# Vibe TC chassis

A 3D model of the Vibe TC touring car chassis, made only from its instruction
manual. Not used by the game yet.

    blender --background --python tools/vibe_tc/build_vibe.py -- <out folder> glb render

(Blender 5.3.) `glb` writes `vibe_tc.glb`, `render` the pictures (`view=cover`
for just one), and `lines` the edges used to lay the model over the manual's
drawings. About 134,000 triangles: far too many for the game as it is.

The manual's pictures are CAD line drawings, so their angle and scale could be
worked out exactly and sizes measured from them. The scale comes from the
12 mm wheel hexes, checked against the full-size drawing in the manual.

**Traced from the manual** (`outlines.json`): chassis plate, top deck, shock
towers, lower arms, steering plates, steering link, servo mount, bumper foam
and strap.

**Measured from the drawings, shapes simplified:** gearbox housings, pulleys
and belts, upper arms, shocks, wheel hubs, driveshafts, track rods, bumper
brace, body posts, battery and its clamps, servo.

**Check on the belts:** both come out at 117 teeth, as in the parts list, and
that number was never fed in.

**Estimated:** motor mount and layshaft strut shapes, anti-roll bar routes,
inside of the diff, motor details, pinion size, speed controller and receiver
boxes, tyre and wheel profile, belts' sideways positions, all colours. The
spur gear is drawn at 38.4 mm; the listed 81T 48DP gear would be 43.9 mm.
