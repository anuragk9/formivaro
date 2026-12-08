package com.formivaro.nutrition.internal;

import com.formivaro.identity.FitnessAccountAccess;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDate;
import java.util.List;
import java.util.Objects;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
public class NutritionService {
    private final JdbcTemplate jdbc;
    private final FitnessAccountAccess accounts;
    private static final BigDecimal HUNDRED = new BigDecimal("100");
    private static final String FOOD_COLUMNS = "id,name,kcal_per_100g,protein_per_100g,carbs_per_100g,fat_per_100g,source";
    private static final String ENTRY_SELECT = """
        select e.id,e.food_id,e.diary_date,e.meal,e.grams,e.version,f.name,
          round(e.grams*f.kcal_per_100g/100,2) as kcal,
          round(e.grams*f.protein_per_100g/100,2) as protein,
          round(e.grams*f.carbs_per_100g/100,2) as carbs,
          round(e.grams*f.fat_per_100g/100,2) as fat
        from nutrition.diary_entry e join nutrition.food f
          on f.user_id=e.user_id and f.id=e.food_id
        """;

    public NutritionService(JdbcTemplate jdbc, FitnessAccountAccess accounts) {
        this.jdbc = jdbc;
        this.accounts = accounts;
    }

    public enum Meal { BREAKFAST, LUNCH, DINNER, SNACK }
    public record FoodInput(String name, BigDecimal kcalPer100g, BigDecimal proteinPer100g,
                            BigDecimal carbsPer100g, BigDecimal fatPer100g) {}
    public record Food(UUID id, String name, BigDecimal kcalPer100g, BigDecimal proteinPer100g,
                       BigDecimal carbsPer100g, BigDecimal fatPer100g, String source) {}
    public record EntryInput(UUID foodId, LocalDate date, Meal meal, BigDecimal grams, Long expectedVersion) {}
    public record Nutrients(BigDecimal kcal, BigDecimal protein, BigDecimal carbs, BigDecimal fat) {
        static Nutrients zero() {
            var zero = BigDecimal.ZERO.setScale(2);
            return new Nutrients(zero, zero, zero, zero);
        }
        Nutrients plus(Nutrients other) {
            return new Nutrients(kcal.add(other.kcal), protein.add(other.protein),
                carbs.add(other.carbs), fat.add(other.fat));
        }
    }
    public record Entry(UUID id, UUID foodId, String foodName, LocalDate date, Meal meal,
                        BigDecimal grams, long version, Nutrients nutrients) {}
    public record Day(LocalDate date, List<Entry> entries, Nutrients totals, Integer goalKcal, long goalVersion) {}

    @Transactional
    public Food createFood(Jwt jwt, UUID id, FoodInput input) {
        UUID owner = accounts.requireVerifiedAdult(jwt).id();
        Food expected = validateFood(id, input);
        var existing = findFood(owner, id);
        if (!existing.isEmpty()) {
            if (expected.equals(existing.getFirst())) return existing.getFirst();
            throw conflict("Food ID already exists with different values; use a new ID");
        }
        jdbc.update("""
            insert into nutrition.food(user_id,id,name,kcal_per_100g,protein_per_100g,carbs_per_100g,fat_per_100g)
            values (?,?,?,?,?,?,?)
            """, owner, id, expected.name(), expected.kcalPer100g(), expected.proteinPer100g(),
            expected.carbsPer100g(), expected.fatPer100g());
        return expected;
    }

    @Transactional
    public List<Food> search(Jwt jwt, String query, int limit, int offset) {
        UUID owner = accounts.requireVerifiedAdult(jwt).id();
        String q = query == null ? "" : query.strip();
        if (q.length()>120 || limit<1 || limit>100 || offset<0 || offset>100000)
            throw bad("Invalid search parameters");
        return jdbc.query("select " + FOOD_COLUMNS + " " + """
             from nutrition.food where user_id=? and strpos(lower(name),lower(?))>0
             order by lower(name),id limit ? offset ?
             """, NutritionService::mapFood, owner,q,limit,offset);
    }

    @Transactional
    public Entry saveEntry(Jwt jwt, UUID id, EntryInput input) {
        var owner = accounts.requireVerifiedAdult(jwt);
        if (id==null || input==null || input.foodId()==null || input.meal()==null || input.date()==null ||
            (input.expectedVersion()!=null && input.expectedVersion()<0)) throw bad("Invalid diary entry");
        checkDate(input.date(), owner);
        BigDecimal grams = decimal(input.grams(), new BigDecimal("5000"), "grams");
        if (grams.signum() <= 0) throw bad("Grams must be positive");
        if (findFood(owner.id(),input.foodId()).isEmpty()) throw missing("Food not found");
        if (Boolean.TRUE.equals(jdbc.queryForObject("""
            select exists(select 1 from nutrition.deleted_entry where user_id=? and id=?)
            """,Boolean.class,owner.id(),id))) throw conflict("Diary entry was deleted; use a new ID");
        var entries = findEntry(owner.id(),id);
        if (entries.isEmpty()) {
            if (input.expectedVersion()!=null) throw missing("Diary entry not found");
            jdbc.update("""
                insert into nutrition.diary_entry(user_id,id,food_id,diary_date,meal,grams) values (?,?,?,?,?,?)
                """,owner.id(),id,input.foodId(),input.date(),input.meal().name(),grams);
        } else {
            Entry current = entries.getFirst();
            checkDate(current.date(),owner);
            // Same-state retry succeeds without a second write, even if the response was lost.
            if (same(current,input,grams)) return current;
            if (!Objects.equals(input.expectedVersion(),current.version())) throw conflict("Diary entry version changed");
            int changed = jdbc.update("""
                update nutrition.diary_entry set food_id=?,diary_date=?,meal=?,grams=?,version=version+1,updated_at=now()
                where user_id=? and id=? and version=?
                """,input.foodId(),input.date(),input.meal().name(),grams,owner.id(),id,current.version());
            if (changed!=1) throw conflict("Diary entry version changed");
        }
        return findEntry(owner.id(),id).getFirst();
    }

