package com.formivaro.workout.internal;
import com.formivaro.identity.FitnessAccountAccess.Preferences;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
class WorkoutPlanTest {
    @Test void allSchedulesRespectRestAndEquipment() {
        for(int mask=1;mask<128;mask++) for(String equipment:new String[]{"Gym","Home / no equipment","Home / equipment"}) {
            var p=WorkoutPlan.generate(new Preferences("General fitness","Beginner",equipment,mask,15));
            assertEquals(7,p.days().size());
            for(int d=0;d<7;d++) {
                var day=p.days().get(d);
                if((mask & (1<<d))==0) assertEquals("REST",day.type());
                else assertNotEquals("REST",day.type());
                if(day.type().equals("STRENGTH")) assertNotEquals("STRENGTH",p.days().get((d+1)%7).type());
                for(var e:day.exercises()) {
                    assertEquals(1,e.sets());
                    if(!equipment.equals("Gym")) assertFalse(e.exercise().equipment().contains("Dumbbell"));
                }
            }
        }
    }
    @Test void mobilityDoesNotScheduleStrength() {
        var p=WorkoutPlan.generate(new Preferences("Mobility","Advanced","Gym",127,90));
        assertTrue(p.days().stream().noneMatch(d->d.type().equals("STRENGTH")));
    }
}
