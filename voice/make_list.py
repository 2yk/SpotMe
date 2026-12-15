#!/usr/bin/env python3
"""Writes voice/cues.json: every line SpotMe can say in a workout. Each entry becomes <key>.m4a."""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WORDS = "zero one two three four five six seven eight nine ten eleven twelve".split()

cues = {
    # Run in reps (Tuesday)
    "warmup": "Warm up. Ten minutes, easy.",
    "fifty_left": "Fifty metres to go.",
    "warmup_plain": "Warm up.",
    "walk": "Walk. Ninety seconds.",
    "walk_plain": "Walk.",
    "cooldown": "Cool down. Five minutes, easy.",
    "cooldown_plain": "Cool down.",
    "run_done": "Run done. Well done.",
    # Countdown before a timed part or move ends
    "five": "Five.",
    "four": "Four.",
    "three": "Three.",
    "two": "Two.",
    "one": "One.",
    # HIIT and core circuits
    "get_ready": "Get ready.",
    "next": "Next.",
    "go": "Go.",
    "rest": "Rest.",
    "change_sides": "Change sides.",
    "last_round": "Last round.",
    "circuit_done": "Circuit done. Well done.",
    # Weights rest timer and cardio goal
    "ten_left": "Ten seconds.",
    "rest_over": "Rest over.",
    "goal": "Goal reached.",
}
for n in range(1, 6):
    cues[f"run_{n}_of_6"] = f"Run {WORDS[n]} of six. Go."
cues["run_6_of_6"] = "Last run. Go."
for n in range(1, 13):  # for a later run phase with other numbers
    cues[f"run_{n}"] = f"Run {WORDS[n]}. Go."
for n in range(2, 11):
    cues[f"round_{n}"] = f"Round {WORDS[n]}."

SPOKEN = [(r"\bDB\b", "Dumbbell"), (r"\bRDL\b", "Romanian Deadlift"), (r"\bEZ-Bar\b", "E Z Bar")]
exercises = json.loads((ROOT / "Packages/RepCoachCore/Sources/RepCoachCore/Resources/exercises.json").read_text())
items = exercises["exercises"]
for item in items.values() if isinstance(items, dict) else items:
    name = item["name"]
    for pattern, words in SPOKEN:
        name = re.sub(pattern, words, name)
    cues[f"move_{item['id']}"] = f"{name}."

# Circuit moves of the plan that the database doesn't list (battle ropes, ski erg ...).
def plan_moves(node):
    if isinstance(node, dict):
        for move in node.get("moves", []):
            name = move["name"]
            for pattern, words in SPOKEN:
                name = re.sub(pattern, words, name)
            cues.setdefault(f"move_{move['exerciseId']}", f"{name}.")
        for value in node.values():
            plan_moves(value)
    elif isinstance(node, list):
        for value in node:
            plan_moves(value)


plan_moves(json.loads((ROOT / "Packages/RepCoachCore/Sources/RepCoachCore/Resources/plan.json").read_text()))

samples = {
    "sample_1": "Warm up. Ten minutes, easy.",
    "sample_2": "Run one of six. Go.",
    "sample_3": "Walk. Ninety seconds. Three. Two. One.",
}
out = ROOT / "voice/cues.json"
out.write_text(json.dumps({"samples": samples, "cues": cues}, indent=1, ensure_ascii=False) + "\n")
print(len(cues), "cues,", sum(map(len, cues.values())), "characters")
