shader_type canvas_item;
render_mode unshaded;

// The same unmodified drawing provides all three crops.
uniform int framing : hint_range(0, 3) = 0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 uv = UV;
	float opacity = 1.0;
	if (framing == 0) {
		opacity = smoothstep(0.0, 0.32, uv.x);
	} else if (framing == 1) {
		opacity = smoothstep(0.12, 0.36, uv.x) * (1.0 - smoothstep(0.71, 0.88, uv.x));
		opacity *= 1.0 - smoothstep(0.44, 0.54, uv.y);
	} else if (framing == 2) {
		uv = vec2(0.338, 0.052) + uv * 0.35;
	}
	vec4 art = texture(TEXTURE, uv);
	float value = dot(art.rgb, vec3(0.28, 0.61, 0.11));
	float red = max(0.0, art.r - max(art.g, art.b));
	if (framing == 3) {
		red = 0.0;
	}
	vec3 paper = value * vec3(1.015, 1.0, 0.99);
	vec3 black = vec3(0.025, 0.020, 0.036);
	vec3 ink = max(black, paper + red * vec3(0.97, -0.28, -0.21));
	COLOR = vec4(ink, art.a * opacity) * tint;
}
