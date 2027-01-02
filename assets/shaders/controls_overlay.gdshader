// The controls overlay in the headset (scripts/controls_overlay.gd): the wheel and both bars on one square.
shader_type spatial;
render_mode unshaded, depth_test_disabled, shadows_disabled, fog_disabled, cull_disabled;

uniform vec3 controls; // throttle, brake (0 to 1), and the wheel's turn (radians, clockwise)
uniform vec2 size;
uniform float edge;
uniform vec4 wheel_box;
uniform vec4 brake_box;
uniform vec4 throttle_box;
uniform vec4 back : source_color;
uniform vec4 frame : source_color;
uniform vec4 brake_colour : source_color;
uniform vec4 throttle_colour : source_color;
uniform sampler2D wheel : source_color, filter_linear_mipmap, repeat_disable;

void bar(vec2 at, vec4 box, vec4 colour, float part, inout vec4 seen) {
	vec2 p = at - box.xy;
	if (p.x < 0.0 || p.y < 0.0 || p.x > box.z || p.y > box.w) {
		return;
	}
	if (p.x < edge || p.y < edge || p.x > box.z - edge || p.y > box.w - edge) {
		seen = frame;
	} else if (box.w - edge - p.y < part * (box.w - 2.0 * edge)) {
		seen = colour;
	}
}

void fragment() {
	vec2 at = UV * size;
	vec4 seen = back;
	bar(at, brake_box, brake_colour, controls.y, seen);
	bar(at, throttle_box, throttle_colour, controls.x, seen);
	vec2 p = (at - wheel_box.xy) / wheel_box.zw - 0.5;
	float c = cos(controls.z);
	float s = sin(controls.z);
	vec4 w = texture(wheel, vec2(c * p.x + s * p.y, c * p.y - s * p.x) + 0.5);
	w *= step(max(abs(p.x), abs(p.y)), 0.5);
	float alpha = w.a + seen.a * (1.0 - w.a);
	ALBEDO = (w.rgb * w.a + seen.rgb * seen.a * (1.0 - w.a)) / max(alpha, 0.001);
	ALPHA = alpha;
}
