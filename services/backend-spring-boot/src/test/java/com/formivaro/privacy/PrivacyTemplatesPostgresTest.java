package com.formivaro.privacy;

import com.formivaro.identity.FitnessAccountAccess;
import com.formivaro.identity.internal.IdentityService;
import com.formivaro.nutrition.internal.MealTemplateController;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.*;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.*;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.server.ResponseStatusException;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.*;
import static org.junit.jupiter.api.Assertions.*;

@Testcontainers
class PrivacyTemplatesPostgresTest {
    @Container static final PostgreSQLContainer<?> postgres=new PostgreSQLContainer<>("postgres:17");
    static JdbcTemplate jdbc;
    static TransactionTemplate tx;
    static IdentityService identity;
    static PrivacyController privacy;
    static MealTemplateController templates;
    @BeforeAll static void setup(){
        var ds=new DriverManagerDataSource(postgres.getJdbcUrl(),postgres.getUsername(),postgres.getPassword());
        Flyway.configure().dataSource(ds).target("9").load().migrate();
        Flyway.configure().dataSource(ds).load().migrate();
        jdbc=new JdbcTemplate(ds);tx=new TransactionTemplate(new DataSourceTransactionManager(ds));
        identity=new IdentityService(jdbc);privacy=new PrivacyController(jdbc);templates=new MealTemplateController(jdbc,new FitnessAccountAccess(identity,jdbc));
    }
    static Jwt account(boolean verified){
        var jwt=Jwt.withTokenValue("test").header("alg","RS256").issuer("http://localhost:8081/realms/formivaro")
            .subject(UUID.randomUUID().toString()).issuedAt(Instant.now()).expiresAt(Instant.now().plusSeconds(300)).build();
        var profile=tx.execute(s->identity.provision(jwt));
        if(verified)jdbc.update("update identity.user_account set adult_verified_at=now() where id=?",profile.id());
        return jwt;
    }
    static UUID food(Jwt jwt,String name){
        UUID owner=identity.get(jwt).id(),id=UUID.randomUUID();
        jdbc.update("insert into nutrition.food(user_id,id,name,kcal_per_100g,protein_per_100g,carbs_per_100g,fat_per_100g) values(?,?,?,200,10,30,4)",owner,id,name);return id;
    }
    static MealTemplateController.Input input(UUID food){return new MealTemplateController.Input("Synthetic lunch",List.of(new MealTemplateController.Item(food,new BigDecimal("150.000"))));}
    static void status(int expected,Runnable work){assertEquals(expected,assertThrows(ResponseStatusException.class,work::run).getStatusCode().value());}
    @Test void templatesAreIsolatedIdempotentAndCannotResurrect(){
        var a=account(true);var b=account(true);var unverified=account(false);var f=food(a,"Test label");var id=UUID.randomUUID();
        var saved=tx.execute(s->templates.create(a,id,input(f)));
        assertEquals(saved,tx.execute(s->templates.create(a,id,input(f))));
        assertEquals(1,tx.execute(s->templates.list(a)).size());assertTrue(tx.execute(s->templates.list(b)).isEmpty());
        status(404,()->tx.execute(s->templates.create(b,id,input(f))));
        status(403,()->tx.execute(s->templates.list(unverified)));
        tx.executeWithoutResult(s->templates.delete(b,id));assertEquals(1,tx.execute(s->templates.list(a)).size());
        tx.executeWithoutResult(s->templates.delete(a,id));assertTrue(tx.execute(s->templates.list(a)).isEmpty());
        status(409,()->tx.execute(s->templates.create(a,id,input(f))));
    }
    @Test void exportAndDeletionAreScopedAndBlockReprovision(){
        var a=account(true);var b=account(true);var owner=identity.get(a).id();var other=identity.get(b).id();var f=food(a,"Only account A");food(b,"Only account B");
        tx.execute(s->templates.create(a,UUID.randomUUID(),input(f)));
        jdbc.update("insert into nutrition.diary_entry(user_id,id,food_id,diary_date,meal,grams) values(?,?,?,current_date,'LUNCH',150)",owner,UUID.randomUUID(),f);
        jdbc.update("insert into nutrition.favorite_food values(?,?)",owner,f);
        jdbc.update("insert into nutrition.photo_quota_user(user_id,quota_date,attempts) values(?,current_date,1)",owner);
        jdbc.update("insert into nutrition.personal_goal(user_id,kcal) values(?,2000)",owner);
        jdbc.update("insert into workout.set_log(user_id,id,exercise_id,exercise_name,log_date,reps,weight_kg) values(?,?,'test','Test',current_date,8,0)",owner,UUID.randomUUID());
        jdbc.update("insert into wellness.daily_log(user_id,log_date,water_ml) values(?,current_date,250)",owner);
        jdbc.update("insert into identity.fitness_preferences(user_id,goal,experience,equipment,workout_days,duration_minutes) values(?,'General fitness','Beginner','Gym',5,30)",owner);
        var export=tx.execute(s->privacy.export(a));
        assertTrue(export.getHeaders().getCacheControl().contains("no-store"));
        assertTrue(export.getBody().toString().contains("Only account A"));assertFalse(export.getBody().toString().contains("Only account B"));
        status(400,()->tx.execute(s->privacy.delete(a,new PrivacyController.Confirmation("no"))));
        assertEquals("DELETING",tx.execute(s->privacy.delete(a,new PrivacyController.Confirmation("DELETE"))).getBody().status());
        assertEquals("DELETING",tx.execute(s->privacy.delete(a,new PrivacyController.Confirmation("DELETE"))).getBody().status());
        for(String table:List.of("nutrition.photo_quota_user","nutrition.meal_template_item","nutrition.meal_template","nutrition.favorite_food","nutrition.diary_entry","nutrition.deleted_entry","nutrition.food","nutrition.personal_goal","workout.set_log","workout.deleted_set","wellness.daily_log","identity.fitness_preferences"))
            assertEquals(0L,jdbc.queryForObject("select count(*) from "+table+" where user_id=?",Long.class,owner),table);
        assertEquals(1L,jdbc.queryForObject("select count(*) from nutrition.food where user_id=?",Long.class,other));
        status(403,()->tx.execute(s->identity.provision(a)));status(403,()->tx.execute(s->templates.list(a)));
        status(409,()->tx.execute(s->privacy.export(a)));
    }
    @Test void unverifiedCanManagePrivacy(){
        var jwt=account(false);
        assertEquals(200,tx.execute(s->privacy.export(jwt)).getStatusCode().value());
        assertEquals("DELETING",tx.execute(s->privacy.delete(jwt,new PrivacyController.Confirmation("DELETE"))).getBody().status());
    }

