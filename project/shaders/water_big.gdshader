shader_type spatial;
render_mode blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
// Rivers, lakes and pools of a big map. level: how high the water stands. flow: which way it runs (rg), how fast (b), where there is water (a). Looks like water.gdshader.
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
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float rough(vec2 p) { return noise(p) * 0.6 + noise(p * 2.3 + 7.1) * 0.4; }
void fragment() {
	vec2 uv = wp.xz / (cells * 2.0) + 0.5; vec4 f4 = texture(flow, uv); float depth = wp.y - texture(heights, uv).r;
	if (f4.a < 0.35 || depth < -0.05) discard;
	float far = clamp(26.0 / max(-VERTEX.z, 1.0), 0.05, 1.0); float t = TIME; float speed = f4.b * 3.19; vec2 way = (f4.rg - 0.502) * 2.0;
	// two layers that run with the water and take turns, so they never stretch
	float ph1 = fract(t * 0.35); float ph2 = fract(t * 0.35 + 0.5); float turn = abs(ph1 * 2.0 - 1.0); vec2 push = way * (0.15 + speed) * 2.6; vec2 p = wp.xz * 0.62; vec2 drift = vec2(t * 0.12, -t * 0.09);
	vec2 a = p - push * ph1 * 0.62 + drift; vec2 b = p - push * ph2 * 0.62 + drift + 5.3; float e = 0.11; float s = (0.055 + 0.05 * speed) * mix(0.3, 1.0, far);
	float h0 = mix(rough(a), rough(b), turn); float hx = mix(rough(a + vec2(e, 0)), rough(b + vec2(e, 0)), turn); float hz = mix(rough(a + vec2(0, e)), rough(b + vec2(0, e)), turn);
	vec3 n = normalize(vec3(-(hx - h0) / e * s, 1.0, -(hz - h0) / e * s));
	float foam = smoothstep(0.86 - max(speed - 1.2, 0.0) * 0.14, 1.12 - max(speed - 1.2, 0.0) * 0.08, h0 + rough(p * 1.9 - push * ph1) * 0.25) * smoothstep(0.8, 2.0, speed) * 0.75;
	if (rain > 0.01) { vec2 g = wp.xz * 2.2; vec2 id = floor(g); float ph = fract(t * 1.3 + hash(id)); vec2 c = vec2(hash(id + 3.1), hash(id + 5.7)) * 0.5 + 0.25; vec2 o = fract(g) - c; float d = length(o); n = normalize(n + vec3(o.x, 0.0, o.y) / max(d, 0.01) * smoothstep(0.05, 0.0, abs(d - ph * 0.4)) * (1.0 - ph) * 0.8 * rain * far); }
	float lap = rough(wp.xz * 1.4 + vec2(t * 0.15, -t * 0.1)); float edge = smoothstep(0.16, 0.02, depth + (lap - 0.5) * 0.12) * (0.35 + 0.35 * min(speed, 1.0)); foam = clamp(max(foam, edge * smoothstep(0.35, 0.6, lap + 0.1)), 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0); float k = smoothstep(0.05, 1.8, depth);
	vec3 body = mix(vec3(0.27, 0.29, 0.19), vec3(0.035, 0.115, 0.125), k); ALBEDO = mix(mix(body, vec3(0.22, 0.32, 0.38), f * 0.8), vec3(0.86, 0.9, 0.88), foam * 0.85);
	float al = mix(mix(0.34, 0.93, smoothstep(0.0, 1.1, depth)), 0.95, f); ALPHA = clamp(max(al, foam * 0.9) * smoothstep(-0.02, 0.10, depth), 0.0, 1.0) * smoothstep(0.35, 0.55, f4.a); ROUGHNESS = mix(0.07, 0.7, foam); SPECULAR = 0.42;
}
