package com.formivaro.nutrition.internal;

import com.formivaro.identity.FitnessAccountAccess;
import java.util.Optional;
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
