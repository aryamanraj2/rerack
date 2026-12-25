#!/usr/bin/env python3
"""Hand-tagged starting list. PLACEHOLDER until the 105B tagging script replaces it in M1."""
import json
import re
from pathlib import Path

ROWS = """
Bench Press|chest|shoulders,triceps|horizontal_press|bench|barbell
Dumbbell Bench Press|chest|shoulders,triceps|horizontal_press|dumbbells,adjustable_bench|dumbbell
Smith Bench Press|chest|shoulders,triceps|horizontal_press|smith,adjustable_bench|barbell
Machine Chest Press|chest|shoulders,triceps|horizontal_press|chest_press|stack
Push-up|chest|shoulders,triceps|horizontal_press||bodyweight
Incline Barbell Press|chest|shoulders,triceps|incline_press|incline_bench|barbell
Incline Dumbbell Press|chest|shoulders,triceps|incline_press|dumbbells,adjustable_bench|dumbbell
Incline Smith Press|chest|shoulders,triceps|incline_press|smith,adjustable_bench|barbell
Chest Dip|chest|triceps,shoulders|dip|dip_bars|bodyweight
Pec Deck Fly|chest||chest_fly|pec_deck|stack
Cable Fly|chest||chest_fly|cable|stack
Dumbbell Fly|chest||chest_fly|dumbbells,adjustable_bench|dumbbell
Overhead Press|shoulders|triceps|vertical_press|squat_rack|barbell
Seated Dumbbell Press|shoulders|triceps|vertical_press|dumbbells,adjustable_bench|dumbbell
Machine Shoulder Press|shoulders|triceps|vertical_press|shoulder_press|stack
Dumbbell Lateral Raise|shoulders||lateral_raise|dumbbells|dumbbell
Cable Lateral Raise|shoulders||lateral_raise|cable|stack
Reverse Pec Deck|rear_delts|upper_back|rear_delt_fly|pec_deck|stack
Face Pull|rear_delts|upper_back|rear_delt_fly|cable|stack
Cable Pushdown|triceps||triceps_extension|cable|stack
Overhead Cable Extension|triceps||triceps_extension|cable|stack
Skull Crusher|triceps||triceps_extension|ez_bar,adjustable_bench|ez_bar
Dumbbell Overhead Extension|triceps||triceps_extension|dumbbells|dumbbell
Deadlift|lower_back|glutes,hamstrings,traps|hinge|platform|barbell
Barbell Row|upper_back|lats,biceps|horizontal_row|platform|barbell
Dumbbell Row|upper_back|lats,biceps|horizontal_row|dumbbells,adjustable_bench|dumbbell
Seated Cable Row|upper_back|lats,biceps|horizontal_row|seated_row|stack
T-Bar Row|upper_back|lats,biceps|horizontal_row|t_bar_row|plate_loaded
Lat Pulldown|lats|biceps,upper_back|vertical_pull|lat_pulldown|stack
Pull-up|lats|biceps,upper_back|vertical_pull|pullup_bar|bodyweight
Straight Arm Pulldown|lats||pullover|cable|stack
Barbell Shrug|traps|forearms|shrug|platform|barbell
Dumbbell Shrug|traps|forearms|shrug|dumbbells|dumbbell
EZ Bar Curl|biceps|forearms|curl|ez_bar|ez_bar
Dumbbell Curl|biceps|forearms|curl|dumbbells|dumbbell
Hammer Curl|biceps|forearms|curl|dumbbells|dumbbell
Cable Curl|biceps|forearms|curl|cable|stack
Preacher Curl|biceps||curl|preacher,ez_bar|ez_bar
Back Squat|quads|glutes,hamstrings|squat|squat_rack|barbell
Smith Squat|quads|glutes,hamstrings|squat|smith|barbell
Hack Squat|quads|glutes|squat|hack_squat|plate_loaded
Leg Press|quads|glutes|leg_press|leg_press|plate_loaded
Bulgarian Split Squat|quads|glutes|lunge|dumbbells,adjustable_bench|dumbbell
Romanian Deadlift|hamstrings|glutes,lower_back|hinge|platform|barbell
Dumbbell Romanian Deadlift|hamstrings|glutes,lower_back|hinge|dumbbells|dumbbell
Leg Extension|quads||leg_extension|leg_extension|stack
Seated Leg Curl|hamstrings||leg_curl|leg_curl|stack
Hip Thrust|glutes|hamstrings|hip_thrust|bench|barbell
Machine Hip Thrust|glutes|hamstrings|hip_thrust|hip_thrust|plate_loaded
Machine Calf Raise|calves||calf_raise|calf_raise|stack
Dumbbell Calf Raise|calves||calf_raise|dumbbells|dumbbell
Hip Abduction|abductors|glutes|hip_abduction|hip_abductor|stack
Hip Adduction|adductors||hip_adduction|hip_adductor|stack
Cable Crunch|abs||core_flexion|cable|stack
Hanging Leg Raise|abs||core_flexion|pullup_bar|bodyweight
Plank|abs||core_brace||bodyweight
"""
root = Path(__file__).resolve().parent.parent
split = lambda s: [x for x in s.split(",") if x]
out = []
for row in ROWS.strip().splitlines():
    name, muscle, also, pattern, stations, load = row.split("|")
    out.append({"id": re.sub(r"[^a-z0-9]+", "-", name.lower()), "name": name, "muscle": muscle,
                "also_works": split(also), "pattern": pattern, "stations": split(stations), "load": load})
e = {k: {i["id"] for i in v} for k, v in json.loads((root / "data/enums.json").read_text()).items()}
for x in out:
    assert {x["muscle"], *x["also_works"]} <= e["muscles"] and x["pattern"] in e["patterns"], x
    assert set(x["stations"]) <= e["stations"] and x["load"] in e["loads"], x
(root / "data/exercises.json").write_text("[\n" + ",\n".join("  " + json.dumps(x) for x in out) + "\n]\n")
print(len(out), "exercises")
