package com.formivaro.nutrition.internal;
import java.io.IOException;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;
@RestController
@RequestMapping("/api/v1/me/nutrition/photo-suggestions")
public class MealPhotoController {
    private final CatalogStorage storage;private final MealPhotoClient client;
    MealPhotoController(CatalogStorage storage,MealPhotoClient client){this.storage=storage;this.client=client;}
    @GetMapping public Map<String,Boolean> status(@AuthenticationPrincipal Jwt jwt){storage.authorize(jwt);return Map.of("enabled",client.available());}
    @PostMapping(consumes="multipart/form-data") public MealPhotoClient.Result scan(@AuthenticationPrincipal Jwt jwt,@RequestParam("image") MultipartFile image,@RequestParam boolean consent) throws IOException {
        storage.authorize(jwt);
        if(!consent||image.getSize()>1_000_000||image.isEmpty())throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Consent and a supported photo are required");
        var result=client.scan(image.getBytes(),()->storage.reservePhotoAttempt(jwt));storage.authorize(jwt);return result;
    }
}
