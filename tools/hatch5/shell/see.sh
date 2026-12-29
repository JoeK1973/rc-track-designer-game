B="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"
rm -rf ../work/s ../work/sl; mkdir -p ../work/s ../work/sl
# see.sh <views> <livery or nothing> <chassis or ->
"$B" -b --factory-startup -P shot.py -- ../work/hatch5_car_hi.glb ${3:--} ../work/s $1 $2 2>&1 | grep -iE "error|line " &
"$B" -b --factory-startup -P shot.py -- ../work/hatch5_car.glb - ../work/sl q,r $2 2>&1 | grep -iE "error|line " &
wait; ls ../work/s
