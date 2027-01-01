# Splitting up main.gd: the plan

`scripts/main.gd` is about 6,200 lines with 238 variables. 91 commits changed it in the last twelve days of December 2026, more than any other
script, so it's where our branches clash. This is how to take it apart without breaking the game. Nothing here has been started.

**The aim:** `main.gd` makes the parts, joins them up and runs the main loop, in under 2,500 lines. Each part can be read and tested by itself.
Nothing a player sees changes at any step.

## What makes it hard

It isn't the length, it's the sharing. Most sections set the same variables: the car, where it was a step ago, the laps, the session.
This is how tangled each one is now:

| Section | Lines | Variables only it uses | Variables it shares |
|---|---|---|---|
| Racing line on the carpet | 72 | 4 | 12 |
| Track designer and Outdoor layouts | 159 | 2 | 18 |
| Test mode | 108 | 2 | 24 |
| Cameras | 208 | 8 | 27 |
| Online rooms | 521 | 3 | 44 |
| Scene graph and rendering | 771 | 7 | 45 |
| Tracks | 446 | 7 | 50 |
| Refuelling | 277 | 7 | 52 |
| Sessions | 278 | 2 | 52 |
| Ghost car and computer drivers | 451 | 3 | 64 |
| Watching and replays | 738 | 13 | 70 |

So the small, loose ones go first. Then the shared variables get homes of their own (steps 4 and 5), and only then the big sections.
Starting with refuelling or replays would mean passing 50 things back and forth.

## The steps

Each one is a branch and a pull request of its own, merged before the next is begun.

| | New script | What moves into it | Lines out | Risk |
|---|---|---|---|---|
| 1 | `carpet_line.gd` | The racing line drawn on the carpet | 60 | Low |
| 2 | `big_screens.gd` | Opening and closing the track designer, layout editor and Livery Viewer, and what they ask for | 200 | Low |
| 3 | `garage.gd` | Every class's setup, what each drives with (`_derived`), and Test mode's | 150 | Low |
| 4 | `own_car.gd` | Your car and all that goes with it: where it was, its laps, battery and tank | 250 | **High** |
| 5 | `track_scene.gd` | The track that's loaded and all that's built for it: walls, ground, gates, hall, boards | 450 | Medium |
| 6 | `tank.gd` | Refuelling and the pits | 250 | Medium |
| 7 | `replay_viewer.gd` | Recording, watching, sharing and the traces | 700 | Medium |
| 8 | `race_field.gd` | The computer drivers and the ghost | 430 | Medium |
| 9 | `room_session.gd` | Online rooms: joining, leaving, the race, and the other cars | 500 | **High** |
| 10 | `game_settings.gd`, `display.gd` | Reading and saving the settings. Graphics, VR, full screen and triple screens | 650 | Medium |
| 11 | `cameras.gd` | The cameras, and where you stand | 200 | Low |

That's about 3,800 lines. Sessions, input, the HUD and the main loop stay until the rest is out, as they join everything together.
Then look again at what's left.

**Steps 1 to 3** are worth doing whatever happens, and show whether this way of working suits us. **Step 4 is the one that matters:** it's what makes
6 to 9 possible. If it goes badly, stop there.

`_on_menu_action` is one list, 250 lines long, of what each menu button does. Each step takes its own lines out: `main.gd` offers the button to each part,
and the part says whether it was one of its own.

## How to do a step

1. **Agree when.** It can't share a week with a branch that changes the same section. Merge those first.
2. **Record how it is now.** For the cars, laps and races: the same AI race before and after (`tools/ai_races.gd`, same seed). For menus and screens:
   every control on the page, written out.
3. **Move, don't improve.** Cut the functions and variables across as they are, names too. If something's wrong in there, make an issue for it.
4. **Pass in what it needs when it's made**, and let it tell `main.gd` things with signals. It doesn't reach back into `main.gd` for anything.
   If it needs more than about ten things, it's being done too soon.
5. **Change the tests that look inside.** They use `main.car` 66 times, `main.gates` 31 and `main.ai_cars` 28. Change them in the same branch: no
   stand-ins left behind in `main.gd`.
6. **Compare with what was recorded**, then run every test. The numbers have to be the same, not close.
7. **Drive it:** a race against computer drivers, a room with a friend, a replay with traces, and the headset if the step touches anything it uses.

## What to watch for

- **The order things happen in.** `_process` runs about 40 things in a set order: fuel before laps, collisions after the computer drivers. A part says what
  to run, and `main.gd` still says when.
- **Waiting.** Joining a room or loading a track takes time, and the player may have left by the end. Keep each check that they're still there.
- **Both of us working.** Joe's branches and Jon's touch `main.gd` nearly every day. Small steps, merged quickly, are the only way this works.
- **VR** can't be tested by a script. Steps 2, 10 and 11 need somebody with a headset.
