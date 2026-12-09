package com.formivaro.privacy;

import java.util.*;
import org.springframework.http.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

/** Account lifecycle is independent of fitness eligibility. No caller-supplied owner IDs. */
@RestController
@RequestMapping("/api/v1/me/privacy")
public class PrivacyController {
    private final JdbcTemplate jdbc;
    public PrivacyController(JdbcTemplate jdbc){this.jdbc=jdbc;}
    private record Account(UUID id,String status){}
    private Account lock(Jwt jwt){
        return jdbc.query("""
            select u.id,u.status from identity.user_account u join identity.identity_subject s on s.user_id=u.id
            where s.issuer=? and s.subject=? for update of u
            """,(r,n)->new Account(r.getObject(1,UUID.class),r.getString(2)),jwt.getClaimAsString("iss"),jwt.getSubject())
            .stream().findFirst().orElseThrow(()->new ResponseStatusException(HttpStatus.NOT_FOUND,"Account not provisioned"));
    }
    private static final Map<String,String> EXPORT=Map.ofEntries(
        Map.entry("profile","select id,status,adult_verified_at,time_zone,locale,display_name,created_at,updated_at,version from identity.user_account where id=?"),
        Map.entry("preferences","select * from identity.fitness_preferences where user_id=?"),
        Map.entry("foods","select * from nutrition.food where user_id=? order by id"),
        Map.entry("diary","select * from nutrition.diary_entry where user_id=? order by diary_date,id"),
        Map.entry("favorites","select * from nutrition.favorite_food where user_id=?"),
        Map.entry("goal","select * from nutrition.personal_goal where user_id=?"),
        Map.entry("mealTemplates","select * from nutrition.meal_template where user_id=? and name is not null order by id"),
        Map.entry("mealTemplateItems","select * from nutrition.meal_template_item where user_id=? order by template_id,position"),
        Map.entry("workoutSets","select * from workout.set_log where user_id=? order by log_date,id"),
        Map.entry("wellness","select * from wellness.daily_log where user_id=? order by log_date")
    );
    // Explicit dependency order. No dynamic SQL identifiers from clients.
    private static final List<String> PURGE=List.of("nutrition.photo_quota_user","nutrition.meal_template_item","nutrition.meal_template","nutrition.favorite_food","nutrition.diary_entry","nutrition.deleted_entry","nutrition.food","nutrition.personal_goal","workout.set_log","workout.deleted_set","wellness.daily_log","identity.fitness_preferences");
    @GetMapping("/export") @Transactional
    public ResponseEntity<Map<String,Object>> export(@AuthenticationPrincipal Jwt jwt){
        var account=lock(jwt);
        if(!Set.of("ACTIVE","LOCKED").contains(account.status()))throw new ResponseStatusException(HttpStatus.CONFLICT,"Account deletion in progress");
        Map<String,Object> body=new LinkedHashMap<>();
        body.put("formatVersion",1);body.put("exportedAt",java.time.Instant.now().toString());
        EXPORT.forEach((name,sql)->body.put(name,jdbc.queryForList(sql,account.id())));
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).header(HttpHeaders.CONTENT_DISPOSITION,"attachment; filename=\"formivaro-data.json\"").contentType(MediaType.APPLICATION_JSON).body(body);
    }
    public record Confirmation(String confirmation){}
    public record Deletion(String status){}
    @GetMapping("/deletion") @Transactional
    public ResponseEntity<Deletion> status(@AuthenticationPrincipal Jwt jwt){return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(new Deletion(lock(jwt).status()));}
    @PostMapping("/deletion") @Transactional
    public ResponseEntity<Deletion> delete(@AuthenticationPrincipal Jwt jwt,@RequestBody Confirmation confirmation){
        if(confirmation==null||!"DELETE".equals(confirmation.confirmation()))throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Explicit confirmation required");
        var account=lock(jwt);
        if(Set.of("DELETING","DELETED").contains(account.status()))return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(new Deletion(account.status()));
        for(String table:PURGE)jdbc.update("delete from "+table+" where user_id=?",account.id());
        // Retain issuer/subject to block provisioning from existing tokens until the IdP cleanup is complete.
        jdbc.update("""
            update identity.user_account set status='DELETING',adult_verified_at=null,display_name=null,
                time_zone='UTC',locale='en',deletion_started_at=now(),updated_at=now(),version=version+1 where id=?
            """,account.id());
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).body(new Deletion("DELETING"));
    }
}
