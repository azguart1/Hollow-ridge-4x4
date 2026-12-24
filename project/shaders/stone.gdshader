shader_type spatial;
// Rocks: stone seen from three sides, moss where it faces up, pale scuffs on the edges, darker toward the ground.
#include "res://shaders/air.gdshaderinc"
uniform float wet = 0.0;      // rain, 0 to 1
uniform sampler2D stone_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float high = 0.0;      // lifts the snow line. A big map has bare ground high up, so its stones are bare too
varying vec3 wp;
varying vec3 wn;
varying vec3 tone;
varying float low;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * (NORMAL / vec3(dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz), dot(MODEL_MATRIX[1].xyz, MODEL_MATRIX[1].xyz), dot(MODEL_MATRIX[2].xyz, MODEL_MATRIX[2].xyz))));
	vec3 o = MODEL_MATRIX[3].xyz; float h = hash(floor(o.xz * 7.0)); float g = hash(floor(o.zx * 5.0) + 3.0);
	tone = mix(mix(vec3(0.92, 0.9, 0.88), vec3(1.06, 0.98, 0.86), h), vec3(0.84, 0.87, 0.9), g * g) * (0.86 + 0.26 * g);
	tone *= cloud_shade(o.xz);
	low = clamp((wp.y - o.y) * 2.0 + 0.55, 0.0, 1.0);
}
vec3 tri(vec3 p, vec3 a, float s) { return texture(stone_t, p.zy * s).rgb * a.x + texture(stone_t, p.xz * s).rgb * a.y + texture(stone_t, p.xy * s).rgb * a.z; }
void fragment() {
	vec3 n = normalize(wn); vec3 a = pow(abs(n), vec3(5.0)); a /= a.x + a.y + a.z;
	vec3 fine = tri(wp, a, 0.55); vec3 wide = tri(wp + 7.3, a, 0.13);
	float f = dot(fine, vec3(0.34)); float w = dot(wide, vec3(0.34));
	vec3 c = fine * mix(0.72, 1.3, smoothstep(0.25, 0.62, w)) * tone;
	c = mix(c, vec3(0.66, 0.64, 0.59) * (0.6 + f), COLOR.r * 0.45 * smoothstep(0.35, 0.55, f + COLOR.r * 0.15));
	float moss = smoothstep(0.62, 0.95, n.y + (w - 0.45) * 1.5) * smoothstep(0.40, 0.56, w + (f - 0.42) * 0.5) * (1.0 - smoothstep(170.0, 235.0, wp.y));
	c = mix(c, mix(vec3(0.17, 0.21, 0.08), vec3(0.32, 0.35, 0.13), f * 1.6), moss * 0.9);
	c = mix(c, vec3(0.62, 0.67, 0.73), smoothstep(235.0, 262.0, wp.y - high + w * 20.0) * smoothstep(0.55, 0.85, n.y + (f - 0.4) * 0.5));
	float spots = smoothstep(0.60, 0.70, fine.g / max(f, 0.02) * 0.3 + w * 0.75) * smoothstep(-0.2, 0.5, n.y) * (1.0 - moss); c = mix(c, vec3(0.30, 0.30, 0.20) * (0.5 + f), spots * 0.35);      // lichen
	c = mix(c * mix(0.62, 1.0, low), vec3(0.20, 0.14, 0.085) * (0.5 + f), (1.0 - smoothstep(0.0, 0.55, low + (w - 0.4) * 0.5)) * 0.55);      // earth splashed up from below
	c *= 1.0 - 0.34 * wet;
	// small bumps from the same picture, so near rocks do not look like plastic
	float e = 0.02; vec3 t = normalize(cross(n, abs(n.y) < 0.9 ? vec3(0, 1, 0) : vec3(1, 0, 0))); vec3 b = cross(n, t); float near = clamp(1.0 - length(VERTEX) / 45.0, 0.0, 1.0);
	if (near > 0.01) {      // further away nobody sees them, and it saves half the work
	float dx = dot(tri(wp + t * e, a, 0.55), vec3(0.34)) - f; float dy = dot(tri(wp + b * e, a, 0.55), vec3(0.34)) - f;
	n = normalize(n - (t * dx + b * dy) * 2.6 * near * (1.0 - moss * 0.6)); }
	ALBEDO = c; ROUGHNESS = mix(0.93, 0.5, wet); SPECULAR = 0.25; NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
