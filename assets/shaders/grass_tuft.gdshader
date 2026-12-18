shader_type spatial;
// Grass tufts (scripts/grass_tufts.gd): real blades, one MultiMesh per patch
// of ground. COLOR.r is how far up the blade a vertex is (0 root, 1 tip).
// INSTANCE_CUSTOM: x the tuft's rank (0..1: low ranks stay furthest away and
// at lower detail), y its shade (-1..1), z its sway phase.
// Thinning out with distance shrinks each tuft into the ground at its own
// distance (no see-through edges to sort, and both eyes agree in VR).
render_mode cull_disabled, specular_schlick_ggx;

uniform vec3 grass : source_color = vec3(0.24, 0.38, 0.10);
// Share of the tufts drawn at all (by rank), and the distances (m) the
// furthest-reaching ones start to go and are gone by.
uniform float density = 1.0;
uniform float near = 7.0;
uniform float far = 18.0;
uniform float sway = 1.0;

varying float shade;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float dist = length(base - CAMERA_POSITION_WORLD);
	float rank = INSTANCE_CUSTOM.x;
	float s = 0.0;
	if (rank < density) {
		// lowest rank reaches `far`, the highest drawn only `near`
		float reach = mix(far, near, rank / max(density, 0.001));
		s = 1.0 - smoothstep(reach * 0.75, reach, dist);
	}
	float t = COLOR.r;
	// Wider blades further off, so they don't shrink to flickering threads.
	float widen = 1.0 + max(dist - 3.0, 0.0) * 0.12;
	VERTEX.xz *= widen;
	// A breeze: the tip moves most.
	float ph = INSTANCE_CUSTOM.z + TIME * 1.7 + dot(base.xz, vec2(0.35, 0.21));
	VERTEX.x += sway * t * t * 0.006 * (sin(ph) + 0.4 * sin(ph * 2.3));
	VERTEX.z += sway * t * t * 0.004 * sin(ph * 1.3 + 1.0);
	VERTEX *= s;
	shade = INSTANCE_CUSTOM.y;
	// Lit nearly as the ground is, so a tuft sits in the lawn.
	NORMAL = normalize(NORMAL * 0.3 + vec3(0.0, 1.0, 0.0));
}

void fragment() {
	float t = COLOR.r;
	vec3 c = grass * (1.0 + 0.16 * shade);
	// darker in the tuft's heart, lighter and a little yellower at the tips
	c *= mix(0.55, 1.12, t);
	c = mix(c, c * vec3(1.12, 1.08, 0.80), t * t * (0.5 + 0.5 * shade));
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	AO = mix(0.45, 1.0, t);
	AO_LIGHT_AFFECT = 0.3;
	BACKLIGHT = c * 0.35;
	// (two-sided: keep the back face's light pointing up too)
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
