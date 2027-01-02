# Working on RC Track Designer

How Joe (`JoeK1973`, commits as JK) and Jon (`jonXmack`) work on this game, for both of us and for any AI
assistant helping us. Put together from the commits so far and what we've each asked for along the way.
If something here is wrong or out of date, change it in the same branch as the work that showed it.

## The one rule behind the rest

**The game should be like the real thing, and the real thing wins.** We race these cars at these tracks. When
the game and a real car, photo, measurement or lap time disagree, the game is what changes. In order of trust:

1. Measured from the real car or track (ruler in the photo, laser scan, a club's drawing)
2. Published rules and makers' figures (BRCA, the club's or series' rules, a motor's kv table)
3. Real race results (rc-results.com)
4. How it feels to someone who drives the real one
5. An estimate: allowed, but **say it's an estimate** in the code comment and the tool's README

Never present an estimate as a fact, and never quietly swap one for another. If evidence is missing, ask for it.

## Working together

- **Branches.** One piece of work, one branch, from an up-to-date `master`: `jm/<topic>` for Jon's, `<topic>` for
  Joe's. Keep unrelated work apart so each can be merged alone. `jm/development` only joins Jon's branches for playing;
  it's never the source of a pull request.
- **Bring `master` in** by merging it into your branch before you ask for a review, then test it (below).
- **Pull requests** go to Joe, from one topic branch. Say what changes for a player, what it was checked against,
  and what's still an estimate.
- **An assistant commits, pushes or raises a pull request only when asked to.** Jon pushes his own.
- **Don't push to `mac-trial`:** every push starts a Mac build and cancels the one running. A `v*` tag publishes a
  release to every player: Joe's decision only.
- **Never commit:** `data/google_oauth.json`, `.DS_Store`, your own custom tracks and setups, `Claude outputs/`,
  screenshots, source photos, or Godot's own rewrites of `project.godot`. Look through `git status` first.
  Do commit a new script's `.uid` and an asset's `.import`.
- **Change only what was asked.** If a driver says the other cars feel great, their numbers don't move. If you find
  another fault, report it and leave it.
- **Commit messages** say what's different for a player, in plain English, then why, and whose measurement or
  correction it came from. "Stonehaven: smooth kerbs, a shallower hut", not "refactor track.json".

## Bugs, ideas and who's doing what

Every bug and idea is an issue in this project, the website's too (with the `website` label). The board shows where each one has got to:
Ideas, Next, Doing, Ready for Joe to try, Done.

