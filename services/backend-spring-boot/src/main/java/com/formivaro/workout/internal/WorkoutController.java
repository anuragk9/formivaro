package com.formivaro.workout.internal;

import com.formivaro.identity.FitnessAccountAccess;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.*;
import org.springframework.http.HttpStatus;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/v1/me/workout")
public class WorkoutController {
    private final FitnessAccountAccess access;
    private final JdbcTemplate jdbc;
    public WorkoutController(FitnessAccountAccess access,JdbcTemplate jdbc) {this.access=access;this.jdbc=jdbc;}
    public record Input(String exerciseId,LocalDate date,Integer reps,BigDecimal weightKg) {}
    public record SetLog(UUID id,String exerciseId,String exerciseName,LocalDate date,int reps,BigDecimal weightKg) {}
    public record History(LocalDate from,LocalDate to,List<SetLog> sets) {}
    private static ResponseStatusException error(HttpStatus status,String message) {return new ResponseStatusException(status,message);}
    @GetMapping("/exercises") @Transactional
    public List<WorkoutPlan.Exercise> exercises(@AuthenticationPrincipal Jwt jwt) {
        access.requireVerifiedAdult(jwt);return WorkoutPlan.CATALOGUE;
    }
    @GetMapping("/plan") @Transactional
    public WorkoutPlan.Plan plan(@AuthenticationPrincipal Jwt jwt,@RequestParam(defaultValue="FULL_BODY") String split) {
        var preferences=access.workoutPreferences(access.requireVerifiedAdult(jwt));
        if(!Set.of("FULL_BODY","UPPER_LOWER","PUSH_PULL_LEGS").contains(split)) throw error(HttpStatus.BAD_REQUEST,"Unknown workout split");
        return WorkoutPlan.generate(preferences,split);
    }
    private List<SetLog> read(UUID owner,UUID id) {
        return jdbc.query("select id,exercise_id,exercise_name,log_date,reps,weight_kg from workout.set_log where user_id=? and id=?", (r,n)->new SetLog(r.getObject(1,UUID.class),r.getString(2),r.getString(3),r.getObject(4,LocalDate.class),r.getInt(5),r.getBigDecimal(6)),owner,id);
    }
    @PutMapping("/sets/{id}") @Transactional
    public SetLog save(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestBody Input input) {
        var owner=access.requireVerifiedAdult(jwt); var today=LocalDate.now(owner.zone());
        if(input==null||input.date()==null||input.date().isAfter(today)||!input.date().isAfter(today.minusYears(1))||input.reps()==null||input.reps()<1||input.reps()>100||input.weightKg()==null||input.weightKg().scale()>2||input.weightKg().compareTo(BigDecimal.ZERO)<0||input.weightKg().compareTo(BigDecimal.valueOf(500))>0)
            throw error(HttpStatus.BAD_REQUEST,"Invalid set");
        var ex=WorkoutPlan.CATALOGUE.stream().filter(e->e.id().equals(input.exerciseId())).findFirst().orElseThrow(()->error(HttpStatus.BAD_REQUEST,"Unknown exercise"));
        if(!WorkoutPlan.supportsExternalLoad(ex) && input.weightKg().signum()!=0) throw error(HttpStatus.BAD_REQUEST,"External weight not supported for this exercise");
        if(Boolean.TRUE.equals(jdbc.queryForObject("select exists(select 1 from workout.deleted_set where user_id=? and id=?)",Boolean.class,owner.id(),id))) throw error(HttpStatus.CONFLICT,"Set removed");
        var prior=read(owner.id(),id);
        if(!prior.isEmpty()) {
            var p=prior.getFirst();
            if(p.exerciseId().equals(input.exerciseId())&&p.date().equals(input.date())&&p.reps()==input.reps()&&p.weightKg().compareTo(input.weightKg())==0)return p;
            throw error(HttpStatus.CONFLICT,"Set ID already used");
        }
        if(jdbc.queryForObject("select count(*) from workout.set_log where user_id=? and log_date=?",Long.class,owner.id(),input.date())>=100) throw error(HttpStatus.BAD_REQUEST,"Daily set log limit reached");
        jdbc.update("insert into workout.set_log(user_id,id,exercise_id,exercise_name,log_date,reps,weight_kg) values(?,?,?,?,?,?,?)",owner.id(),id,ex.id(),ex.name(),input.date(),input.reps(),input.weightKg());
        return read(owner.id(),id).getFirst();
    }
    @DeleteMapping("/sets/{id}") @ResponseStatus(HttpStatus.NO_CONTENT) @Transactional
    public void delete(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id) {
        var owner=access.requireVerifiedAdult(jwt);
        jdbc.update("delete from workout.set_log where user_id=? and id=?",owner.id(),id);
        jdbc.update("insert into workout.deleted_set(user_id,id) values(?,?) on conflict do nothing",owner.id(),id);
    }
    @GetMapping("/history") @Transactional
    public History history(@AuthenticationPrincipal Jwt jwt,@RequestParam(defaultValue="7") int days,@RequestParam(required=false) @DateTimeFormat(iso=DateTimeFormat.ISO.DATE) LocalDate end) {
        var owner=access.requireVerifiedAdult(jwt);var today=LocalDate.now(owner.zone());
        if(end==null) end=today;
        if(days<1||days>31||end.isAfter(today)||!end.isAfter(today.minusYears(1))||!end.minusDays(days-1).isAfter(today.minusYears(1)))throw error(HttpStatus.BAD_REQUEST,"Invalid history range");
        var from=end.minusDays(days-1);
        var rows=jdbc.query("select id,exercise_id,exercise_name,log_date,reps,weight_kg from workout.set_log where user_id=? and log_date between ? and ? order by log_date desc,created_at desc,id", (r,n)->new SetLog(r.getObject(1,UUID.class),r.getString(2),r.getString(3),r.getObject(4,LocalDate.class),r.getInt(5),r.getBigDecimal(6)),owner.id(),from,end);
        return new History(from,end,rows);
    }
}
