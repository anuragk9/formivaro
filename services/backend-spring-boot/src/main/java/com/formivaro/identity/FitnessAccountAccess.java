package com.formivaro.identity;

import com.formivaro.identity.internal.IdentityService;
import java.time.ZoneId;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

/** Public identity-module boundary for adult-only personal fitness operations. */
@Service
public class FitnessAccountAccess {
    private final IdentityService identity;
    private final JdbcTemplate jdbc;

    public FitnessAccountAccess(IdentityService identity, JdbcTemplate jdbc) {
        this.identity = identity;
        this.jdbc = jdbc;
    }

    public record Owner(UUID id, ZoneId zone) {}

    /** Lock the account until the caller's transaction completes. Never trust a client user ID. */
    @Transactional(propagation = Propagation.MANDATORY)
    public Owner requireVerifiedAdult(Jwt jwt) {
        UUID id = identity.get(jwt).id();
        return jdbc.query("""
            select status, adult_verified_at, time_zone from identity.user_account
            where id = ? for update
            """, (rs, n) -> {
                if (!"ACTIVE".equals(rs.getString("status")) || rs.getTimestamp("adult_verified_at") == null)
                    throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Adult eligibility required");
                return new Owner(id, ZoneId.of(rs.getString("time_zone")));
            }, id).stream().findFirst().orElseThrow(() ->
                new ResponseStatusException(HttpStatus.FORBIDDEN, "Account unavailable"));
    }
    public record Preferences(String goal, String experience, String equipment, int days, int minutes) {}

    @Transactional(propagation = Propagation.MANDATORY)
    public Preferences workoutPreferences(Owner owner) {
        return jdbc.query("""
            select goal, experience, equipment, workout_days, duration_minutes
            from identity.fitness_preferences where user_id=?
            """, (rs,n) -> new Preferences(rs.getString(1), rs.getString(2), rs.getString(3),
                rs.getInt(4), rs.getInt(5)), owner.id()).stream().findFirst().orElseThrow(() ->
                    new ResponseStatusException(HttpStatus.CONFLICT, "Complete fitness preferences first"));
    }
}
