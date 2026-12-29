# build.sh <body>...: a body's shell, both its models, its liveries and its template, put in the game.
# Run it here. PY: Python with numpy, scipy, scikit-image and Pillow; B: Blender; W: a folder for what's made on the way.
PY=${PY:-python}; B=${B:-blender}; W=${W:-../work}; A=../../../assets; mkdir -p $W/liv
for k in "$@"; do
  export BODY=$k
  $PY shell2.py ${H:-1.4}
  "$B" -b --factory-startup -P asm.py -- hi $A/models/tour5_${k}_car_hi.glb
  "$B" -b --factory-startup -P asm.py -- lite $A/models/tour5_${k}_car.glb
  $PY paint.py $A/models/tour5_${k}_car_hi.glb $W/liv
  $PY paint.py $A/models/tour5_${k}_car_hi.glb $A/livery_template/tour5_$k template
  case $k in sport) p=ss;; vee) p=vn;; esac
  for f in $W/liv/tour5_${k}_*.jpg; do n=${f##*/tour5_${k}_}; cp $f $A/textures/livery/tour5_${p}_$n; done
done
