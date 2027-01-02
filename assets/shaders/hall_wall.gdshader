// The club hall's blockwork, worked out from the wall's own measurements (UV is
// metres along and up the wall), so blocks are the same real size on a hall of
// any size: big tan and brown blocks with pale mortar, and a thin course of
// light grey bricks at door-head height. Mortar lines fade out with distance
// instead of shimmering.
//
// Vertex colour: r = a soldier-brick lintel instead of blocks, g = blocks
// drilled for climbing holds, b = how much in shadow, a = 0 for plain concrete. UV2.x tells the walls apart; UV2.y is which wall's
// row of lamp_tex to use.
//
// The light is the hall's even glow times what the lamps give each spot (see
// hall_light.gd). The overhead light that casts the cars' shadows leaves the
// walls alone: it isn't where the lamps are.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D macro_noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 block = vec2(0.45, 0.225);
uniform float band_bottom = 2.025;
uniform float band_height = 0.075;
uniform sampler2D lamp_tex : hint_default_white, filter_linear, repeat_disable;
uniform vec4 lengths = vec4(1.0); // of walls a, b, c, d
uniform float ridge = 8.0;
uniform float lamp_rows = 24.0; // for each wall
uniform float bounced = 0.12;
uniform float lamps = 2.2;
// 1: blocks painted white all over, with faint joints and no grey band (the
// Forest of Dean hall).
uniform float painted = 0.0;
uniform vec3 paint = vec3(0.83, 0.82, 0.795);
// St Austell's: painted this other colour from here up.
uniform float upper_from = 1000.0;
uniform vec3 upper_paint = vec3(0.8, 0.75, 0.6);
// Holbeach's: a painted band from here to there up the wall, and smooth
// boards above it with a strip over each join.
uniform vec2 stripe = vec2(1000.0, 1000.0);
uniform vec3 stripe_paint = vec3(0.05, 0.15, 0.09);
uniform vec3 board_paint = vec3(0.78, 0.75, 0.70);
uniform vec2 board = vec2(1.2, 1.75);
// The Rug Racers hall's: how buff its blocks are (0: the club hall's tan and
// brown), and the height its darker gables start at.
uniform float buff = 0.0;
uniform float gable = 1000.0;
// The Essex Winter Series': 1 makes the drilled blocks pale ribbed cladding instead.
uniform float cladding = 0.0;
// How much the joints between painted blocks show (Kettering's: faintly).
uniform float joints = 1.0;
// Crewe's: painted up to this height, bare brick above; and the brick's own colour.
uniform float dado = 0.0;
uniform vec3 brick_tint = vec3(1.0);

varying flat float wall_id;
varying flat float wall_row;
varying vec4 tint;
varying vec3 right_dir;

