package com.formivaro.wellness.internal;

import com.formivaro.identity.FitnessAccountAccess;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.*;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/v1/me/wellness")
public class WellnessController {
    private final FitnessAccountAccess access;
    private final JdbcTemplate jdbc;
    public WellnessController(FitnessAccountAccess access, JdbcTemplate jdbc) {
        this.access=access; this.jdbc=jdbc;
    }
    public record Input(Integer waterMl, BigDecimal weightKg, Long expectedVersion) {}
    public record Day(LocalDate date, Integer waterMl, BigDecimal weightKg, long version) {}
    public record History(LocalDate from, LocalDate to, List<Day> days) {}
    private static ResponseStatusException error(HttpStatus status, String message) {
        return new ResponseStatusException(status,message);
    }
    static boolean validDate(LocalDate date, LocalDate today) {
        return date != null && !date.isAfter(today) && date.isAfter(today.minusYears(1));
    }
    static void validate(Input input) {
        if(input==null || input.expectedVersion()==null || input.expectedVersion() < -1 ||
           (input.waterMl()!=null && (input.waterMl()<0 || input.waterMl()>15000)) ||
           (input.weightKg()!=null && (input.weightKg().scale()>2 || input.weightKg().compareTo(BigDecimal.valueOf(20))<0 || input.weightKg().compareTo(BigDecimal.valueOf(500))>0)))
            throw error(HttpStatus.BAD_REQUEST,"Invalid wellness values or version");
    }
    private List<Day> read(UUID owner,LocalDate from,LocalDate to) {
        return jdbc.query("""
            select log_date,water_ml,weight_kg,version from wellness.daily_log
            where user_id=? and log_date between ? and ? order by log_date
            """, (r,n)->new Day(r.getObject(1,LocalDate.class),r.getObject(2,Integer.class),r.getBigDecimal(3),r.getLong(4)),owner,from,to);
    }
    static boolean same(Day prior,Input input) {
        return Objects.equals(prior.waterMl(),input.waterMl()) &&
            (prior.weightKg()==null ? input.weightKg()==null : input.weightKg()!=null && prior.weightKg().compareTo(input.weightKg())==0);
    }
    @GetMapping("/history") @Transactional
    public History history(@AuthenticationPrincipal Jwt jwt,@RequestParam(defaultValue="7") int days) {
        var owner=access.requireVerifiedAdult(jwt);var today=LocalDate.now(owner.zone());
        if(days<1||days>31) throw error(HttpStatus.BAD_REQUEST,"Invalid history length");
        var from=today.minusDays(days-1);
        return new History(from,today,read(owner.id(),from,today));
    }
    @PutMapping("/days/{date}") @Transactional
    public Day save(@AuthenticationPrincipal Jwt jwt,@PathVariable @org.springframework.format.annotation.DateTimeFormat(iso=org.springframework.format.annotation.DateTimeFormat.ISO.DATE) LocalDate date,@RequestBody Input input) {
        var owner=access.requireVerifiedAdult(jwt);
        if(!validDate(date,LocalDate.now(owner.zone()))) throw error(HttpStatus.BAD_REQUEST,"Invalid date");
        validate(input);
        var rows=read(owner.id(),date,date);
        if(rows.isEmpty()) {
            if(input.expectedVersion()!=-1) throw error(HttpStatus.CONFLICT,"Refresh daily log");
            jdbc.update("insert into wellness.daily_log(user_id,log_date,water_ml,weight_kg) values(?,?,?,?)",owner.id(),date,input.waterMl(),input.weightKg());
        } else {
            var old=rows.getFirst();
            if(same(old,input)) return old; // safe retry of the same desired state
            if(old.version()!=input.expectedVersion()) throw error(HttpStatus.CONFLICT,"Refresh daily log");
            jdbc.update("update wellness.daily_log set water_ml=?,weight_kg=?,version=version+1,updated_at=now() where user_id=? and log_date=?",input.waterMl(),input.weightKg(),owner.id(),date);
        }
        return read(owner.id(),date,date).getFirst();
    }
}
