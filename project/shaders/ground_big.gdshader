shader_type spatial;
render_mode cull_disabled;
// The ground of a big map. look_a: forest floor, rock, dirt, sand. look_b: snow, swamp, red rock, gravel. What is left is grass. surface: kind, trees, road.
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D heights_smooth : filter_linear, repeat_disable;
uniform sampler2D look_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D look_b : filter_linear_mipmap, repeat_disable;
uniform sampler2D surface : filter_linear_mipmap, repeat_disable;
uniform sampler2D grass_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float cells = 3072.0;
uniform float wet = 0.0;
uniform float clear = 0.0;        // the road editor: brighter, forests light green, water plainly blue
uniform sampler2D flow : filter_linear, repeat_disable;
uniform float lines = 0.0;        // the road editor: height lines every 10 and 50 m
uniform float steepness = 0.0;    // and green, yellow, red for how steep it is
const float S = 2.0;
varying vec3 wp;
float hs(vec2 g) { return texture(heights_smooth, (g + 0.5) / cells).r; }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 g = wp.xz / S + (cells - 1.0) * 0.5; ivec2 i = clamp(ivec2(round(g)), ivec2(0), ivec2(int(cells) - 1));
	wp.y = texelFetch(heights, i, 0).r + VERTEX.y; VERTEX.y = wp.y;
}
void fragment() {
	vec2 g = wp.xz / S + (cells - 1.0) * 0.5; float dist = -VERTEX.z;
	vec3 n = normalize(vec3(hs(g - vec2(1, 0)) - hs(g + vec2(1, 0)), 2.0 * S, hs(g - vec2(0, 1)) - hs(g + vec2(0, 1))));
	float d1 = texture(dirt_t, wp.xz * 0.011).g; float d2 = texture(grass_t, wp.xz * 0.0037).g; float d3 = texture(dirt_t, wp.zx * 0.057).g;
	float big = d1 * 1.6 + d2 * 0.9;
	vec2 uv = (g + 0.5 + (vec2(d3, texture(dirt_t, wp.xz * 0.049 + 0.37).g) - 0.45) * 5.0) / cells;      // bent a little, so no border runs straight
	vec4 a = texture(look_a, uv); vec4 b = texture(look_b, uv); vec3 sf = texture(surface, (g + 0.5) / cells).rgb;
	float ng = 1.0 - min(1.0, dot(a, vec4(1.0)) + dot(b, vec4(1.0)));
	vec3 gt = texture(grass_t, wp.xz * 0.21).rgb; vec3 di = texture(dirt_t, wp.xz * 0.23).rgb; vec3 st = texture(stone_t, wp.xz * 0.16).rgb; vec3 sn = texture(snow_t, wp.xz * 0.12).rgb;
	vec3 aw = pow(abs(n), vec3(4.0)); aw /= aw.x + aw.y + aw.z;
	vec3 ro = texture(rock_t, wp.zy * 0.09).rgb * aw.x + texture(rock_t, wp.xz * 0.09).rgb * aw.y + texture(rock_t, wp.xy * 0.09).rgb * aw.z;
	vec3 ro2 = texture(rock_t, wp.zy * 0.021).rgb * aw.x + texture(rock_t, wp.xz * 0.021).rgb * aw.y + texture(rock_t, wp.xy * 0.021).rgb * aw.z; float rl = dot(mix(ro, ro2, 0.45), vec3(0.34)); 
	vec3 grass = gt * mix(vec3(1.12, 1.0, 0.8), vec3(0.72, 0.82, 0.72), clamp(big - 0.45, 0.0, 1.0));
	vec3 floor_ = mix(di * vec3(0.62, 0.58, 0.47), gt * vec3(0.55, 0.62, 0.5), smoothstep(0.35, 0.6, d3)); 
	floor_ = mix(floor_, vec3(0.050, 0.092, 0.042) * (0.65 + d1 * 0.9 + (d3 - 0.45) * 0.5), smoothstep(160.0, 700.0, dist) * 0.93);      // from far away you see the tree tops
	vec3 granite = vec3(0.43, 0.415, 0.385) * (0.30 + rl * 1.35); granite *= mix(0.72, 1.08, smoothstep(0.3, 0.62, texture(dirt_t, wp.xz * 0.031 + 0.2).g));
	float band = texture(dirt_t, vec2(0.13, (wp.y + d1 * 9.0 + n.x * 2.0) * 0.021)).g + texture(dirt_t, vec2(0.61, (wp.y + d1 * 6.0) * 0.083)).g * 0.6;      // layers of the red rock
	vec3 red = mix(vec3(0.42, 0.185, 0.105), vec3(0.56, 0.32, 0.20), smoothstep(0.55, 0.95, band)) * (0.42 + rl * 1.25); red = mix(red, vec3(0.62, 0.47, 0.34) * (0.5 + rl), smoothstep(0.95, 1.12, band) * 0.6);
	float rip = sin(wp.x * 5.1 + wp.z * 1.7 + (d3 * 9.0 + di.g * 2.5)) * 0.5 + 0.5; vec3 sand = vec3(0.62, 0.48, 0.31) * (0.84 + di.g * 0.26 + rip * 0.05 * smoothstep(60.0, 10.0, dist)) * mix(0.93, 1.05, d1);
	vec3 swamp = mix(texture(mud_t, wp.xz * 0.15).rgb * 0.62, gt * vec3(0.52, 0.6, 0.34), smoothstep(0.38, 0.58, d3 * 0.6 + gt.g * 0.6));
	vec3 gravel = vec3(0.33, 0.305, 0.265) * (0.40 + dot(st, vec3(0.34)) * 1.25);
	vec3 c = grass * ng + floor_ * a.r + granite * a.g + di * mix(vec3(1.0), vec3(1.12, 0.9, 0.74), smoothstep(0.0, 0.3, texture(look_b, uv, 4.0).b)) * a.b + sand * a.a + sn * b.r + swamp * b.g + red * b.b + gravel * b.a;
	float steep = smoothstep(0.78, 0.64, n.y + (big - 0.8) * 0.12) * (1.0 - b.b) * (1.0 - a.a) * (1.0 - a.g); c = mix(c, granite * vec3(0.86, 0.82, 0.74), steep);
	float road = smoothstep(0.3, 0.7, sf.b + (di.g - 0.42) * 0.4); c = mix(c, mix(di, gravel, b.a), road);
	if (clear > 0.5) {
		float wood = a.r * (1.0 - steep); c = mix(c, vec3(0.115, 0.215, 0.085) * (0.8 + d1 * 0.5), wood * 0.92); c = c * 1.45 + 0.012; c = mix(c, vec3(dot(c, vec3(0.33))), 0.08);
		float w = smoothstep(0.35, 0.65, texture(flow, wp.xz / (cells * S) + 0.5).a); c = mix(c, vec3(0.06, 0.26, 0.50), w * 0.85);
	}
	if (steepness > 0.5) { float sl = sqrt(max(1.0 - n.y * n.y, 0.0)) / max(n.y, 0.05); vec3 sc = sl < 0.21 ? vec3(0.10, 0.55, 0.16) : sl < 0.45 ? vec3(0.85, 0.62, 0.06) : vec3(0.72, 0.07, 0.04); c = mix(c, sc * (0.55 + dot(c, vec3(0.6))), 0.62); }
	if (lines > 0.5) {
		float hy = hs(g); vec2 gr = vec2(hs(g + vec2(1, 0)) - hs(g - vec2(1, 0)), hs(g + vec2(0, 1)) - hs(g - vec2(0, 1))) * 0.25; float pix = max(length(fwidth(wp.xz)), 0.01) * 0.7; float rise = max(length(gr), 0.004) * pix;      // metres of height in one pixel
		for (int k = 0; k < 2; k++) { float st = k == 0 ? 10.0 : 50.0; float d = abs(hy - round(hy / st) * st) / rise; float room = st / rise; float m = smoothstep(k == 0 ? 1.0 : 1.6, k == 0 ? 0.4 : 0.8, d) * smoothstep(5.0, 11.0, room); c = mix(c, vec3(0.05, 0.028, 0.012), m * (k == 0 ? 0.30 : 0.55)); }
	}
	ALBEDO = c * mix(1.0, 0.68, wet * (1.0 - b.r)); ROUGHNESS = mix(mix(0.95, 0.62, b.g * 0.7), 0.55, wet * (1.0 - b.r) * 0.7); SPECULAR = mix(0.12 + 0.2 * b.g, 0.35, wet);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
