## The car as drawn: port of buildCarModel() in components/drive/carModel.ts
## (the Blender-made parts) and poseWheels() in TrackDriveSim.tsx.
##
## Local frame: +x forward, +y up, +z to the car's right (same as the web sim).
## The web sim paints the livery onto a canvas at run time; here it is a PNG
## baked from that same code (tools/bake_livery/). Without it the body
## falls back to the livery's base colour.
extends Node3D

const Assets = preload("res://scripts/assets.gd")
const CarPhysics = preload("res://scripts/car_physics.gd")
const CarSetup = preload("res://scripts/car_setup.gd")
const Liveries = preload("res://scripts/liveries.gd")

const WHEEL_TRACK := 0.082
## The formula cars' tyres as modelled (radius, m, front and rear). They're drawn at
## the real cars' sizes (CarSetup.CARS), as Joe gave them: 59 and 62 mm on the F1
## car, 55 mm all round on the Formula Classic. The Mini starts on 44 mm.
const MODELLED := {"f1": [0.0305, 0.0323], "classic": [0.0295, 0.031], "mini": [0.023, 0.024]}
## The cars draw on a layer of their own (as well as being seen by every
## camera), so the tyre marks on the ground aren't drawn on them too.
const LAYER := 1 << 19
const GROUP := "car_visuals" ## every one that's in the tree (see DrawnGround)
## Base colours of the website's liveries (carModel.ts LIVERIES), used when a
## livery's baked texture is missing.
const LIVERY_BASES := {"blaze": Color("#1f56d1"), "venom": Color("#2bd13e"), "silver": Color("#c3c8ce"),
	"scarlet": Color("#d91f26"), "sunburst": Color("#ffcc12"),
	# The MTC's own (Liveries.MTC_COLOURS and MTC_PAINT_JOBS).
	"orange": Color("#ff6a00"), "lime": Color("#9be000"), "teal": Color("#00a596"), "sky": Color("#12a5ea"),
	"purple": Color("#6a22c9"), "pink": Color("#ff2f92"), "white": Color("#f1f3f5"),
	"riptide": Color("#0a2c9c"), "magma": Color("#e02a10"), "venom_pro": Color("#e2f500"), "nebula": Color("#ff45b4"),
	"tiki": Color("#ff7f11"), "glacier": Color("#00a79a"), "sunset": Color("#ff3f7a"), "midas": Color("#d39a26"),
	# Its second shell's (Liveries.MTC_B).
	"b_splash": Color("#007f7a"), "b_blaze": Color("#1f56d1"), "b_venom": Color("#2bbd3e"), "b_scarlet": Color("#d91f26"),
	"b_sunburst": Color("#ffc412"), "b_silver": Color("#aeb4bb"),
	# The frontie's (Liveries.FWD_OWN).
	"penlines": Color("#f3f4f5"),
	# The F1 car's (Liveries.F1_OWN).
	"speckle": Color("#a9abae"), "dart": Color("#f4f5f6"), "pinstripe": Color("#0c0c0f"), "aurora": Color("#2a50e0"), "retro": Color("#f3ead6"),
	# The Formula Classic's (Liveries.CLASSIC_OWN).
	"ember": Color("#ff5a0c"), "greenwood": Color("#0b4a2b"), "chequer": Color("#ffd21a"), "nineties": Color("#f5f6f8"), "cobalt": Color("#0a2fa8"),
	# The 1:5 car's (Liveries.TC5_OWN).
	"apex": Color("#d3131b"), "regatta": Color("#0d2f7c"), "hornet": Color("#ffc800"), "graphite": Color("#2a2d32"), "heritage": Color("#0f4a30"),
	# The 1:5 four-wheel drive car's (Liveries.HATCH5_OWN).
	"rally": Color("#d3121b"), "wasp": Color("#ffc60a"), "tiger": Color("#0f5fd6"), "candy": Color("#ff1f8f"), "ivy": Color("#0b4023"),
	# The 1:5 four-wheel drive touring car's (Liveries.TOUR5_OWN).
	"ss_wildfire": Color("#d8f500"), "ss_glacier": Color("#eef4f8"), "ss_copper": Color("#1b1d21"), "ss_jade": Color("#0c8a5c"),
	"ss_crimson": Color("#c70f22"), "ss_solar": Color("#ffd018"),
	"vn_venom": Color("#d9f205"), "vn_riptide": Color("#19c3f0"), "vn_magma": Color("#ff8a12"), "vn_orchid": Color("#ff4fa3"), "vn_gunmetal": Color("#3c434b"), "vn_racer": Color("#0b4a2e"),
	# The GTs' second body's (Liveries.EXTRA_BODIES).
	"gc_blaze": Color("#1f56d1"), "gc_venom": Color("#2bbd3e"), "gc_scarlet": Color("#d91f26"), "gc_sunburst": Color("#ffc412"), "gc_silver": Color("#b4bac1"),
	# and the Minis'.
	"mh_blaze": Color("#1f56d1"), "mh_venom": Color("#2bbd3e"), "mh_scarlet": Color("#d91f26"), "mh_sunburst": Color("#ffc412"), "mh_silver": Color("#b4bac1")}

