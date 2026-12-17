# The people's models

How `assets/people` was made, from one full-length model and a head each (GLB files
from an image-to-3D program, too big to keep here). Everything works in `/tmp/ch`:
the body as `c.glb` (its pictures as `t0..2.jpg`), the heads as `h<number>.glb`
(their colour pictures as `h<number>_1.jpg`) and the Christmas jumper as `jumper.png`.

1. `hd.py <numbers>` turns heads to face straight ahead (`al66.py`: by the face
   alone, for long hair) and draws them with a ruler for `SPEC` in `heads.py`.
2. `body.py` bakes the shared body: plain, Christmas jumper, marshal's vest.
3. `heads.py joe <numbers>` cuts each head at the neck, makes it light and bakes it.
4. `people3.py` lets the body out or takes it in for each person (`WHO`), poses it
   and puts the heads on. The hands and transmitter come from `tools/make_people.py`.

Copy the results to `assets/people` with the names that `scripts/people.gd` uses.
