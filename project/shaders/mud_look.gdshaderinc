// How mud looks. Shared by the ground (thin edges, far away) and the soft layer (mud.gdshader), so they meet without a line.
float mhash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float mnoise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(mhash(i), mhash(i + vec2(1, 0)), f.x), mix(mhash(i + vec2(0, 1)), mhash(i + vec2(1, 1)), f.x), f.y); }
float mlump(vec2 p) { return mnoise(p * 1.7) * 0.6 + mnoise(p * 4.3 + 3.0) * 0.3 + mnoise(p * 9.1) * 0.1; }
// col, rough, shine. thick = metres of mud, low = metres below the flat top (ruts), wet = rain 0 to 1
// The map editor's colour map of mud depth: flat steps with a dark line between them. It is always in the shader, so nothing is prepared when it is switched on.
uniform float depth_view = 0.0;
uniform vec3 depth_steps = vec3(0.1, 0.25, 0.45);
uniform vec3 depth_tint[4] : source_color;
vec3 depth_look(float thick, float edge) {      // edge = how much thick changes from one dot of the screen to the next
	vec3 c = depth_tint[0]; float line = 0.0;
	for (int i = 0; i < 3; i++) { if (thick > depth_steps[i]) c = depth_tint[i + 1]; line = max(line, smoothstep(1.6, 0.6, abs(thick - depth_steps[i]) / max(edge, 0.0001))); }
	return mix(c, vec3(0.02), line * 0.8 * step(edge, 0.05));
}
void mud_look(sampler2D tex, vec2 p, float thick, float low, float wet, out vec3 col, out float rough, out float pool) {
	vec3 a = texture(tex, p * 0.23).rgb; vec3 b = texture(tex, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 0.061 + 0.37).rgb; float big = mnoise(p * 0.16 + 4.0) * 0.6 + mnoise(p * 0.47) * 0.4;
	col = mix(a, b, 0.45) * mix(vec3(1.0, 0.87, 0.70), vec3(0.66, 0.56, 0.44), smoothstep(0.3, 0.7, big));
	col *= mix(1.0, 0.62, smoothstep(0.08, 0.45, thick));                      // deep mud is darker: that is how to spot a bog
	// water stands in the low spots and in ruts
	float dip = big + (mlump(p) - 0.5) * 0.5;
	pool = smoothstep(0.69 - wet * 0.11 - clamp(thick, 0.0, 0.5) * 0.12, 0.74 - wet * 0.09 - clamp(thick, 0.0, 0.5) * 0.10, dip) * smoothstep(0.05, 0.09, thick);
	pool = max(pool, smoothstep(0.05, 0.13, low + (mlump(p * 0.7) - 0.5) * 0.09) * 0.9);
	col = mix(col, vec3(0.105, 0.068, 0.036), pool * 0.7);
	rough = mix(mix(0.7, 0.48, max(wet * 0.8, smoothstep(0.1, 0.4, thick))), 0.13, pool);
}
