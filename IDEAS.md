# Ideas, bugs and feedback

A shared list for Joe (JK) and Jon (JM). The letters after each one say who raised it. "Player" is feedback from someone else.

- **Add one** under the heading it fits: `- [ ] **Short name** (JK)`, with a line or two underneath.
- **Tick it** (`[x]`) in the same branch as the work that finishes it, so it shows as done here once that's merged.
- **Part done, or waiting to merge?** Leave it unticked and say so underneath.

## Bugs

- [ ] **Track designer can't be scrolled on a short screen** (JM)  
  With the settings open, the track went off the bottom of most windows. Fixed, waiting to merge: `jm/designer-scroll`.

## Tracks

- [x] **South Hants outdoor track** (JK)
- [ ] **Stoke indoor hall and track** (JK)  
  25 m long. Waiting to merge: `jm/stoke-hall` in both the game and the website, together.
- [ ] **International tracks** (JM)  
  Takahashi, Homestead, Hongyu, Jordan Valley, SCOR and others. Waiting to merge: `jm/international-tracks`.
- [ ] **Old circuits that have gone** (JK)  
  Needs the community to find pictures. There are only 3 of Tolworth, which isn't enough.

## Cars and bodies

- [ ] **Choose between body shells** (JK)  
  For the 1:12 GTs, the MTC and the 1:5 4WD Touring, including its second shell. Waiting to merge: `jm/phat-gtf`.
- [ ] **More real body shells** (JM)  
  The Phat Bodies GTF is done (`jm/phat-gtf`). The Mad Mini Max is next and needs photos.
- [ ] **LMH and GT3 shells for touring cars** (JK)  
  The same car as the touring car with a different body, for endurance racing.

## Handling and physics

- [x] **Real motors and a battery display** (JM)
- [ ] **Battery sizes and voltage drop** (JK)  
  Choose the pack on the setup sheet, with its real weight. Punch and top speed fade as it runs down. Waiting to merge: `jm/battery-fade`.
- [ ] **Mini Clubman on a 1300 kV motor** (JM)  
  Waiting to merge: `jm/mini-clubman-kv`.
- [ ] **Crash physics: 1:12 cars** (JM)  
  Knocks against the pipes follow how the shell, posts and bumper really give. Waiting to merge: `jm/crash-physics`.
- [ ] **Crash physics: the other classes** (JM)  
  Touring, Frontie and MTC need the gap to the bumper measured, and whether they bounce more or less than an LMGT3. The Minis and LMP12
  use estimated gaps until theirs are measured.
- [ ] **Rubber tyres by hardness** (JM)  
  Ultra Soft to Extra Hard, for 1:10 touring, Frontie, MTC and 1:5. The Frontie starts on Control, the BRCA's slick. Waiting to merge: `jm/rubber-tyres`.
- [ ] **Indoor and outdoor starting setups for touring cars** (JM)  
  The baseline would change with the track, but never a setup you've changed yourself. For now they start on Soft (28) everywhere. Needs:
  - The right tyre to depend on the surface: 28 on carpet, 36 (the BRCA's control) on tarmac. Now a 28 usually has more grip than a 36 on both.
  - Real indoor and outdoor setup sheets, for the gearing, ride height, droop, springs and roll bars.
- [ ] **Tyre additive** (JM)  
  Research the types (SXT 3.0, Spider Blue, Spider Green and so on) and how soak time changes grip. Choose how many mm is covered, and
  whether it's the inside edge, the outside edge or the full tyre. It wears off as the race goes on.
  For foam tyres first, but rubber ones use it too: the BRCA's 1:10 electric nationals supply a control additive, MR33 V3 Asphalt. Some clubs ban it.

## Weather and track conditions

- [ ] **Wet and damp tracks** (JM)  
  Rain on or off. The racing line dries as cars circulate, so slicks can be quicker on the parts that have dried. Look at Gran Turismo,
  Forza, iRacing's Tempest, and Assetto Corsa's Pure, Sol and Active Rain Mod.
- [ ] **Wet tyres** (JM)  
  For 1:10 touring and Frontie, and 1:5 (such as GRP's XR1). The BRCA's 2026 4WD touring wet is the Shimizu D01J, and Aldershot uses it for
  Frontie too. Needs wet tracks first.
- [ ] **Temperature and seasons** (JM)  
  Grip goes up with heat, indoors too. A season choice, a temperature control, or both.
- [ ] **Track rubbering in** (JM)  
  Carpet already shows a dark racing line, but it adds no grip. To decide: would it be noticed in a 5 minute race with 10 cars, over a
  meeting of 4 qualifiers and a final, or in a 4 hour endurance race?

## Racing

- [ ] **Battery changes in pit stops** (JK)  
  About 10 to 15 seconds in a set pit box, for electric endurance racing. Could build on the 1:5 refuelling. Needs battery voltage drop first.
- [ ] **Team endurance racing** (JK)  
  A very big one. To decide: how drivers in a team hand the car over.
- [ ] **Frontie gearing limits for 2027** (JM)  
  The final drive ratio can go as low as 3.0 on large tracks and 3.5 everywhere else. The game's limit is 4.5, the 2026 rule. To find out:
  what counts as a large track.
- [ ] **Control tyres for race meetings** (JM)  
  Let a meeting fix the tyre, such as 28 shore for CWIC. For the future, not yet. The BRCA's for 2027:
  - Frontie: Ride TR09 belted slick, RI-36086BRCA27
  - 17.5T and Modified touring: Contact 36D outdoor, JR-36RYBRCA27 (36 shore)
  - Formula 1: Hudy DY803073 front and DY803083 rear

## Menus and display

- [x] **Flat menus in VR** (JK)  
  A flat screen until you drive or watch a replay.
- [ ] **Simpler menus** (JK)  
  Part done: Single Player is now four tabs (track, car, setup, session). The other screens are still to do.
- [ ] **New interface design in Figma** (JM)  
  For any screen size, and VR. Follow Baymard's best practice, and look at Gran Turismo, Forza, iRacing and Assetto Corsa. Jon has
  screenshots of almost every screen.
- [ ] **Servo position and telemetry** (Player)  
  Part done: replays show steering, throttle, brake and lap traces. Still to do: showing them while you drive.

## Website and releases

- [ ] **New room version for the 1:12 changes** (JM)  
  `jm/crash-physics` and `jm/mini-clubman-kv` change how cars drive, so `DRIVES` goes up by one in the game and on the website, released together.
- [ ] **Website: rubber tyres to match the game** (JM)  
  It still has Soft, Medium and Hard, for the Frontie too. Until it changes, exporting its setup fields undoes the game's new ones.

## Code

- [ ] **Code audit** (JM)  
  Waiting to merge, `jm/coding-rules`: quicker setup sheet buttons, tests on every pull request, and menu pages that share their labels and buttons.
- [ ] **Coding rules in AGENTS.md** (JM)  
  Waiting to merge: `jm/coding-rules`.
- [ ] **Split up main.gd** (JM)  
  Planned in 11 steps: `docs/splitting-up-main.md`, in `jm/coding-rules`. To decide: when to start.
- [ ] **Halls say what's different about them** (JM)  
  `hall_builder.gd` asks which club it is all through the file, and each new hall means finding every place.
