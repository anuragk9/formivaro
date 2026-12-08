package com.formivaro.nutrition.internal;

import com.formivaro.SecurityConfiguration;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@WebMvcTest(NutritionController.class)
@Import(SecurityConfiguration.class)
class NutritionSecurityTest {
    @Autowired MockMvc mvc;
    @MockitoBean JwtDecoder decoder;
    @MockitoBean NutritionService service;
    @Test void anonymousCannotAccessDiaryOrCatalogue() throws Exception {
        String id=UUID.randomUUID().toString();
        mvc.perform(get("/api/v1/me/nutrition/foods")).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/me/nutrition/days/2026-12-08")).andExpect(status().isUnauthorized());
        mvc.perform(put("/api/v1/me/nutrition/foods/"+id)).andExpect(status().isUnauthorized());
        mvc.perform(put("/api/v1/me/nutrition/entries/"+id)).andExpect(status().isUnauthorized());
        mvc.perform(delete("/api/v1/me/nutrition/entries/"+id)).andExpect(status().isUnauthorized());
        verifyNoInteractions(service);
    }
    @Test void authenticatedRequestUsesJwtAndUnimplementedRoutesRemainDenied() throws Exception {
        when(service.search(any(),eq(""),eq(30),eq(0))).thenReturn(List.of());
        mvc.perform(get("/api/v1/me/nutrition/foods").with(jwt())).andExpect(status().isOk())
            .andExpect(content().json("[]"));
        verify(service).search(any(),eq(""),eq(30),eq(0));
        mvc.perform(post("/api/v1/me/nutrition/scan").with(jwt())).andExpect(status().isForbidden());
    }
}
