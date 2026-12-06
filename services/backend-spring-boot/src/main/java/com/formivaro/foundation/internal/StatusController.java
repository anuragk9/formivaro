package com.formivaro.foundation.internal;
import java.util.Map;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;
@RestController
public class StatusController {
    private final JdbcTemplate jdbc;
    public StatusController(JdbcTemplate jdbc) { this.jdbc = jdbc; }
    @GetMapping("/api/v1/status")
    public Map<String, String> status() {
        String version = jdbc.queryForObject("select version from foundation.release_info where id = 1", String.class);
        return Map.of("service", "formivaro-backend", "status", "UP", "database", "UP", "version", version);
    }
}
