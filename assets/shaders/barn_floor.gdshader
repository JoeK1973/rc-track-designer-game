// The Forest of Dean hall's floor: dark green ribbed carpet, with polished
// concrete at the far end. Everything is mapped in world space (metres on x
// and z), under the lamps' light (hall_light.gd) and the baked soft shadows
// (ground_bake.gd), like the club hall's wooden floor.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D fibre_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 green : source_color = vec3(0.165, 0.258, 0.248);
uniform vec3 concrete : source_color = vec3(0.49, 0.445, 0.385);
// The two bare patches: from x, z to x, z.
uniform vec4 bare_a = vec4(0.0);
uniform vec4 bare_b = vec4(0.0);

// 1: those are carpet too (the Essex Winter Series hall).
uniform float matt = 0.0;
// 1: smooth vinyl instead of ribbed carpet (Crewe).
uniform float vinyl = 0.0;

uniform sampler2D ao_tex : hint_default_white, filter_linear, repeat_disable;
uniform sampler2D lamp_tex : hint_default_white, filter_linear, repeat_disable;
uniform vec4 ao_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float direct = 0.5;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float inside(vec2 p, vec4 r) {
	vec2 q = min(p - r.xy, r.zw - p);
	return step(0.0, min(q.x, q.y));
}

void fragment() {
	vec2 w = world.xz;
	vec2 hall = (w - ao_rect.xy) / ao_rect.zw;
	float bare = max(inside(w, bare_a), inside(w, bare_b));
	float mean = textureLod(fibre_tex, vec2(0.5), 12.0).r;
	float fib = texture(fibre_tex, w / 0.33).r - mean;
	float tufts = texture(fibre_tex, w.yx / 1.1 + vec2(0.3, 0.1)).r - mean;
	float macro = texture(macro_noise, w / 4.5).r;
	vec3 carpet = green * (1.0 + (1.9 * fib + 0.7 * tufts) * (1.0 - vinyl)) * mix(mix(0.86, 1.1, macro), 1.0, vinyl * 0.75);
	float cloud = texture(macro_noise, w / 2.3 + 0.4).r;
	float speck = texture(macro_noise, w / 0.5).r;
	vec3 slab = concrete * (0.80 + 0.26 * cloud + 0.12 * (speck - 0.5));
	slab = mix(slab, concrete * (1.0 + 0.9 * fib) * mix(0.93, 1.06, macro), matt);
	ALBEDO = mix(carpet, slab, bare) * mix(1.0, texture(lamp_tex, hall).r, direct);
	ROUGHNESS = mix(mix(0.95, 0.42, vinyl), mix(0.24 + 0.14 * cloud, 0.95, matt), bare);
	SPECULAR = mix(mix(0.12, 0.4, vinyl), mix(0.5, 0.12, matt), bare);
	AO = texture(ao_tex, hall).r;
	AO_LIGHT_AFFECT = 0.0;
}
