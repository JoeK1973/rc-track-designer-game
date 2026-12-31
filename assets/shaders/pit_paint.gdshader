shader_type spatial;
render_mode cull_disabled;
// The refuelling boxes' paint: yellow outlines and numbers, but the player's own is filled in and
// flashes red, with a white number (scripts/pits.gd). It never goes out altogether, so it can always be found.
// UV.x is the box's number; UV.y is 0 for an outline, 1 for a number and 2 for what fills a box.

uniform float mine = 0.0; // the player's box (0: nobody's)

varying flat vec2 what;

void vertex() {
	what = UV;
	if (UV.y > 1.5 && abs(UV.x - mine) > 0.5) {
		VERTEX = vec3(0.0); // (the others aren't filled in: nothing's drawn)
	}
}

void fragment() {
	ROUGHNESS = 0.8;
	if (abs(what.x - mine) > 0.5) {
		ALBEDO = vec3(0.827, 0.448, 0.01);
	} else if (what.y > 0.5 && what.y < 1.5) {
		ALBEDO = vec3(0.85);
		EMISSION = vec3(0.15);
	} else {
		float on = smoothstep(0.35, 0.65, 0.5 + 0.5 * sin(TIME * TAU * 1.25));
		ALBEDO = mix(vec3(0.13, 0.0, 0.0), vec3(0.62, 0.0, 0.0), on);
		EMISSION = vec3(0.1, 0.0, 0.0) * on; // (seen in the shade and from the rostrum)
	}
}
