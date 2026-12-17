shader_type spatial;
// Someone's head (cull_disabled: hair and glasses are thin).
render_mode cull_disabled;
uniform sampler2D albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap_anisotropic;
uniform float lift = 0.0;

void fragment() {
	vec3 c = texture(albedo, UV).rgb;
	ALBEDO = c;
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	NORMAL_MAP = texture(bumps, UV).rgb;
	EMISSION = c * lift;
}