- **Look for an issue before starting something new.** If somebody's name is on its card, talk to them first.
- **Put your name in the card's Who box and move it to Doing** before you start. One or two each in Doing, and three in Ready for Joe to try.
- **Say "Fixes #12" in the pull request** (with the issue's own number), so merging it closes the issue. From the website's project it's
  "Fixes JoeK1973/rc-track-designer-game#12".
- **Say so on the issue when the game and the website must go out together:** physics, track files or rooms.
- **Anyone can read the issues.** No private details, and nothing about permissions or people that they haven't agreed to share.
- **An assistant can add and update issues, but starts on one only when asked.** Being on the board isn't a request.

## Testing

Godot 4.8. Quit and reopen the editor after switching branches.

**An assistant tests its own work, without asking first** (Joe, 31 Dec 2026), and says what it ran and what it couldn't. Never
`designer_cloud_test` or `room_firestore_test`: they use the live database.

```
godot --headless --fixed-fps 60 --path . --script res://tools/<name>_test.gd
```

- `python3 tools/run_tests.py setups menu_fit` runs the ones you name, or all of them if you name none, and keeps them off your saved files. GitHub runs
  it on every pull request. Failures that were there already are listed in it: take one out once it's put right.
- Run the tests for what you touched. Write or update one with the change itself. Some say "Runs the game itself": give
  `config/name` in `project.godot` a name with "dev" in it first, and put it back afterwards.
- `menu_fit_test` for anything on a menu; `setups_test` and `tester_test` for a setting or a car's numbers.
- **A `SCRIPT ERROR` in the output is a failure**, even if the test ends with "All passed": what came after it in that function never ran.
- If a test fails, run it on `master` too before deciding whose fault it is, and say which failures were there already.
- Then **look at it in the game**, from the rostrum. For a track or hall, set the view beside the photo it came from
  (`tools/hall_photo.gd`).
- Physics runs at 500 steps a second. Measure at that: coarser steps invent wobbles that aren't there.
- Say what you checked and what you didn't. "Tests pass" isn't "it feels right".

## Writing code

Write it as the file round it is written, and leave it easier to read than you found it.

**Where it goes**

- **`main.gd` only joins things up.** A new feature gets its own script, and `main.gd` makes it and calls it. Most branches change
  `main.gd`, so every line there is one more to clash over. How it's to be split up: `docs/splitting-up-main.md`.
- **Look for it before you write it.** `UiStyle` has labels, buttons, rows, headers, cards, switches and tabs. Anything that a second
  page needs goes in there, not copied into the page.
- **A car's or hall's differences are data, not `if`s.** Put a value in its table (`CARS`, `TWELFTHS`, `SPEED_CLASSES`) and read it
  everywhere. `cls in BIG` is fine. A list of class names in the middle of a function isn't: the next class gets forgotten.
- One place for each number. If the website has it too, say so beside it.

**How it's written**

- **Give everything a type:** every parameter and return, and variables with `:=` or `: Type`. Something that can be null and has no type
  says so in a comment.
- **A function does one thing.** Past about 50 lines, or four levels of indent, look for a part with a name of its own. Long is fine
  where it's one sequence that has to stay in order, such as `step_car`.
- Names say what something is in the game's own words. `_name` is private to its file: if another needs it, drop the underscore.
- **Every number has a name and a unit, and says where it came from:** measured, published, or an estimate.
- Comments say why, or what would go wrong. They don't repeat the code. Lines stop at 140 characters.
- Take out what nothing uses, in the same change. Git remembers it.
- Keep a fixed set of fields in a small class, not a Dictionary read with `.get("...")`, where a misspelt name gives null and no error.
  Dictionaries are for what's saved, sent or read from JSON.

**When it runs**

- **What runs every physics step runs 500 times a second for every car.** No files, no `find_children`, no building strings or lists that
  could be made once. Every frame is nearly as strict: in the headset there are 11 ms for everything.
- **Work out only what changed.** One setting on one car doesn't need every class worked out, or every page redrawn.
- **Measure before you make something faster, and after.** Say both times. If it's no faster, keep the simpler one.
- After an `await`, check that what you were working on is still there (`is_instance_valid`) and is still wanted.
- Anything from outside (a file, the website, another player) can be missing, old or wrong. Check it, carry on with something safe, and tell
  the player if they'd notice.

**Tidying up**

- Tidying goes in its own branch and changes nothing a player can see. Show that it doesn't: the same numbers before and after, not
  only tests that pass.
- Don't tidy round a fix you were asked for. Make an issue for it, or say so.

## Adding a car class

**Ask for these before building.** Don't start on shapes or handling from memory.

Photos of the real car, **two rulers in every picture** (one along, one across), taken from well back and zoomed in,
as a phone's wide lens stretches whatever's nearest:

- [ ] Body: both sides, front, back, top, both front corners, both back corners, inside
- [ ] Chassis with the body off: top, underneath, both sides, front and back ends close up
- [ ] Rear pod and axle, front end and steering, side springs, damper, where the battery and electronics sit
- [ ] Wheels and tyres: face on, and edge on for the width

Figures:

- [ ] The rules it's raced to, with a link: sizes, weights, control tyres, gears, what's banned
- [ ] Wheelbase, width over the wheels front and back, ride height, ready-to-race weight, balance front to back
- [ ] Tyres: diameter and width at each end, shore, glue; the smallest and biggest anyone really runs, and on what grip
- [ ] Motor turns and **kv from a maker's table** (1:12 classes use Surpass's V3), cells, pinion and spur
- [ ] What people actually ran at a recent meeting: gears, tyres, drag brake
- [ ] **Turning circle at a crawl on full lock**, outside edge to outside edge, and the steering angle it was set to
- [ ] Servo speed, and the voltage it gets
- [ ] How it slows with the throttle off and **no drag brake set**, and what drag brake people run
- [ ] Lap times at a club track we have, or can build

Then:

- **Bodies and chassis are our own designs** in the right proportions. No makers' names, badges, stickers or copied shapes.
  Check that nothing pokes through the shell, with the body on and off.
