package com.formivaro.identity.internal;

import java.time.Instant;
import java.util.concurrent.Executors;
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
class IdentityPostgresTest {
    @Container static final PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:17");
    static JdbcTemplate jdbc;
    static TransactionTemplate tx;
    static IdentityService service;

    @BeforeAll static void setup() {
        var ds = new DriverManagerDataSource(postgres.getJdbcUrl(), postgres.getUsername(), postgres.getPassword());
        // Simulate upgrading an installed Phase 0 database before applying V2.
        Flyway.configure().dataSource(ds).target("1").load().migrate();
        Flyway.configure().dataSource(ds).load().migrate();
        jdbc = new JdbcTemplate(ds);
        tx = new TransactionTemplate(new DataSourceTransactionManager(ds));
        service = new IdentityService(jdbc);
    }
    static Jwt token(String sub) {
        return Jwt.withTokenValue("test").header("alg", "RS256").issuer("http://localhost:8081/realms/formivaro")
            .subject(sub).issuedAt(Instant.now()).expiresAt(Instant.now().plusSeconds(300)).build();
    }
    static AccountProfile provision(String sub) { return tx.execute(s -> service.provision(token(sub))); }
    @Test void repeatedProvisioningIsStableAndSubjectsAreIsolated() {
        var a = provision("alpha");
        assertEquals(a.id(), provision("alpha").id());
        assertNotEquals(a.id(), provision("beta").id());
        assertFalse(a.adultVerified());
        assertEquals(a.id(), service.get(token("alpha")).id());
    }
    @Test void concurrentProvisioningReturnsOneAccount() throws Exception {
        try (var pool = Executors.newFixedThreadPool(2)) {
            var a = pool.submit(() -> provision("concurrent"));
            var b = pool.submit(() -> provision("concurrent"));
            assertEquals(a.get().id(), b.get().id());
        }
    }
    @Test void lockedAccountCannotBeReactivatedByLogin() {
        var a = provision("locked");
        jdbc.update("update identity.user_account set status='LOCKED' where id=?", a.id());
        assertEquals(403, assertThrows(ResponseStatusException.class, () -> provision("locked")).getStatusCode().value());
        assertEquals(403, assertThrows(ResponseStatusException.class, () -> service.get(token("locked"))).getStatusCode().value());
    }
    @Test void unknownSubjectCannotReadOtherAccount() {
        assertEquals(404, assertThrows(ResponseStatusException.class, () -> service.get(token("unknown"))).getStatusCode().value());
    }
    @Test void fitnessPreferencesArePersistentAndPrivate() {
        provision("prefs-a"); provision("prefs-b");
        var controller = new FitnessPreferencesController(service, jdbc);
        var prefs = new FitnessPreferencesController.Preferences("Build strength", "Beginner", "Gym", java.util.List.of(0,2,4), 45, true);
        assertEquals(204, controller.read(token("prefs-a")).getStatusCode().value());
        tx.execute(t -> controller.save(token("prefs-a"), prefs));
        assertEquals(prefs, controller.read(token("prefs-a")).getBody());
        assertEquals(204, controller.read(token("prefs-b")).getStatusCode().value());
        assertFalse(service.get(token("prefs-a")).adultVerified());
        var invalid = new FitnessPreferencesController.Preferences("Build strength", "Beginner", "Gym", java.util.List.of(0,0),45,true);
        assertEquals(400, assertThrows(ResponseStatusException.class, () -> tx.execute(t -> controller.save(token("prefs-a"),invalid))).getStatusCode().value());
        var notAdult = new FitnessPreferencesController.Preferences("Build strength", "Beginner", "Gym", java.util.List.of(0),45,false);
        assertEquals(400, assertThrows(ResponseStatusException.class, () -> tx.execute(t -> controller.save(token("prefs-a"),notAdult))).getStatusCode().value());
        jdbc.update("update identity.user_account set status='LOCKED' where id=?", service.get(token("prefs-a")).id());
        assertEquals(403, assertThrows(ResponseStatusException.class, () -> controller.read(token("prefs-a"))).getStatusCode().value());
    }
    @Test void timeZoneIsPersonalAndDoesNotGrantEligibility() {
        var a=provision("zone-a"); var b=provision("zone-b");
        assertEquals("Asia/Kolkata", a.timeZone());
        var changed=tx.execute(s -> service.changeTimeZone(token("zone-a"), "Europe/London"));
        assertEquals("Europe/London", changed.timeZone());
        assertEquals(a.version()+1, changed.version());
        assertFalse(changed.adultVerified());
        assertEquals(changed, tx.execute(s -> service.changeTimeZone(token("zone-a"), "Europe/London")));
        assertEquals(b, service.get(token("zone-b")));
        assertEquals(400, assertThrows(ResponseStatusException.class,
            () -> tx.execute(s -> service.changeTimeZone(token("zone-a"), "IST"))).getStatusCode().value());
        jdbc.update("update identity.user_account set status='LOCKED' where id=?", a.id());
        assertEquals(403, assertThrows(ResponseStatusException.class,
            () -> tx.execute(s -> service.changeTimeZone(token("zone-a"), "UTC"))).getStatusCode().value());
    }
}
