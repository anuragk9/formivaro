package com.formivaro.foundation.internal;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import static org.mockito.Mockito.*;
import static org.junit.jupiter.api.Assertions.*;
class StatusControllerTest {
    @Test void readsMigrationVersion() {
        JdbcTemplate jdbc = mock(JdbcTemplate.class);
        when(jdbc.queryForObject("select version from foundation.release_info where id = 1", String.class)).thenReturn("0.1.0");
        assertEquals("UP", new StatusController(jdbc).status().get("database"));
    }
}
