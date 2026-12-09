package com.formivaro.workout.internal;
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
class WorkoutPostgresTest {
    @Container static final PostgreSQLContainer<?> db=new PostgreSQLContainer<>("postgres:17");
    static JdbcTemplate jdbc;static TransactionTemplate tx;static IdentityService identity;static WorkoutController controller;
    @BeforeAll static void setup(){var ds=new DriverManagerDataSource(db.getJdbcUrl(),db.getUsername(),db.getPassword());Flyway.configure().dataSource(ds).target("6").load().migrate();Flyway.configure().dataSource(ds).load().migrate();jdbc=new JdbcTemplate(ds);tx=new TransactionTemplate(new DataSourceTransactionManager(ds));identity=new IdentityService(jdbc);controller=new WorkoutController(new FitnessAccountAccess(identity,jdbc),jdbc);}
    static Jwt user(boolean verified){var jwt=Jwt.withTokenValue("test").header("alg","RS256").issuer("http://localhost:8081/realms/formivaro").subject(UUID.randomUUID().toString()).issuedAt(Instant.now()).expiresAt(Instant.now().plusSeconds(300)).build();var p=tx.execute(s->identity.provision(jwt));if(verified)jdbc.update("update identity.user_account set adult_verified_at=now() where id=?",p.id());return jwt;}
    @Test void savesOnceIsolatesAndPreventsReplayAfterDeletion(){var a=user(true);var b=user(true);var minor=user(false);var id=UUID.randomUUID();var date=LocalDate.now(java.time.ZoneId.of("Asia/Kolkata"));var input=new WorkoutController.Input("goblet-squat",date,8,new BigDecimal("5.00"));var result=tx.execute(s->controller.save(a,id,input));assertEquals(result,tx.execute(s->controller.save(a,id,input)));assertEquals(1,tx.execute(s->controller.history(a,7,date)).sets().size());assertTrue(tx.execute(s->controller.history(b,7,date)).sets().isEmpty());assertEquals(403,assertThrows(ResponseStatusException.class,()->tx.execute(s->controller.history(minor,7,date))).getStatusCode().value());tx.executeWithoutResult(s->controller.delete(b,id));assertEquals(1,tx.execute(s->controller.history(a,7,date)).sets().size());tx.executeWithoutResult(s->controller.delete(a,id));assertTrue(tx.execute(s->controller.history(a,7,date)).sets().isEmpty());assertEquals(409,assertThrows(ResponseStatusException.class,()->tx.execute(s->controller.save(a,id,input))).getStatusCode().value());}
}
