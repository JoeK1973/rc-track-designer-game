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