    @Test void retentionPreservesCurrentHistoryAndReusableFoods() {
        var a=account(true); var owner=identity.get(a).id(); var f=food(a,"Reusable label");
        var template=UUID.randomUUID(); tx.execute(s->templates.create(a,template,input(f)));
        jdbc.update("insert into nutrition.favorite_food values(?,?)",owner,f);
        jdbc.update("update identity.user_account set time_zone='Asia/Kolkata' where id=?",owner);
        var cutoff=jdbc.query("select ((current_timestamp at time zone 'Asia/Kolkata')::date - interval '1 year')::date",(r,n)->r.getObject(1,LocalDate.class)).getFirst();
        var old=UUID.randomUUID();var recent=UUID.randomUUID();
        jdbc.update("insert into nutrition.diary_entry(user_id,id,food_id,diary_date,meal,grams) values(?,?,?,?,'LUNCH',150)",owner,old,f,cutoff);
        jdbc.update("insert into nutrition.diary_entry(user_id,id,food_id,diary_date,meal,grams) values(?,?,?,?,'LUNCH',150)",owner,recent,f,cutoff.plusDays(1));
        var oldSet=UUID.randomUUID();var recentSet=UUID.randomUUID();
        jdbc.update("insert into workout.set_log(user_id,id,exercise_id,exercise_name,log_date,reps,weight_kg) values(?,?,'test','Test',?,8,0)",owner,oldSet,cutoff);
        jdbc.update("insert into workout.set_log(user_id,id,exercise_id,exercise_name,log_date,reps,weight_kg) values(?,?,'test','Test',?,8,0)",owner,recentSet,cutoff.plusDays(1));
        jdbc.update("insert into wellness.daily_log(user_id,log_date,water_ml) values(?,?,250)",owner,cutoff);
        jdbc.update("insert into wellness.daily_log(user_id,log_date,water_ml) values(?,?,250)",owner,cutoff.plusDays(1));
        var tm=new DataSourceTransactionManager(jdbc.getDataSource());
        var retention=new HistoryRetention(jdbc,tm); retention.runBatch(); retention.runBatch();
        assertEquals(1L,jdbc.queryForObject("select count(*) from nutrition.diary_entry where user_id=? and id=?",Long.class,owner,recent));
        assertEquals(0L,jdbc.queryForObject("select count(*) from nutrition.diary_entry where user_id=? and id=?",Long.class,owner,old));
        assertEquals(1L,jdbc.queryForObject("select count(*) from nutrition.deleted_entry where user_id=? and id=?",Long.class,owner,old));
        assertEquals(1L,jdbc.queryForObject("select count(*) from workout.deleted_set where user_id=? and id=?",Long.class,owner,oldSet));
        assertEquals(1L,jdbc.queryForObject("select count(*) from workout.set_log where user_id=? and id=?",Long.class,owner,recentSet));
        assertEquals(1L,jdbc.queryForObject("select count(*) from wellness.daily_log where user_id=?",Long.class,owner));
        for(String table:List.of("nutrition.food","nutrition.favorite_food","nutrition.meal_template","nutrition.meal_template_item"))
            assertEquals(1L,jdbc.queryForObject("select count(*) from "+table+" where user_id=?",Long.class,owner),table);
    }
}
