package com.formivaro.privacy;

import java.time.LocalDate;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/** Optional physical retention: never enable without backup/restore and user-policy approval. */
@Component
@EnableScheduling
@ConditionalOnProperty(name="FORMIVARO_RETENTION_ENABLED",havingValue="true")
class HistoryRetention {
    private static final Logger log=LoggerFactory.getLogger(HistoryRetention.class);
    private final JdbcTemplate jdbc;
    private final TransactionTemplate tx;
    HistoryRetention(JdbcTemplate jdbc,PlatformTransactionManager tm){this.jdbc=jdbc;this.tx=new TransactionTemplate(tm);}
    private record Owner(UUID id,LocalDate cutoff){}

    @Scheduled(initialDelayString="${FORMIVARO_RETENTION_INITIAL_DELAY_MS:60000}",fixedDelayString="${FORMIVARO_RETENTION_INTERVAL_MS:3600000}")
    public void runBatch(){
        // A transaction per account; SKIP LOCKED avoids interfering with active writes/export/delete.
        int processed=0;
        for(int i=0;i<25;i++){
            if(!Boolean.TRUE.equals(tx.execute(s->purgeOne())))break;
            processed++;
        }
        // Short-lived operational counts do not need a one-year history.
        tx.executeWithoutResult(s->{
            jdbc.update("delete from nutrition.photo_quota_global where quota_date < (current_timestamp at time zone 'UTC')::date - 7");
            jdbc.update("delete from nutrition.photo_quota_user where quota_date < (current_timestamp at time zone 'UTC')::date - 7");
        });
        if(processed>0)log.info("Retention batch completed for {} accounts",processed);
    }

    boolean purgeOne(){
        var candidate=jdbc.query("""
            select u.id, ((current_timestamp at time zone u.time_zone)::date - interval '1 year')::date as cutoff
            from identity.user_account u
            where u.status in ('ACTIVE','LOCKED') and (
              exists(select 1 from nutrition.diary_entry d where d.user_id=u.id and d.diary_date <= ((current_timestamp at time zone u.time_zone)::date - interval '1 year')::date)
              or exists(select 1 from workout.set_log w where w.user_id=u.id and w.log_date <= ((current_timestamp at time zone u.time_zone)::date - interval '1 year')::date)
              or exists(select 1 from wellness.daily_log w where w.user_id=u.id and w.log_date <= ((current_timestamp at time zone u.time_zone)::date - interval '1 year')::date)
            ) order by u.id limit 1 for update of u skip locked
            """,(r,n)->new Owner(r.getObject(1,UUID.class),r.getObject(2,LocalDate.class)));
        if(candidate.isEmpty())return false;
        var o=candidate.getFirst();
        // Opaque tombstones prevent a delayed retry with an edited date from recreating an expired record.
        jdbc.update("""
            with expired as (delete from nutrition.diary_entry where user_id=? and diary_date<=? returning user_id,id)
            insert into nutrition.deleted_entry(user_id,id) select user_id,id from expired where true on conflict do nothing
            """,o.id(),o.cutoff());
        jdbc.update("""
            with expired as (delete from workout.set_log where user_id=? and log_date<=? returning user_id,id)
            insert into workout.deleted_set(user_id,id) select user_id,id from expired where true on conflict do nothing
            """,o.id(),o.cutoff());
        jdbc.update("delete from wellness.daily_log where user_id=? and log_date<=?",o.id(),o.cutoff());
        return true;
    }
}
