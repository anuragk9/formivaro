package com.formivaro.identity.internal;

import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
public class IdentityService {
    private final JdbcTemplate jdbc;
    public IdentityService(JdbcTemplate jdbc) { this.jdbc = jdbc; }

    @Transactional
    public AccountProfile provision(Jwt jwt) {
        Subject subject = subject(jwt);
        // Serialise concurrent first-login transactions for this issuer/subject.
        // Unique constraint is the final database invariant; no account linking by email.
        String key = subject.issuer().length() + ":" + subject.issuer() + subject.id();
        jdbc.query("select pg_advisory_xact_lock(hashtextextended(?, 0))",
            (rs, rowNum) -> 1, key);
        Optional<AccountProfile> existing = find(subject);
        if (existing.isPresent()) return requireActive(existing.get());
        UUID id = UUID.randomUUID();
        jdbc.update("insert into identity.user_account (id, status) values (?, 'ACTIVE')", id);
        jdbc.update("insert into identity.identity_subject (id, user_id, issuer, subject) values (?, ?, ?, ?)",
            UUID.randomUUID(), id, subject.issuer(), subject.id());
        return find(subject).orElseThrow();
    }

    @Transactional(readOnly = true)
    public AccountProfile get(Jwt jwt) {
        return requireActive(find(subject(jwt)).orElseThrow(() ->
            new ResponseStatusException(HttpStatus.NOT_FOUND, "Account not provisioned")));
    }

    private static final java.util.Set<String> SELECTABLE_ZONES = java.util.Set.of(
        "Asia/Kolkata", "UTC", "Asia/Dubai", "Asia/Kathmandu", "Asia/Dhaka", "Asia/Singapore", "Asia/Tokyo", "Australia/Sydney", "Pacific/Auckland", "Europe/London", "Europe/Paris", "America/New_York", "America/Chicago", "America/Denver", "America/Los_Angeles");

    @Transactional
    public AccountProfile changeTimeZone(Jwt jwt, String zone) {
        if (zone == null || !SELECTABLE_ZONES.contains(zone))
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Unsupported time zone");
        UUID owner = get(jwt).id();
        // Serialize with logging, retention and account deletion. Never accept a client user ID.
        var current = jdbc.query("select time_zone from identity.user_account where id=? and status='ACTIVE' for update",
            (rs, n) -> rs.getString(1), owner).stream().findFirst().orElseThrow(() ->
                new ResponseStatusException(HttpStatus.FORBIDDEN, "Account unavailable"));
        if (!current.equals(zone)) {
            jdbc.update("update identity.user_account set time_zone=?, updated_at=now(), version=version+1 where id=?", zone, owner);
        }
        return get(jwt);
    }

    private Optional<AccountProfile> find(Subject subject) {
        return jdbc.query("""
            select u.id, u.status, u.adult_verified_at, u.time_zone, u.locale, u.display_name, u.version
            from identity.identity_subject s join identity.user_account u on s.user_id = u.id
            where s.issuer = ? and s.subject = ?
            """, (rs, rowNum) -> new AccountProfile(rs.getObject("id", UUID.class),
                rs.getString("status"), rs.getTimestamp("adult_verified_at") != null,
                rs.getString("time_zone"), rs.getString("locale"), rs.getString("display_name"),
                rs.getLong("version")), subject.issuer(), subject.id()).stream().findFirst();
    }

    private static AccountProfile requireActive(AccountProfile profile) {
        if (!"ACTIVE".equals(profile.status()))
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Account unavailable");
        return profile;
    }

    private static Subject subject(Jwt jwt) {
        String issuer = jwt.getClaimAsString("iss");
        String id = jwt.getSubject();
        if (issuer == null || issuer.isBlank() || issuer.length() > 2048 ||
            id == null || id.isBlank() || id.length() > 255)
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Invalid identity");
        return new Subject(issuer, id);
    }
    private record Subject(String issuer, String id) {}
}
