package com.formivaro.nutrition.internal;

import com.formivaro.identity.FitnessAccountAccess;
import java.util.*;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/v1/me/nutrition")
public class NutritionConvenienceController {
    private final JdbcTemplate jdbc;
    private final FitnessAccountAccess access;
    private final NutritionService nutrition;
    public NutritionConvenienceController(JdbcTemplate jdbc,FitnessAccountAccess access,NutritionService nutrition) {
        this.jdbc=jdbc;this.access=access;this.nutrition=nutrition;
    }
    private static ResponseStatusException bad(String message) {return new ResponseStatusException(HttpStatus.BAD_REQUEST,message);}
    @GetMapping("/favorites") @Transactional
    public List<UUID> favorites(@AuthenticationPrincipal Jwt jwt) {
        var owner=access.requireVerifiedAdult(jwt).id();
        return jdbc.query("select food_id from nutrition.favorite_food where user_id=? order by food_id",(r,n)->r.getObject(1,UUID.class),owner);
    }
    public record FavoriteSource(UUID foodId, Long fdcId, String indianId) {}
    @GetMapping("/favorite-sources") @Transactional
    public List<FavoriteSource> favoriteSources(@AuthenticationPrincipal Jwt jwt) {
        var owner=access.requireVerifiedAdult(jwt).id();
        return jdbc.query("""
            select f.id,f.fdc_id,f.indian_id
            from nutrition.favorite_food v join nutrition.food f
              on f.user_id=v.user_id and f.id=v.food_id
            where v.user_id=? and (f.fdc_id is not null or f.indian_id is not null)
            order by f.id
            """,(r,n)->new FavoriteSource(r.getObject(1,UUID.class),r.getObject(2,Long.class),r.getString(3)),owner);
    }
    @GetMapping("/favorite-foods") @Transactional
    public List<NutritionService.Food> favoriteFoods(@AuthenticationPrincipal Jwt jwt,@RequestParam(defaultValue="") String q,@RequestParam(defaultValue="0") int offset) {
        var owner=access.requireVerifiedAdult(jwt).id();
        if(q.length()>120||offset<0||offset>100000)throw bad("Invalid search");
        return jdbc.query("""
            select f.id,f.name,f.kcal_per_100g,f.protein_per_100g,f.carbs_per_100g,f.fat_per_100g,f.source
            from nutrition.food f join nutrition.favorite_food v on v.user_id=f.user_id and v.food_id=f.id
            where f.user_id=? and strpos(lower(f.name),lower(?))>0 order by lower(f.name),f.id limit 30 offset ?
            """,NutritionService::mapFood,owner,q.strip(),offset);
    }
    @PutMapping("/favorites/{id}") @ResponseStatus(HttpStatus.NO_CONTENT) @Transactional
    public void favorite(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id) {
        var owner=access.requireVerifiedAdult(jwt).id();
        if(!Boolean.TRUE.equals(jdbc.queryForObject("select exists(select 1 from nutrition.food where user_id=? and id=?)",Boolean.class,owner,id)))
            throw new ResponseStatusException(HttpStatus.NOT_FOUND,"Food not found");
        jdbc.update("insert into nutrition.favorite_food(user_id,food_id) values(?,?) on conflict do nothing",owner,id);
    }
    @DeleteMapping("/favorites/{id}") @ResponseStatus(HttpStatus.NO_CONTENT) @Transactional
    public void unfavorite(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id) {
        var owner=access.requireVerifiedAdult(jwt).id();
        jdbc.update("delete from nutrition.favorite_food where user_id=? and food_id=?",owner,id);
    }
    public record Goal(Integer kcal,long version) {}
    public record GoalInput(Integer kcal,Long expectedVersion) {}
    private Goal readGoal(UUID owner) {
        var rows=jdbc.query("select kcal,version from nutrition.personal_goal where user_id=?",(r,n)->new Goal(r.getObject(1,Integer.class),r.getLong(2)),owner);
        return rows.isEmpty()?new Goal(null,-1):rows.getFirst();
    }
    @GetMapping("/goal") @Transactional
    public Goal goal(@AuthenticationPrincipal Jwt jwt) {return readGoal(access.requireVerifiedAdult(jwt).id());}
    @PutMapping("/goal") @Transactional
    public Goal setGoal(@AuthenticationPrincipal Jwt jwt,@RequestBody GoalInput input) {
        var owner=access.requireVerifiedAdult(jwt).id();
        if(input==null||input.expectedVersion()==null||input.expectedVersion() < -1||input.kcal()==null||input.kcal()<1||input.kcal()>10000) throw bad("Invalid goal");
        var old=readGoal(owner);
        if(Objects.equals(old.kcal(),input.kcal())) return old;
        if(old.version()!=input.expectedVersion()) throw new ResponseStatusException(HttpStatus.CONFLICT,"Refresh goal");
        if(old.version()==-1)jdbc.update("insert into nutrition.personal_goal(user_id,kcal) values(?,?)",owner,input.kcal());
        else jdbc.update("update nutrition.personal_goal set kcal=?,version=version+1 where user_id=?",input.kcal(),owner);
        return readGoal(owner);
    }
    @DeleteMapping("/goal") @ResponseStatus(HttpStatus.NO_CONTENT) @Transactional
    public void clearGoal(@AuthenticationPrincipal Jwt jwt,@RequestParam long expectedVersion) {
        var owner=access.requireVerifiedAdult(jwt).id();var old=readGoal(owner);
        if(old.kcal()==null)return;
        if(old.version()!=expectedVersion)throw new ResponseStatusException(HttpStatus.CONFLICT,"Refresh goal");
        // Keep monotonically increasing versions across clear/recreate (nullable kcal).
        jdbc.update("update nutrition.personal_goal set kcal=null,version=version+1 where user_id=?",owner);
    }
    public record BatchItem(UUID id,NutritionService.EntryInput entry) {}
    @PostMapping("/batch") @Transactional
    public List<NutritionService.Entry> batch(@AuthenticationPrincipal Jwt jwt,@RequestBody List<BatchItem> items) {
        access.requireVerifiedAdult(jwt);
        if(items==null||items.isEmpty()||items.size()>20)throw bad("Choose 1–20 entries");
        Set<UUID> ids=new HashSet<>();
        for(var item:items)if(item==null||item.id()==null||!ids.add(item.id())||item.entry()==null||item.entry().expectedVersion()!=null)throw bad("Invalid batch item");
        // Each call joins this transaction; any failed item rolls the entire batch back.
        return items.stream().map(item->nutrition.saveEntry(jwt,item.id(),item.entry())).toList();
    }
}
