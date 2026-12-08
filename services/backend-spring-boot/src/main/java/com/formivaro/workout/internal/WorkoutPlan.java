package com.formivaro.workout.internal;

import com.formivaro.identity.FitnessAccountAccess.Preferences;
import java.util.*;

/** Original textual catalogue and conservative, repeatable starter templates. */
final class WorkoutPlan {
    record Exercise(String id,String name,String muscle,String equipment,String instructions) {}
    record Prescription(Exercise exercise,int sets,int reps,int restSeconds) {}
    record Day(int weekday,String type,int availableMinutes,List<Prescription> exercises,String guidance) {}
    record Plan(String goal,String experience,String equipment,List<Day> days,String note) {}
    static final List<Exercise> CATALOGUE = List.of(
        new Exercise("chair-squat","Chair sit-to-stand","Legs","Chair","Use a stable chair against a wall. Sit and stand slowly with feet flat; use hands for support if needed."),
        new Exercise("wall-pushup","Wall push-up","Chest and arms","Wall","Place hands at chest height against a solid wall. Bend elbows gently, then press away. Keep your body aligned."),
        new Exercise("bridge","Glute bridge","Hips","None","Lie on your back with knees bent. Lift hips comfortably, then lower slowly. Avoid arching the lower back."),
        new Exercise("bird-dog","Bird dog","Core and back","None","From hands and knees, extend one leg or opposite arm and leg only as far as balance allows. Return slowly. Alternate sides."),
        new Exercise("calf-raise","Supported calf raise","Calves","Wall","Hold a stable support. Rise onto the balls of your feet slowly and lower with control."),
        new Exercise("prone-w","Prone W raise","Upper back","None","Lie face down if comfortable, elbows bent in a W. Gently lift hands and elbows a little without straining the neck, then lower."),
        new Exercise("dumbbell-row","Supported dumbbell row","Back","Dumbbell and bench","Support one hand on a stable bench, hinge at hips and pull a light dumbbell toward your hip. Lower slowly; alternate sides."),
        new Exercise("goblet-squat","Goblet squat","Legs","Dumbbell","Hold a light dumbbell at chest height. Bend knees and hips to a comfortable depth, then stand. Keep feet grounded."),
        new Exercise("dumbbell-press","Dumbbell floor press","Chest and arms","Dumbbells","Lie on your back with knees bent. Press light dumbbells upward and lower until upper arms gently touch the floor. Keep wrists neutral."),
        new Exercise("dumbbell-curl","Dumbbell curl","Arms","Dumbbells","Stand or sit upright. Bend elbows to lift light dumbbells without swinging; lower slowly."),
        new Exercise("heel-slide","Heel slide","Mobility","None","Lie on your back if comfortable. Slide one heel toward you and then away without forcing range. Alternate sides."),
        new Exercise("shoulder-roll","Shoulder roll","Mobility","None","Sit or stand comfortably. Roll shoulders slowly in a small comfortable range."),
        new Exercise("seated-knee-extension","Seated knee extension","Legs","Chair","Sit in a stable chair. Straighten one knee to a comfortable range, then lower slowly. Alternate sides."),
        new Exercise("wall-slide","Wall slide","Shoulders","Wall","Stand near a wall. Slide hands upward within a comfortable range without forcing the shoulders, then lower."),
        new Exercise("standing-march","Supported standing march","Hips","Chair","Hold a stable support. Lift one knee a little, lower slowly, and alternate sides."),
        new Exercise("seated-ankle-pump","Seated ankle pump","Calves","Chair","Sit comfortably with feet supported. Gently lift toes and then heels without forcing range."));
    static Exercise find(String id) { return CATALOGUE.stream().filter(e -> e.id().equals(id)).findFirst().orElseThrow(); }
    static Plan generate(Preferences p) {
        // Choose maximum non-adjacent subset of preferred days, including Sun/Mon.
        int chosen=0;
        if (!p.goal().equals("Mobility")) for(int mask=1;mask<128;mask++) {
            if ((mask & p.days()) != mask || (mask & (mask << 1)) != 0 || (mask & 65) == 65) continue;
            if (Integer.bitCount(mask)>Integer.bitCount(chosen) && Integer.bitCount(mask)<=3) chosen=mask;
        }
        boolean gym=p.equipment().equals("Gym");
        String[] strength=gym ? new String[]{"goblet-squat","dumbbell-press","dumbbell-row","bridge","calf-raise"}
            : new String[]{"chair-squat","wall-pushup","prone-w","bridge","bird-dog"};
        int sets=p.experience().equals("Beginner")||p.minutes()==15 ? 1 : 2;
        int count=Math.min(strength.length,p.minutes()==15?3:5);
        int reps=p.goal().equals("Improve endurance")?12:8;
        List<Day> days=new ArrayList<>();
        for(int i=0;i<7;i++) {
            if ((p.days() & (1<<i))==0) days.add(new Day(i,"REST",0,List.of(),"Rest or comfortable everyday movement."));
            else if ((chosen & (1<<i))!=0) {
                List<Prescription> exercises=new ArrayList<>();
                for(int j=0;j<count;j++) exercises.add(new Prescription(find(strength[j]),sets,reps,90));
                days.add(new Day(i,"STRENGTH",p.minutes(),List.copyOf(exercises),"Warm up gently. Use easy effort and stop before fatigue compromises form. Rest longer or skip any exercise as needed."));
            } else days.add(new Day(i,"RECOVERY",p.minutes(),List.of(new Prescription(find("heel-slide"),1,6,30),new Prescription(find("shoulder-roll"),1,6,30)),"Optional gentle movement or a comfortable walk. Rest instead if needed."));
        }
        return new Plan(p.goal(),p.experience(),p.equipment(),List.copyOf(days),"Starter template, not a clinical or trainer-reviewed prescription. Available minutes are a ceiling, not a required duration. Start easy. Stop for pain, dizziness or unusual breathlessness; seek appropriate care. Check suitability with a professional if you have injuries or health limitations. Home equipment is not specified, so home plans use bodyweight and stable support only.");
    }
}
