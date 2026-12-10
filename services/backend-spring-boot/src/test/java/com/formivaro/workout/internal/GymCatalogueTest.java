package com.formivaro.workout.internal;
import com.formivaro.identity.FitnessAccountAccess.Preferences;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
class GymCatalogueTest {
    @Test void catalogueAndWeights(){
        assertEquals(102,WorkoutPlan.CATALOGUE.size());
        assertEquals(102,WorkoutPlan.CATALOGUE.stream().map(WorkoutPlan.Exercise::id).distinct().count());
        for(String id:new String[]{"leg-press","lat-pulldown","barbell-bench-press","dumbbell-curl"})
            assertTrue(WorkoutPlan.supportsExternalLoad(WorkoutPlan.find(id)));
        assertFalse(WorkoutPlan.supportsExternalLoad(WorkoutPlan.find("bridge")));
    }
    @Test void homePlansKeepMachineExercisesOut(){
        for(int mask=1;mask<128;mask++)for(String location:new String[]{"Gym","Home / no equipment","Home / equipment"}){
            var plan=WorkoutPlan.generate(new Preferences("General fitness","Beginner",location,mask,45));
            for(var day:plan.days())if(day.type().equals("STRENGTH")){
                if(location.equals("Gym"))assertEquals("leg-press",day.exercises().getFirst().exercise().id());
                else assertTrue(day.exercises().stream().noneMatch(x->WorkoutPlan.supportsExternalLoad(x.exercise())));
                assertNotEquals("STRENGTH",plan.days().get((day.weekday()+1)%7).type());
            }
        }
    }
}
