package com.formivaro.nutrition.internal;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/me/nutrition")
public class NutritionController {
    private final NutritionService nutrition;
    public NutritionController(NutritionService nutrition) { this.nutrition=nutrition; }

    @PutMapping("/foods/{id}")
    public NutritionService.Food createFood(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,
                                            @RequestBody NutritionService.FoodInput input) {
        return nutrition.createFood(jwt,id,input);
    }
    @GetMapping("/foods")
    public List<NutritionService.Food> search(@AuthenticationPrincipal Jwt jwt,
        @RequestParam(defaultValue="") String q,@RequestParam(defaultValue="30") int limit,
        @RequestParam(defaultValue="0") int offset) {
        return nutrition.search(jwt,q,limit,offset);
    }
    @PutMapping("/entries/{id}")
    public NutritionService.Entry save(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,
                                       @RequestBody NutritionService.EntryInput input) {
        return nutrition.saveEntry(jwt,id,input);
    }
    @DeleteMapping("/entries/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@AuthenticationPrincipal Jwt jwt,@PathVariable UUID id,@RequestParam long expectedVersion) {
        nutrition.deleteEntry(jwt,id,expectedVersion);
    }
    @GetMapping("/days/{date}")
    public NutritionService.Day day(@AuthenticationPrincipal Jwt jwt,
        @PathVariable @DateTimeFormat(iso=DateTimeFormat.ISO.DATE) LocalDate date) {
        return nutrition.day(jwt,date);
    }
}
