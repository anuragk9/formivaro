package com.formivaro.identity.internal;

import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
public class FitnessPreferencesController {
    private final IdentityService identity;
    private final JdbcTemplate jdbc;
    public FitnessPreferencesController(IdentityService identity, JdbcTemplate jdbc) {
        this.identity = identity; this.jdbc = jdbc;
    }
    public record Preferences(String goal, String experience, String equipment,
                              List<Integer> days, Integer durationMinutes, Boolean adultAttested) {}

    @GetMapping("/api/v1/me/preferences")
    @Transactional(readOnly = true)
    public ResponseEntity<Preferences> read(@AuthenticationPrincipal Jwt jwt) {
        UUID id = identity.get(jwt).id();
        return jdbc.query("""
            select p.goal,p.experience,p.equipment,p.workout_days,p.duration_minutes
            from identity.fitness_preferences p join identity.user_account u on u.id=p.user_id
            where p.user_id=? and u.status='ACTIVE'
            """, (rs,n) -> new Preferences(rs.getString(1), rs.getString(2), rs.getString(3),
                decode(rs.getInt(4)), rs.getInt(5), true), id).stream().findFirst()
                .map(ResponseEntity::ok).orElseGet(() -> ResponseEntity.noContent().build());
    }

    @PutMapping("/api/v1/me/preferences")
    @Transactional
    public Preferences save(@AuthenticationPrincipal Jwt jwt, @RequestBody Preferences p) {
        UUID id = identity.get(jwt).id();
        String status = jdbc.queryForObject("select status from identity.user_account where id=? for update", String.class, id);
        if (!"ACTIVE".equals(status)) throw new ResponseStatusException(HttpStatus.FORBIDDEN,"Account unavailable");
        int mask = validate(p);
        jdbc.update("""
            insert into identity.fitness_preferences(user_id,goal,experience,equipment,workout_days,duration_minutes)
            values (?,?,?,?,?,?) on conflict(user_id) do update set goal=excluded.goal,
            experience=excluded.experience,equipment=excluded.equipment,workout_days=excluded.workout_days,
            duration_minutes=excluded.duration_minutes,updated_at=now()
            """, id,p.goal(),p.experience(),p.equipment(),mask,p.durationMinutes());
        return new Preferences(p.goal(),p.experience(),p.equipment(),decode(mask),p.durationMinutes(),true);
    }
    static List<Integer> decode(int mask) {
        return java.util.stream.IntStream.range(0,7).filter(i -> (mask & (1 << i)) != 0).boxed().toList();
    }
    private static boolean allowed(String value, Set<String> values) { return value != null && values.contains(value); }
    static int validate(Preferences p) {
        if (p == null || !Boolean.TRUE.equals(p.adultAttested()) ||
            !allowed(p.goal(),Set.of("General fitness","Build strength","Improve endurance","Mobility","Build muscle")) ||
            !allowed(p.experience(),Set.of("Beginner","Intermediate","Advanced")) ||
            !allowed(p.equipment(),Set.of("Home / no equipment","Home / equipment","Gym")) ||
            p.durationMinutes()==null || p.durationMinutes()<15 || p.durationMinutes()>90 || p.durationMinutes()%15!=0 ||
            p.days()==null || p.days().isEmpty() || p.days().size()>7)
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Invalid preferences or missing adult self-attestation");
        int mask=0;
        for (Integer day:p.days()) {
            if (day==null || day<0 || day>6 || (mask & (1<<day))!=0)
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Invalid workout days");
            mask |= 1<<day;
        }
        return mask;
    }
}
