shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/land.gdshaderinc"
// The ground of a big map. look_a: forest floor, rock, dirt, sand. look_b: snow, swamp, red rock, gravel. What is left is grass. surface: kind, trees, road.
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D heights_smooth : filter_linear, repeat_disable;
uniform sampler2D look_a : filter_linear_mipmap, repeat_disable;
uniform sampler2D look_b : filter_linear_mipmap, repeat_disable;
uniform sampler2D surface : filter_linear_mipmap, repeat_disable;
uniform sampler2D turf_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crag_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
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
	vec2 g = wp.xz / S + (cells - 1.0) * 0.5; float dist = -VERTEX.z; vec3 px = dFdx(wp); vec3 py = dFdy(wp);
	float hl = hs(g - vec2(1, 0)); float hr = hs(g + vec2(1, 0)); float hu = hs(g - vec2(0, 1)); float hd = hs(g + vec2(0, 1));
	vec3 n = normalize(vec3(hl - hr, 2.0 * S, hu - hd)); float hump = clamp((hs(g) - (hl + hr + hu + hd) * 0.25) * 0.5, -0.22, 0.14) * smoothstep(0.35, 0.78, n.y);      // hollows are darker, humps lighter
	vec4 far_ = texture(noise_t, wp.xz * 0.0071); vec4 mid = texture(noise_t, wp.zx * 0.041); float d1 = mix(far_.r, texture(noise_t, wp.xz * 0.00093 + 0.3).r, smoothstep(300.0, 1300.0, dist)); float d3 = mix(mid.g, 0.5, smoothstep(150.0, 550.0, dist));
	vec2 uv = (g + 0.5 + (vec2(mid.g, mid.b) - 0.5) * 3.4) / cells;      // bent a little, so no border runs straight
	vec4 a = texture(look_a, uv); vec4 b = texture(look_b, uv); vec3 sf = texture(surface, (g + 0.5) / cells).rgb;
	float ng = 1.0 - min(1.0, dot(a, vec4(1.0)) + dot(b, vec4(1.0)));
	vec4 tu = texture(turf_t, wp.xz * 0.23); vec4 so = texture(soil_t, wp.xz * 0.22); tu = mix(tu, textureLod(turf_t, wp.xz * 0.23, 9.0), smoothstep(35.0, 200.0, dist) * 0.80);      // from further away the same picture side by side would show
	 vec3 di = so.rgb; float ht = tu.a * ng + so.a * (a.b + a.a * 0.3);
	vec3 grass = tu.rgb * land_tone(wp.xz) * 1.12; vec3 sn = vec3(0.60, 0.66, 0.73);
	vec4 li = vec4(0.05, 0.035, 0.02, 0.4); if (a.r > 0.01) li = textureGrad(litter_t, wp.xz * 0.27, px.xz * 0.27, py.xz * 0.27); ht += li.a * a.r;
	vec3 floor_ = mix(li.rgb * 1.2, tu.rgb * vec3(0.66, 0.80, 0.58), over(smoothstep(0.40, 0.72, d3 * 0.7 + d1 * 0.35), li.a, tu.a) * 0.9);
	floor_ = mix(floor_, vec3(0.030, 0.056, 0.027) * (0.80 + d1 * 0.45), smoothstep(160.0, 700.0, dist) * 0.93);      // from far away you see the tree tops
	float steep = smoothstep(0.78, 0.64, n.y - 0.06 + (d3 - 0.5) * 0.10) * (1.0 - b.b) * (1.0 - a.a) * (1.0 - a.g); vec3 granite = vec3(0.13); vec3 red = vec3(0.24, 0.12, 0.07); float rl = 0.08;
	if (a.g + b.b + steep > 0.004) {      // stone is seen from three sides, but only looked up where there is any
		vec3 aw = pow(abs(n), vec3(4.0)); aw /= aw.x + aw.y + aw.z;
		vec4 ro = textureGrad(crag_t, wp.zy * 0.10, px.zy * 0.10, py.zy * 0.10) * aw.x + textureGrad(crag_t, wp.xz * 0.10, px.xz * 0.10, py.xz * 0.10) * aw.y + textureGrad(crag_t, wp.xy * 0.10, px.xy * 0.10, py.xy * 0.10) * aw.z; vec2 side = abs(n.x) > abs(n.z) ? wp.zy : wp.xy; vec2 sx = abs(n.x) > abs(n.z) ? px.zy : px.xy; vec2 sy = abs(n.x) > abs(n.z) ? py.zy : py.xy;
		vec3 wide = n.y > 0.72 ? textureGrad(crag_t, wp.xz * 0.023, px.xz * 0.023, py.xz * 0.023).rgb : textureGrad(crag_t, side * 0.023, sx * 0.023, sy * 0.023).rgb; rl = mix(dot(mix(ro.rgb, wide, 0.38), vec3(0.34)), dot(textureLod(crag_t, wp.xz * 0.10, 9.0).rgb, vec3(0.34)) * mix(0.82, 1.20, d3), smoothstep(80.0, 520.0, dist) * 0.93); ht = mix(ht, ro.a, max(max(a.g, b.b), steep));
		granite = vec3(0.43, 0.415, 0.385) * (0.27 + rl * 1.75) * mix(0.70, 1.06, smoothstep(0.32, 0.68, d1 * 0.6 + d3 * 0.4));
		float y = wp.y + (d1 - 0.5) * 11.0 + n.x * 2.0; float band = textureLod(noise_t, vec2(0.13, y * 0.0113), 0.0).r * 0.62 + textureLod(noise_t, vec2(0.61, y * 0.047), 0.0).g * 0.38;      // layers of the red rock
		red = mix(vec3(0.40, 0.165, 0.092), vec3(0.55, 0.30, 0.185), smoothstep(0.32, 0.64, band)) * (0.40 + rl * 1.7); red = mix(red, vec3(0.60, 0.44, 0.31) * (0.46 + rl * 1.3), smoothstep(0.58, 0.72, band) * 0.42); red *= mix(1.0, 0.80, smoothstep(0.42, 0.36, band) * (1.0 - n.y));
	}
	float rip = sin(wp.x * 5.1 + wp.z * 1.7 + d3 * 9.0 + so.a * 1.2) * 0.5 + 0.5; vec3 sand = vec3(0.56, 0.43, 0.275) * (0.86 + so.a * 0.10 + rip * 0.07 * smoothstep(60.0, 10.0, dist)) * mix(0.90, 1.04, d1);
	vec3 swamp = vec3(0.045, 0.03, 0.018); if (b.g > 0.01) swamp = mix(textureGrad(mud_t, wp.xz * 0.15, px.xz * 0.15, py.xz * 0.15).rgb * 0.62, tu.rgb * vec3(0.62, 0.74, 0.42), over(smoothstep(0.44, 0.70, d3), 0.4, tu.a) * 0.85);
	vec4 st = vec4(0.16, 0.14, 0.11, 0.5); if (b.a + sf.b > 0.01) st = textureGrad(gravel_t, wp.xz * 0.19, px.xz * 0.19, py.xz * 0.19); vec3 gravel = vec3(0.33, 0.305, 0.265) * (0.36 + dot(st.rgb, vec3(0.34)) * 1.55); ht = mix(ht, st.a, b.a);
	if (b.r > 0.01) sn = textureGrad(snow_t, wp.xz * 0.12, px.xz * 0.12, py.xz * 0.12).rgb * vec3(0.80, 0.845, 0.90) * (0.93 + 0.09 * far_.b); 
	vec3 c = grass * ng + floor_ * a.r + granite * a.g + di * mix(vec3(1.0), vec3(1.12, 0.9, 0.74), smoothstep(0.0, 0.3, texture(look_b, uv, 4.0).b)) * a.b + sand * a.a + sn * b.r + swamp * b.g + red * b.b + gravel * b.a;
	c = mix(c, granite * vec3(0.86, 0.82, 0.74), over(steep, 0.45, ht) * (1.0 - b.r * 0.85 * smoothstep(0.15, 0.55, d3)));
	c *= (1.0 + hump) * cloud_shade(wp.xz);
	float raw = sf.b - 0.11 + (so.a - 0.42) * 0.22; float road = smoothstep(0.3, 0.7, raw); float rim = smoothstep(0.04, 0.26, raw) * smoothstep(0.66, 0.34, raw);
	vec3 lane = mix(di, mix(gravel, di, 0.25), b.a) * mix(vec3(0.95), vec3(1.10, 1.08, 1.04), smoothstep(0.5, 0.9, raw)) * (0.93 + 0.14 * d3); c = mix(c, mix(di * 0.60, gravel * 0.9, 0.35), rim * 0.62); c = mix(c, lane * cloud_shade(wp.xz), road); ht = mix(ht, mix(so.a, st.a, b.a), road);      // packed light in the middle, a dark crumbly edge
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
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); float near = 1.0 - smoothstep(14.0, 34.0, dist); if (near > 0.01 && clear < 0.5) NORMAL = bumped(NORMAL, VERTEX, ht, 0.035 * near);
}
