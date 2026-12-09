package com.formivaro.nutrition.internal;

import com.formivaro.identity.FitnessAccountAccess;
import com.formivaro.identity.internal.IdentityService;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.UUID;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.server.ResponseStatusException;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import static org.junit.jupiter.api.Assertions.*;

@Testcontainers
class NutritionPostgresTest {
    @Container static final PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:17");
    static JdbcTemplate jdbc;
    static TransactionTemplate tx;
    static IdentityService identity;
    static NutritionService nutrition;

    @BeforeAll static void setup() {
        var ds = new DriverManagerDataSource(postgres.getJdbcUrl(),postgres.getUsername(),postgres.getPassword());
        Flyway.configure().dataSource(ds).target("3").load().migrate();
        Flyway.configure().dataSource(ds).load().migrate();
        jdbc = new JdbcTemplate(ds);
        tx = new TransactionTemplate(new DataSourceTransactionManager(ds));
        identity = new IdentityService(jdbc);
        nutrition = new NutritionService(jdbc,new FitnessAccountAccess(identity,jdbc));
    }
    static Jwt account(boolean verified) {
        var jwt=Jwt.withTokenValue("test").header("alg","RS256").issuer("http://localhost:8081/realms/formivaro")
            .subject(UUID.randomUUID().toString()).issuedAt(Instant.now()).expiresAt(Instant.now().plusSeconds(300)).build();
        var profile=tx.execute(s->identity.provision(jwt));
        // Only a synthetic test fixture, not an application verification endpoint.
        if (verified) jdbc.update("update identity.user_account set adult_verified_at=now() where id=?",profile.id());
        return jwt;
    }
    static BigDecimal d(String s) { return new BigDecimal(s); }
    static NutritionService.FoodInput food() {
        return new NutritionService.FoodInput("Synthetic label",d("200"),d("10"),d("30"),d("4"));
    }
    static LocalDate today() { return LocalDate.now(java.time.ZoneId.of("Asia/Kolkata")); }
    static NutritionService.EntryInput entry(UUID food,LocalDate date,String grams,Long version) {
        return new NutritionService.EntryInput(food,date,NutritionService.Meal.LUNCH,d(grams),version);
    }
    static void status(int status,Runnable action) {
        assertEquals(status,assertThrows(ResponseStatusException.class,action::run).getStatusCode().value());
    }
    @Test void savesSearchesCalculatesEditsAndDeletes() {
        var jwt=account(true); var foodId=UUID.randomUUID(); var id=UUID.randomUUID(); var date=today();
        var f=tx.execute(s->nutrition.createFood(jwt,foodId,food()));
        assertEquals(f,tx.execute(s->nutrition.createFood(jwt,foodId,food())));
        assertEquals(1,tx.execute(s->nutrition.search(jwt,"SYNTHETIC",30,0)).size());
        assertTrue(tx.execute(s->nutrition.search(jwt,"%",30,0)).isEmpty());
        var initial=entry(foodId,date,"150",null);
        var e=tx.execute(s->nutrition.saveEntry(jwt,id,initial));
        assertEquals(d("300.00"),e.nutrients().kcal());
        assertEquals(d("15.00"),e.nutrients().protein());
        assertEquals(d("45.00"),e.nutrients().carbs());
        assertEquals(d("6.00"),e.nutrients().fat());
        assertEquals(e,tx.execute(s->nutrition.saveEntry(jwt,id,initial)));
        var otherId=UUID.randomUUID();
        tx.execute(s->nutrition.saveEntry(jwt,otherId,entry(foodId,date,"50",null)));
        var day=tx.execute(s->nutrition.day(jwt,date));
        assertEquals(2,day.entries().size()); assertEquals(d("400.00"),day.totals().kcal());
        var edited=tx.execute(s->nutrition.saveEntry(jwt,id,entry(foodId,date,"100",0L)));
        assertEquals(1L,edited.version());
        assertEquals(d("300.00"),tx.execute(s->nutrition.day(jwt,date)).totals().kcal());
        status(409,()->tx.execute(s->nutrition.saveEntry(jwt,id,entry(foodId,date,"75",0L))));
        status(409,()->tx.executeWithoutResult(s->nutrition.deleteEntry(jwt,id,0)));
        tx.executeWithoutResult(s->nutrition.deleteEntry(jwt,id,1));
        tx.executeWithoutResult(s->nutrition.deleteEntry(jwt,id,1));
        assertEquals(d("100.00"),tx.execute(s->nutrition.day(jwt,date)).totals().kcal());
        status(409,()->tx.execute(s->nutrition.saveEntry(jwt,id,initial)));
    }
    @Test void rejectsCrossUserAccessAndUnverifiedOrLockedAccounts() {
        var a=account(true); var b=account(true); var minor=account(false);
        var foodId=UUID.randomUUID(); var id=UUID.randomUUID(); var date=today();
        tx.execute(s->nutrition.createFood(a,foodId,food()));
        tx.execute(s->nutrition.saveEntry(a,id,entry(foodId,date,"100",null)));
        assertTrue(tx.execute(s->nutrition.search(b,"",30,0)).isEmpty());
        assertTrue(tx.execute(s->nutrition.day(b,date)).entries().isEmpty());
        status(404,()->tx.execute(s->nutrition.saveEntry(b,UUID.randomUUID(),entry(foodId,date,"100",null))));
        status(404,()->tx.executeWithoutResult(s->nutrition.deleteEntry(b,id,0)));
        status(403,()->tx.execute(s->nutrition.day(minor,date)));
        jdbc.update("update identity.user_account set status='LOCKED' where id=?",identity.get(a).id());
        status(403,()->tx.execute(s->nutrition.search(a,"",30,0)));
    }
    @Test void rejectsInvalidDatesPortionsAndLabels() {
        var jwt=account(true); var foodId=UUID.randomUUID(); var id=UUID.randomUUID(); var date=today();
        tx.execute(s->nutrition.createFood(jwt,foodId,food()));
        status(400,()->tx.execute(s->nutrition.saveEntry(jwt,id,entry(foodId,date,"0",null))));
        status(400,()->tx.execute(s->nutrition.saveEntry(jwt,id,entry(foodId,date.plusDays(1),"100",null))));
        status(400,()->tx.execute(s->nutrition.day(jwt,date.minusYears(1))));
        var invalid=new NutritionService.FoodInput("Invalid",d("100"),d("60"),d("50"),d("0"));
        status(400,()->tx.execute(s->nutrition.createFood(jwt,UUID.randomUUID(),invalid)));
        status(409,()->tx.execute(s->nutrition.createFood(jwt,foodId,
            new NutritionService.FoodInput("Changed",d("200"),d("10"),d("30"),d("4")))));
    }
    @Test void importsImmutableSourceOncePerAccount() {
        var a=account(true); var b=account(true); var unverified=account(false);
        var store=new CatalogStorage(jdbc,new FitnessAccountAccess(identity,jdbc));
        long fdc=12345L;
        var first=tx.execute(s->store.save(a,fdc,food()));
        assertEquals("USDA_FDC",first.source());
        assertEquals(first,tx.execute(s->store.save(a,fdc,new NutritionService.FoodInput("Changed",d("100"),d("10"),d("30"),d("4")))));
        assertEquals(first,tx.execute(s->store.existing(a,fdc)).orElseThrow());
        assertEquals(first,tx.execute(s->nutrition.search(a,"",30,0)).getFirst());
        assertTrue(tx.execute(s->store.existing(b,fdc)).isEmpty());
        assertNotEquals(first.id(),tx.execute(s->store.save(b,fdc,food())).id());
        status(403,()->tx.execute(s->store.existing(unverified,fdc)));
        status(409,()->tx.execute(s->nutrition.createFood(a,first.id(),food())));
        var e=tx.execute(s->nutrition.saveEntry(a,UUID.randomUUID(),entry(first.id(),today(),"150",null)));
        assertEquals(d("300.00"),e.nutrients().kcal());
    }
    @Test void importsIndianFoodOncePerOwner() {
        var a=account(true); var b=account(true); var unverified=account(false);
        var store=new CatalogStorage(jdbc,new FitnessAccountAccess(identity,jdbc));
        String ref="2026.11.17:synthetic:home";
        var first=tx.execute(s->store.saveIndian(a,ref,food()));
        assertEquals("KATORI_INDIAN",first.source());
        assertEquals(first,tx.execute(s->store.saveIndian(a,ref,food())));
        assertNotEquals(first.id(),tx.execute(s->store.saveIndian(b,ref,food())).id());
        status(403,()->tx.execute(s->store.saveIndian(unverified,ref,food())));
        assertEquals(d("300.00"),tx.execute(s->nutrition.saveEntry(a,UUID.randomUUID(),entry(first.id(),today(),"150",null))).nutrients().kcal());
    }
    @Test void favoritesAndGoalsAreOwnerScopedAndVersioned() {
        var a=account(true);var b=account(true);var unverified=account(false);var id=UUID.randomUUID();
        var c=new NutritionConvenienceController(jdbc,new FitnessAccountAccess(identity,jdbc),nutrition);
        tx.execute(s->nutrition.createFood(a,id,food()));
        tx.executeWithoutResult(s->c.favorite(a,id));tx.executeWithoutResult(s->c.favorite(a,id));
        assertEquals(java.util.List.of(id),tx.execute(s->c.favorites(a)));
        assertEquals(id,tx.execute(s->c.favoriteFoods(a,"Synthetic",0)).getFirst().id());
        assertTrue(tx.execute(s->c.favorites(b)).isEmpty());
        status(404,()->tx.executeWithoutResult(s->c.favorite(b,id)));
        status(403,()->tx.execute(s->c.favorites(unverified)));
        var first=tx.execute(s->c.setGoal(a,new NutritionConvenienceController.GoalInput(2000,-1L)));
        assertEquals(0L,first.version());
        assertEquals(2000,tx.execute(s->nutrition.day(a,today())).goalKcal().intValue());
        assertNull(tx.execute(s->nutrition.day(b,today())).goalKcal());
        status(409,()->tx.execute(s->c.setGoal(a,new NutritionConvenienceController.GoalInput(1800,-1L))));
        tx.executeWithoutResult(s->c.clearGoal(a,0));
        assertNull(tx.execute(s->c.goal(a)).kcal());
        assertEquals(1L,tx.execute(s->c.goal(a)).version());
        assertEquals(2L,tx.execute(s->c.setGoal(a,new NutritionConvenienceController.GoalInput(2100,1L))).version());
        tx.executeWithoutResult(s->c.unfavorite(a,id));assertTrue(tx.execute(s->c.favorites(a)).isEmpty());
    }
    @Test void externalFavoritesExposeExactSourceIdsOnlyForOwner() {
        var a=account(true);var b=account(true);var unverified=account(false);
        var c=new NutritionConvenienceController(jdbc,new FitnessAccountAccess(identity,jdbc),nutrition);
        var store=new CatalogStorage(jdbc,new FitnessAccountAccess(identity,jdbc));
        String ref="2026.11.17:synthetic:home";
        var indian=tx.execute(s->store.saveIndian(a,ref,food()));
        var usda=tx.execute(s->store.save(a,123456L,food()));
        var other=tx.execute(s->store.saveIndian(b,ref,food()));
        var custom=tx.execute(s->nutrition.createFood(a,UUID.randomUUID(),food()));
        tx.executeWithoutResult(s->{c.favorite(a,indian.id());c.favorite(a,usda.id());c.favorite(a,custom.id());c.favorite(b,other.id());});
        var refs=tx.execute(s->c.favoriteSources(a));
        assertEquals(2,refs.size());
        assertTrue(refs.contains(new NutritionConvenienceController.FavoriteSource(indian.id(),null,ref)));
        assertTrue(refs.contains(new NutritionConvenienceController.FavoriteSource(usda.id(),123456L,null)));
        assertEquals(java.util.List.of(new NutritionConvenienceController.FavoriteSource(other.id(),null,ref)),tx.execute(s->c.favoriteSources(b)));
        status(403,()->tx.execute(s->c.favoriteSources(unverified)));
        tx.executeWithoutResult(s->c.unfavorite(a,indian.id()));
        assertEquals(1,tx.execute(s->c.favoriteSources(a)).size());
        assertEquals(1,tx.execute(s->c.favoriteSources(b)).size());
    }
    @Test void batchIsAtomicAndRetryDoesNotDuplicate() {
        var a=account(true);var b=account(true);var id=UUID.randomUUID();var other=UUID.randomUUID();
        var c=new NutritionConvenienceController(jdbc,new FitnessAccountAccess(identity,jdbc),nutrition);
        tx.execute(s->nutrition.createFood(a,id,food()));tx.execute(s->nutrition.createFood(b,other,food()));
        var item=new NutritionConvenienceController.BatchItem(UUID.randomUUID(),entry(id,today(),"100",null));
        var invalid=new NutritionConvenienceController.BatchItem(UUID.randomUUID(),entry(other,today(),"100",null));
        status(404,()->tx.execute(s->c.batch(a,java.util.List.of(item,invalid))));
        assertTrue(tx.execute(s->nutrition.day(a,today())).entries().isEmpty());
        var second=new NutritionConvenienceController.BatchItem(UUID.randomUUID(),entry(id,today(),"150",null));
        var batch=java.util.List.of(item,second);
        assertEquals(2,tx.execute(s->c.batch(a,batch)).size());
        assertEquals(2,tx.execute(s->c.batch(a,batch)).size());
        assertEquals(2,tx.execute(s->nutrition.day(a,today())).entries().size());
        assertEquals(d("500.00"),tx.execute(s->nutrition.day(a,today())).totals().kcal());
        status(400,()->tx.execute(s->c.batch(a,java.util.List.of(item,item))));
    }

