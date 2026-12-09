package com.formivaro.nutrition.internal;

import com.formivaro.identity.FitnessAccountAccess;
import java.util.Optional;
import java.time.LocalDate;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
class CatalogStorage {
    private final JdbcTemplate jdbc;
    private final FitnessAccountAccess accounts;
    CatalogStorage(JdbcTemplate jdbc,FitnessAccountAccess accounts){this.jdbc=jdbc;this.accounts=accounts;}
    @Transactional public void authorize(Jwt jwt){accounts.requireVerifiedAdult(jwt);}
    // Reservation commits before any provider I/O. A failed or timed-out attempt still counts.
    @Value("${FORMIVARO_SCAN_GLOBAL_DAILY_LIMIT:20}") private int globalLimit=20;
    @Value("${FORMIVARO_SCAN_USER_DAILY_LIMIT:5}") private int userLimit=5;
    @Transactional public void reservePhotoAttempt(Jwt jwt){
        var owner=accounts.requireVerifiedAdult(jwt).id();
        if(globalLimit<1 || globalLimit>10000 || userLimit<1 || userLimit>globalLimit)
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"Invalid scanner quota configuration");
        LocalDate day=jdbc.query("select (current_timestamp at time zone 'UTC')::date",(r,n)->r.getObject(1,LocalDate.class)).getFirst();
        int global=jdbc.update("""
            insert into nutrition.photo_quota_global(quota_date,attempts) values (?,1)
            on conflict (quota_date) do update set attempts=photo_quota_global.attempts+1
            where photo_quota_global.attempts < ?
            """,day,globalLimit);
        if(global!=1)throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,"Daily photo quota reached");
        int personal=jdbc.update("""
            insert into nutrition.photo_quota_user(user_id,quota_date,attempts) values (?,?,1)
            on conflict (user_id,quota_date) do update set attempts=photo_quota_user.attempts+1
            where photo_quota_user.attempts < ?
            """,owner,day,userLimit);
        // Runtime exception rolls back the global reservation if the user quota is exhausted.
        if(personal!=1)throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,"Daily photo quota reached");
    }
    @Transactional public Optional<NutritionService.Food> existing(Jwt jwt,long fdcId){
        return find(accounts.requireVerifiedAdult(jwt).id(),fdcId);
    }
    @Transactional public NutritionService.Food save(Jwt jwt,long fdcId,NutritionService.FoodInput input){
        var owner=accounts.requireVerifiedAdult(jwt).id();
        var existing=find(owner,fdcId);
        if(existing.isPresent())return existing.get();
        var f=NutritionService.validateFood(UUID.randomUUID(),input);
        jdbc.update("""
            insert into nutrition.food(user_id,id,name,kcal_per_100g,protein_per_100g,carbs_per_100g,fat_per_100g,source,fdc_id)
            values (?,?,?,?,?,?,?,'USDA_FDC',?)
            """,owner,f.id(),f.name(),f.kcalPer100g(),f.proteinPer100g(),f.carbsPer100g(),f.fatPer100g(),fdcId);
        return find(owner,fdcId).orElseThrow();
    }
    @Transactional public NutritionService.Food saveIndian(Jwt jwt,String id,NutritionService.FoodInput input){
        var owner=accounts.requireVerifiedAdult(jwt).id();
        var old=findIndian(owner,id); if(old.isPresent())return old.get();
        var f=NutritionService.validateFood(UUID.randomUUID(),input);
        jdbc.update("""
            insert into nutrition.food(user_id,id,name,kcal_per_100g,protein_per_100g,carbs_per_100g,fat_per_100g,source,indian_id)
            values (?,?,?,?,?,?,?,'KATORI_INDIAN',?)
            """,owner,f.id(),f.name(),f.kcalPer100g(),f.proteinPer100g(),f.carbsPer100g(),f.fatPer100g(),id);
        return findIndian(owner,id).orElseThrow();
    }
    private Optional<NutritionService.Food> findIndian(UUID owner,String id){
        return jdbc.query("""
            select id,name,kcal_per_100g,protein_per_100g,carbs_per_100g,fat_per_100g,source
            from nutrition.food where user_id=? and indian_id=?
            """,NutritionService::mapFood,owner,id).stream().findFirst();
    }
    private Optional<NutritionService.Food> find(UUID owner,long fdcId){
        return jdbc.query("""
            select id,name,kcal_per_100g,protein_per_100g,carbs_per_100g,fat_per_100g,source
            from nutrition.food where user_id=? and fdc_id=?
            """,NutritionService::mapFood,owner,fdcId).stream().findFirst();
    }
}