## Set before adding to the scene, or later with set_livery(): a stock id or
## a custom livery's ("custom:<file>", scripts/liveries.gd).
var livery := "blaze"
## Set before adding to the scene, or later with set_detail(): the detailed body
## (touring_car_hi.glb, as in the Livery Viewer) in place of the game's. Godot
## simplifies it with distance, so it costs most close up.
var hi_detail := false
## Set before adding to the scene, or later with set_car(): "tc", the touring
## car; "fwd", the "frontie" hatchback (frontie_car.glb, made by tools/frontie/);
## "mtc", the small front-wheel drive car (mtc_car.glb, made by tools/mtc/);
## "f1", the open-wheeler (f1_car.glb, made by tools/f1/); "classic", the older
## kind (classic_car.glb, made by tools/classic/); "tc5", the big 1:5 touring car
## (tc5_car.glb, made by tools/tc5/); "hatch5", the 1:5 four-wheel drive hatchback
## (hatch5_car.glb, made by tools/hatch5/); or "tour5", the 1:5 four-wheel drive touring
## car, whose livery says which body (tour5_<body>_car.glb, made by tools/tour5/); or the 1:12 pan cars, "lmp12", "gt12",
## "gt12evo", "lmgt3" and "mini" (made by tools/lmp12/, tools/gt12/ and tools/mini/, with no detailed bodies yet, and no chassis for the Mini).
var car := "tc"
## The body it has: the car's, or the MTC's second shell when it wears a livery
## painted for that ("mtc_b"), or the 1:5 four-wheel drive touring car's, the GTs' or the Minis' that goes with
## its livery (Liveries.body_for).
var _shell := "tc"
## The bodies' models, the cars' chassis and the bodies' stock liveries' names.
const MODELS := {"tc": "touring_car", "fwd": "frontie_car", "mtc": "mtc_car", "mtc_b": "mtc_b_car", "f1": "f1_car", "classic": "classic_car", "tc5": "tc5_car", "hatch5": "hatch5_car",
	"tour5_sport": "tour5_sport_car", "tour5_vee": "tour5_vee_car", "lmp12": "lmp12_car", "gt12": "gt12_car", "gt12evo": "gt12evo_car", "lmgt3": "lmgt3_car", "mini": "mini_car",
	"gt12_coupe": "gt12_coupe_car", "gt12evo_coupe": "gt12evo_coupe_car", "lmgt3_coupe": "lmgt3_coupe_car", "mini_hatch": "mini_hatch_car"}
const CHASSIS := {"tc": "4wd_tc_car", "fwd": "frontie_chassis", "mtc": "mtc_chassis", "f1": "f1_chassis", "classic": "classic_chassis", "tc5": "tc5_chassis", "hatch5": "hatch5_chassis", "tour5": "tour5_chassis",
	"lmp12": "lmp12_chassis", "gt12": "gt12_chassis", "gt12evo": "gt12evo_chassis", "lmgt3": "lmgt3_chassis"}
