// Everything in the hall's roof (steel, liner panels, rooflights), in one
// material so the whole roof is one draw call. Vertex colour is the paint;
// its alpha says what it is: 0 = steel, 0.5 = rooflight, 1 = liner panel.
// UV is metres along the hall and up the slope on the sheets. Nothing lights a
// roof from below in the sim, so the light bounced up off the floor is added
// here.
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx, shadows_disabled;

// Warm, off the wooden floor.
uniform vec3 bounce = vec3(0.37, 0.34, 0.295);
uniform float bay = 4.0;
// 1: square ceiling tiles instead of liner sheets (Kettering).
uniform float tiles = 0.0;
// How dark the sheets' ribs are, and how wide (Crewe's decking has deep ones).
uniform float ribs = 0.10;
uniform float rib_wide = 0.03;
// How much of the light gets up there: lamps shine down, so a roof is duller than the floor.
uniform float level = 1.0;

varying vec4 paint;

void vertex() {
	paint = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
}

float lines(float x, float spacing, float width) {
	float w = max(fwidth(x), 1e-4) / spacing;
	float half_width = 0.5 * width / spacing;
	float d = abs(fract(x / spacing + 0.5) - 0.5);
	return clamp((half_width - d) / w + 0.5, 0.0, 1.0) * min(1.0, 2.0 * half_width / w);
}

void fragment() {
	vec3 albedo = paint.rgb;
	if (paint.a > 0.75 && tiles > 0.5) {
		vec2 t = floor(UV / 0.6);
		albedo *= 0.965 + 0.05 * fract(sin(dot(t, vec2(12.9898, 78.233))) * 437.5453);
		albedo *= 1.0 - 0.34 * max(lines(UV.x, 0.6, 0.018), lines(UV.y, 0.6, 0.018));
	} else if (paint.a > 0.75) {
		// Profiled liner sheets: ribs running down the slope.
		albedo *= 1.0 - ribs * lines(UV.x, 0.2, rib_wide);
		albedo *= 1.0 - 0.06 * lines(UV.y, 1.1, 0.01);
	} else if (paint.a > 0.25) {
		// Twin-wall rooflights: a fine grid, with the odd bright streak.
		albedo *= 1.0 - 0.22 * lines(UV.x, 0.076, 0.012);
		albedo *= 1.0 - 0.18 * lines(UV.y, 0.11, 0.012);
		albedo *= 1.0 + 0.35 * lines(UV.x + 0.2, 0.5, 0.03);
	}
	if (paint.a < 0.25 || paint.a > 0.75) { // (daylight still comes in at a rooflight)
		albedo *= level;
	}
	ALBEDO = albedo;
	ROUGHNESS = 0.7;
	SPECULAR = 0.3;
	EMISSION = albedo * bounce;
}
