package com.formivaro;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.web.SecurityFilterChain;

@Configuration
public class SecurityConfiguration {
    @Bean SecurityFilterChain security(HttpSecurity http) throws Exception {
        // This is a bearer-token-only API. A future cookie-based admin BFF must
        // have a separate security chain with CSRF protection enabled.
        return http.csrf(AbstractHttpConfigurer::disable)
            .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .requestCache(AbstractHttpConfigurer::disable)
            .authorizeHttpRequests(auth -> auth
                .requestMatchers(HttpMethod.GET, "/api/v1/status", "/actuator/health").permitAll()
                .requestMatchers(HttpMethod.GET, "/api/v1/me").authenticated()
                .requestMatchers(HttpMethod.POST, "/api/v1/me/provision").authenticated()
                .requestMatchers(HttpMethod.GET, "/api/v1/me/preferences").authenticated()
                .requestMatchers(HttpMethod.PUT, "/api/v1/me/preferences").authenticated()
                .requestMatchers(HttpMethod.PUT, "/api/v1/me/time-zone").authenticated()
                .requestMatchers(HttpMethod.GET, "/api/v1/me/nutrition/foods", "/api/v1/me/nutrition/days/*").authenticated()
                .requestMatchers(HttpMethod.PUT, "/api/v1/me/nutrition/foods/*", "/api/v1/me/nutrition/entries/*").authenticated()
                .requestMatchers(HttpMethod.GET, "/api/v1/me/nutrition/catalog").authenticated()
                .requestMatchers(HttpMethod.PUT, "/api/v1/me/nutrition/catalog/*").authenticated()
                .requestMatchers(HttpMethod.DELETE, "/api/v1/me/nutrition/entries/*").authenticated()
                .requestMatchers(HttpMethod.GET, "/api/v1/me/nutrition/indian", "/api/v1/me/nutrition/photo-suggestions").authenticated()
                .requestMatchers(HttpMethod.PUT, "/api/v1/me/nutrition/indian/*").authenticated()
                .requestMatchers(HttpMethod.POST, "/api/v1/me/nutrition/photo-suggestions").authenticated()
                .requestMatchers(HttpMethod.GET, "/api/v1/me/workout/plan", "/api/v1/me/workout/exercises", "/api/v1/me/workout/history").authenticated()
                .requestMatchers(HttpMethod.PUT, "/api/v1/me/workout/sets/*").authenticated()
                .requestMatchers(HttpMethod.DELETE, "/api/v1/me/workout/sets/*").authenticated()
                .requestMatchers(HttpMethod.GET, "/api/v1/me/wellness/history").authenticated()
                .requestMatchers(HttpMethod.PUT, "/api/v1/me/wellness/days/*").authenticated()
                .requestMatchers(HttpMethod.GET, "/api/v1/me/nutrition/favorites", "/api/v1/me/nutrition/favorite-foods", "/api/v1/me/nutrition/favorite-sources", "/api/v1/me/nutrition/goal").authenticated()
                .requestMatchers(HttpMethod.PUT, "/api/v1/me/nutrition/favorites/*", "/api/v1/me/nutrition/goal").authenticated()
                .requestMatchers(HttpMethod.DELETE, "/api/v1/me/nutrition/favorites/*", "/api/v1/me/nutrition/goal").authenticated()
                .requestMatchers(HttpMethod.POST, "/api/v1/me/nutrition/batch").authenticated()
                .requestMatchers(HttpMethod.GET, "/api/v1/me/nutrition/templates", "/api/v1/me/privacy/export", "/api/v1/me/privacy/deletion").authenticated()
                .requestMatchers(HttpMethod.PUT, "/api/v1/me/nutrition/templates/*").authenticated()
                .requestMatchers(HttpMethod.DELETE, "/api/v1/me/nutrition/templates/*").authenticated()
                .requestMatchers(HttpMethod.POST, "/api/v1/me/privacy/deletion").authenticated()
                .anyRequest().denyAll())
            .oauth2ResourceServer(oauth -> oauth.jwt(Customizer.withDefaults()))
            .build();
    }
}
