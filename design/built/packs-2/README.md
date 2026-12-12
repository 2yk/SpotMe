# Small packs and the packs library: for the Designer's review

Branch `packs-1`. No boards; the screens follow the current looks. Behaviour in `docs/SPEC.md`, "Packs".
The owner, 12 Dec: "create small packs for workouts and in multiple packs can be done on a day"; asked what was
missing, he picked "Split my days into packs" and "A packs library".

## iPhone (440 pt)

| File | What it shows |
| --- | --- |
| `P-Today-Sat.png` | A split day: the hero is the next small pack, the button names it, the day's packs listed under it |
| `P-Today-Mon-in-progress.png` | A pack under way |
| `P-Plan-Sat.png` | Plan on a split day: the Workouts card, then a section for each small pack |
| `P-Packs.png` | New **Packs** tab: the user's own, then the plan's by day |
| `P-Pack-days.png` | A pack's editor with a switch for each weekday |
| `P-Add-workout.png` | Add workout, now with other days' plan packs ("From the plan") |

## Watch (42 mm, from the UI test)

| File | What it shows |
| --- | --- |
| `W-Next-pack.png` | Core C was finished first; the next one still to do is up |
| `W-Pack-done.png` | The finished pack checked off under "Also today" |

## Please look at

1. A fifth tab (Packs) on the iPhone.
2. On Today's hero a pack says "4 exercises" (the warmup not counted) while the progress bar says "of 5".
3. The pack names and which exercise sits in which pack are the builder's grouping (`plan.json`, `parts`).
