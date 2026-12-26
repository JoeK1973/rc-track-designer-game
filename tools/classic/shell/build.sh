B="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"
"$B" -b --factory-startup -P asm.py -- hi ../work/classic_car_hi.glb ../work/hi.blend $1 > ../work/hi.log 2>&1 &
"$B" -b --factory-startup -P asm.py -- lite ../work/classic_car.glb ../work/lite.blend $1 > ../work/lite.log 2>&1 &
wait; grep -hE "TRIS|Error|line" ../work/hi.log ../work/lite.log