    @Transactional
    public void deleteEntry(Jwt jwt, UUID id, long expectedVersion) {
        var owner = accounts.requireVerifiedAdult(jwt);
        if (expectedVersion<0) throw bad("Invalid version");
        var entries = findEntry(owner.id(),id);
        if (entries.isEmpty()) {
            if (Boolean.TRUE.equals(jdbc.queryForObject("""
                select exists(select 1 from nutrition.deleted_entry where user_id=? and id=?)
                """,Boolean.class,owner.id(),id))) return;
            throw missing("Diary entry not found");
        }
        Entry entry = entries.getFirst();
        checkDate(entry.date(),owner);
        if (entry.version()!=expectedVersion) throw conflict("Diary entry version changed");
        if (jdbc.update("delete from nutrition.diary_entry where user_id=? and id=? and version=?",
            owner.id(),id,expectedVersion)!=1) throw conflict("Diary entry version changed");
        jdbc.update("insert into nutrition.deleted_entry(user_id,id) values (?,?)",owner.id(),id);
    }

    @Transactional
    public Day day(Jwt jwt, LocalDate date) {
        var owner = accounts.requireVerifiedAdult(jwt);
        checkDate(date,owner);
        List<Entry> entries = jdbc.query(ENTRY_SELECT + " where e.user_id=? and e.diary_date=? order by e.created_at,e.id",
            NutritionService::mapEntry,owner.id(),date);
        Nutrients totals = entries.stream().map(Entry::nutrients).reduce(Nutrients.zero(),Nutrients::plus);
        var goals = jdbc.query("select kcal,version from nutrition.personal_goal where user_id=?", (r,n)->new NutritionConvenienceController.Goal(r.getObject(1,Integer.class),r.getLong(2)),owner.id());
        var goal=goals.isEmpty()?new NutritionConvenienceController.Goal(null,-1):goals.getFirst();
        return new Day(date,entries,totals,goal.kcal(),goal.version());
    }

    private List<Food> findFood(UUID owner, UUID id) {
        return jdbc.query("select " + FOOD_COLUMNS + " from nutrition.food where user_id=? and id=?",
            NutritionService::mapFood,owner,id);
    }
    private List<Entry> findEntry(UUID owner, UUID id) {
        return jdbc.query(ENTRY_SELECT + " where e.user_id=? and e.id=?",NutritionService::mapEntry,owner,id);
    }
    static Food mapFood(ResultSet rs,int row) throws SQLException {
        return new Food(rs.getObject("id",UUID.class),rs.getString("name"),rs.getBigDecimal("kcal_per_100g"),
            rs.getBigDecimal("protein_per_100g"),rs.getBigDecimal("carbs_per_100g"),rs.getBigDecimal("fat_per_100g"),rs.getString("source"));
    }
    private static Entry mapEntry(ResultSet rs,int row) throws SQLException {
        return new Entry(rs.getObject("id",UUID.class),rs.getObject("food_id",UUID.class),rs.getString("name"),
            rs.getObject("diary_date",LocalDate.class),Meal.valueOf(rs.getString("meal")),rs.getBigDecimal("grams"),
            rs.getLong("version"),new Nutrients(rs.getBigDecimal("kcal"),rs.getBigDecimal("protein"),
                rs.getBigDecimal("carbs"),rs.getBigDecimal("fat")));
    }
    static Food validateFood(UUID id, FoodInput input) {
        if (id==null || input==null || input.name()==null || input.name().strip().isEmpty() || input.name().strip().length()>120)
            throw bad("Food name required (maximum 120 characters)");
        var kcal=decimal(input.kcalPer100g(),new BigDecimal("1000"),"kcalPer100g");
        var protein=decimal(input.proteinPer100g(),HUNDRED,"proteinPer100g");
        var carbs=decimal(input.carbsPer100g(),HUNDRED,"carbsPer100g");
        var fat=decimal(input.fatPer100g(),HUNDRED,"fatPer100g");
        if (protein.add(carbs).add(fat).compareTo(HUNDRED)>0) throw bad("Macronutrients exceed 100 g per 100 g");
        return new Food(id,input.name().strip(),kcal,protein,carbs,fat,"USER_PROVIDED");
    }
    private static BigDecimal decimal(BigDecimal value,BigDecimal max,String field) {
        if (value==null || value.signum()<0 || value.compareTo(max)>0 || value.stripTrailingZeros().scale()>3)
            throw bad("Invalid " + field + " (maximum three decimal places)");
        return value.setScale(3,RoundingMode.UNNECESSARY);
    }
    private static boolean same(Entry e,EntryInput i,BigDecimal grams) {
        return e.foodId().equals(i.foodId()) && e.date().equals(i.date()) && e.meal()==i.meal() && e.grams().compareTo(grams)==0;
    }
    private static void checkDate(LocalDate date,FitnessAccountAccess.Owner owner) {
        LocalDate today=LocalDate.now(owner.zone());
        if (date==null || date.isAfter(today) || date.isBefore(today.minusYears(1).plusDays(1)))
            throw bad("Diary date must be within the rolling one-year window");
    }
    private static ResponseStatusException bad(String s) { return new ResponseStatusException(HttpStatus.BAD_REQUEST,s); }
    private static ResponseStatusException missing(String s) { return new ResponseStatusException(HttpStatus.NOT_FOUND,s); }
    private static ResponseStatusException conflict(String s) { return new ResponseStatusException(HttpStatus.CONFLICT,s); }
}
