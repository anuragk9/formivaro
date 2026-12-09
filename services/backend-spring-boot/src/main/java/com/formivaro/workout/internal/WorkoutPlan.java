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
        new Exercise("seated-ankle-pump","Seated ankle pump","Calves","Chair","Sit comfortably with feet supported. Gently lift toes and then heels without forcing range."),
        new Exercise("barbell-bench-press","Flat Barbell Bench Press","Chest","Barbell and bench","Use a stable bench, rack safeties and a spotter. Lower a light bar towards the chest under control and press upward. Keep feet supported."),
        new Exercise("incline-dumbbell-press","Incline Dumbbell Press","Chest","Dumbbells and incline bench","Set a modest incline. Lower dumbbells beside the upper chest within a comfortable range, then press upward without bouncing."),
        new Exercise("chest-press-machine","Machine Chest Press","Chest","Chest press machine","Adjust the seat so handles align near chest height. Press forward smoothly and return without letting the stack slam."),
        new Exercise("pec-deck","Pec Deck / Butterfly","Chest","Pec deck machine","Adjust the seat and handles. Bring arms together in a comfortable arc with soft elbows; return slowly without overstretching."),
        new Exercise("lat-pulldown","Lat Pulldown","Back","Cable machine","Secure thighs under the pad. Pull the bar toward the upper chest, not behind the neck. Return overhead slowly without swinging."),
        new Exercise("seated-cable-row","Seated Cable Row","Back","Cable machine","Sit tall with supported feet. Pull the handle toward the torso, then extend arms slowly without rocking."),
        new Exercise("dumbbell-shoulder-press","Dumbbell Shoulder Press","Shoulders","Dumbbells","Sit supported or stand stable. Press light dumbbells overhead within a comfortable range and lower under control."),
        new Exercise("lateral-raise","Dumbbell Side Raise / Lateral Raise","Shoulders","Dumbbells","Raise light dumbbells out to the sides to a comfortable height with slightly bent elbows. Lower slowly without swinging."),
        new Exercise("barbell-curl","Barbell Biceps Curl","Biceps","Barbell","Stand steady with elbows near the sides. Curl a light bar without leaning back, and lower slowly."),
        new Exercise("hammer-curl","Dumbbell Hammer Curl","Biceps","Dumbbells","Hold dumbbells with palms facing each other. Bend elbows while keeping upper arms still, then lower slowly."),
        new Exercise("triceps-pushdown","Cable Triceps Pushdown","Triceps","Cable machine","Keep elbows near your sides. Extend elbows to press the cable handle downward; return slowly without leaning on the handle."),
        new Exercise("leg-press","Leg Press Machine","Legs","Leg press machine","Adjust the seat and safety stops. Keep feet flat on the platform. Bend knees to a comfortable depth, then press without locking knees."),
        new Exercise("leg-extension","Leg Extension Machine","Legs","Leg extension machine","Align knees with the machine pivot and pad above ankles. Extend knees within a comfortable range, then lower slowly."),
        new Exercise("leg-curl","Seated Leg Curl Machine","Legs","Leg curl machine","Adjust the seat and pads according to the machine. Bend knees against resistance, then return slowly."),
        new Exercise("barbell-squat","Barbell Back Squat","Legs","Barbell and squat rack","Use a rack with safeties and appropriate supervision. Squat to a comfortable depth, keeping feet grounded. Stand smoothly with a light load."),
        new Exercise("romanian-deadlift","Romanian Deadlift (RDL)","Legs","Barbell","With soft knees, hinge at the hips and keep the bar close to the legs. Stop before losing a comfortable neutral back position and stand tall."),
        new Exercise("dumbbell-shrug","Dumbbell Shrugs","Shoulders","Dumbbells","Raise shoulders straight upward while holding light dumbbells, then lower slowly without rolling the shoulders."),
        new Exercise("standing-calf-machine","Standing Calf Raise Machine","Calves","Calf raise machine","Adjust the machine pads and use stable support. Raise heels smoothly and lower within a comfortable range."),
        new Exercise("cable-face-pull","Cable Face Pull","Shoulders","Cable machine","Set a rope around face height. Pull toward the face with controlled elbows and return slowly without arching the back."),
        new Exercise("ab-crunch","Abdominal Crunch","Abs","None","Lie with knees bent. Gently curl the upper torso a short distance without pulling the neck; lower slowly."),
        new Exercise("flat-dumbbell-bench","Flat Dumbbell Bench Press","Chest","Dumbbells and bench","Use a stable bench and light dumbbells. Lower beside the chest within a comfortable range and press smoothly."),
        new Exercise("incline-barbell-press","Incline Barbell Bench Press","Chest","Barbell and incline bench","Use rack safeties and a spotter. Lower a light bar toward the upper chest, then press under control."),
        new Exercise("cable-crossover","Cable Crossover / Cable Fly","Chest","Cable machine","Stand stable with soft elbows. Bring the handles together in a comfortable arc; return slowly."),
        new Exercise("dumbbell-fly","Flat Dumbbell Fly","Chest","Dumbbells and bench","Use light weights and soft elbows. Open arms only within a comfortable range and return without stretching too far."),
        new Exercise("reverse-pec-deck","Reverse Pec Deck / Rear Delt Fly","Shoulders","Pec deck machine","Face the pad and adjust handles. Open arms outward without shrugging, then return slowly."),
        new Exercise("straight-arm-pulldown","Straight Arm Cable Pulldown","Back","Cable machine","With soft elbows and a stable stance, draw the handle toward the thighs without bending the back."),
        new Exercise("chest-supported-row","Chest Supported Machine Row","Back","Row machine","Adjust chest pad and handles. Pull toward the torso while staying supported; return smoothly."),
        new Exercise("one-arm-cable-row","Single Arm Cable Row","Back","Cable machine","Keep torso stable. Pull one handle toward your side and return slowly. Alternate sides."),
        new Exercise("front-raise","Dumbbell Front Raise","Shoulders","Dumbbells","Lift light dumbbells forward to a comfortable height, without swinging or arching."),
        new Exercise("machine-shoulder-press","Machine Shoulder Press","Shoulders","Shoulder press machine","Adjust the seat. Press handles upward within a comfortable range and lower under control."),
        new Exercise("cable-lateral-raise","Cable Side Raise","Shoulders","Cable machine","Use a low pulley and light load. Raise the arm sideways comfortably without leaning or shrugging."),
        new Exercise("preacher-curl","Preacher Curl Machine","Biceps","Preacher curl machine","Adjust the seat and support upper arms. Curl smoothly without forcing elbow extension."),
        new Exercise("incline-curl","Incline Dumbbell Curl","Biceps","Dumbbells and incline bench","Sit supported. Curl without moving upper arms, and lower within a comfortable range."),
        new Exercise("cable-curl","Cable Biceps Curl","Biceps","Cable machine","Keep elbows near sides. Curl the handle smoothly without rocking."),
        new Exercise("rope-pushdown","Rope Triceps Pushdown","Triceps","Cable machine","Keep elbows near sides. Push rope down by straightening elbows; return slowly."),
        new Exercise("overhead-rope-extension","Overhead Cable Triceps Extension","Triceps","Cable machine","Stand stable with a light load. Extend elbows comfortably while keeping the torso steady."),
        new Exercise("hack-squat","Hack Squat Machine","Legs","Hack squat machine","Adjust safeties and foot placement. Lower only to a comfortable depth, then press smoothly."),
        new Exercise("lying-leg-curl","Lying Leg Curl Machine","Legs","Leg curl machine","Align knees with the pivot and adjust the pad. Curl heels toward hips and lower slowly."),
        new Exercise("seated-calf-raise","Seated Calf Raise Machine","Calves","Calf raise machine","Adjust the thigh pad and safety lever. Raise heels and lower within a comfortable range."),
        new Exercise("dumbbell-step-up","Dumbbell Step Up","Legs","Dumbbells and stable step","Use a low stable step and light weights. Step up under control and step down slowly; alternate sides."),
        new Exercise("hip-thrust-machine","Hip Thrust Machine","Hips","Hip thrust machine","Adjust the pad and feet. Extend hips without arching the lower back and return smoothly."),
        new Exercise("cable-crunch","Cable Crunch","Abs","Cable machine","Use light resistance and a comfortable kneeling position. Curl the torso gently without pulling the neck."),
        new Exercise("reverse-crunch","Reverse Crunch","Abs","None","Lie on your back with knees bent. Gently curl pelvis toward ribs without swinging; lower slowly."),
        new Exercise("push-up","Push Up","Chest","None","Keep body aligned. Lower only as far as comfortable, then press up. Use an easier wall variation if needed."));
    static Exercise find(String id) { return CATALOGUE.stream().filter(e -> e.id().equals(id)).findFirst().orElseThrow(); }
    static boolean supportsExternalLoad(Exercise e) {
        return e.equipment().contains("Dumbbell") || e.equipment().contains("Barbell")
            || e.equipment().toLowerCase(Locale.ROOT).contains("machine");
    }
    static Plan generate(Preferences p) { return generate(p,"FULL_BODY"); }
    static Plan generate(Preferences p,String requested) {
        if(!Set.of("FULL_BODY","UPPER_LOWER","PUSH_PULL_LEGS").contains(requested)) throw new IllegalArgumentException("Unknown workout split");
        // Choose maximum non-adjacent subset of preferred days, including Sun/Mon.
        int chosen=0;
        if (!p.goal().equals("Mobility")) for(int mask=1;mask<128;mask++) {
            if ((mask & p.days()) != mask || (mask & (mask << 1)) != 0 || (mask & 65) == 65) continue;
            if (Integer.bitCount(mask)>Integer.bitCount(chosen) && Integer.bitCount(mask)<=3) chosen=mask;
        }
        boolean gym=p.equipment().equals("Gym");
        String[] strength=gym ? new String[]{"leg-press","chest-press-machine","lat-pulldown","bridge","calf-raise"}
            : new String[]{"chair-squat","wall-pushup","prone-w","bridge","bird-dog"};
        int sets=p.experience().equals("Beginner")||p.minutes()==15 ? 1 : 2;
        int sessions=Integer.bitCount(chosen);
        String split=gym && !p.experience().equals("Beginner") && sessions>=2 && p.minutes()>=30 ? requested : "FULL_BODY";
        if(split.equals("PUSH_PULL_LEGS") && sessions<3) split="FULL_BODY";
        int session=0;
        int reps=p.goal().equals("Improve endurance")?12:8;
        List<Day> days=new ArrayList<>();
        for(int i=0;i<7;i++) {
            if ((p.days() & (1<<i))==0) days.add(new Day(i,"REST",0,List.of(),"Rest or comfortable everyday movement."));
            else if ((chosen & (1<<i))!=0 && !(split.equals("UPPER_LOWER") && session>=2)) {
                String focus="Full body";
                String[] ids=strength;
                if(split.equals("UPPER_LOWER")) {
                    boolean upper=session%2==0; focus=upper?"Upper body":"Lower body";
                    ids=upper?new String[]{"chest-press-machine","lat-pulldown","seated-cable-row","machine-shoulder-press","cable-curl"}:new String[]{"leg-press","leg-curl","leg-extension","hip-thrust-machine","seated-calf-raise"};
                } else if(split.equals("PUSH_PULL_LEGS")) {
                    focus=switch(session){case 0->"Push";case 1->"Pull";default->"Legs";};
                    ids=switch(session){case 0->new String[]{"chest-press-machine","incline-dumbbell-press","machine-shoulder-press","lateral-raise","rope-pushdown"};case 1->new String[]{"lat-pulldown","chest-supported-row","seated-cable-row","reverse-pec-deck","cable-curl"};default->new String[]{"leg-press","leg-curl","leg-extension","hip-thrust-machine","seated-calf-raise"};};
                }
                session++;
                int count=Math.min(ids.length,p.minutes()==15?3:5);
                List<Prescription> exercises=new ArrayList<>();
                for(int j=0;j<count;j++) exercises.add(new Prescription(find(ids[j]),sets,reps,90));
                days.add(new Day(i,"STRENGTH",p.minutes(),List.copyOf(exercises),focus+" · Warm up gently. Use easy effort and stop before fatigue compromises form. Rest longer or skip any exercise as needed."));
            } else days.add(new Day(i,"RECOVERY",p.minutes(),List.of(new Prescription(find("heel-slide"),1,6,30),new Prescription(find("shoulder-roll"),1,6,30)),"Optional gentle movement or a comfortable walk. Rest instead if needed."));
        }
        return new Plan(p.goal(),p.experience(),p.equipment(),List.copyOf(days),"Selected programme: "+split+". "+(split.equals(requested)?"":"Requested split needs gym access, sufficient non-adjacent days, 30+ minutes and non-beginner experience. Full body used instead. ")+"Starter template, not a clinical or trainer-reviewed prescription. Available minutes are a ceiling, not a required duration. Start easy. Stop for pain, dizziness or unusual breathlessness; seek appropriate care. Check suitability with a professional if you have injuries or health limitations. Home equipment is not specified, so home plans use bodyweight and stable support only.");
    }
}
