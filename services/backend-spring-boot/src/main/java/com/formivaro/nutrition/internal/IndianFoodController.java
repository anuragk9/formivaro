package com.formivaro.nutrition.internal;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;
@RestController
@RequestMapping("/api/v1/me/nutrition/indian")
public class IndianFoodController {
    private final CatalogStorage storage; private final IndianFoodCatalogue catalogue;
    IndianFoodController(CatalogStorage storage,IndianFoodCatalogue catalogue){this.storage=storage;this.catalogue=catalogue;}
    @GetMapping public IndianFoodCatalogue.Page search(@AuthenticationPrincipal Jwt jwt,@RequestParam(defaultValue="") String q,@RequestParam(defaultValue="1") int page){storage.authorize(jwt);return catalogue.search(q,page);}
    @PutMapping("/{id}") public NutritionService.Food save(@AuthenticationPrincipal Jwt jwt,@PathVariable String id){storage.authorize(jwt);return storage.saveIndian(jwt,id,catalogue.detail(id).input());}
}
