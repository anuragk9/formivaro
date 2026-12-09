package com.formivaro.workout.internal;
import com.formivaro.identity.FitnessAccountAccess.Preferences;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;
class WorkoutSplitTest {
    @Test void gymSplitsAndFallback(){
        var gym=new Preferences("General fitness","Intermediate","Gym",127,45);
        var ppl=WorkoutPlan.generate(gym,"PUSH_PULL_LEGS");
        assertEquals(3,ppl.days().stream().filter(d->d.type().equals("STRENGTH")).count());
        assertTrue(ppl.note().startsWith("Selected programme: PUSH_PULL_LEGS"));
        var upper=WorkoutPlan.generate(gym,"UPPER_LOWER");
        assertEquals(2,upper.days().stream().filter(d->d.type().equals("STRENGTH")).count());
        assertTrue(WorkoutPlan.generate(new Preferences("General fitness","Beginner","Gym",127,45),"PUSH_PULL_LEGS").note().startsWith("Selected programme: FULL_BODY"));
        assertThrows(IllegalArgumentException.class,()->WorkoutPlan.generate(gym,"UNKNOWN"));
    }
}
