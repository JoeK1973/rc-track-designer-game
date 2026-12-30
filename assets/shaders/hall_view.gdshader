// What's outside the Forest of Dean hall's windows: a field going up to a
// wood under a pale winter sky. It's worked out from the way you look through the
// glass, so it stays far away as you move, for one flat quad a window.
// UV is metres along and up the wall; COLOR.a darkens it (tinted doors).
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform sampler2D macro_noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float strength = 0.85;
// The height of the middle of the windows, and 1 for summer trees close by with
// no field (Holbeach's, high up).
uniform float level = 1.75;
uniform float leafy = 0.0;
// 1: a street of brick houses with cars parked outside (Kettering's).
uniform float street = 0.0;

varying vec3 world;
varying float dim;
varying vec3 inward;

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

// 1 inside a box with its middle at 0, this far each way, softened over a pixel.
float inside(vec2 p, vec2 reach, vec2 px) {
	vec2 a = clamp((reach - abs(p)) / max(px, vec2(1e-4)) + 0.5, 0.0, 1.0);
	return a.x * a.y;
}

// The houses' fronts: s along the street, y up.
vec3 houses(vec2 p, vec3 sky) {
	vec2 px = fwidth(p);
	float terrace = floor(p.x / 19.0);
	float in_row = p.x - terrace * 19.0;
	float built = clamp((in_row - 3.2) / px.x, 0.0, 1.0);
	float fine = clamp(0.03 / px.y, 0.0, 1.0);
	vec3 brick = mix(vec3(0.40, 0.17, 0.11), vec3(0.56, 0.29, 0.20), hash(floor(p.y / 0.075) * 7.0 + floor(p.x / 0.225 + 0.5 * mod(floor(p.y / 0.075), 2.0))) * fine + 0.5 * (1.0 - fine));
	brick = mix(brick, vec3(0.58, 0.48, 0.40), 0.35 * fine * step(0.86, fract(p.y / 0.075)));
	vec3 c = brick;
	// White sash windows on two floors, and a door in every other house.
	vec2 cell = vec2(floor(in_row / 2.65), step(2.75, p.y));
	vec2 w = vec2(in_row - (cell.x + 0.5) * 2.65, p.y - (1.45 + cell.y * 2.55));
	float door = (1.0 - cell.y) * step(0.5, mod(cell.x, 2.0));
	float frame = inside(w, vec2(0.56, 0.72), px);
	vec2 pane = abs(fract(vec2(w.x / 0.33, w.y / 0.34) + 0.5) - 0.5) * 0.33;
	float glass = inside(w, vec2(0.49, 0.65), px) * (1.0 - clamp((0.022 - min(0.165 - abs(0.165 - pane.x), pane.y)) / max(px.x, 0.004) + 0.5, 0.0, 1.0) * 0.7);
	c = mix(c, mix(vec3(0.93), vec3(0.20, 0.24, 0.28), glass), frame * (1.0 - door));
	float leaf = inside(w + vec2(0.0, 0.42), vec2(0.5, 1.08), px);
	c = mix(c, mix(vec3(0.9), vec3(0.10, 0.15, 0.24), inside(w + vec2(0.0, 0.45), vec2(0.43, 1.02), px)), leaf * door);
	c = mix(c, vec3(0.88), inside(vec2(0.0, p.y - 5.35), vec2(1.0, 0.09), px));
	float up = clamp((p.y - 5.44) / px.y, 0.0, 1.0);
	vec3 tiles = vec3(0.30, 0.22, 0.19) * (0.92 + 0.12 * step(0.5, fract(p.y / 0.3)) * clamp(0.1 / px.y, 0.0, 1.0));
	c = mix(c, tiles, up);
	c = mix(c, sky, clamp((p.y - 8.1) / px.y, 0.0, 1.0));
	vec3 behind = mix(vec3(0.24, 0.30, 0.17), sky, smoothstep(3.4, 4.4, p.y + texture(macro_noise, vec2(p.x * 0.11, 0.3)).r));
	return mix(behind, c, built);
}

// A row of cars, tails towards the hall. w: how much of one is here.
vec4 cars(vec2 p) {
	vec2 px = fwidth(p);
	float n = floor(p.x / 2.9);
	float x = p.x - (n + 0.5) * 2.9 - 0.25 * (hash(n + 4.0) - 0.5);
	float y = p.y;
	float k = hash(n + 11.0);
	vec3 paint = k < 0.3 ? vec3(0.80, 0.82, 0.83) : (k < 0.55 ? vec3(0.32, 0.34, 0.36) : (k < 0.8 ? vec3(0.07, 0.08, 0.10) : vec3(0.10, 0.17, 0.33)));
	float roof = clamp((y - 0.95) / 0.5, 0.0, 1.0);
	float half_wide = y < 0.95 ? 0.90 - 0.10 * smoothstep(0.55, 0.2, y) : mix(0.80, 0.56, roof * roof);
	float body = clamp((half_wide - abs(x)) / px.x + 0.5, 0.0, 1.0) * clamp((1.47 - 0.06 * x * x - y) / px.y + 0.5, 0.0, 1.0) * clamp((y - 0.24) / px.y + 0.5, 0.0, 1.0);
	float tyres = inside(vec2(abs(x) - 0.74, y - 0.2), vec2(0.115, 0.2), px);
	vec3 c = paint * mix(0.62, 1.12, smoothstep(0.25, 1.0, y));
	c = mix(c, vec3(0.42, 0.50, 0.56) * mix(0.6, 1.25, roof), inside(vec2(x, y - 1.17), vec2(half_wide - 0.1, 0.17), px));
	c = mix(c, vec3(0.62, 0.03, 0.03), inside(vec2(abs(x) - 0.72, y - 0.82), vec2(0.12, 0.09), px));
	c = mix(c, vec3(0.09), inside(vec2(x, y - 0.33), vec2(0.84, 0.07), px));
	c = mix(c, vec3(0.80, 0.62, 0.12), inside(vec2(x, y - 0.56), vec2(0.26, 0.055), px));
	c = mix(vec3(0.03), c, body);
	return vec4(c, max(body, tyres) * step(0.22, hash(n + 23.0)));
}

