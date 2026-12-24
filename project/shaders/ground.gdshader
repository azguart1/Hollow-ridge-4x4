shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/mud_look.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/land.gdshaderinc"
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D heights_smooth : filter_linear, repeat_disable;
uniform sampler2D splat : filter_linear_mipmap, repeat_disable;
uniform sampler2D paths : filter_linear_mipmap, repeat_disable;      // side trails: 1 in the middle, 0 from 4 m away
uniform sampler2D turf_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;      // in these, alpha is height
uniform sampler2D soil_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crag_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float sink = 0.0;
uniform float wet = 0.0;          // rain, 0 to 1
uniform float mud_full = 0.64;    // metres of mud where splat.g is 1
const float N = 1024.0; const float S = 2.0;
varying vec3 wp;
float hs(vec2 g) { return texture(heights_smooth, (g + 0.5) / N).r; }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 g = wp.xz / S + (N - 1.0) * 0.5;
	ivec2 i = clamp(ivec2(round(g)), ivec2(0), ivec2(1023));
	wp.y = texelFetch(heights, i, 0).r - sink + VERTEX.y;
	VERTEX.y = wp.y;
}
void fragment() {
	vec2 g = wp.xz / S + (N - 1.0) * 0.5; float dist = length(VERTEX);
	float hl = hs(g - vec2(1, 0)); float hr = hs(g + vec2(1, 0)); float hu = hs(g - vec2(0, 1)); float hd = hs(g + vec2(0, 1));
	vec3 n = normalize(vec3(hl - hr, 2.0 * S, hu - hd)); float hump = clamp((hs(g) - (hl + hr + hu + hd) * 0.25) * 0.55, -0.22, 0.14) * smoothstep(0.35, 0.78, n.y);      // hollows are darker, humps lighter
	vec3 m = texture(splat, (g + 0.5) / N).rgb; vec3 px = dFdx(wp); vec3 py = dFdy(wp);
	vec4 far_ = texture(noise_t, wp.xz * 0.0071); far_.r = mix(far_.r, texture(noise_t, wp.xz * 0.00093 + 0.3).r, smoothstep(300.0, 1300.0, dist)); float mid = mix(texture(noise_t, wp.zx * 0.041).g, 0.5, smoothstep(150.0, 550.0, dist));
	vec4 tu = texture(turf_t, wp.xz * 0.23); vec4 so = texture(soil_t, wp.xz * 0.22); tu = mix(tu, textureLod(turf_t, wp.xz * 0.23, 9.0), smoothstep(35.0, 200.0, dist) * 0.80);      // from further away the same picture side by side would show
	 vec3 tone = land_tone(wp.xz);
	vec3 gr = tu.rgb * tone * 1.12; float ht = tu.a;
	vec4 li = texture(litter_t, wp.xz * 0.27); float bare = over(smoothstep(0.70, 0.96, far_.g * 0.55 + mid * 0.55) * (1.0 - m.b), tu.a, li.a); gr = mix(gr, li.rgb * 1.25, bare * 0.62); ht = mix(ht, li.a, bare);      // bare patches of old needles
	float steep = smoothstep(0.80, 0.68, n.y - 0.06 + (mid - 0.5) * 0.10); float high = smoothstep(150.0, 235.0, wp.y + 12.0 + (far_.r - 0.5) * 46.0);
	vec3 c = gr; vec3 ro = vec3(0.09, 0.08, 0.07);
	if (steep + high > 0.002) {      // stone is seen from three sides, but only looked up where there is any
		vec3 aw = pow(abs(n), vec3(4.0)); aw /= aw.x + aw.y + aw.z;
		vec4 r4 = textureGrad(crag_t, wp.zy * 0.10, px.zy * 0.10, py.zy * 0.10) * aw.x + textureGrad(crag_t, wp.xz * 0.10, px.xz * 0.10, py.xz * 0.10) * aw.y + textureGrad(crag_t, wp.xy * 0.10, px.xy * 0.10, py.xy * 0.10) * aw.z;
		r4 = mix(r4, textureLod(crag_t, wp.xz * 0.10, 9.0) * mix(0.84, 1.20, mid), smoothstep(70.0, 420.0, dist) * 0.80);      // far away the same picture over and over would show
		ro = r4.rgb * mix(vec3(1.30, 1.26, 1.20), vec3(1.05, 1.08, 1.10), far_.b) * mix(0.82, 1.12, far_.r); float k = max(over(steep, ht, r4.a), over(high * 0.72, ht, r4.a) * 0.92); c = mix(c, ro, k); ht = mix(ht, r4.a, k);
	}
	vec3 sn = texture(snow_t, wp.xz * 0.12).rgb * vec3(0.80, 0.845, 0.90); float white = smoothstep(0.30, 0.52, m.b + (far_.g - 0.5) * 0.34 + (mid - 0.5) * 0.16 - hump * 0.9 - smoothstep(0.80, 0.62, n.y) * 0.34 - ht * 0.10);      // it lies in the hollows, and steep rock shows through
	c = mix(c, sn * (0.93 + 0.09 * far_.b), white); ht = mix(ht, 0.5, white);
	float raw = m.r - 0.2 + (so.a - 0.42) * 0.36; float path = smoothstep(0.25, 0.75, raw); float rim = smoothstep(0.02, 0.24, raw) * smoothstep(0.62, 0.30, raw) * (1.0 - white);
	vec3 earth = so.rgb * mix(vec3(0.94), vec3(1.10, 1.08, 1.04), smoothstep(0.45, 0.8, raw)) * (0.93 + 0.14 * mid);      // packed light in the middle
	c = mix(c, so.rgb * 0.62, rim * 0.62); c = mix(c, mix(earth, sn, m.b * 0.45), path); ht = mix(ht, so.a, path);      // and a dark, crumbly edge: that is how a trail stands out
	float side = texture(paths, (g + 0.5) / N).r;
	if (side > 0.02) {      // two worn wheel tracks, and what is left of the grass between and beside them
		float off = (1.0 - side) * 4.0 - 0.31 + (far_.r - 0.5) * 0.22 + (so.a - 0.42) * 0.36;
		float worn = smoothstep(1.85, 1.35, off); float track = smoothstep(0.42, 0.18, abs(off - 0.92));
		vec3 sc = mix(so.rgb * 0.94, so.rgb * vec3(0.70, 0.645, 0.60), track); sc = mix(sc, gr * 0.85, (1.0 - track) * smoothstep(0.45, 0.1, off) * 0.55 * (1.0 - steep) * (1.0 - high)); sc = mix(sc, sn * mix(0.95, 0.7, track), m.b * 0.55);
		c = mix(c, so.rgb * 0.60, smoothstep(2.4, 1.8, off) * (1.0 - worn) * 0.45 * (1.0 - white)); c = mix(c, sc, worn); ht = mix(ht, so.a, worn); path = max(path, worn);
	}
	float mud = smoothstep(0.015, 0.07, m.g); vec3 mc = c; float mr = 0.95; float pool = 0.0;
	if (mud > 0.0) mud_look(mud_t, wp.xz, m.g * mud_full, 0.0, wet, mc, mr, pool);
	c *= mix((1.0 + hump) * cloud_shade(wp.xz), 1.0, mud); c = mix(c, mc, mud);
	float shore = smoothstep(13.4, 12.0, wp.y + (so.a - 0.4) * 0.5);
	c = mix(c, so.rgb * vec3(0.74, 0.71, 0.66), shore);
	float damp = smoothstep(12.5, 12.05, wp.y) * (1.0 - mud); float soak = wet * (1.0 - m.b);
	ALBEDO = c * mix(1.0, 0.68, soak * (1.0 - mud * 0.7)); ROUGHNESS = mix(mix(mix(0.95, 0.5, damp * 0.8), 0.55, soak * mix(0.5, 1.0, path)), mr, mud); SPECULAR = max(max(mix(0.2, 0.3, pool) * mud, 0.38 * damp), soak * 0.35 * mix(0.4, 1.0, path) * (1.0 - mud));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); float near = (1.0 - smoothstep(14.0, 34.0, dist)) * (1.0 - mud); if (near > 0.01) NORMAL = bumped(NORMAL, VERTEX, ht, 0.035 * near);
	float edge = fwidth(m.g) * mud_full;      // map editor: grey ground, coloured mud
	if (depth_view > 0.5) { ALBEDO = mix(vec3(dot(ALBEDO, vec3(0.3, 0.6, 0.1))), ALBEDO, 0.15) * 0.55; SPECULAR *= 0.3; if (m.g > 0.008) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = depth_look(m.g * mud_full, edge); } }
}
