package com.formivaro.nutrition.internal;

import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/v1/me/nutrition/catalog")
public class PublicFoodController {
    private final CatalogStorage storage;
    private final UsdaFoodClient provider;
    PublicFoodController(CatalogStorage storage,UsdaFoodClient provider){this.storage=storage;this.provider=provider;}
    @GetMapping
    public UsdaFoodClient.Page search(@AuthenticationPrincipal Jwt jwt,@RequestParam String q,
                                    @RequestParam(defaultValue="1") int page){
        storage.authorize(jwt);
        String query=q.strip();
        if(query.length()<2 || query.length()>120 || page<1 || page>50)throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Invalid public food search");
        return provider.search(query,page);
    }
    @PutMapping("/{fdcId}")
    public NutritionService.Food save(@AuthenticationPrincipal Jwt jwt,@PathVariable long fdcId){
        if(fdcId<=0)throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Invalid FDC ID");
        var old=storage.existing(jwt,fdcId);
        if(old.isPresent())return old.get();
        // No database lock or transaction during external network I/O. Recheck eligibility before saving.
        return storage.save(jwt,fdcId,provider.detail(fdcId));
    }
}
