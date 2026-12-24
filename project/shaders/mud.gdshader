shader_type spatial;
// The top of the mud. Its shape is the hard ground, plus how thick the mud is, minus the ruts and plus the banks. Water in a rut is flat and has its own edge.
// ruts: red = height (128 is flat), green = how worked (packed below 128, churned above), blue = the way a tire rolled (0 none), alpha = how deep water stands in it.
#include "res://shaders/mud_look.gdshaderinc"
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D heights_smooth : filter_linear, repeat_disable;
uniform sampler2D splat : filter_linear, repeat_disable;
uniform sampler2D ruts : filter_linear, repeat_disable;
uniform sampler2D mud_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float full = 0.64;
uniform float wet = 0.0;
uniform vec4 table = vec4(0.05, 0.2, 0.13, 0.02);
uniform vec4 spot = vec4(0.0, 0.0, -1.0, 0.0);      // a place with a kind of its own: x, z, radius, which
uniform float N = 1024.0; uniform float green = 1.0;      // cells along the map, and which part of splat is the mud: 1 green, 0 red
const float S = 2.0; const float C = 132.0;
uniform sampler2D own : filter_linear, repeat_disable, hint_default_black;      // 9 x 9 points: red sticky, green thick puddle, blue muddy water, alpha the stronger sort
uniform float placed = 0.0;
uniform vec3 bottoms = vec3(0.45, 0.55, 0.1);
varying vec4 kind_;
varying vec3 wp; varying vec2 cell; varying float thick; varying float top;
float hg(ivec2 i) { return texelFetch(heights, clamp(i, ivec2(0), ivec2(int(N) - 1)), 0).r; }
vec4 rut4(vec2 uv) { vec4 t = textureLod(ruts, uv, 0.0); return vec4((t.r * 255.0 - 128.0) * 0.005, (t.g * 255.0 - 128.0) / 127.0, t.b, t.a * 255.0 * 0.005); }
float rut(vec2 uv) { return (textureLod(ruts, uv, 0.0).r * 255.0 - 128.0) * 0.005; }
float mud(vec2 xz) { return dot(textureLod(splat, (xz / S + N * 0.5) / N, 0.0).rg, vec2(1.0 - green, green)) * full * (1.0 + 0.35 * wet); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; cell = (VERTEX.xz / 0.125 + 2.0) / C;
	vec2 g = wp.xz / S + (N - 1.0) * 0.5; ivec2 i = ivec2(floor(g + 0.0005)); vec2 f = clamp(g - vec2(i), 0.0, 1.0);
	float a = hg(i); float b = hg(i + ivec2(1, 0)); float c = hg(i + ivec2(0, 1)); float d = hg(i + ivec2(1, 1));      // the same two triangles the ground is made of
	float y = f.x + f.y < 1.0 ? a + (b - a) * f.x + (c - a) * f.y : d + (c - d) * (1.0 - f.x) + (b - d) * (1.0 - f.y);
	kind_ = placed > 0.5 ? textureLod(own, (VERTEX.xz * 0.5 + 0.5) / 9.0, 0.0) : vec4(0.0); float sum = kind_.r + kind_.g + kind_.b; kind_.a = sum > 0.0 ? kind_.a / sum : 0.0;
	thick = mud(wp.xz) * (1.0 - kind_.g - kind_.b + kind_.g * mix(bottoms.x, bottoms.y, kind_.a) + kind_.b * bottoms.z); float k = smoothstep(0.0, 0.06, thick); vec4 r = rut4(cell);
	float bump = (mlump(wp.xz) - 0.5) * 0.05 * (1.0 + max(r.y, 0.0)) * (1.0 - 0.7 * max(-r.y, 0.0)) * (1.0 - smoothstep(0.0, 0.02, r.w)) * (1.0 + 1.2 * smoothstep(0.02, 0.1, r.x));
	bump += kind_.r * (mlump(wp.xz * 0.55 + 3.0) - 0.5) * mix(0.10, 0.15, kind_.a) * smoothstep(0.1, 0.0, abs(r.x));      // sticky mud lies in heavy folds
	y += thick + max(r.x + r.w, 0.02 - thick) * k + bump * k - (1.0 - k) * 0.06;
	top = max(r.x + r.w, 0.02 - thick); wp.y = y; VERTEX.y = y;
}
// What a tire leaves: slanted blocks with a line down the middle, along the way it rolled. Worked out from the spot inside a 2 m square, so far from the middle of the map it is still sharp.
float tread(vec2 xz, float way) {
	float a = (way * 255.0 - 1.0) / 254.0 * 3.14159265; vec2 d = vec2(cos(a), sin(a)); vec2 p = xz - floor(xz / 2.0) * 2.0 - 1.0; float side = dot(p, vec2(-d.y, d.x)); float row = dot(p, d) * 8.0 + abs(fract(side * 3.0) - 0.5) * 1.2;
	return smoothstep(0.16, 0.34, abs(fract(row) - 0.5));
}
// Lumps of sticky mud: 0 in the cracks, 1 on top.
float clod(vec2 p) { p += vec2(mnoise(p * 0.8), mnoise(p * 0.8 + 5.0)) * 0.9; float a = 1.0 - abs(mnoise(p) * 2.0 - 1.0); float b = 1.0 - abs(mnoise(p * 2.7 + 3.0) * 2.0 - 1.0); return clamp(1.15 - a * a * 0.75 - b * b * 0.45, 0.0, 1.0); }
// How high the water stands beside this spot, from the four cells around it. -9 where there is none.
float level(vec2 uv) {
	ivec2 i = ivec2(floor(uv * C - 0.5)); float l = -9.0;
	for (int k = 0; k < 4; k++) { vec4 t = texelFetch(ruts, clamp(i + ivec2(k & 1, k >> 1), ivec2(0), ivec2(131)), 0); if (t.a > 0.002) l = max(l, (t.r + t.a) * 1.275 - 0.64); }
	return l;
}
void fragment() {
	vec2 e = vec2(1.0 / C, 0.0); vec4 r = rut4(cell); float k = smoothstep(0.0, 0.06, thick);
	float rx = rut(cell + e.xy); float rX = rut(cell - e.xy); float rz = rut(cell + e.yx); float rZ = rut(cell - e.yx); vec2 dr = vec2(rx - rX, rz - rZ) / 0.25;
	vec3 soil = mud_soil(thick); if (spot.z > 0.0) { float o = (1.0 - soil.x) * smoothstep(spot.z, spot.z * 0.8, distance(wp.xz, spot.xy)); soil = mix(soil, vec3(float(spot.w == 0.0), float(spot.w == 1.0), float(spot.w >= 2.0)), o); }
	float near = 1.0 - smoothstep(9.0, 26.0, -VERTEX.z); float churn = max(r.y, 0.0); float pack = max(-r.y, 0.0); float q = 0.03; vec2 lp = wp.xz * mix(1.0, 1.9, churn); float l = mlump(lp);
	vec2 dl = vec2(mlump(lp + vec2(q, 0)) - l, mlump(lp + vec2(0, q)) - l) / q * mix(0.06, 0.13, churn) * (1.0 - 0.75 * pack);
	// tread marks, only where a tire rolled and only up close
	float way = texelFetch(ruts, ivec2(cell * C), 0).b; float print_ = way > 0.002 ? near * smoothstep(0.01, 0.05, -r.x) * (1.0 - 0.7 * churn) : 0.0; float t = 0.0; vec2 dt = vec2(0.0);
	if (print_ > 0.01) { t = tread(wp.xz, way); dt = vec2(tread(wp.xz + vec2(0.012, 0.0), way) - t, tread(wp.xz + vec2(0.0, 0.012), way) - t) / 0.012 * 0.012; }
	soil = mix(soil, vec3(0.0, 0.0, 1.0), kind_.r); vec3 col; float ro; float big; mud_skin(mud_t, wp.xz, soil, r.y, wet, col, ro, big);
	if (placed > 0.5) {      // sticky: nearly black, wet and greasy, the worst sort grey. Under soup and brown water: silt
		// clods pressed together: rounded lumps with dark cracks between them, dull on top and greasy in the cracks
		float g = dot(col, vec3(0.4, 0.4, 0.2)); vec2 fp = wp.xz * 1.5 + 7.0; vec2 e1 = vec2(0.03, 0.0); float fo = clod(fp); vec2 df = vec2(clod(fp + e1.xy) - fo, clod(fp + e1.yx) - fo) / 0.03;
		col = mix(col, mix(vec3(0.150, 0.098, 0.060), vec3(0.135, 0.122, 0.104), kind_.a) * (0.55 + g * 5.0) * mix(0.35, 1.15, fo), kind_.r); ro = mix(ro, mix(0.42, 0.82, smoothstep(0.1, 0.5, fo)) - 0.12 * churn - 0.1 * pack, kind_.r); dl += df * 0.2 * kind_.r * (1.0 - 0.75 * pack);
		col = mix(col, vec3(0.16, 0.11, 0.065), kind_.g * 0.6 + kind_.b * 0.5);
	}
	// water: puddles where nobody drove, and what seeped into the ruts, with lumps and tread sticking out of the thin parts
	float dip = big + (mlump(wp.xz) - 0.5) * 0.5; float th = clamp(thick, 0.0, 0.5); float flat_ = 1.0 - smoothstep(0.01, 0.05, abs(r.x));
	float pool = smoothstep(0.69 - wet * 0.11 - th * 0.12, 0.74 - wet * 0.09 - th * 0.10, dip) * smoothstep(0.05, 0.09, thick) * flat_ * (1.0 - 0.75 * kind_.r) * (1.0 - kind_.g - kind_.b);
	float lv = level(cell); float fill = smoothstep(0.0, 0.014, lv - r.x - (l - 0.35) * 0.035 - t * 0.012 * print_) * smoothstep(0.03, 0.008, top - lv); pool = max(pool, fill);
	vec3 gn = vec3(0.0); vec2 g = (wp.xz / S + N * 0.5) / N; vec2 o = vec2(1.0 / N, 0.0);      // the slope of the hill, smoothly
	vec2 slope = vec2(texture(heights_smooth, g + o.xy).r - texture(heights_smooth, g - o.xy).r, texture(heights_smooth, g + o.yx).r - texture(heights_smooth, g - o.yx).r) / (2.0 * S);
	vec2 rip = vec2(mnoise(wp.xz * 7.0 + TIME * 0.6) - 0.5, mnoise(wp.zx * 7.0 - TIME * 0.5) - 0.5) * 0.02;
	vec2 n2 = mix((dr + dl) * k + dt * print_, rip, pool); vec3 n = normalize(vec3(-slope.x - n2.x, 1.0, -slope.y - n2.y));
	// how deep in a rut we are, against the mud around: the bottom of a rut is dark, the edge of a bank is light
	float around = (rut(cell + e.xy * 3.0) + rut(cell - e.xy * 3.0) + rut(cell + e.yx * 3.0) + rut(cell - e.yx * 3.0)) * 0.25; float low = around - r.x;
	float shade = mix(1.0, 0.45, smoothstep(0.0, 0.16, low)) * mix(1.0, 1.22, smoothstep(0.02, 0.09, -low)) * mix(1.0, 0.8, smoothstep(0.05, 0.4, -r.x)); shade *= mix(1.0, 0.72 + 0.4 * t, print_);
	vec3 murky = mix(vec3(0.13, 0.085, 0.045), vec3(0.075, 0.05, 0.03), smoothstep(0.02, 0.15, lv - r.x) * 0.8 + soil.z * 0.2);
	ALBEDO = mix(col * shade, murky, pool * 0.85); ROUGHNESS = mix(ro, 0.09, pool); SPECULAR = mix(mix(mix(0.16, 0.3, max(churn, wet)), 0.14, kind_.r), 0.34, pool); NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float edge = fwidth(thick); if (depth_view > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; ROUGHNESS = 1.0; EMISSION = depth_look(thick, edge); }      // map editor
}
