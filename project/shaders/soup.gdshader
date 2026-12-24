shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Thick puddles and muddy water (mud_soup.gd). COLOR: red is a thick puddle, green the thickest sort, blue muddy water.
// Soup is dull, folds slowly, blows bubbles and keeps the hollow of a wheel for a moment. Muddy water is thin, bright and shows its bed at the edge.
#include "res://shaders/mud_look.gdshaderinc"
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D splat : filter_linear, repeat_disable;
uniform float full = 0.64;
uniform float N = 1024.0;
uniform float green = 1.0;
uniform vec3 bottoms = vec3(0.45, 0.55, 0.1);
uniform vec4 wakes[32];
varying vec3 wp; varying vec3 kind; varying vec2 lean; varying float hollow; varying float stir;
const float S = 2.0;
float mud(vec2 xz) { vec4 t = textureLod(splat, (xz / S + N * 0.5) / N, 0.0); return (green > 0.5 ? t.g : t.r) * full; }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; kind = COLOR.rgb; vec2 slope = vec2(0.0); float down = 0.0; stir = 0.0; float thickest = clamp(kind.g / max(kind.r, 0.01), 0.0, 1.0); float slow = mix(1.6, 3.6, thickest);
	for (int i = 0; i < 32; i++) {
		if (wakes[i].z > 8.0) continue;
		vec2 d = wp.xz - wakes[i].xy; float r = length(d); float w = wakes[i].w;
		if (kind.r > 0.01 && r < 1.1) {      // a hollow with a lip around it, slowly closing
			float left = w * kind.r * exp(-wakes[i].z / slow); float in_ = exp(-r * r / 0.05); float lip = exp(-(r - 0.42) * (r - 0.42) / 0.02); down += (0.17 * in_ - 0.05 * lip) * left;
			slope += d / max(r, 0.01) * left * (0.17 * in_ * 2.0 * r / 0.05 + 0.05 * lip * 2.0 * (r - 0.42) / 0.02 * -1.0) * 0.6; stir = max(stir, left * smoothstep(1.0, 0.2, r));
		}
		if (kind.b > 0.01) { float at = wakes[i].z * 1.3; float ring = exp(-(r - at) * (r - at) / 0.05) * exp(-wakes[i].z * 1.4) * w * kind.b; slope += d / max(r, 0.01) * ring * sin((r - at) * 16.0) * 0.35; stir = max(stir, exp(-wakes[i].z / 2.5) * w * kind.b * smoothstep(1.2, 0.1, r)); }
	}
	down = clamp(down, -0.07, 0.2); hollow = down; wp.y -= down; VERTEX.y -= down; lean = slope;
}
void fragment() {
	float p = clamp(kind.r + kind.b, 0.0, 1.0); float t2 = clamp(kind.g / max(kind.r, 0.01), 0.0, 1.0); float water_ = kind.b / max(p, 0.01); float part = mix(mix(bottoms.x, bottoms.y, t2), bottoms.z, water_); part = mix(1.0, part, p);
	float bed = texture(heights, (wp.xz / S + N * 0.5) / N).r + mud(wp.xz) * part; float deep = wp.y + hollow - bed; if (deep < -0.01) discard;
	// soup: slow folds that drift, skin that is drier in places, and bubbles
	float t = TIME; vec2 q = wp.xz; vec2 warp = vec2(mnoise(q * 0.7 + t * 0.03), mnoise(q * 0.7 + 9.0 - t * 0.025)) * 2.4; float fold = mnoise(q * 1.6 + warp); float f2 = mnoise((q + vec2(0.06, 0.0)) * 1.6 + warp); float f3 = mnoise((q + vec2(0.0, 0.06)) * 1.6 + warp); vec2 dfold = vec2(f2 - fold, f3 - fold) / 0.06;
	float skin = smoothstep(0.52, 0.78, mnoise(q * 0.9 + warp * 0.6 + 5.0) * 0.75 + mnoise(q * 6.0) * 0.25) * (1.0 - stir);
	vec2 c = floor(q / 0.55); vec2 at = (c + 0.25 + 0.5 * vec2(mhash(c), mhash(c + 7.0))) * 0.55; float life = fract(t * (0.10 + 0.12 * mhash(c + 3.0)) + mhash(c + 1.0)); float big = (0.03 + 0.05 * mhash(c + 5.0)) * smoothstep(0.0, 0.6, life) * step(0.55, mhash(c + floor(t * 0.1 + mhash(c + 1.0)))); float r = distance(q, at);
	float bub = (1.0 - water_) * step(life, 0.93) * smoothstep(big, big * 0.8, r) * step(0.012, big); float ring = (1.0 - water_) * smoothstep(0.012, 0.0, abs(r - big * (1.0 + 6.0 * max(life - 0.93, 0.0)))) * step(0.012, big); vec2 dome = (q - at) / max(big, 0.01) * bub;
	// brown water: quick small ripples
	vec2 rp = q * 5.0; float n0 = mnoise(rp + t * 0.7) + 0.5 * mnoise(rp * 2.3 - t * 0.9); vec2 rip = vec2(mnoise(rp + vec2(0.2, 0) + t * 0.7) + 0.5 * mnoise((rp + vec2(0.2, 0)) * 2.3 - t * 0.9) - n0, mnoise(rp + vec2(0, 0.2) + t * 0.7) + 0.5 * mnoise((rp + vec2(0, 0.2)) * 2.3 - t * 0.9) - n0);
	vec2 s = mix(dfold * 0.045 * (1.0 + t2) + dome * 0.8, rip * 0.09, water_) + lean; vec3 n = normalize(vec3(-s.x, 1.0, -s.y)); NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 soup = mix(vec3(0.205, 0.145, 0.085), vec3(0.150, 0.112, 0.076), t2) * (0.82 + 0.36 * fold); soup = mix(soup, soup * 1.35 + 0.012, skin); soup *= 1.0 - 0.3 * stir - 0.35 * smoothstep(0.02, 0.15, hollow); soup = mix(soup, soup * 1.25, bub * 0.6); soup *= 1.0 - 0.4 * ring;
	vec3 thin = mix(vec3(0.30, 0.205, 0.115), vec3(0.205, 0.135, 0.072), smoothstep(0.03, 0.35, deep)); thin = mix(thin, vec3(0.34, 0.25, 0.155), stir * 0.7);      // wheels stir the silt up, so it gets paler
	ALBEDO = mix(soup, thin, water_); ROUGHNESS = mix(mix(0.42, 0.72, skin) + 0.06 * t2, 0.1, water_); SPECULAR = mix(0.2, 0.4, water_);
	ALPHA = smoothstep(0.0, mix(0.025, 0.14, water_), deep) * mix(0.995, mix(0.72, 0.95, smoothstep(0.05, 0.3, deep)), water_) * smoothstep(0.0, 0.12, p);
	if (depth_view > 0.5) ALPHA *= 0.3;
}
