shader_type spatial;
// The top of the mud. Its shape is the hard ground, plus how thick the mud is, minus the ruts.
#include "res://shaders/mud_look.gdshaderinc"
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D heights_smooth : filter_linear, repeat_disable;
uniform sampler2D splat : filter_linear, repeat_disable;
uniform sampler2D ruts : filter_linear, repeat_disable;
uniform sampler2D mud_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float full = 0.64;
uniform float wet = 0.0;
const float N = 1024.0; const float S = 2.0;
varying vec3 wp; varying vec2 cell; varying float thick;
float hg(ivec2 i) { return texelFetch(heights, clamp(i, ivec2(0), ivec2(1023)), 0).r; }
float rut(vec2 uv) { return (textureLod(ruts, uv, 0.0).r * 255.0 - 128.0) * 0.005; }
float mud(vec2 xz) { return textureLod(splat, (xz / S + N * 0.5) / N, 0.0).g * full * (1.0 + 0.35 * wet); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; cell = (VERTEX.xz / 0.125 + 2.0) / 132.0;
	vec2 g = wp.xz / S + (N - 1.0) * 0.5; ivec2 i = ivec2(floor(g + 0.0005)); vec2 f = clamp(g - vec2(i), 0.0, 1.0);
	float a = hg(i); float b = hg(i + ivec2(1, 0)); float c = hg(i + ivec2(0, 1)); float d = hg(i + ivec2(1, 1));      // the same two triangles the ground is made of
	float y = f.x + f.y < 1.0 ? a + (b - a) * f.x + (c - a) * f.y : d + (c - d) * (1.0 - f.x) + (b - d) * (1.0 - f.y);
	thick = mud(wp.xz); float k = smoothstep(0.0, 0.06, thick);
	y += thick + max(rut(cell), 0.02 - thick) * k + (mlump(wp.xz) - 0.5) * 0.05 * k - (1.0 - k) * 0.06;
	wp.y = y; VERTEX.y = y;
}
void fragment() {
	vec2 e = vec2(1.0 / 132.0, 0.0); float r = rut(cell); float k = smoothstep(0.0, 0.06, thick);
	vec2 dr = vec2(rut(cell + e.xy) - rut(cell - e.xy), rut(cell + e.yx) - rut(cell - e.yx)) / 0.25; float q = 0.06; float l = mlump(wp.xz);
	vec2 dl = vec2(mlump(wp.xz + vec2(q, 0)) - l, mlump(wp.xz + vec2(0, q)) - l) / q * 0.06;
	vec3 col; float ro; float pool; mud_look(mud_t, wp.xz, thick, -r, wet, col, ro, pool);
	vec3 gn = normalize(cross(dFdy(wp), dFdx(wp))); if (gn.y < 0.0) gn = -gn;
	vec2 g = (wp.xz / S + N * 0.5) / N; vec2 o = vec2(1.0 / N, 0.0);      // the slope of the hill, smoothly
	vec2 slope = vec2(texture(heights_smooth, g + o.xy).r - texture(heights_smooth, g - o.xy).r, texture(heights_smooth, g + o.yx).r - texture(heights_smooth, g - o.yx).r) / (2.0 * S);
	vec3 n = normalize(vec3(-slope.x - (dr.x + dl.x) * k * (1.0 - pool), 1.0, -slope.y - (dr.y + dl.y) * k * (1.0 - pool)));
	ALBEDO = col * mix(1.0, 0.75, smoothstep(0.0, 0.3, -r)); ROUGHNESS = ro; SPECULAR = mix(0.2, 0.3, pool); NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float edge = fwidth(thick); if (depth_view > 0.5) { ALBEDO = vec3(0.0); SPECULAR = 0.0; ROUGHNESS = 1.0; EMISSION = depth_look(thick, edge); }      // map editor
}
