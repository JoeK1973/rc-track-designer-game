## Light from the hall's lamps, worked out once when the track loads and kept in
## small textures, so it costs nothing to speak of while driving: one over the
## floor, and one with a row for each wall (a, b, c, d from the top).
##
## Each texel is how much lamp light lands there compared with the middle of
## the floor (1 = the average over the floor). The lamps are panels behind frosted
## covers: they shine straight out most, but spill enough sideways to light the
## top of the wall beside them. Light that has bounced off something first is the
## same everywhere: the shaders add it.
extends RefCounted

## Distance between the points worked out (m). The light changes slowly.
const STEP := 0.4
## Rows of points up each wall, and texels left between walls so that they
## don't run into each other.
const WALL_ROWS := 24
## Light spilt sideways by a lamp's cover, beside 1 straight out.
const SPILL := 0.35


## cut: the cosines, from straight out, between which a shade cuts a lamp's light off (none: ZERO).
static func _lit(at: Vector3, normal: Vector3, lamps: PackedVector3Array, aims: PackedVector3Array, cut := Vector2.ZERO) -> float:
	var sum := 0.0
	for i in lamps.size():
		var d := lamps[i] - at
		var on := d.dot(normal)
		if on > 0.0:
			var d2 := d.length_squared() + 0.1 # a panel, not a point
			var far := sqrt(d2)
			var turn := -d.dot(aims[i]) / far
			if cut.y > 0.0 and turn <= cut.x:
				continue
			var out := SPILL + turn * (1.0 - SPILL)
			if cut.y > 0.0:
				out = smoothstep(cut.x, cut.y, turn) # (as bright every way out of the shade)
			if out > 0.0:
				sum += out * on / (d2 * far)
	return sum


## lamps: transforms with y pointing out of the top of each lamp. walls: the
## club hall's wall frames, with sizes their lengths; top: height of the ridge.
## Gives {floor: Texture2D, walls: Texture2D}.
static func bake(lamps: Array[Transform3D], bounds: Dictionary, walls: Array, sizes: Array, top: float, cut := Vector2.ZERO, rows := WALL_ROWS, step := STEP) -> Dictionary:
	var spots := PackedVector3Array()
	var aims := PackedVector3Array()
	for t in lamps:
		spots.append(t.origin)
		aims.append(-t.basis.y.normalized())

	var size_x: float = bounds.maxX - bounds.minX
	var size_z: float = bounds.maxZ - bounds.minZ
	var nx := clampi(ceili(size_x / STEP / 1.5), 4, 128)
	var nz := clampi(ceili(size_z / STEP / 1.5), 4, 128)
	var ground := PackedFloat32Array()
	ground.resize(nx * nz)
	var total := 0.0
	for j in nz:
		for i in nx:
			var at := Vector3(bounds.minX + (i + 0.5) / nx * size_x, 0.0, bounds.minZ + (j + 0.5) / nz * size_z)
			var e := _lit(at, Vector3.UP, spots, aims, cut)
			ground[j * nx + i] = e
			total += e
	var mean := maxf(total / (nx * nz), 1e-6)
	for i in ground.size():
		ground[i] /= mean

	var across := 4
	for s: float in sizes:
		across = maxi(across, ceili(s / step))
	across = mini(across, 256)
	var sides := PackedFloat32Array()
	sides.resize(across * rows * walls.size())
	for w in walls.size():
		var side: Transform3D = walls[w]
		for j in rows:
			var y := float(j) / (rows - 1) * top
			for i in across:
				var u: float = (i + 0.5) / across * float(sizes[w])
				sides[(w * rows + j) * across + i] = _lit(side * Vector3(u, y, 0.0), side.basis.z, spots, aims, cut) / mean

	return {
		"floor": _texture(nx, nz, ground),
		"walls": _texture(across, rows * walls.size(), sides),
	}


static func _texture(w: int, h: int, data: PackedFloat32Array) -> ImageTexture:
	var image := Image.create_from_data(w, h, false, Image.FORMAT_RF, data.to_byte_array())
	image.convert(Image.FORMAT_RH)
	return ImageTexture.create_from_image(image)