## The 1:12 ones, and those with only the one body so far: no detailed one.
const TWELFTHS := ["lmp12", "gt12", "gt12evo", "lmgt3", "mini"]
const STAND_INS := ["gt12", "gt12evo", "lmgt3", "mini", "gt12_coupe", "gt12evo_coupe", "lmgt3_coupe", "mini_hatch"]
const PAINTS := {"tc": "touring", "fwd": "frontie", "mtc": "mtc", "mtc_b": "frontie", "f1": "f1", "classic": "classic", "tc5": "tc5", "hatch5": "hatch5",
	"tour5_sport": "tour5", "tour5_vee": "tour5", "lmp12": "lmp12", "gt12": "gt12", "gt12evo": "gt12evo", "lmgt3": "lmgt3", "mini": "mini",
	"gt12_coupe": "gt12", "gt12evo_coupe": "gt12evo", "lmgt3_coupe": "lmgt3", "mini_hatch": "mini_hatch"}
var _asked := "blaze" # the livery asked for (a design may be for the other car)
var _parts: Array[Node] = [] # everything _ready made
var _body: Node3D
## Under the detailed body: the 4WD TC chassis (4wd_tc_car.glb), or the
## other cars' own (tools/4wd_tc/ makes them all), in place of
## the body's flat floor. Its hubs ride on the
## wheels' pivots, and its steering link slides as they turn.
var _chassis: Array[Node3D] = []
var _steer_link: Node3D
var _pod: Node3D # the formula cars': the motor and back axle, which turn about the ball or plate they hang on
var _inside: MeshInstance3D # the detailed shell's dark lining, on the cars that have one
var _body_off := false # the shell lifted off, to see the chassis (set_body_off)
var _lift: Tween
const LIFT := 0.16 # how far the shell rises before it's gone (m, on a 1:10 car)
## How big the 1:5 cars are against the others: their shadows, and the cameras that follow them.
const BIG := 2.1
const SMALL := 0.88 # and the 1:12 ones
var wheelbase := 0.0 # its wheelbase as set (m): the wheels move, half of it each end (0: as the model is)
var _body_material: StandardMaterial3D
var _body_atlas := true # the converted body (atlas) rather than the Blender one
var _touring := false # the touring car model (touring_car.glb)
var _touring_blaze: Texture2D # its own body texture (the blaze livery)
var front_pivots: Array[Node3D] = []
var pivots: Array[Node3D] = [] # FR, FL, RR, RL
var pivot_heights: Array[float] = []
var pivot_places: Array[Vector3] = [] # where the model has them
## pivots[i] uses the physics' wheel travel[TRAVEL_INDEX[i]] (FL, FR, RL, RR).
const TRAVEL_INDEX := [1, 0, 3, 2]
var spinners: Array[Node3D] = []


## Its size against a 1:10 car.
static func size_of(id: String) -> float:
	return BIG if id in CarSetup.BIG else (SMALL if id in TWELFTHS else 1.0)


## A 1:5 car's wheelbase or the MTC's, from its setup sheet.
func set_wheelbase(m: float) -> void:
	wheelbase = m
	if car == "mtc" and pivots.size() == 4:
		# Its shell and chassis are drawn longer or shorter too, so the arches stay over the wheels.
		var usual := float(CarSetup.CARS.mtc.length)
		var k := m / usual if absf(m - usual) < 0.02 else 1.0 # (another car's, until it's told its own)
		for i in 4:
			pivots[i].position.x = pivot_places[i].x * k
		for part: Node3D in [_body] + _chassis:
			if is_instance_valid(part) and part != _steer_link and not part.get_parent() in pivots:
				part.scale.x = k
		if is_instance_valid(_steer_link):
			_steer_link.position.x = pivot_places[0].x * (k - 1.0)
		return
	if not car in CarSetup.BIG or m <= 0.0 or pivots.size() < 4:
		return
	var front := pivots[0].position.x
	var rear := pivots[2].position.x
	var more := (m - (front - rear)) / 2.0
	for i in 4:
		pivots[i].position.x += more if i < 2 else -more


## Swaps to another of the cars.
func set_car(id: String) -> void:
	if id == car:
		return
	car = id
	if _body != null: # (built already)
		_rebuild()


