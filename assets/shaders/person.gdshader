// The drivers on the rostrum and the marshals (tools/make_people.py made them).
// UV.x says what a surface is made of; its colour comes from colours[], so one
// model can wear anything. COLOR.r is how much light gets into the folds.
shader_type spatial;

// skin, hair, top, trousers, shoes, vest, band, kit, wheel, cap, eyes, lips
uniform vec3 colours[12] : source_color;

uniform float lift = 0.0;

varying vec3 local;

void vertex() {
	local = VERTEX;
}

float hash(vec3 p) {
	p = fract(p * 0.3183 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	int part = int(UV.x * 16.0);
	vec3 c = colours[part];
	float light = COLOR.r;
	float worn = noise(local * 14.0);
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
	if (part == 0) { // skin: redder where it's thin and in the creases
		c *= mix(vec3(0.90, 0.80, 0.76), vec3(1.05, 1.0, 0.98), smoothstep(0.25, 0.85, light)) * (0.94 + 0.12 * worn);
		ROUGHNESS = 0.58;
		SPECULAR = 0.4;
	} else if (part == 1) { // hair: streaks down it
		c *= 0.65 + 0.7 * noise(local * vec3(190.0, 26.0, 190.0));
		ROUGHNESS = 0.62;
	} else if (part == 3) { // jeans: paler where they rub
		c *= 0.84 + 0.34 * worn * smoothstep(0.4, 1.0, light);
	} else if (part == 5) { // fluorescent: gives back more light than falls on it
		c *= 1.15;
		EMISSION = c * 0.10;
	} else if (part == 6) {
		ROUGHNESS = 0.35;
		SPECULAR = 0.7;
	} else if (part == 7) {
		ROUGHNESS = 0.45;
		SPECULAR = 0.5;
	} else if (part == 10) { // eyes: the iris in the middle of each
		float from_middle = length(vec2(local.y - 0.0845, abs(local.z) - 0.0315));
		c = mix(c, vec3(0.62, 0.59, 0.56), smoothstep(0.0055, 0.0068, from_middle));
		ROUGHNESS = 0.2;
	} else {
		c *= 0.93 + 0.14 * worn;
	}
	ALBEDO = c * mix(0.5, 1.0, light);
	EMISSION += c * lift * light; // (a hall's lamps reach an upright figure from all round)
	AO = light;
	AO_LIGHT_AFFECT = 0.35;
}
