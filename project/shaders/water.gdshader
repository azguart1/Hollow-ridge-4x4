shader_type spatial;
render_mode blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
// The lake and the creek. Reads the ground's height, so shallow water is clear, deep water is dark and every shore gets a soft edge.
#include "res://shaders/water_look.gdshaderinc"
uniform sampler2D heights : filter_linear, repeat_disable;
uniform float creek = 0.0;      // 1 for the creek: UV.x across, UV.y along, COLOR = speed, fall, fade at the lake, edge
uniform float raised = 0.0;
uniform float lake = 12.0;
uniform float rain = 0.0;
varying vec3 wp; varying vec3 way;
const float N = 1024.0; const float S = 2.0;
void vertex() {
	way = NORMAL;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (creek > 0.5) { float up = raised * clamp((wp.y - lake) / 0.6, 0.0, 1.0); VERTEX.y += up; wp.y += up; }
}
void fragment() {
	float depth = wp.y - texture(heights, wp.xz / (N * S) + 0.5).r;
	if (depth < -0.25) discard;
	float far = clamp(26.0 / max(-VERTEX.z, 1.0), 0.05, 1.0);
	vec3 n; float foam; float t = TIME;
	float speed = COLOR.r * 3.0 * creek; float fall = COLOR.g * creek;
	if (creek > 0.5) {
		// ripples ride down the creek: two layers that take turns, so they never stretch
		vec2 u = vec2(UV.x * 1.5, UV.y * 0.75); float run = t * (0.5 + speed * 0.7); float e = 0.12;
		vec2 h = slope(u - vec2(0.0, run)) + slope(u * 1.9 - vec2(3.7, run * 1.5)) * 0.7; float s = (0.055 + 0.055 * speed + fall * 0.42) * mix(0.35, 1.0, far);
		vec3 along = normalize(way); vec3 across = vec3(-along.z, 0.0, along.x); n = normalize(vec3(0, 1, 0) - across * h.x * s * 1.5 - along * h.y * s * 1.5);
		float streak = rough(vec2(UV.x * 2.6, UV.y * 0.55 - run * 0.9)); float curl = rough(vec2(UV.x * 1.3 + 9.0, UV.y * 0.9 - run * 0.6));
		foam = smoothstep(0.72 - fall * 0.75 - max(speed - 1.0, 0.0) * 0.13, 0.95 - fall * 0.5, streak * 0.75 + curl * 0.35);
	} else {
		vec2 p = wp.xz * 0.55; vec2 h = slope(p + vec2(t * 0.28, t * 0.17)) + slope(p * 0.31 + vec2(-t * 0.10, t * 0.13)) * 0.8; h *= 0.095 * far * (0.45 + 1.1 * texture(noise_t, wp.xz * 0.0063 + t * 0.002).b);      // calm patches and rippled ones
		n = normalize(vec3(-h.x, 1.0, -h.y)); foam = 0.0;
	}
	if (rain > 0.01) n = rings(n, wp.xz, t, rain * far);
	// the edge: a thin moving line of foam, then clear water, then dark
	float lap = rough(wp.xz * 1.4 + vec2(t * 0.15, -t * 0.1)); float edge = smoothstep(0.16, 0.02, depth + (lap - 0.5) * 0.12) * (0.35 + 0.45 * creek);
	foam = clamp(max(foam, edge * smoothstep(0.35, 0.6, lap + 0.1)), 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0); vec3 col; float al; float ro; water_look(wp.xz, depth, 1.9, f, foam, far, col, al, ro);
	ALBEDO = col; ALPHA = clamp(al * smoothstep(-0.03, 0.09, depth), 0.0, 1.0) * mix(1.0, COLOR.b * smoothstep(1.0, 0.9, COLOR.a), creek); ROUGHNESS = ro; SPECULAR = 0.5;
}
// The sun on the water: a warm, soft path that never glares.
void light() {
	float s = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 220.0); DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI; SPECULAR_LIGHT += min(s, 0.62) * 0.5 * ATTENUATION * LIGHT_COLOR / PI;
}
