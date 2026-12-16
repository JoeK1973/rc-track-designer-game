// The hall's varnished wooden floor: the photo texture, made as pale as the real
// one, under the light from the lamps (see hall_light.gd) and the soft shadows
// baked round whatever stands on it (ground_bake.gd). UV is metres.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D arm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 1.7;
uniform vec3 tint = vec3(1.22, 1.40, 1.32);
uniform float saturation = 0.9;

uniform sampler2D ao_tex : hint_default_white, filter_linear, repeat_disable;
uniform sampler2D lamp_tex : hint_default_white, filter_linear, repeat_disable;
// The hall's floor: x, z, width, depth. Shared by the two textures above.
uniform vec4 ao_rect = vec4(0.0, 0.0, 1.0, 1.0);
// How much of the light has come straight from the lamps.
uniform float direct = 0.6;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world.xz / tile;
	vec2 hall = (world.xz - ao_rect.xy) / ao_rect.zw;
	vec3 c = texture(albedo_tex, uv).rgb;
	c = mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, saturation) * tint;
	ALBEDO = c * mix(1.0, texture(lamp_tex, hall).r, direct);
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = 0.6;
	ROUGHNESS = texture(arm_tex, uv).g * 0.55;
	AO = texture(ao_tex, hall).r;
	AO_LIGHT_AFFECT = 0.0;
}
