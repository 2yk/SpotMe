# Packs and plan 13: for the Designer's review

Branch `packs-1`. No boards existed for either; the screens follow the current looks. The owner asked to try the build on his iPhone on 12 Dec, ahead of this review.

- Packs: behaviour in `docs/SPEC.md`, "Packs"; screenshots in `../packs-1/` (`W-` watch 46 mm, `P-` phone).
- Plan 13 (the owner's "Daily Flex Training Plan"): screenshots here (watch 42 mm, phone).

## Please look at

1. **40 new figures** (the owner, 12 Dec: "add all the new workouts movements"), drawn by the builder with your tools and not yet passed by you: sheets in `figures/` (start, end, turned both ways, 80 px still), on the watch in `W-Circuit-figures.png` (now 56 pt, was 44) and `W-Exercise-figures.png`. In `design/figures`: one script each in `authoring3d/`, `rig.base()` for variations on an existing figure, and `bundle.py` now also lists poses that aren't in the database (circuit moves and `slow-step-down`, `wall-handstand-hold`) under their own ids. `slow-step-down` and `wall-handstand-hold` still have no database entry, so no muscles or swaps. Not drawn: the wrist itself (no joint), a burpee's plank (two poses only).
2. A day whose name ends in a letter ("Calisthenics A") shrinks to one line in the large title.
3. A day with a run puts the run above the day's header on the watch's Today (`W-Today-Sat.png`).
4. An interval run has no time or distance goal; its ready screen says "No goal" and shows the prescription as its note (`W-Run-Intervals.png`).