- Say in `tools/<car>/README.md` what was measured, what's from the rules and what's estimated.
- Settings the rules don't allow don't go on its setup sheet. Ranges cover what people run, no further.
- New ids go at the **end** of `CAR_IDS` and `LIVERY_IDS`: older versions count along them.
- Every car and livery needs its picture in Single player: `tools/make_card_pictures.gd` (`single_fit_test` says if one's missing).
- `"trial": true` keeps its laps off the leaderboards until its handling is settled and the website has the class.
- Similar classes should differ only where the real ones do. The GT12, GT12 Evo and LMGT3 steer alike; change them together.

## Handling

- **Find out where on the lap.** Turn-in, mid-corner, on the power, off it, slow hairpin or sweeper: they're different
  faults. Ask for the tyres, gears, grip and drag brake being used, and how they drive. Jon turns a car in by lifting
  and letting the drag brake slow the back, not by braking.
- **Measure what the driver means.** Understeer is the *path* running wide, so measure how deep and how wide the car goes,
  and the speed it loses. How far the nose turns counts sliding as turning: we got the Mini wrong twice that way.
- Compare with a car that feels right, at the same speed and stick, on medium and high grip, on the standard tyres and
  on the ones people run. Look for spins as well as for turning.
- Compare with the version before too. If a driver liked an earlier one, find out what's changed.
- **Follow the real direction of every setting.** If cutting tyres down makes a real car turn in harder, it must here.
- Prefer the real cause over a fudge: gearing, tyre size, drag and wheelbase before grip numbers.
- A change to a car's standard feel means its Test mode numbers in `car_feel.gd` change with it.
- The feel is settled by someone driving it, not by the numbers. Joe's test drivers and Jon's club racing both count;
  when they disagree, say so and don't average them.
- Cars are made up to their class's weight with ballast on the chassis (Jon). A smaller battery doesn't make one lighter:
  it's thinner, and the lead lies flat, so the weight's lower down.
- Hitting things: a glancing touch slides along, clipping a board's end is a nudge, square on stops the car.

### Real figures for the 1:12 cars

| | Motor, kv | Gears | Tyres front/rear (mm) | Turning circle |
|---|---|---|---|---|
| LMP12 | 13.5T, 3200, 1S | 39/76 (45/72 run at the 2026 Schumacher GP) | 40.5 / 41.5 | 1.2 m |
| GT12 | 13.5T, 3200, 1S | 38/76 (estimate) | 40.5 / 41.5 | 1.2 m |
| GT12 Evo | 17.5T, 2300, 1S | 44/72 (estimate) | 43 / 43, 38 shore | 1.2 m |
| LMGT3 | 25.5T, 1650, 2S | 40/77 | 43 / 43, 38 shore | 1.2 m |
| Mini Sport | 25.5T, 1650, 2S | 22/40 | 46 / 48; a regular Mini racer runs 41.5 to 44.5 | 1.24 m |
| Mini Clubman | 30.5T, 1300 (one read 1314), 2S | 24/40 | as the Sport | 1.24 m |

The two Minis always handle the same (Jon): only their motors and gears differ, so a change to one's handling is a change to both.
The LMGT3, GT12 and GT12 Evo have the same shell, so the same drag and downforce. The LMGT3 is the class Jon knows best: what he says about its
handling usually goes for the GT12 and the Evo too.
The GT12 Evo is on the LMGT3's tyres, wide at the back. Its motor and battery are its own, and it starts on a diff, as GT12 drivers tend to (Jon).
The LMGT3 has the Mini Sport's motor, so it pulls and slows as the Sport does. An LMP12 is only a little quicker than a GT12 or an LMGT3 on a
straight: it makes its time on the infield, with more grip.
The order never changes: LMP12, then LMGT3, then Mini Sport. The last two share a motor; the Mini's boxy shell and simpler chassis separate them.
No tyre under 39 mm. 43 mm is the most on anything but a Mini, and what a Mini runs at most where grip is high.

## Adding a track

**Ask for:**

- [ ] An overhead picture (drone, or from a balcony) or the club's drawing
- [ ] Photos from every corner and from the rostrum, all of the floor in view, with the finished barriers down
- [ ] Something of known size: indoors, **how many rolls of carpet and how wide they are**, and their length
- [ ] What's a board, a flexible barrier or only tape; where the timing line is; which way round; the grid; pit lane
- [ ] Where the drivers stand, and the hall: signs, doors, windows, curtains
- [ ] Results from a meeting **on that same layout** (an rc-results.com link)

Outdoors, heights come from the Environment Agency's laser scan (OpenDataNI in Northern Ireland). Satellite views are for
measuring only: they don't go in the game.

**Then:**

1. Work the size out from the photos, and say how sure you are. Lay the result over the photos to check it.
2. Check that a lap counts, there's no way round a checkpoint, and nothing leaks between two parts of the lap
   (`lap_gates_test.gd`). Close small gaps that only drawing left.
3. Run computer drivers round it, one alone and then six. Nobody should need a marshal.
4. **Compare with the real lap times**, per class, on the gears people ran:

   | | Fastest qualifier | Middle of the field | Computer | Gap |
   |---|---|---|---|---|

   Use average laps from qualifying, not just best laps. The computer drivers are careful: in the 1:12 Minis they're
   10 to 15% off the fastest. So look at whether **every class is out by the same amount**. If they all are, suspect the track's size or
   the computer drivers; if one is, suspect that car. The gaps between classes matter as much as the times.
5. Have someone who's driven there try it. Expect a round of corrections, and record them in the commit.

- Outdoor tracks live in `tracks/<name>/` and in `BUILT_IN_OUTDOOR`, and need `tools/make_racing_lines.gd` run, then
  `tools/make_card_pictures.gd` for the picture and length on its card in Single player. Changing
  anything in `tracks/` makes players download it, so small shared things go elsewhere.
- Indoor ones don't come with the game: they're public tracks in somebody's account (Joe, 31 Dec 2026). Use the real hall if we
  have it (`HallKind`).

Results used so far (rc-results.com listing numbers): Mini Masters Crewe 126321, Mini Masters Forest of Dean 128573, LMP Nationals
Crewe 127896 and 128016, Schumacher GP at Tamworth 129318 (no track yet).

## The website and older versions

The game shares accounts, tracks, rooms and much of its physics with https://rc-track-sim.vercel.app.

- Where a comment says "keep the same as the website", change both or tell Joe. An assistant without the website's code
  says so and doesn't guess.
- The 1:12 classes, and how hard the rubber tyres are (`RUBBER` in `car_setup.gd`), are only in the game so far. The website's soft,
  medium and hard are kept in step with them (`_fit_tyre`). The Frontie starts on Control, the BRCA's
  slick (2027, as in 2026): its shore isn't published, so 31 is an estimate. Gears, steering angle and the MTC's wheelbase are in both: `GEARBOXES`, `F1_PINIONS`,
  `MTC_BASES` in `car_setup.gd` and `carSetup.ts`.
- `tools/export_setup_fields.mjs` rewrites `data/setup_fields.json` from the website and drops what only the game has.
- Older versions must still join rooms and open tracks. Add fields they can ignore; never reuse or reorder an id.
- The one exception: when any class drives differently, add one to `DRIVES` in `scripts/online/online_race.gd` and the website's
  `components/drive/onlineRace.ts`. A room then takes only that version, so the game and the website have to go out together.
- Saved setups, designs and replays from before a change must still load.

## Words on screen

Plain English for someone at a club night. Say what a setting does to the car, not how the code works. British spelling,
real units (mm, shore, teeth, km/h). Short: one sentence beside a setting. Show a worked-out figure, such as rollout, rather
than explaining how to work it out.

**Names and labels are in Title Case:** every label on the setup sheet (its sections, settings and choices), and the names of
tracks, layouts, halls and car classes. "Front Tyre Diameter", "Brake Bias to the Front", "Very Hard", "Brookland: Long
Straight". Small words (of, to, the, and, in, on, at) stay small unless they come first or last, units stay as they are (mm,
N/mm, cSt), and both halves of a hyphenated word get a capital ("Anti-Roll Bar"). Help, notes and messages are ordinary
sentences. The setup sheet's labels come from the website (above), so change them there too, or the next export undoes it.

**On the setup sheet the unit goes in the label, never the value:** "Centre Spring  N/mm" and "1.3", not "1.3 N/mm" (`unit` in
`data/setup_fields.json`). Whole things (teeth, piston holes, shock oil, percentages) have no ".0".

## Still open

- `tester_test`'s "60 cars at the ends of the sliders" fails and has for a while.
- An LMP12 slows very little with no drag brake set. The GT12 and the Evo slow as the LMGT3 does, so that they steer alike. Nobody has
  checked either against real ones.
- Real figures wanted: a GT12's rear axle, brake strength, GT12 and Evo gearing.
