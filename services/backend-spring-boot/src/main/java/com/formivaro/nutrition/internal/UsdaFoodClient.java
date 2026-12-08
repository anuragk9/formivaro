package com.formivaro.nutrition.internal;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.io.IOException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Semaphore;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ResponseStatusException;

@Component
class UsdaFoodClient {
    private static final String BASE = "https://api.nal.usda.gov/fdc/v1/";
    private static final List<String> TYPES = List.of("SR Legacy", "Survey (FNDDS)");
    private final ObjectMapper json;
    private final String key;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3))
        .followRedirects(HttpClient.Redirect.NEVER).build();
    private final Semaphore slots = new Semaphore(4);
    // Single-instance development quota guard: burst 5, refill 1 every 5 seconds.
    private double credits=5;
    private long last=System.nanoTime();

    UsdaFoodClient(ObjectMapper json, @Value("${USDA_FDC_API_KEY:}") String key) {
        this.json=json; this.key=key.strip();
    }
    public record Hit(long fdcId, String name, String dataType) {}
    public record Page(List<Hit> foods, boolean hasMore) {}

    Page search(String q,int page) {
        var body=json.createObjectNode().put("query",q).put("pageSize",20).put("pageNumber",page);
        body.putArray("dataType").add("SR Legacy").add("Survey (FNDDS)");
        return parsePage(fetch("foods/search",body.toString()),page);
    }
    NutritionService.FoodInput detail(long id) {
        return parseDetail(fetch("food/"+id,null),id);
    }
    static Page parsePage(JsonNode root,int page) {
        if (!root.path("foods").isArray()) throw unavailable();
        List<Hit> hits=new ArrayList<>();
        for (JsonNode row:root.path("foods")) {
            long id=row.path("fdcId").asLong(0);
            String name=row.path("description").asText("").strip(), type=row.path("dataType").asText("");
            if(id>0 && !name.isEmpty() && name.length()<=120 && TYPES.contains(type)) hits.add(new Hit(id,name,type));
        }
        return new Page(List.copyOf(hits),page<root.path("totalPages").asInt(0) && page<50);
    }
    static NutritionService.FoodInput parseDetail(JsonNode root,long id) {
        if(root.path("fdcId").asLong(0)!=id || !TYPES.contains(root.path("dataType").asText())) throw unsupported();
        String name=root.path("description").asText("");
        var input=new NutritionService.FoodInput(name, nutrient(root,1008,"kcal"),nutrient(root,1003,"g"),
            nutrient(root,1005,"g"),nutrient(root,1004,"g"));
        try { NutritionService.validateFood(UUID.randomUUID(),input); }
        catch(ResponseStatusException ex) { throw unsupported(); }
        return input;
    }
    private static BigDecimal nutrient(JsonNode root,int id,String unit) {
        BigDecimal value=null;
        for(JsonNode row:root.path("foodNutrients")) {
            var n=row.path("nutrient"); var amount=row.path("amount");
            if(n.path("id").asInt()!=id || !unit.equalsIgnoreCase(n.path("unitName").asText()) || !amount.isNumber()) continue;
            var candidate=amount.decimalValue();
            if(candidate.signum()<0 || (value!=null && value.compareTo(candidate)!=0)) throw unsupported();
            value=candidate;
        }
        if(value==null) throw unsupported();
        return value.setScale(3,RoundingMode.HALF_UP);
    }
    private synchronized boolean permit() {
        long now=System.nanoTime();
        credits=Math.min(5,credits+(now-last)/5_000_000_000.0); last=now;
        if(credits<1)return false;
        credits--; return true;
    }
    private JsonNode fetch(String path,String body) {
        if(key.isBlank()) throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"Public food search is not configured");
        if(!slots.tryAcquire()) throw throttled();
        try {
            if(!permit()) throw throttled();
            var builder=HttpRequest.newBuilder(URI.create(BASE+path)).timeout(Duration.ofSeconds(8))
                .header("X-Api-Key",key).header("Accept","application/json");
            var req=(body==null?builder.GET():builder.header("Content-Type","application/json")
                .POST(HttpRequest.BodyPublishers.ofString(body))).build();
            var res=http.send(req,HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
            if(res.statusCode()==429)throw throttled();
            if(res.statusCode()==404)throw new ResponseStatusException(HttpStatus.NOT_FOUND,"Public food not found");
            if(res.statusCode()!=200)throw unavailable();
            var result=json.readTree(res.body());
            if(result==null || !result.isObject())throw unavailable();
            return result;
        } catch(InterruptedException ex) { Thread.currentThread().interrupt(); throw unavailable(); }
          catch(IOException | IllegalArgumentException ex) { throw unavailable(); }
        finally { slots.release(); }
    }
    private static ResponseStatusException unsupported(){return new ResponseStatusException(HttpStatus.UNPROCESSABLE_ENTITY,"Food lacks a supported complete nutrition label");}
    private static ResponseStatusException unavailable(){return new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"Public food provider unavailable");}
    private static ResponseStatusException throttled(){return new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,"Public food quota busy; retry later");}
}
