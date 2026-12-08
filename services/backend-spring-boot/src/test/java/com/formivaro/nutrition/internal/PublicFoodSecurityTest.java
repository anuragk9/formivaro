package com.formivaro.nutrition.internal;

import com.formivaro.SecurityConfiguration;
import java.util.List;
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

@WebMvcTest(PublicFoodController.class)
@Import(SecurityConfiguration.class)
class PublicFoodSecurityTest {
    @Autowired MockMvc mvc;
    @MockitoBean JwtDecoder decoder;
    @MockitoBean CatalogStorage storage;
    @MockitoBean UsdaFoodClient provider;
    @Test void anonymousCannotSearchOrImport() throws Exception {
        mvc.perform(get("/api/v1/me/nutrition/catalog").param("q","rice")).andExpect(status().isUnauthorized());
        mvc.perform(put("/api/v1/me/nutrition/catalog/123")).andExpect(status().isUnauthorized());
        verifyNoInteractions(storage,provider);
    }
    @Test void authenticatedSearchRequiresEligibilityFirst() throws Exception {
        when(provider.search("rice",1)).thenReturn(new UsdaFoodClient.Page(List.of(),false));
        mvc.perform(get("/api/v1/me/nutrition/catalog").param("q","rice").with(jwt()))
            .andExpect(status().isOk()).andExpect(jsonPath("$.hasMore").value(false));
        var order=inOrder(storage,provider);order.verify(storage).authorize(any());order.verify(provider).search("rice",1);
    }
}
