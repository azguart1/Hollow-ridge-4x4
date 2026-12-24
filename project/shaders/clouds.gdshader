shader_type spatial;
render_mode unshaded, blend_mix, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
// Clouds on a dome around the camera: two looks at one noise picture, and a third toward the sun for their lit side. Cheap, and they drift without waking the sky.
#include "res://shaders/air.gdshaderinc"
uniform vec3 lit : source_color = vec3(0.86, 0.85, 0.83);
uniform vec3 dark : source_color = vec3(0.58, 0.63, 0.70);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float cover = 0.0;      // rain, 0 to 1
uniform float much = 1.0;
varying vec3 way;
void vertex() { way = VERTEX; }
float puff(vec2 u, float t) { float a = texture(noise_t, u + vec2(t, t * 0.45)).r; vec4 b = texture(noise_t, u * 2.7 + vec2(t * 1.6, 0.3 - t * 0.5)); float c = texture(noise_t, u * 7.3 - vec2(t * 2.2, 0.17)).b; return a * 0.60 + b.g * 0.20 + b.a * 0.10 + c * 0.10; }
void fragment() {
	vec3 d = normalize(way); if (d.y < 0.015) discard;
	vec2 u = d.xz / (d.y + 0.16) * 0.155; float t = TIME * 0.0011; float n = puff(u, t); float edge = mix(0.555, 0.24, cover);
	float a = smoothstep(edge, edge + 0.095, n); float toward = puff(u + normalize(sun_dir.xz + 0.001) * 0.022 * (1.15 - sun_dir.y), t);
	float thick = smoothstep(edge, edge + 0.32, n); float l = clamp(0.62 + (n - toward) * 3.6 - thick * 0.34, 0.0, 1.0); l += pow(max(dot(d, sun_dir), 0.0), 6.0) * (1.0 - thick) * 0.45 * (1.0 - cover);
	ALBEDO = mix(dark, lit, clamp(l, 0.0, 1.0)); ALPHA = a * mix(0.86 * much, 0.96, cover) * smoothstep(0.03, 0.24, d.y);
}
