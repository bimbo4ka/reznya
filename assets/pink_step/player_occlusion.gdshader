shader_type canvas_item;

uniform vec2 origin;
uniform vec4 blockers[32];
uniform int count;
varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// Clip each blade and trail pixel along its own segment from Rin.
	vec2 delta = world_pos - origin;
	vec2 inv = 1.0 / mix(max(delta, vec2(0.0001)), min(delta, vec2(-0.0001)), lessThan(delta, vec2(0.0)));
	for (int i = 0; i < count; i++) {
		vec2 a = (blockers[i].xy - origin) * inv;
		vec2 b = (blockers[i].zw - origin) * inv;
		vec2 entry = min(a, b);
		vec2 exit_t = max(a, b);
		if (max(max(entry.x, entry.y), 0.0) <= min(min(exit_t.x, exit_t.y), 1.0)) {
			discard;
		}
	}
}
