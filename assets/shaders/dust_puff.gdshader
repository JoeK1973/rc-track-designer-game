shader_type spatial;
// Puffs of dust thrown up by the cars (scripts/car_dust.gd), one MultiMesh.
// Each is a quad turned to face the eye (each eye, in VR), soft and round.
// INSTANCE_CUSTOM: x its age as a share of its life, y its shade, z which dust
// (0 soil off the grass, 1 pale dust off the tarmac), w a little variety.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;

uniform vec3 soil : source_color = vec3(0.46, 0.38, 0.27);
uniform vec3 pale : source_color = vec3(0.58, 0.56, 0.52);
// Soft where it meets the ground, the grass or a car (no hard line where the
// flat quad cuts into them).
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;

varying float age;
varying vec3 tint;
varying float seed;

void vertex() {
	// Facing the eye, keeping the instance's size.
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(INV_VIEW_MATRIX[0].xyz) * size, 0.0),
		vec4(normalize(INV_VIEW_MATRIX[1].xyz) * size, 0.0),
		vec4(normalize(INV_VIEW_MATRIX[2].xyz) * size, 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	age = INSTANCE_CUSTOM.x;
	tint = mix(soil, pale, INSTANCE_CUSTOM.z) * INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.w;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// Lumpy rather than a perfect disc.
	float a = atan(p.y, p.x);
	float edge = 0.85 + 0.12 * sin(a * 3.0 + seed * 6.28) * sin(a * 5.0 - seed * 4.0);
	float soft = 1.0 - smoothstep(edge * 0.35, edge, r);
	// Thick as it bursts out, thinning as it spreads.
	float fade = smoothstep(0.0, 0.08, age) * (1.0 - age) * (1.0 - age);
	float scene = texture(depth_texture, SCREEN_UV).r;
	vec4 at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, scene, 1.0);
	float behind = -VERTEX.z - (-at.z / at.w); // < 0: something in front
	float meet = clamp(-behind / 0.08, 0.0, 1.0);
	ALPHA = soft * fade * meet * 0.42;
	ALBEDO = tint;
	ROUGHNESS = 1.0;
	// Lit from the side the light comes from, whatever way the puff faces.
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.6));
	BACKLIGHT = tint * 0.5;
}
