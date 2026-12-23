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
// Which kinds of mud these are, by depth: x slick, y clay, z bog. The same sums as soil() in mud.gd.
vec3 mud_soil(float thick) { float bog = smoothstep(0.25, 0.42, thick); float slick = 1.0 - smoothstep(0.07, 0.13, thick); return vec3(slick, 1.0 - slick - bog, bog); }
// The bare mud: colour and roughness. work: -1 packed smooth, 1 churned. big is a slow noise that also says where puddles lie.
void mud_skin(sampler2D tex, vec2 p, vec3 soil, float work, float wet, out vec3 col, out float rough, out float big) {
	vec3 a = texture(tex, p * 0.23).rgb; vec3 b = texture(tex, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 0.061 + 0.37).rgb; vec3 c = texture(tex, mat2(vec2(0.6, -0.8), vec2(0.8, 0.6)) * p * 0.9).rgb;
	big = mnoise(p * 0.16 + 4.0) * 0.6 + mnoise(p * 0.47) * 0.4; float fine = dot(c, vec3(0.5, 0.35, 0.15)) / 0.33;
	col = mix(a, b, 0.4) * mix(vec3(0.95, 0.86, 0.72), vec3(0.66, 0.56, 0.44), smoothstep(0.3, 0.7, big));
	col *= soil.x * vec3(0.95, 0.93, 0.9) + soil.y * vec3(0.98, 0.87, 0.75) + soil.z * vec3(0.50, 0.50, 0.52);      // clay is warm, a bog is nearly black: that is how to spot it
	col *= mix(1.0, clamp(0.45 + 0.6 * fine, 0.4, 1.5), 0.55);
	col *= 1.0 - 0.3 * max(work, 0.0) - 0.12 * max(-work, 0.0) - 0.22 * wet;
	rough = clamp(dot(soil, vec3(0.72, 0.76, 0.64)) - 0.16 * max(work, 0.0) - 0.1 * max(-work, 0.0) - 0.16 * wet + (fine - 1.0) * 0.12, 0.25, 0.9);
}
// The whole look where nobody drove: also on the ground's own thin edges and far away. low = metres below the flat top
void mud_look(sampler2D tex, vec2 p, float thick, float low, float wet, out vec3 col, out float rough, out float pool) {
	float big; mud_skin(tex, p, mud_soil(thick), 0.0, wet, col, rough, big);
	float dip = big + (mlump(p) - 0.5) * 0.5;      // water stands in the low spots
	pool = smoothstep(0.69 - wet * 0.11 - clamp(thick, 0.0, 0.5) * 0.12, 0.74 - wet * 0.09 - clamp(thick, 0.0, 0.5) * 0.10, dip) * smoothstep(0.05, 0.09, thick);
	pool = max(pool, smoothstep(0.05, 0.13, low + (mlump(p * 0.7) - 0.5) * 0.09) * 0.9);
	col = mix(col, vec3(0.105, 0.068, 0.036), pool * 0.7); rough = mix(rough, 0.13, pool);
}