func _rebuild() -> void:
	for n in _parts + _chassis:
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			n.get_parent().remove_child(n)
			n.queue_free()
	_parts.clear()
	_chassis.clear()
	_steer_link = null
	_pod = null
	front_pivots.clear()
	pivots.clear()
	pivot_heights.clear()
	pivot_places.clear()
	spinners.clear()
	_body = null
	_inside = null
	_body_material = null
	livery = _asked
	_ready()


## The body model: the game's, or the detailed one.
func _model(hi: bool) -> Node3D:
	var model := Assets.scene("res://assets/models/%s%s.glb" % [MODELS[_shell], "_hi" if hi and not _shell in STAND_INS else ""])
	if car != "tc" and model != null:
		# Its posts, clips and underside: black plastic that hardly shines (the
		# import leaves the model's own setting for that out).
		for mi: MeshInstance3D in Assets.meshes(model):
			for s in mi.mesh.get_surface_count():
				var sm := Assets.surface_material(mi, s) as StandardMaterial3D
				if sm != null and sm.resource_name == "Underside":
					sm.metallic_specular = 0.12
				elif sm != null and sm.resource_name == "Foam" and car in TWELFTHS: # (dry black foam)
					sm.metallic_specular = 0.08
	return model


func _ready() -> void:
	add_to_group(GROUP)
	var before := get_children()
	_shell = Liveries.body_for(livery, car)
	_build()
	for n in get_children():
		if not before.has(n):
			_parts.append(n)
	_show_body()


