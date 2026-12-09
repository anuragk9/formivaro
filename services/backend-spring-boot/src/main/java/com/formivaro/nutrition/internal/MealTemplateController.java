package com.formivaro.nutrition.internal;

import com.formivaro.identity.FitnessAccountAccess;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.*;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/v1/me/nutrition/templates")
public class MealTemplateController {
    private final JdbcTemplate jdbc;
    private final FitnessAccountAccess access;
    public MealTemplateController(JdbcTemplate jdbc,FitnessAccountAccess access) {this.jdbc=jdbc;this.access=access;}
    public record Item(UUID foodId,BigDecimal grams) {}
    public record Input(String name,List<Item> items) {}
    public record Detail(UUID foodId,String foodName,BigDecimal grams) {}
    public record Template(UUID id,String name,List<Detail> items) {}
    private record Header(UUID id,String name) {}
    private static ResponseStatusException error(HttpStatus status,String message){return new ResponseStatusException(status,message);}
    private List<Detail> items(UUID owner,UUID id){return jdbc.query("""
        select i.food_id,f.name,i.grams from nutrition.meal_template_item i
        join nutrition.food f on f.user_id=i.user_id and f.id=i.food_id
        where i.user_id=? and i.template_id=? order by i.position
        """,(r,n)->new Detail(r.getObject(1,UUID.class),r.getString(2),r.getBigDecimal(3)),owner,id);}
    @GetMapping @Transactional
    public List<Template> list(@AuthenticationPrincipal Jwt jwt){
        UUID owner=access.requireVerifiedAdult(jwt).id();
        return jdbc.query("select id,name from nutrition.meal_template where user_id=? and name is not null order by lower(name),id",
            (r,n)->new Header(r.getObject(1,UUID.class),r.getString(2)),owner).stream()
            .map(h->new Template(h.id(),h.name(),items(owner,h.id()))).toList();
    }
    @PutMapping("/{id}") @Transactional
    public Template create(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestBody Input input){
        UUID owner=access.requireVerifiedAdult(jwt).id();
        if(input==null||input.name()==null||input.name().strip().isEmpty()||input.name().strip().length()>80||input.items()==null||input.items().isEmpty()||input.items().size()>20)
            throw error(HttpStatus.BAD_REQUEST,"Choose a name and 1–20 foods");
        String name=input.name().strip();
        var normalized=new ArrayList<Item>();
        for(var item:input.items()){
            if(item==null||item.foodId()==null||item.grams()==null||item.grams().signum()<=0||item.grams().compareTo(BigDecimal.valueOf(5000))>0||item.grams().stripTrailingZeros().scale()>3)
                throw error(HttpStatus.BAD_REQUEST,"Invalid portion");
            normalized.add(new Item(item.foodId(),item.grams().setScale(3,RoundingMode.UNNECESSARY)));
        }
        var existing=jdbc.query("select id,name from nutrition.meal_template where user_id=? and id=?",(r,n)->new Header(r.getObject(1,UUID.class),r.getString(2)),owner,id);
        if(!existing.isEmpty()){
            var old=existing.getFirst();var details=items(owner,id);
            if(name.equals(old.name())&&normalized.equals(details.stream().map(d->new Item(d.foodId(),d.grams())).toList()))return new Template(id,name,details);
            throw error(HttpStatus.CONFLICT,"Template already used or removed");
        }
        if(jdbc.queryForObject("select count(*) from nutrition.meal_template where user_id=? and name is not null",Long.class,owner)>=100)
            throw error(HttpStatus.CONFLICT,"Limit of 100 saved meals reached");
        for(var item:normalized)if(!Boolean.TRUE.equals(jdbc.queryForObject("select exists(select 1 from nutrition.food where user_id=? and id=?)",Boolean.class,owner,item.foodId())))
            throw error(HttpStatus.NOT_FOUND,"Food not found");
        jdbc.update("insert into nutrition.meal_template(user_id,id,name) values(?,?,?)",owner,id,name);
        for(int i=0;i<normalized.size();i++){var item=normalized.get(i);jdbc.update("insert into nutrition.meal_template_item(user_id,template_id,position,food_id,grams) values(?,?,?,?,?)",owner,id,i,item.foodId(),item.grams());}
        return new Template(id,name,items(owner,id));
    }
    @DeleteMapping("/{id}") @ResponseStatus(HttpStatus.NO_CONTENT) @Transactional
    public void delete(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id){
        UUID owner=access.requireVerifiedAdult(jwt).id();
        // Keep an opaque tombstone to prevent a lost create response from resurrecting a removed template.
        jdbc.update("delete from nutrition.meal_template_item where user_id=? and template_id=?",owner,id);
        jdbc.update("update nutrition.meal_template set name=null where user_id=? and id=?",owner,id);
    }
}