vec3 street_view(vec3 eye, vec3 dir) {
	vec3 n = normalize(inward);
	vec3 r = vec3(n.z, 0.0, -n.x);
	float go = max(-dot(dir, n), 0.02);
	float near = dot(eye - world, n);
	vec3 sky = mix(vec3(0.93, 0.95, 0.96), vec3(0.72, 0.82, 0.92), smoothstep(0.0, 0.6, dir.y));
	vec3 a = eye + dir * (near + 12.5) / go;
	vec3 c = houses(vec2(dot(a, r), a.y), sky);
	// The road and the pavement, in front of the houses.
	vec3 g = eye - dir * (eye.y + 0.05) / min(dir.y, -1e-3);
	float out_ = -dot(g - world, n);
	vec3 road = mix(vec3(0.33, 0.335, 0.35), vec3(0.52, 0.51, 0.49), step(9.6, out_) + step(out_, 1.3));
	road *= 0.92 + 0.16 * texture(macro_noise, vec2(dot(g, r), out_) * 0.4).r;
	c = mix(c, road, step(a.y, -0.05));
	float spot = dot(g, r) / 2.9;
	float parked = step(0.22, hash(floor(spot) + 23.0)) * smoothstep(0.42, 0.28, abs(fract(spot) - 0.5));
	c *= 1.0 - 0.72 * step(a.y, -0.05) * parked * smoothstep(2.8, 3.1, out_) * step(out_, 7.0);
	vec3 b = eye + dir * (near + 3.1) / go;
	vec4 car = cars(vec2(dot(b, r), b.y + 0.05));
	return mix(c, car.rgb, car.a);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dim = COLOR.a;
	inward = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 dir = normalize(world - CAMERA_POSITION_WORLD);
	float round_ = atan(dir.z, dir.x) / TAU;
	// (its height in the window counts more than yours, or from the rostrum
	// there'd only be grass)
	float up = 0.35 * dir.y / max(length(dir.xz), 0.05) + (world.y - level) * 0.13;
	float wood = 0.085 + 0.05 * (texture(macro_noise, vec2(round_ * 9.0, 0.2)).r - 0.5) + 0.03 * (texture(macro_noise, vec2(round_ * 60.0, 0.6)).r - 0.5);
	float field_top = 0.02 + 0.03 * (texture(macro_noise, vec2(round_ * 3.0, 0.8)).r - 0.5);
	vec3 sky = mix(vec3(0.86, 0.90, 0.92), vec3(0.62, 0.74, 0.88), smoothstep(0.08, 0.3, up));
	float twigs = texture(macro_noise, vec2(round_ * 40.0, up * 6.0)).r;
	vec3 trees = mix(vec3(0.12, 0.10, 0.075), vec3(0.33, 0.28, 0.21), twigs);
	float mown = texture(macro_noise, vec2(round_ * 12.0, up * 9.0)).r;
	vec3 grass = mix(vec3(0.22, 0.34, 0.10), vec3(0.36, 0.50, 0.17), mown);
	vec3 c = mix(trees, sky, smoothstep(wood - 0.012, wood + 0.02, up));
	c = mix(grass, c, smoothstep(field_top - 0.004, field_top + 0.004, up));
	if (leafy > 0.5) {
		float leaves = texture(macro_noise, vec2(round_ * 34.0, up * 5.0)).r * 0.6 + texture(macro_noise, vec2(round_ * 110.0, up * 15.0)).r * 0.4;
		float crown = 0.16 + 0.22 * (texture(macro_noise, vec2(round_ * 7.0, 0.35)).r - 0.5) + 0.1 * (leaves - 0.5);
		vec3 green = mix(vec3(0.16, 0.24, 0.12), vec3(0.62, 0.74, 0.44), smoothstep(0.3, 0.7, leaves));
		c = mix(green, vec3(0.93, 0.96, 1.0), smoothstep(crown - 0.02, crown + 0.03, up));
	}
	if (street > 0.5) {
		c = street_view(CAMERA_POSITION_WORLD, dir);
	}
	ALBEDO = c * strength * dim;
}