func _build() -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.32
	paint.metallic = 0.05
	paint.clearcoat_enabled = true
	paint.clearcoat = 1.0
	paint.clearcoat_roughness = 0.05
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var wing_lexan := StandardMaterial3D.new()
	wing_lexan.albedo_color = Color(0xf4 / 255.0, 0xf8 / 255.0, 1.0, 0.32)
	wing_lexan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wing_lexan.roughness = 0.05
	wing_lexan.clearcoat_enabled = true
	wing_lexan.clearcoat = 1.0
	wing_lexan.cull_mode = BaseMaterial3D.CULL_DISABLED
	wing_lexan.render_priority = 2

	var kit := Assets.scene("res://assets/models/car.glb")
	# The touring car (website tools/blender/convert_touring_car.py) is
	# preferred: body only, plus the wheel pivots WheelFR/FL/RR/RL.
	var touring: Node3D = _model(true) if hi_detail else null
	if touring == null:
		touring = _model(false)
	var converted := Assets.scene("res://assets/models/car_body.glb") if touring == null else null
	if kit == null:
		push_error("car.glb missing")
		return
	_vertex_colours(kit)

	# Body: the converted body (car_body.glb) with the livery atlas is
	# preferred; the Blender-built body (car.glb) stands in if it's missing.
	var body: Node3D = null
	var wheel_points := {}
	if touring != null:
		body = touring.find_child("Body", true, false) as Node3D
		if body != null:
			for n in ["WheelFR", "WheelFL", "WheelRR", "WheelRL"]:
				var point := touring.find_child(n, true, false) as Node3D
				if point != null:
					wheel_points[n] = point.position
			var mi := Assets.meshes(body)[0] as MeshInstance3D
			# The painted surface; the underside ("Underside", plain dark grey)
			# and the windows ("Glass", tinted see-through) keep their own.
			var paint_surface := 0
			for s in mi.mesh.get_surface_count():
				var sm := Assets.surface_material(mi, s)
				if sm != null and not UNPAINTED.has(sm.resource_name):
					paint_surface = s
					break
			var source := Assets.surface_material(mi, paint_surface) as StandardMaterial3D
			var m := (source.duplicate() if source != null else StandardMaterial3D.new()) as StandardMaterial3D
			# Painted Lexan: the model's metalness map reads as chrome.
			m.metallic_texture = null
			m.metallic = 0.05
			m.clearcoat_enabled = true
			m.clearcoat = 1.0
			m.clearcoat_roughness = 0.06
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			# No normal map: Tripo's has its own paint scheme in it as bumps,
			# which shows through every livery. The mesh carries the shape.
			m.normal_enabled = false
			m.normal_texture = null
			_touring_blaze = m.albedo_texture
			_body_material = m
			_touring = true
			_paint(body, m)
	if body == null and converted != null:
		body = converted.find_child("Body", true, false) as Node3D
		if body != null:
			var m := paint.duplicate() as StandardMaterial3D
			_body_material = m
			_set_all(body, m)
	if body == null:
		body = kit.find_child("Body", true, false) as Node3D
		var m := paint.duplicate() as StandardMaterial3D
		m.cull_mode = BaseMaterial3D.CULL_BACK
		_body_material = m
		_body_atlas = false
		_set_all(body, m)
	set_livery(livery)
	_adopt(body)
	_body = body

	for part_name in ([] if _touring else ["Chassis", "Wing"]):
		var part := kit.find_child(part_name, true, false) as Node3D
		if part == null:
			continue
		if part_name == "Wing":
			# The clear Lexan parts get the transparent material; the stands
			# keep their black plastic.
			for mi in Assets.meshes(part):
				var mesh_instance: MeshInstance3D = mi
				for s in mesh_instance.mesh.get_surface_count():
					var mat := Assets.surface_material(mesh_instance, s)
					if mat != null and mat.resource_name.begins_with("WingLexan"):
						mesh_instance.set_surface_override_material(s, wing_lexan)
						mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_adopt(part)

	# Wheels.
	# (the MTC's model has its own, smaller; the F1 car's has two, the back ones wider)
	var wheel_model := touring.find_child("Wheel", true, false) as Node3D if touring != null else null
	if wheel_model == null:
		wheel_model = kit.find_child("Wheel", true, false) as Node3D
		_real_rims(wheel_model)
	var rear_wheel := touring.find_child("WheelRear", true, false) as Node3D if touring != null else null
	var places := [
		[CarPhysics.CAR_A, WHEEL_TRACK, true],
		[CarPhysics.CAR_A, -WHEEL_TRACK, true],
		[-CarPhysics.CAR_B, WHEEL_TRACK, false],
		[-CarPhysics.CAR_B, -WHEEL_TRACK, false],
	]
	var point_names := ["WheelFR", "WheelFL", "WheelRR", "WheelRL"]
	for i in places.size():
		var place: Array = places[i]
		var pivot := Node3D.new()
		pivot.position = wheel_points.get(point_names[i], Vector3(place[0], CarPhysics.WHEEL_RADIUS, place[1]))
		var stood := pivot.position
		var smaller := _smaller(place[2])
		pivot.position.y *= smaller
		var spinner := Node3D.new()
		var wheel := Node3D.new()
		if place[1] < 0:
			# Outer face away from the car: turned round, not mirrored (a mirrored
			# wheel shades itself, its shadow pass culling the wrong faces).
			wheel.rotation.y = PI
		if wheel_model != null:
			var w := (wheel_model if place[2] or rear_wheel == null else rear_wheel).duplicate() as Node3D
			w.position = Vector3.ZERO
			w.scale *= Vector3(smaller, smaller, 1.0)
			wheel.add_child(w)
		spinner.add_child(wheel)
		pivot.add_child(spinner)
		add_child(pivot)
		spinners.append(spinner)
		pivots.append(pivot)
		pivot_heights.append(pivot.position.y)
		pivot_places.append(stood)
		if place[2]:
			front_pivots.append(pivot)

	if _touring:
		_fit_chassis(touring if hi_detail else null)

	kit.free()
	if converted != null:
		converted.free()
	if touring != null:
		touring.free()

	_add_contact_shadow()
	_own_layer(self)
	set_wheelbase(wheelbase)


## How big its front or back wheels are drawn, against the model's.
func _smaller(front: bool) -> float:
	if not MODELLED.has(car):
		return 1.0
	var size: Dictionary = CarPhysics.CarSetup.CARS[car]
	return size.wheel / MODELLED[car][0] if front else size.get("wheel_back", size.wheel) / MODELLED[car][1]


## Everything of the car's on the car layer only.
static func _own_layer(node: Node) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = LAYER
	for c in node.get_children():
		_own_layer(c)


## The livery on every surface of the touring body but the UNPAINTED ones.
func _paint(body: Node3D, m: Material) -> void:
	for mesh in Assets.meshes(body):
		var mesh_instance := mesh as MeshInstance3D
		for s in mesh_instance.mesh.get_surface_count():
			var sm := Assets.surface_material(mesh_instance, s)
			if sm == null or not UNPAINTED.has(sm.resource_name):
				mesh_instance.set_surface_override_material(s, m)


