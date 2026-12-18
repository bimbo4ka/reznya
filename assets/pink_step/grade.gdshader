shader_type canvas_item;
render_mode unshaded;

uniform bool blackout = false;
uniform vec2 origin;
uniform float comedown : hint_range(0.0, 1.0) = 0.0;
uniform vec2 tremor = vec2(0.0);
uniform float relief : hint_range(0.0, 1.0) = 0.0;
uniform float emergency = 0.0;
uniform float impact = 0.0;
uniform bool mono = false;
uniform float shock : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// Work on the 640 x 360 grid, leaving the reticle and HUD intact.
	vec2 uv = (floor(UV / TEXTURE_PIXEL_SIZE + tremor) + 0.5) * TEXTURE_PIXEL_SIZE;
	vec3 ink = texture(TEXTURE,uv).rgb;
	vec2 q = uv * 2.0 - 1.0;
	float edge = smoothstep(0.20,1.85,dot(q,q));
	float red = smoothstep(0.16,0.32,ink.r - max(ink.g*1.72,ink.b*1.83));
	float exposure = 1.0 - edge * 0.35 * (1.0-red);
	float luma = dot(ink,vec3(0.285,0.565,0.15));
	vec3 shades = vec3(max(0.026, (luma - 0.17)*1.23 + 0.144)) * vec3(0.96,0.98,1.03);
	// Keep pink signage and fabric pale, even on the antialiased text edges.
	float pink = smoothstep(0.24,0.6,ink.r-ink.g)*smoothstep(0.23,0.44,ink.b);
	shades += vec3(0.18*pink);
	vec3 color = mono ? mix(shades,ink*vec3(1.28,0.86,0.87),red) : mix(ink,vec3(luma),0.09*(1.0-red));
	if (relief>0.0) {
		vec3 tint = mix(vec3(0.94,0.20,0.46),vec3(0.18,0.94,0.85),smoothstep(-0.75,0.75,q.x));
		color += (mono ? vec3(0.50) : tint)*(0.12+0.48*edge)*relief;
	}
	if (blackout) {
		float dist = length((uv-origin)*vec2(1.77778,1.0));
		float light = 1.0-smoothstep(0.14,0.51,dist);
		color *= mix(vec3(0.38,0.48,0.56),vec3(1.03,1.04,1.06),max(light,red));
		if (!mono) color += light*vec3(0.035,0.004,0.055);
	}
	if (shock > 0.0) {
		float throb = shock * (0.55 + 0.45 * cos(11.5*shock));
		vec2 offset = round(q * throb * 5.0) * TEXTURE_PIXEL_SIZE;
		color = mix(color,shades,shock*0.48);
		color.r += (texture(TEXTURE,uv + offset).r-ink.r) * shock;
		color.b += (texture(TEXTURE,uv - offset).b-ink.b) * shock;
		color += vec3(0.78,0.018,0.045) * (0.14+edge) * (shock*0.72+throb*0.4);
	}
	if (emergency>0.0) {
		float glow = 0.16+0.46*smoothstep(0.04,0.31,abs(uv.x-0.24))+0.19*smoothstep(0.2,1.0,uv.y);
		vec3 flash = mix(vec3(0.10,0.25,0.97),vec3(0.97,0.08,0.19),smoothstep(0.08,0.41,uv.x+0.07*uv.y));
		color += (mono ? vec3(0.25) : flash)*glow*emergency;
	}
	color += vec3(0.19,0.122,0.073) * impact * (1.0 - edge);
	if (comedown>0.0) {
		float tone = dot(color,vec3(0.285,0.565,0.15));
		vec3 cold = mono ? vec3(tone*0.89) : vec3(0.72,0.91,1.08)*tone+vec3(0.006,0.013,0.035);
		color = mix(color,cold,comedown*(1.0-0.50*red));
	}
	vec3 noir = color * (0.91 + 0.22 * smoothstep(0.10,0.78,luma));
	noir += vec3(0.007,0.008,0.012) * (1.0-luma);
	vec3 crimson = vec3(min(1.0,ink.r*1.10),ink.g*0.88,ink.b*0.94);
	COLOR = vec4(mix(noir,crimson,red*0.86)*exposure,1.0);
}
