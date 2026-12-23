shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/mud_look.gdshaderinc"
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D heights_smooth : filter_linear, repeat_disable;
uniform sampler2D splat : filter_linear_mipmap, repeat_disable;
uniform sampler2D paths : filter_linear_mipmap, repeat_disable;      // side trails: 1 in the middle, 0 from 4 m away
uniform sampler2D grass_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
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
	vec2 g = wp.xz / S + (N - 1.0) * 0.5;
	vec3 n = normalize(vec3(hs(g - vec2(1, 0)) - hs(g + vec2(1, 0)), 2.0 * S, hs(g - vec2(0, 1)) - hs(g + vec2(0, 1))));
	vec3 m = texture(splat, (g + 0.5) / N).rgb;
	float big = texture(dirt_t, wp.xz * 0.011).g * 1.6 + texture(grass_t, wp.xz * 0.0037).g * 0.9;
	vec3 gr = texture(grass_t, wp.xz * 0.21).rgb * mix(vec3(1.12, 1.0, 0.8), vec3(0.72, 0.82, 0.72), clamp(big - 0.45, 0.0, 1.0));
	vec3 di = texture(dirt_t, wp.xz * 0.23).rgb;
	vec3 aw = pow(abs(n), vec3(4.0)); aw /= aw.x + aw.y + aw.z;
	vec3 ro = texture(rock_t, wp.zy * 0.09).rgb * aw.x + texture(rock_t, wp.xz * 0.09).rgb * aw.y + texture(rock_t, wp.xy * 0.09).rgb * aw.z;
	float steep = smoothstep(0.80, 0.68, n.y + (big - 0.8) * 0.12);
	float high = smoothstep(150.0, 235.0, wp.y + big * 40.0);
	vec3 c = mix(gr, mix(gr, ro, 0.65), high);
	c = mix(c, ro, steep);
	c = mix(c, texture(snow_t, wp.xz * 0.12).rgb, smoothstep(0.25, 0.6, m.b));
	float path = smoothstep(0.25, 0.75, m.r + (di.g - 0.42) * 0.7);
	c = mix(c, mix(di, texture(snow_t, wp.xz * 0.12).rgb, m.b * 0.45), path);
	float side = texture(paths, (g + 0.5) / N).r;
	if (side > 0.02) {      // two worn wheel tracks, and what is left of the grass between and beside them
		float off = (1.0 - side) * 4.0 + (big - 0.8) * 0.22 + (di.g - 0.42) * 0.7;
		float worn = smoothstep(1.85, 1.35, off); float track = smoothstep(0.42, 0.18, abs(off - 0.92));
		vec3 snowy = texture(snow_t, wp.xz * 0.12).rgb;
		vec3 sc = mix(di * 0.92, di * vec3(0.66, 0.6, 0.55), track); sc = mix(sc, gr * 0.85, (1.0 - track) * smoothstep(0.45, 0.1, off) * 0.55 * (1.0 - steep) * (1.0 - high)); sc = mix(sc, snowy * mix(0.95, 0.7, track), m.b * 0.55);
		c = mix(c, sc, worn); path = max(path, worn);
	}
	float mud = smoothstep(0.015, 0.07, m.g); vec3 mc = c; float mr = 0.95; float pool = 0.0;
	if (mud > 0.0) mud_look(mud_t, wp.xz, m.g * mud_full, 0.0, wet, mc, mr, pool);
	c = mix(c, mc, mud);
	float shore = smoothstep(13.4, 12.0, wp.y);
	c = mix(c, di * vec3(0.72, 0.7, 0.66), shore);
	float damp = smoothstep(12.5, 12.05, wp.y) * (1.0 - mud); float soak = wet * (1.0 - m.b);
	ALBEDO = c * mix(1.0, 0.68, soak * (1.0 - mud * 0.7)); ROUGHNESS = mix(mix(mix(0.95, 0.5, damp * 0.8), 0.55, soak * mix(0.5, 1.0, path)), mr, mud); SPECULAR = max(max(mix(0.2, 0.3, pool) * mud, 0.38 * damp), soak * 0.35 * mix(0.4, 1.0, path) * (1.0 - mud));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float edge = fwidth(m.g) * mud_full;      // map editor: grey ground, coloured mud
	if (depth_view > 0.5) { ALBEDO = mix(vec3(dot(ALBEDO, vec3(0.3, 0.6, 0.1))), ALBEDO, 0.15) * 0.55; SPECULAR *= 0.3; if (m.g > 0.008) { ALBEDO = vec3(0.0); SPECULAR = 0.0; EMISSION = depth_look(m.g * mud_full, edge); } }
}