## The chassis under the detailed body, or none (`model` null). Without its
## model file, the body keeps its flat floor.
func _fit_chassis(model: Node3D) -> void:
	for n in _chassis:
		if is_instance_valid(n):
			n.queue_free()
	_chassis.clear()
	_steer_link = null
	_pod = null
	_inside = null
	_body_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if model == null:
		return
	var chassis_model := Assets.scene("res://assets/models/%s.glb" % CHASSIS[car]) if CHASSIS.has(car) else null
	if chassis_model == null:
		var under := model.find_child("Floor", true, false) as Node3D
		if under != null:
			_adopt(under)
			_own_layer(under)
			_chassis.append(under)
		if car != "tc":
			_line()
		return
	_vertex_colours(chassis_model)
	for part_name in ["Chassis", "SteerLink", "Pod", "HubFR", "HubFL", "HubRR", "HubRL"]:
		var part := chassis_model.find_child(part_name, true, false) as Node3D
		if part == null:
			continue
		_adopt(part)
		var hub := ["HubFR", "HubFL", "HubRR", "HubRL"].find(part_name)
		if hub >= 0 and hub < pivots.size():
			part.reparent(pivots[hub], false)
			part.position = -pivot_places[hub]
		elif part_name == "SteerLink":
			_steer_link = part
		elif part_name == "Pod":
			_pod = part
		# In the body's shadow anyway.
		for mi in Assets.meshes(part):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_own_layer(part)
		_chassis.append(part)
	chassis_model.free()
	if car in ["mtc", "f1", "classic", "tc5", "hatch5", "tour5"]: # (their shells have an inside of their own)
		_body_material.cull_mode = BaseMaterial3D.CULL_BACK
	else:
		_line()


func _line() -> void:
	# The shell's inside, dark as if backed with black: only its outside is
	# painted, and the inside is the game's lighter body seen from within.
	var lining := _lining()
	if lining != null:
		var inside := MeshInstance3D.new()
		inside.mesh = lining
		inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inside.layers = LAYER
		add_child(inside)
		_chassis.append(inside)
		_inside = inside
		_body_material.cull_mode = BaseMaterial3D.CULL_BACK


static var _lining_meshes := {} # car -> ArrayMesh


## The game's body's painted surface, only its inside showing, dark.
func _lining() -> ArrayMesh:
	if _lining_meshes.has(car):
		return _lining_meshes[car]
	var made: ArrayMesh = null
	var model := _model(false)
	if model == null:
		return null
	var body := model.find_child("Body", true, false)
	for mi: MeshInstance3D in Assets.meshes(body):
		for s in mi.mesh.get_surface_count():
			var sm := Assets.surface_material(mi, s)
			if sm != null and UNPAINTED.has(sm.resource_name):
				continue
			var from := mi.mesh.surface_get_arrays(s)
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
				arrays[k] = from[k]
			var dark := StandardMaterial3D.new()
			dark.albedo_color = Color(0.09, 0.09, 0.1)
			dark.roughness = 0.6
			dark.cull_mode = BaseMaterial3D.CULL_FRONT
			made = ArrayMesh.new()
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			made.surface_set_material(0, dark)
			break
		if made != null:
			break
	model.free()
	_lining_meshes[car] = made
	return made


## Lifts the shell off, to see the chassis, or puts it back (the Livery
## Viewer's button). It stays off through a change of car or livery.
func set_body_off(off: bool) -> void:
	if off == _body_off:
		return
	_body_off = off
	if _lift != null:
		_lift.kill()
	if _body == null or not is_inside_tree():
		_show_body()
		return
	var top := LIFT * size_of(car)
	var from := _body.position.y if _body.visible else top
	_body.visible = true
	if _inside != null:
		_inside.visible = true
	_raise_body(from)
	_lift = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN if off else Tween.EASE_OUT)
	_lift.tween_method(_raise_body, from, top if off else 0.0, 0.35)
	_lift.tween_callback(_show_body)


