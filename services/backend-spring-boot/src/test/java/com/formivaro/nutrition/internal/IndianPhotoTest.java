package com.formivaro.nutrition.internal;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.math.BigDecimal;
import java.nio.file.Files;
import java.nio.file.Path;
import javax.imageio.ImageIO;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.web.server.ResponseStatusException;
import static org.junit.jupiter.api.Assertions.*;
class IndianPhotoTest {
    final ObjectMapper json=new ObjectMapper();
    @TempDir Path dir;
    @Test void validatesIndianDataAndFindsAliases() throws Exception {
        var file=dir.resolve("fixture.json");
        Files.writeString(file,"""
          {"version":"2026.11.17","sha256":"fixture","attribution":"Data: Katori Indian food nutrition dataset, getkatori.com/data (CC BY 4.0)","foods":[{"id":"2026.11.17:chapati:home","name":"Chapati (home)","slug":"chapati","preparation":"home","serving":"Synthetic test serving","servingGrams":40,"kcalPer100g":200,"proteinPer100g":10,"carbsPer100g":30,"fatPer100g":4,"sourceUrl":"https://getkatori.com/calories/chapati","fdcIds":"123"}]}
          """);
        var catalogue=new IndianFoodCatalogue(json,file.toString());
        assertEquals(1,catalogue.search("roti",1).foods().size());
        assertEquals(0,catalogue.search("rice",1).foods().size());
        assertEquals(new BigDecimal("200"),catalogue.detail("2026.11.17:chapati:home").kcalPer100g());
        assertThrows(ResponseStatusException.class,()->new IndianFoodCatalogue(json,"").search("roti",1));
    }
    @Test void parsesSuggestionsWithoutInventingUnknownWeight() throws Exception {
        var result=MealPhotoClient.parse(json.readTree("""
            {"items":[{"name":"Dal","estimatedGrams":150},{"name":"Roti","estimatedGrams":null},{"name":"dal","estimatedGrams":1},{"name":"Rice","estimatedGrams":3000}]}
            """));
        assertEquals(3,result.items().size());assertEquals(150,result.items().get(0).estimatedGrams());
        assertNull(result.items().get(1).estimatedGrams());assertNull(result.items().get(2).estimatedGrams());
        assertThrows(ResponseStatusException.class,()->MealPhotoClient.parse(json.createObjectNode()));
    }
    @Test void validatesAndResizesPhotos() throws Exception {
        var image=new BufferedImage(1200,600,BufferedImage.TYPE_INT_RGB);var out=new ByteArrayOutputStream();ImageIO.write(image,"png",out);
        var cleaned=MealPhotoClient.sanitize(out.toByteArray());var decoded=ImageIO.read(new java.io.ByteArrayInputStream(cleaned));
        assertEquals(1024,decoded.getWidth());assertEquals(512,decoded.getHeight());
        assertThrows(ResponseStatusException.class,()->MealPhotoClient.sanitize(new byte[]{1,2,3}));
        assertThrows(ResponseStatusException.class,()->new MealPhotoClient(json,false,"","gemini-3.1-flash-lite").scan(out.toByteArray(),()->fail("Disabled scanner must not reserve quota")));
    }
}
