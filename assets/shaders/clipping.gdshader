shader_type spatial;
// Grass clippings thrown up by the cars (scripts/car_dust.gd): small flat
// flecks, one MultiMesh. INSTANCE_CUSTOM: x its age as a share of its life,
// y its shade, z and w the angles it is turned by (tumbling as they change).
// At the end of its life it shrinks away into the grass.
render_mode cull_disabled, specular_schlick_ggx;

uniform vec3 grass : source_color = vec3(0.24, 0.38, 0.10);

varying float shade;

void vertex() {
	float age = INSTANCE_CUSTOM.x;
	float tilt = INSTANCE_CUSTOM.z;
	float turn = INSTANCE_CUSTOM.w;
	mat3 r = mat3(vec3(cos(turn), 0.0, -sin(turn)), vec3(0.0, 1.0, 0.0), vec3(sin(turn), 0.0, cos(turn)))
		* mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(tilt), sin(tilt)), vec3(0.0, -sin(tilt), cos(tilt)));
	VERTEX = r * VERTEX * (1.0 - smoothstep(0.7, 1.0, age));
	NORMAL = r * NORMAL;
	shade = INSTANCE_CUSTOM.y;
}

void fragment() {
	// Freshly cut: a little lighter and yellower than the lawn.
	vec3 c = mix(grass, vec3(0.42, 0.52, 0.16), 0.45) * shade;
	ALBEDO = c;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	BACKLIGHT = c * 0.6;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
