package com.formivaro.identity.internal;

import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class IdentityController {
    private final IdentityService service;
    public IdentityController(IdentityService service) { this.service = service; }

    @PostMapping("/api/v1/me/provision")
    public AccountProfile provision(@AuthenticationPrincipal Jwt jwt) { return service.provision(jwt); }

    @GetMapping("/api/v1/me")
    public AccountProfile me(@AuthenticationPrincipal Jwt jwt) { return service.get(jwt); }
    public record TimeZoneInput(String timeZone) {}

    @PutMapping("/api/v1/me/time-zone")
    public AccountProfile timeZone(@AuthenticationPrincipal Jwt jwt, @RequestBody TimeZoneInput input) {
        return service.changeTimeZone(jwt, input == null ? null : input.timeZone());
    }
}
