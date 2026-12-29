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

varying vec3 world;
varying float dim;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dim = COLOR.a;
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
	ALBEDO = c * strength * dim;
}