func _raise_body(y: float) -> void:
	for n: Node3D in [_body, _inside]:
		if is_instance_valid(n):
			n.position.y = y


## The shell on or off, with nothing in between.
func _show_body() -> void:
	if _lift != null:
		_lift.kill()
		_lift = null
	_raise_body(0.0)
	for n: Node3D in [_body, _inside]:
		if is_instance_valid(n):
			n.visible = not _body_off
	# (with the shell on, the chassis is in its shadow anyway)
	for part in _chassis:
		if is_instance_valid(part) and part != _inside:
			for mi in Assets.meshes(part):
				(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _body_off else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## How far behind the steering axis the track rods join the hubs (m).
const STEER_ARM := 0.0287
const STEER_ARM_BIG := 0.045 # (the 1:5 cars')
const STEER_ARM_SMALL := 0.012 # (the 1:12 ones')


## Swaps between the game's body and the detailed one.
func set_detail(hi: bool) -> void:
	if hi == hi_detail:
		return
	if _body == null: # not built yet
		hi_detail = hi
		return
	if not _touring:
		return
	var model := _model(hi)
	if model == null:
		return
	var body := model.find_child("Body", true, false) as Node3D
	if body != null:
		hi_detail = hi
		_paint(body, _body_material)
		_body.queue_free()
		_adopt(body)
		_own_layer(body)
		_body = body
		_parts.append(body)
		_fit_chassis(model if hi else null)
		set_wheelbase(wheelbase)
		set_livery(_asked) # a custom design is sharper on the detailed body
	model.free()


## The real wheels: 53 mm rims in 64 mm tyres. car.glb's tyre is right
## (64 mm) but its rim is 47 mm, so the rim's parts (everything but the
## rubber) are widened about the axle (the mesh's z axis).
const RIM_DIAMETER := 0.053
const MODEL_RIM_DIAMETER := 0.0472


## The touring body's surfaces no livery paints over.
const UNPAINTED := ["Underside", "Glass", "Clip", "Bolt", "ClearWing", "Dark", "Nut", "Lamp", "Tail"]


func _real_rims(model: Node3D) -> void:
	if model == null:
		return
	var k := RIM_DIAMETER / MODEL_RIM_DIAMETER
	for mi in Assets.meshes(model):
		var mesh_instance := mi as MeshInstance3D
		var src := mesh_instance.mesh
		var out := ArrayMesh.new()
		for s in src.get_surface_count():
			var arrays := src.surface_get_arrays(s)
			var mat := Assets.surface_material(mesh_instance, s)
			if mat == null or not mat.resource_name.begins_with("Rubber"):
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				for i in verts.size():
					verts[i] = Vector3(verts[i].x * k, verts[i].y * k, verts[i].z)
				arrays[Mesh.ARRAY_VERTEX] = verts
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			out.surface_set_material(s, src.surface_get_material(s))
		mesh_instance.mesh = out


func _adopt(node: Node3D) -> void:
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.owner = null
	add_child(node)
	for mi in Assets.meshes(node):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _set_all(node: Node, material: Material) -> void:
	for mi in Assets.meshes(node):
		(mi as MeshInstance3D).material_override = material


## three.js's glTF loader uses COLOR_0 (baked shading) as vertex colours.
func _vertex_colours(root: Node) -> void:
	for mi in Assets.meshes(root):
		var m: MeshInstance3D = mi
		if m.mesh == null:
			continue
		for s in m.mesh.get_surface_count():
			var mat := Assets.surface_material(m, s)
			if mat is StandardMaterial3D and not (mat as StandardMaterial3D).vertex_color_use_as_albedo:
				var copy := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				copy.vertex_color_use_as_albedo = true
				m.set_surface_override_material(s, copy)


## Soft contact shadow so the car sits on the carpet.
func _add_contact_shadow() -> void:
	var w := 256
	var h := 160
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	# A rounded rectangle (40, 38, 176 × 84, radius 30) blurred by ~14 px.
	var rx0 := 40.0 + 30.0
	var rx1 := 216.0 - 30.0
	var ry0 := 38.0 + 30.0
	var ry1 := 122.0 - 30.0
	for y in h:
		for x in w:
			var dx := maxf(0.0, maxf(rx0 - x, x - rx1))
			var dy := maxf(0.0, maxf(ry0 - y, y - ry1))
			var sd := sqrt(dx * dx + dy * dy) - 30.0
			var a := 0.75 / (1.0 + exp(1.702 * sd / 14.0))
			img.set_pixel(x, y, Color(0, 0, 0, a))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.render_priority = 1
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.62, 0.36) * size_of(car)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.0025
	if car in ["f1", "classic"]: # (they sit further forward)
		mi.position.x = 0.03
	add_child(mi)


