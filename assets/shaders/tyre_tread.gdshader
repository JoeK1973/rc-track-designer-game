shader_type spatial;
// The tread on the tyres round the outdoor tracks (scripts/tyre_treads.gd): the
// one drawn on Ashby's, six blocks across the picture, on tyres built without.

uniform vec3 tint : source_color = vec3(1.0);
uniform float rough = 0.8;
uniform sampler2D tread : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Stacked tyres lying flat: how tall each is, and where its tread starts and
// stops up it (m). Their UV.x runs 0 to 1 over each of the ring's flat faces.
uniform vec3 stack = vec3(0.0);
// Otherwise plain cylinders: UV.x is metres round, UV.y 1 to 1 - width across
// the tread, and 0.5 on the ends.
uniform float width = 0.2;
// Pictures per unit of UV.x (a whole number of blocks, so it joins up).
uniform float around = 3.333;

varying float up;

void vertex() {
	up = VERTEX.y;
}

void fragment() {
	float across = stack.x > 0.0 ? (mod(up, stack.x) - stack.y) / (stack.z - stack.y) : (1.0 - UV.y) / width;
	// (the picture's tread is its middle 0.58, between plain shoulders)
	float mark = texture(tread, vec2(UV.x * around, 0.79 - 0.58 * across)).r;
	float on = step(-0.001, across) * step(across, 1.001);
	ALBEDO = tint * COLOR.rgb * mix(1.0, mark, on); // (COLOR: the hollow ones' shading)
	ROUGHNESS = rough;
}