    @Test void photoQuotaPersistsAndRollsBackExhaustedUserReservations() {
        var a=account(true);var b=account(true);var unverified=account(false);
        var storage=new CatalogStorage(jdbc,new FitnessAccountAccess(identity,jdbc));
        var restarted=new CatalogStorage(jdbc,new FitnessAccountAccess(identity,jdbc));
        var day=jdbc.query("select (current_timestamp at time zone 'Asia/Kolkata')::date",(r,n)->r.getObject(1,LocalDate.class)).getFirst();
        tx.executeWithoutResult(t->jdbc.update("delete from nutrition.photo_quota_global where quota_date=?",day));
        for(int i=0;i<5;i++)tx.executeWithoutResult(t->storage.reservePhotoAttempt(a));
        status(429,()->tx.executeWithoutResult(t->restarted.reservePhotoAttempt(a)));
        status(403,()->tx.executeWithoutResult(t->storage.reservePhotoAttempt(unverified)));
        assertEquals(5,jdbc.queryForObject("select attempts from nutrition.photo_quota_global where quota_date=?",Integer.class,day));
        tx.executeWithoutResult(t->restarted.reservePhotoAttempt(b));
        assertEquals(6,jdbc.queryForObject("select attempts from nutrition.photo_quota_global where quota_date=?",Integer.class,day));
        jdbc.update("update nutrition.photo_quota_global set attempts=20 where quota_date=?",day);
        status(429,()->tx.executeWithoutResult(t->storage.reservePhotoAttempt(b)));
        assertEquals(1,jdbc.queryForObject("select attempts from nutrition.photo_quota_user where user_id=? and quota_date=?",Integer.class,identity.get(b).id(),day));
    }
}
