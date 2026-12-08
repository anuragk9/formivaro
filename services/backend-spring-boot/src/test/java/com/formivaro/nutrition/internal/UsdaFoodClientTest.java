package com.formivaro.nutrition.internal;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import java.math.BigDecimal;
import org.springframework.web.server.ResponseStatusException;
import static org.junit.jupiter.api.Assertions.*;

class UsdaFoodClientTest {
    private final ObjectMapper json=new ObjectMapper();
    private static final String DETAIL="""
        {"fdcId":123,"description":"Synthetic food","dataType":"SR Legacy","foodNutrients":[
            {"nutrient":{"id":1008,"unitName":"kcal"},"amount":200},
            {"nutrient":{"id":1003,"unitName":"g"},"amount":10},
            {"nutrient":{"id":1005,"unitName":"g"},"amount":30},
            {"nutrient":{"id":1004,"unitName":"g"},"amount":4}]}
        """;
    @Test void extractsCompletePer100gLabel() throws Exception {
        var food=UsdaFoodClient.parseDetail(json.readTree(DETAIL),123);
        assertEquals(new BigDecimal("200.000"),food.kcalPer100g());
        assertEquals(new BigDecimal("10.000"),food.proteinPer100g());
        assertEquals(new BigDecimal("30.000"),food.carbsPer100g());
        assertEquals(new BigDecimal("4.000"),food.fatPer100g());
    }
    @Test void rejectsMissingNutrientsWrongUnitsAndUnsupportedType() throws Exception {
        for(String raw:new String[]{DETAIL.replace("1004","9999"),DETAIL.replace("kcal","kJ"),DETAIL.replace("SR Legacy","Branded"),DETAIL.replace("123","124")}){
            var node=json.readTree(raw);
            assertEquals(422,assertThrows(ResponseStatusException.class,()->UsdaFoodClient.parseDetail(node,123)).getStatusCode().value());
        }
    }
    @Test void filtersUnsupportedSearchResultsAndRespectsPagination() throws Exception {
        var page=UsdaFoodClient.parsePage(json.readTree("""
            {"totalPages":3,"foods":[{"fdcId":123,"description":"Example","dataType":"SR Legacy"},
            {"fdcId":124,"description":"Example packaged","dataType":"Branded"}]}
            """),1);
        assertTrue(page.hasMore());assertEquals(1,page.foods().size());assertEquals(123L,page.foods().getFirst().fdcId());
    }
}
