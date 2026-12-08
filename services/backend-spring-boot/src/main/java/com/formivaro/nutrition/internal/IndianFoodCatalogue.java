package com.formivaro.nutrition.internal;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.math.BigDecimal;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.*;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ResponseStatusException;

@Component
class IndianFoodCatalogue {
    private final Map<String, Hit> rows;
    static final String CREDIT="Data: Katori Indian food nutrition dataset, getkatori.com/data (CC BY 4.0)";
    public record Hit(String id,String name,String slug,String preparation,String serving,BigDecimal servingGrams,
                      BigDecimal kcalPer100g,BigDecimal proteinPer100g,BigDecimal carbsPer100g,BigDecimal fatPer100g,
                      String sourceUrl,String fdcIds) {
        NutritionService.FoodInput input(){return new NutritionService.FoodInput(name,kcalPer100g,proteinPer100g,carbsPer100g,fatPer100g);}
    }
    public record Page(List<Hit> foods,boolean hasMore,String attribution){}
    public record Dataset(String version,String sha256,String attribution,List<Hit> foods){}
    IndianFoodCatalogue(ObjectMapper json,@Value("${FORMIVARO_INDIAN_CATALOGUE_FILE:}") String file) throws java.io.IOException {
        var map=new LinkedHashMap<String,Hit>();
        if(!file.isBlank()) {
            var path=Path.of(file);
            if(Files.size(path)>5_000_000)throw new IllegalArgumentException("Indian catalogue too large");
            var data=json.readValue(path.toFile(),Dataset.class);
            if(data.foods()==null||data.foods().isEmpty()||data.foods().size()>5000||!CREDIT.equals(data.attribution()))throw new IllegalArgumentException("Invalid Indian catalogue");
            for(var hit:data.foods()){
                NutritionService.validateFood(UUID.randomUUID(),hit.input());
                if(hit.id()==null||!hit.id().matches("[0-9.]{10}:[a-z0-9-]{1,80}:(home|restaurant|dhaba)")||hit.servingGrams()==null||hit.servingGrams().signum()<=0||hit.servingGrams().compareTo(BigDecimal.valueOf(5000))>0||hit.sourceUrl()==null||!hit.sourceUrl().startsWith("https://getkatori.com/calories/")||hit.fdcIds()==null||hit.fdcIds().isBlank()||map.putIfAbsent(hit.id(),hit)!=null)throw new IllegalArgumentException("Invalid Indian catalogue record");
            }
        }
        rows=Collections.unmodifiableMap(map);
    }
    private void ready(){if(rows.isEmpty())throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"Indian catalogue not configured");}
    static String normalize(String s){return s.toLowerCase(Locale.ROOT).replaceAll("[^\\p{L}\\p{N}]+"," ").strip();}
    static boolean matches(Hit hit,String query){
        String text=normalize(hit.name()+" "+hit.slug());
        if(text.contains(query))return true;
        for(var aliases:List.of(List.of("roti","chapati","chapatti","phulka"),List.of("dal","daal","dhal"),List.of("chole","chana","chana masala"),List.of("curd","dahi","yogurt"),List.of("rice","chawal")))
            if(aliases.contains(query)&&aliases.stream().anyMatch(a->Arrays.asList(text.split(" ")).contains(a)||text.contains(a)))return true;
        return false;
    }
    Page search(String q,int page){ready();String query=normalize(q);if(query.length()>120||page<1||page>250)throw new ResponseStatusException(HttpStatus.BAD_REQUEST,"Invalid search");
        var hits=rows.values().stream().filter(h->matches(h,query)).sorted(Comparator.comparing(Hit::name)).toList();int start=Math.min((page-1)*20,hits.size()),end=Math.min(start+20,hits.size());return new Page(hits.subList(start,end),end<hits.size(),CREDIT);}
    Hit detail(String id){ready();var h=rows.get(id);if(h==null)throw new ResponseStatusException(HttpStatus.NOT_FOUND,"Indian food not found");return h;}
}
