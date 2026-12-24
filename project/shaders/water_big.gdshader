shader_type spatial;
render_mode blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
// Rivers, lakes and pools of a big map. level: how high the water stands. flow: which way it runs (rg), how fast (b), where there is water (a). Looks like water.gdshader.
#include "res://shaders/water_look.gdshaderinc"
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D level : filter_linear, repeat_disable;
uniform sampler2D flow : filter_linear, repeat_disable;
uniform float cells = 3072.0;
uniform float raised = 0.0;
uniform float rain = 0.0;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec2 uv = wp.xz / (cells * 2.0) + 0.5;
	wp.y = textureLod(level, uv, 0.0).r + raised * min(textureLod(flow, uv, 0.0).b * 3.2, 1.0); VERTEX.y = wp.y;
}
void fragment() {
	vec2 uv = wp.xz / (cells * 2.0) + 0.5; vec4 f4 = texture(flow, uv); float depth = wp.y - texture(heights, uv).r;
	if (f4.a < 0.35 || depth < -0.05) discard;
	float far = clamp(26.0 / max(-VERTEX.z, 1.0), 0.05, 1.0); float t = TIME; float speed = f4.b * 3.19; vec2 way = (f4.rg - 0.502) * 2.0;
	// two layers that run with the water and take turns, so they never stretch
	float ph1 = fract(t * 0.35); float ph2 = fract(t * 0.35 + 0.5); float turn = abs(ph1 * 2.0 - 1.0); vec2 push = way * (0.15 + speed) * 2.6; vec2 p = wp.xz * 0.62; vec2 drift = vec2(t * 0.12, -t * 0.09);
	vec2 a = p - push * ph1 * 0.62 + drift; vec2 b = p - push * ph2 * 0.62 + drift + 5.3; float s = (0.085 + 0.075 * speed) * mix(0.3, 1.0, far);
	float h0 = mix(rough(a), rough(b), turn); vec2 h = (mix(slope(a), slope(b), turn) + slope(wp.xz * 0.17 + drift) * 0.7) * s * (0.55 + 0.9 * texture(noise_t, wp.xz * 0.0063 + t * 0.002).b); vec3 n = normalize(vec3(-h.x, 1.0, -h.y));
	float foam = smoothstep(0.86 - max(speed - 1.2, 0.0) * 0.14, 1.12 - max(speed - 1.2, 0.0) * 0.08, h0 + rough(p * 1.9 - push * ph1) * 0.25) * smoothstep(0.8, 2.0, speed) * 0.75;
	if (rain > 0.01) n = rings(n, wp.xz, t, rain * far);
	float lap = rough(wp.xz * 1.4 + vec2(t * 0.15, -t * 0.1)); float edge = smoothstep(0.16, 0.02, depth + (lap - 0.5) * 0.12) * (0.35 + 0.35 * min(speed, 1.0)); foam = clamp(max(foam, edge * smoothstep(0.35, 0.6, lap + 0.1)), 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0); vec3 col; float al; float ro; water_look(wp.xz, depth, 2.4, f, foam, far, col, al, ro);
	ALBEDO = col; ALPHA = clamp(al * smoothstep(-0.02, 0.10, depth), 0.0, 1.0) * smoothstep(0.35, 0.55, f4.a); ROUGHNESS = ro; SPECULAR = 0.5;
}
// The sun on the water: a warm, soft path that never glares.
void light() {
	float s = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 220.0); DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI; SPECULAR_LIGHT += min(s, 0.62) * 0.5 * ATTENUATION * LIGHT_COLOR / PI;
}
