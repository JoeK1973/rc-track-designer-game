shader_type spatial;
// The shared body: its jumper, trousers and skin in each person's own colours.
// marks: red how much of the jumper's colour (1) or the trousers' (0.5), green how rough, blue how much of the skin's.
render_mode cull_disabled; // (the inside of a collar shows)
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D marks : filter_linear_mipmap;
uniform vec3 jumper : source_color = vec3(1.0);
uniform vec3 trousers : source_color = vec3(1.0);
uniform vec3 skin : source_color = vec3(0.7, 0.5, 0.4);
uniform float lift = 0.0;
uniform bool seated = false;

void turn(inout vec3 v, float a) {
	v.xy = vec2(cos(a) * v.x - sin(a) * v.y, sin(a) * v.x + cos(a) * v.y);
}

// Sitting: the shins turn back at the knees, then the whole legs forward at the hips (facing +X). Hands beside the hips stay.
void vertex() {
	if (seated) {
		float leg = 1.0 - smoothstep(0.215, 0.24, abs(VERTEX.z)) * step(0.7, VERTEX.y);
		float knee = -1.5 * (1.0 - smoothstep(0.40, 0.54, VERTEX.y));
		float hip = 1.5 * (1.0 - smoothstep(0.80, 0.98, VERTEX.y)) * leg;
		const vec3 KNEE = vec3(-0.01, 0.47, 0.0);
		const vec3 HIP = vec3(0.02, 0.90, 0.0);
		vec3 p = VERTEX - KNEE;
		turn(p, knee);
		p += KNEE - HIP;
		turn(p, hip);
		VERTEX = p + HIP;
		turn(NORMAL, knee + hip);
		turn(TANGENT, knee + hip);
	}
}

void fragment() {
	vec3 c = texture(albedo, UV).rgb;
	vec3 m = texture(marks, UV).rgb;
	float top = smoothstep(0.7, 0.85, m.r);
	c *= mix(vec3(1.0), jumper, top);
	c *= mix(vec3(1.0), trousers, smoothstep(0.2, 0.4, m.r) * (1.0 - top));
	c *= mix(vec3(1.0), skin, smoothstep(0.3, 0.7, m.b));
	ALBEDO = c;
	ROUGHNESS = m.g;
	SPECULAR = 0.3;
	NORMAL_MAP = texture(bumps, UV).rgb;
	EMISSION = c * lift;
}
