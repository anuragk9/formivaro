package com.formivaro.identity.internal;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import com.formivaro.SecurityConfiguration;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@WebMvcTest(IdentityController.class)
@Import(SecurityConfiguration.class)
class IdentitySecurityTest {
    @Autowired MockMvc mvc;
    @MockitoBean JwtDecoder decoder;
    @MockitoBean IdentityService service;

    @Test void anonymousIsDenied() throws Exception {
        mvc.perform(get("/api/v1/me")).andExpect(status().isUnauthorized());
        mvc.perform(post("/api/v1/me/provision")).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/me/preferences")).andExpect(status().isUnauthorized());
        mvc.perform(put("/api/v1/me/preferences")).andExpect(status().isUnauthorized());
        mvc.perform(put("/api/v1/me/time-zone")).andExpect(status().isUnauthorized());
        verifyNoInteractions(service);
    }
    @Test void authenticatedProfileDoesNotGrantAdultEligibility() throws Exception {
        when(service.get(any())).thenReturn(new AccountProfile(UUID.randomUUID(), "ACTIVE", false, "UTC", "en", null, 0));
        mvc.perform(get("/api/v1/me").with(jwt())).andExpect(status().isOk())
            .andExpect(jsonPath("$.adultVerified").value(false));
    }
    @Test void unimplementedGymRouteRemainsDenied() throws Exception {
        mvc.perform(post("/api/v1/gyms").with(jwt())).andExpect(status().isForbidden());
    }
    @Test void authenticatedUserCanChangeTimeZone() throws Exception {
        when(service.changeTimeZone(any(), eq("Asia/Kolkata"))).thenReturn(
            new AccountProfile(UUID.randomUUID(), "ACTIVE", false, "Asia/Kolkata", "en", null, 1));
        mvc.perform(put("/api/v1/me/time-zone").with(jwt())
            .contentType("application/json").content("{\"timeZone\":\"Asia/Kolkata\"}"))
            .andExpect(status().isOk()).andExpect(jsonPath("$.timeZone").value("Asia/Kolkata"));
    }
}
