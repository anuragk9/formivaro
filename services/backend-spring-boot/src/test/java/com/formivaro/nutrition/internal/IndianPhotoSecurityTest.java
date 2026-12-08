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
import org.springframework.mock.web.MockMultipartFile;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
@WebMvcTest({IndianFoodController.class,MealPhotoController.class})
@Import(SecurityConfiguration.class)
class IndianPhotoSecurityTest {
 @Autowired MockMvc mvc;
 @MockitoBean JwtDecoder decoder;
 @MockitoBean CatalogStorage storage;
 @MockitoBean IndianFoodCatalogue catalogue;
 @MockitoBean MealPhotoClient client;
 @Test void anonymousDenied() throws Exception {
    mvc.perform(get("/api/v1/me/nutrition/indian")).andExpect(status().isUnauthorized());
    mvc.perform(get("/api/v1/me/nutrition/photo-suggestions")).andExpect(status().isUnauthorized());
    mvc.perform(multipart("/api/v1/me/nutrition/photo-suggestions").file(new MockMultipartFile("image",new byte[]{1})).param("consent","true")).andExpect(status().isUnauthorized());
    verifyNoInteractions(storage,catalogue,client);
 }
 @Test void checksEligibilityAndConsentBeforeProvider() throws Exception {
    mvc.perform(multipart("/api/v1/me/nutrition/photo-suggestions").file(new MockMultipartFile("image",new byte[]{1})).param("consent","false").with(jwt())).andExpect(status().isBadRequest());
    verify(storage).authorize(any());verifyNoInteractions(client);
    when(catalogue.search("dal",1)).thenReturn(new IndianFoodCatalogue.Page(List.of(),false,IndianFoodCatalogue.CREDIT));
    mvc.perform(get("/api/v1/me/nutrition/indian").param("q","dal").with(jwt())).andExpect(status().isOk()).andExpect(jsonPath("$.hasMore").value(false));
    verify(catalogue).search("dal",1);
 }
}