## The livery last asked for with set_livery().
func asked_livery() -> String:
	return _asked


## Positive Ackermann: the inside wheel turns more than the outside one (25°
## and 18° at full lock). front_pivots[0] is the right wheel, [1] the left.
## One of the stock liveries, or the player's own; the plain one if it isn't for this car.
func set_livery(id: String) -> void:
	_asked = id
	livery = id if (LIVERY_BASES.has(id) and Liveries.fits(id, car)) or Liveries.is_custom(id) else Liveries.plain(car)
	if _body_material == null:
		return
	if Liveries.body_for(livery, car) != _shell: # painted for another of its bodies
		_rebuild()
		return
	if Liveries.is_custom(livery):
		# The player's own design, if it's painted for this car's layout.
		var custom := Liveries.texture(livery, Liveries.MAX_SIZE if hi_detail else Liveries.TRACK_SIZE) if _touring and Liveries.fits(livery, car) else null
		if custom != null:
			_body_material.albedo_texture = custom
			_body_material.metallic = 0.05
			return
		livery = Liveries.plain(_shell)
	if _touring:
		var tex: Texture2D = Assets.texture("res://assets/textures/livery/%s.jpg" % ("mtc_b_splash" if livery == "b_splash" else "%s_%s" % [PAINTS[_shell], Liveries.paint_of(livery)]))
		_body_material.albedo_texture = tex if tex != null else _touring_blaze
		_body_material.metallic = 0.55 if Liveries.paint_of(livery) == "silver" else 0.05
		return
	var file := ("body_atlas_%s.png" if _body_atlas else "body_livery_%s.png") % livery
	var tex := Assets.texture("res://assets/textures/livery/" + file)
	_body_material.albedo_texture = tex
	_body_material.albedo_color = Color.WHITE if tex != null else LIVERY_BASES[livery]
	_body_material.metallic = 0.55 if livery == "silver" else 0.05
	_body_material.roughness = 0.38 if livery == "silver" else 0.32


## travel: each wheel's suspension travel from ride height (m, FL FR RL RR),
## or empty to leave them at ride height.
func pose_wheels(steer: float, wheel_spin: float, travel: Array = []) -> void:
	if front_pivots.size() < 2:
		return
	if travel.size() == 4:
		for i in pivots.size():
			pivots[i].position.y = pivot_heights[i] + float(travel[TRAVEL_INDEX[i]])
	var lock_ratio := minf(1.7, absf(steer) / CarPhysics.MAX_STEER) # (some cars steer further: CarFeel)
	var sgn := signf(steer)
	var inner := sgn * lock_ratio * CarPhysics.MAX_STEER_INNER
	var outer := sgn * lock_ratio * CarPhysics.MAX_STEER_OUTER
	front_pivots[0].rotation.y = -(inner if steer > 0.0 else outer)
	front_pivots[1].rotation.y = -(outer if steer > 0.0 else inner)
	if _steer_link != null:
		_steer_link.position.z = (STEER_ARM_BIG if car in CarSetup.BIG else (STEER_ARM_SMALL if car in TWELFTHS else STEER_ARM)) * sin((front_pivots[0].rotation.y + front_pivots[1].rotation.y) / 2.0)
	if _pod != null and pivots.size() == 4:
		var right := pivots[2].position.y - pivot_places[2].y
		var left := pivots[3].position.y - pivot_places[3].y
		_pod.rotation = Vector3((left - right) / absf(pivots[2].position.z - pivots[3].position.z), 0.0,
				(left + right) / 2.0 / (pivots[2].position.x - _pod.position.x))
	for spinner in spinners:
		spinner.rotation.z = -wheel_spin