void vertex() {
	wall_id = UV2.x;
	wall_row = UV2.y;
	tint = COLOR;
	// Along the wall, for tilting the normal at the block edges.
	right_dir = cross(vec3(0.0, 1.0, 0.0), (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// How much of a pixel (w wide, centred on x) the joint at each whole number
// covers; half is half the joint's width. All in block units.
float joint(float x, float w, float half_width) {
	float d = abs(fract(x + 0.5) - 0.5);
	return clamp((half_width - d) / w + 0.5, 0.0, 1.0) * min(1.0, 2.0 * half_width / w);
}

void fragment() {
	vec2 p = UV;
	float above = step(band_bottom + band_height, p.y) * (1.0 - painted);
	float in_band = step(band_bottom, p.y) * (1.0 - painted) * (1.0 - above) * (1.0 - step(0.5, tint.r));
	float lintel = step(0.5, tint.r);

	// Courses are counted from the floor, and again from the top of the band.
	vec2 size = block;
	vec2 q = vec2(p.x, p.y - above * (band_bottom + band_height));
	if (in_band > 0.5) {
		size = vec2(0.225, band_height);
		q.y = p.y - band_bottom;
	} else if (lintel > 0.5) {
		size = vec2(0.075, 0.225);
	}
	vec2 g = q / size;
	float row = floor(g.y);
	// Running bond; a lintel's bricks stand side by side.
	g.x += (1.0 - lintel) * (mod(row + above, 2.0) * 0.5 + in_band * 0.25);
	vec2 id = vec2(floor(g.x), row + above * 40.0 + in_band * 90.0 + wall_id * 131.0);

	vec2 w = max(fwidth(p) / size, vec2(1e-4));
	// Slightly ragged joints.
	float ragged = texture(macro_noise, p * 1.7 + wall_id * 0.3).r - 0.5;
	vec2 half_joint = vec2(0.0075) * (1.0 + ragged * 0.9) / size;
	float jx = joint(g.x, w.x, half_joint.x);
	float jy = joint(g.y, w.y, half_joint.y);
	float mortar = max(jx, jy);

	// Each block its own shade, between warm tan and dark brown.
	float h1 = hash(id);
	float h2 = hash(id + 17.3);
	float h3 = hash(id + 41.9);
	float big = texture(macro_noise, p / 11.0 + wall_id * 0.37).r;
	float mid = texture(macro_noise, p / 1.3 + vec2(0.37, 0.71) + h1).r;
	float grain = texture(macro_noise, p * 2.9 + h2).r;
	vec3 tan_block = vec3(0.400, 0.305, 0.195);
	vec3 brown_block = vec3(0.225, 0.165, 0.108);
	vec3 olive_block = vec3(0.265, 0.212, 0.130);
	vec3 base = mix(brown_block, tan_block, clamp(h1 * 0.75 + (big - 0.5) * 0.9 + 0.08, 0.0, 1.0));
	base = mix(base, olive_block, h2 * 0.5);
	base = mix(base, vec3(0.330, 0.195, 0.120), step(0.965, h3) * 0.5); // the odd reddish one
	vec3 pale = mix(vec3(0.365, 0.315, 0.225), vec3(0.475, 0.415, 0.300), clamp(h1 * 0.8 + (big - 0.5) * 0.7 + 0.1, 0.0, 1.0));
	base = mix(base, pale * mix(vec3(1.0), vec3(0.74, 0.68, 0.62), step(gable, p.y)), buff);
	vec3 grey = mix(vec3(0.38, 0.355, 0.33), vec3(0.52, 0.495, 0.465), h1);
	base = mix(base, grey, max(in_band, lintel));
	// Darker towards the edges of a block, mottled in the middle.
	vec2 e = abs(fract(g) - 0.5) * 2.0;
	float face = 1.0 - 0.16 * smoothstep(0.55, 1.0, max(e.x, e.y)) * (1.0 - smoothstep(0.1, 0.5, w.x));
	base *= face * (0.84 + 0.22 * mid + 0.16 * (grain - 0.5));
	// Holes for climbing holds, one in the middle of each block.
	vec2 centre = (fract(g) - 0.5) * size;
	float hole = (1.0 - cladding) * (1.0 - smoothstep(0.004, 0.008 + fwidth(p.x), length(centre))) * tint.g * (1.0 - lintel) * (1.0 - in_band);
	base *= 1.0 - 0.6 * hole * clamp(0.008 / fwidth(p.x), 0.0, 1.0);

	vec3 mortar_colour = vec3(0.62, 0.55, 0.43) * (0.85 + 0.3 * grain);
	vec3 albedo = mix(base, mortar_colour, mortar) * brick_tint;
	vec3 white = mix(paint, upper_paint, step(upper_from, p.y)) * (0.955 + 0.05 * h1 + 0.05 * (big - 0.5)) * (1.0 - 0.07 * mortar * joints);
	albedo = mix(albedo, white, max(painted, 1.0 - step(dado, p.y)));
	float clad = cladding * step(0.5, tint.g);
	float rib_w = max(fwidth(p.x), 1e-4) / 0.2;
	float rib = max(joint(p.x / 0.2, rib_w, 0.09), joint(p.x / 0.2 + 0.32, rib_w, 0.05) * 0.5);
	albedo = mix(albedo, vec3(0.60, 0.60, 0.56) * (1.0 - 0.16 * rib) * (0.96 + 0.08 * (big - 0.5)), clad);
	float concrete = 1.0 - tint.a;
	albedo = mix(albedo, vec3(0.43, 0.395, 0.335) * (0.80 + 0.22 * mid + 0.22 * big + 0.10 * (grain - 0.5)), concrete);
	albedo *= 1.0 - tint.b;
	float striped = step(stripe.x, p.y);
	float boarded = step(stripe.y, p.y);
	if (striped > 0.0) {
		vec2 fw = max(fwidth(p), vec2(1e-4));
		vec2 b = vec2(p.x, p.y - stripe.y) / board;
		float strip = max(joint(b.x, fw.x / board.x, 0.022 / board.x), joint(b.y, fw.y / board.y, 0.012 / board.y) * 0.6);
		vec3 boards = board_paint * (0.97 + 0.05 * (big - 0.5) + 0.04 * (mid - 0.5)) * mix(vec3(1.0), vec3(0.93, 0.90, 0.84), strip);
		albedo = mix(stripe_paint * (0.94 + 0.12 * (big - 0.5)), boards, boarded);
	}

	// Grime and scuffs along the bottom.
	float scuff = texture(macro_noise, vec2(p.x / 0.9, p.y / 0.25) + vec2(0.13, 0.4)).r;
	albedo *= 1.0 - mix(0.2, 0.1, painted) * (1.0 - smoothstep(0.0, 0.8, p.y)) * smoothstep(0.35, 0.75, scuff);
	// Bright pools high up beside the columns, where the lamps are nearest.
	// A lintel's UV starts at its own edge; its wall_id says where that is.
	float along = lintel > 0.5 ? p.x + wall_id - 5.0 : p.x;
	float row_v = (wall_row * lamp_rows + 0.5 + clamp(p.y / ridge, 0.0, 1.0) * (lamp_rows - 1.0)) / (lamp_rows * 4.0);
	float lamp = texture(lamp_tex, vec2(along / lengths[int(wall_row + 0.5)], row_v)).r;
	ALBEDO = albedo * (bounced + lamps * lamp);

	// Joints are raked back a little: tilt the normal at the block edges.
	float near = (1.0 - smoothstep(0.05, 0.3, w.y)) * (1.0 - striped) * tint.a * (1.0 - clad) * joints;
	vec2 tilt = vec2(0.0);
	if (near > 0.0) {
		vec2 c = fract(g) - 0.5;
		vec2 to_edge = (0.5 - abs(c)) * size;
		vec2 lip = smoothstep(vec2(0.016), vec2(0.008), to_edge) * smoothstep(vec2(0.003), vec2(0.008), to_edge);
		tilt = sign(c) * lip * 0.5 * near;
	}
	vec3 right_vs = (VIEW_MATRIX * vec4(right_dir, 0.0)).xyz;
	vec3 up_vs = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(NORMAL + right_vs * tilt.x + up_vs * tilt.y);
	ROUGHNESS = mix(0.92, 0.5, striped * (1.0 - boarded));
	SPECULAR = 0.3;
}

void light() {
}
