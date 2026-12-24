// How all clean water looks: lakes, the creek and the rivers of the big map. Waves come from one small picture (tex/ripple.png: slope in red and green, height in blue) in place of sums done for every dot.
uniform sampler2D ripple_t : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float rough(vec2 p) { return texture(ripple_t, p * 0.115).b * 0.6 + texture(ripple_t, p * 0.263 + 0.37).b * 0.4; }
vec2 slope(vec2 p) { return texture(ripple_t, p * 0.115).rg * 1.2 + texture(ripple_t, p * 0.263 + 0.37).rg * 0.8 - 1.004; }
vec3 rings(vec3 n, vec2 xz, float t, float strong) {      // from raindrops
	vec2 g = xz * 2.2; vec2 id = floor(g); float ph = fract(t * 1.3 + hash(id)); vec2 c = vec2(hash(id + 3.1), hash(id + 5.7)) * 0.5 + 0.25; vec2 o = fract(g) - c; float d = length(o);
	return normalize(n + vec3(o.x, 0.0, o.y) / max(d, 0.01) * smoothstep(0.05, 0.0, abs(d - ph * 0.4)) * (1.0 - ph) * 0.8 * strong);
}
// shallow: the bottom shines through, with slow webs of light on it. Deep: dark green blue. Flat to the eye: the sky, which the engine mirrors by itself.
void water_look(vec2 xz, float depth, float deep_at, float f, float foam, float far, out vec3 col, out float al, out float ro) {
	float k = smoothstep(0.04, deep_at, depth); vec3 body = mix(vec3(0.155, 0.185, 0.110), vec3(0.052, 0.120, 0.112), smoothstep(0.0, 0.42, k)); body = mix(body, vec3(0.014, 0.052, 0.062), smoothstep(0.35, 1.0, k)); body *= 0.86 + 0.28 * texture(noise_t, xz * 0.011).r;
	float web = 1.0 - abs(texture(ripple_t, xz * 0.21 + TIME * 0.021).b + texture(ripple_t, xz * 0.17 - TIME * 0.017).b - 1.0) * 5.5; body += vec3(0.11, 0.13, 0.085) * max(web, 0.0) * smoothstep(0.75, 0.15, depth) * smoothstep(0.03, 0.12, depth) * far;
	col = mix(mix(body, vec3(0.10, 0.155, 0.185), f * 0.6), vec3(0.62, 0.67, 0.645), foam * 0.72); al = max(mix(mix(0.30, 0.94, smoothstep(0.0, 1.0, depth)), 0.97, f), foam * 0.88); ro = mix(mix(0.24, 0.12, far), 0.7, foam);
}
