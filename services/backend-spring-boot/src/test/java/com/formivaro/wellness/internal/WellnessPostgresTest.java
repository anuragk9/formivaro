package com.formivaro.wellness.internal;
import com.formivaro.identity.FitnessAccountAccess;
import com.formivaro.identity.internal.IdentityService;
import java.math.BigDecimal;
import java.time.*;
import java.util.UUID;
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
class WellnessPostgresTest {
    @Container static final PostgreSQLContainer<?> db=new PostgreSQLContainer<>("postgres:17");
    static JdbcTemplate jdbc;static TransactionTemplate tx;static IdentityService identity;static WellnessController controller;
    @BeforeAll static void setup(){var ds=new DriverManagerDataSource(db.getJdbcUrl(),db.getUsername(),db.getPassword());Flyway.configure().dataSource(ds).target("7").load().migrate();Flyway.configure().dataSource(ds).load().migrate();jdbc=new JdbcTemplate(ds);tx=new TransactionTemplate(new DataSourceTransactionManager(ds));identity=new IdentityService(jdbc);controller=new WellnessController(new FitnessAccountAccess(identity,jdbc),jdbc);}
    static Jwt user(boolean verified){var jwt=Jwt.withTokenValue("test").header("alg","RS256").issuer("http://localhost:8081/realms/formivaro").subject(UUID.randomUUID().toString()).issuedAt(Instant.now()).expiresAt(Instant.now().plusSeconds(300)).build();var p=tx.execute(s->identity.provision(jwt));if(verified)jdbc.update("update identity.user_account set adult_verified_at=now() where id=?",p.id());return jwt;}
    @Test void versionedWritesIsolateAndClearValues(){
        var a=user(true); var b=user(true); var unverified=user(false); var date=LocalDate.now(java.time.ZoneId.of("Asia/Kolkata"));
        var first=new WellnessController.Input(250,new BigDecimal("72.50"),-1L);
        var saved=tx.execute(s->controller.save(a,date,first));
        assertEquals(0,saved.version()); assertEquals(saved,tx.execute(s->controller.save(a,date,first)));
        var updated=tx.execute(s->controller.save(a,date,new WellnessController.Input(500,null,0L)));
        assertEquals(1,updated.version()); assertNull(updated.weightKg());
        assertEquals(409,assertThrows(ResponseStatusException.class,()->tx.execute(s->controller.save(a,date,first))).getStatusCode().value());
        assertTrue(tx.execute(s->controller.history(b,7)).days().isEmpty());
        assertEquals(403,assertThrows(ResponseStatusException.class,()->tx.execute(s->controller.history(unverified,7))).getStatusCode().value());
        assertEquals(500,tx.execute(s->controller.history(a,7)).days().getFirst().waterMl());
        assertEquals(400,assertThrows(ResponseStatusException.class,()->tx.execute(s->controller.save(a,date.plusDays(1),first))).getStatusCode().value());
        assertEquals(400,assertThrows(ResponseStatusException.class,()->tx.execute(s->controller.save(a,date,new WellnessController.Input(-1,null,1L)))).getStatusCode().value());
    }
}
