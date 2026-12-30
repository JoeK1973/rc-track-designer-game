// Behind the desktop's main menu: the picture of carpet and tarmac, filling the
// window whatever its shape, darkened a little (more round the edges) so the
// menu stands out.
shader_type canvas_item;

uniform vec2 window = vec2(1600.0, 900.0);
uniform float brightness = 0.8;

void fragment() {
	vec2 pic = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 share = window / pic;
	share /= max(share.x, share.y);
	vec3 c = texture(TEXTURE, (UV - 0.5) * share + 0.5).rgb;
	float d = distance(UV, vec2(0.5, 0.45));
	COLOR = vec4(c * brightness * mix(1.0, 0.7, smoothstep(0.3, 0.85, d)), 1.0);
}
