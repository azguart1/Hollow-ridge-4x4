shader_type spatial;
render_mode blend_mix, cull_disabled, shadows_disabled, depth_draw_never;
// The lake and the creek. Reads the ground's height, so shallow water is clear, deep water is dark and every shore gets a soft edge.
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
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float rough(vec2 p) { return noise(p) * 0.6 + noise(p * 2.3 + 7.1) * 0.4; }
void fragment() {
	float depth = wp.y - texture(heights, wp.xz / (N * S) + 0.5).r;
	if (depth < -0.25) discard;
	float far = clamp(26.0 / max(-VERTEX.z, 1.0), 0.05, 1.0);
	vec3 n; float foam; float t = TIME;
	float speed = COLOR.r * 3.0 * creek; float fall = COLOR.g * creek;
	if (creek > 0.5) {
		// ripples ride down the creek: two layers that take turns, so they never stretch
		vec2 u = vec2(UV.x * 1.5, UV.y * 0.75); float run = t * (0.5 + speed * 0.7); float e = 0.12;
		vec2 a = u - vec2(0.0, run); vec2 b = u * 1.9 - vec2(3.7, run * 1.5);
		float h0 = rough(a) + rough(b) * 0.6; float hx = rough(a + vec2(e, 0)) + rough(b + vec2(e, 0)) * 0.6; float hy = rough(a + vec2(0, e)) + rough(b + vec2(0, e)) * 0.6;
		float s = (0.05 + 0.05 * speed + fall * 0.5) * mix(0.35, 1.0, far);
		vec3 along = normalize(way);
		vec3 across = vec3(-along.z, 0.0, along.x);
		n = normalize(vec3(0, 1, 0) - across * (hx - h0) / e * s - along * (hy - h0) / e * s);
		float streak = rough(vec2(UV.x * 2.6, UV.y * 0.55 - run * 0.9)); float curl = rough(vec2(UV.x * 1.3 + 9.0, UV.y * 0.9 - run * 0.6));
		foam = smoothstep(0.72 - fall * 0.75 - max(speed - 1.0, 0.0) * 0.13, 0.95 - fall * 0.5, streak * 0.75 + curl * 0.35);
	} else {
		vec2 p = wp.xz * 0.55; float e = 0.1; vec2 m1 = vec2(t * 0.28, t * 0.17); vec2 m2 = vec2(-t * 0.21, t * 0.3); float s = 0.055 * far;
		float a = rough(p + m1) + rough(p * 1.7 + m2) * 0.7; float ax = rough(p + m1 + vec2(e, 0)) + rough(p * 1.7 + m2 + vec2(e, 0)) * 0.7; float ay = rough(p + m1 + vec2(0, e)) + rough(p * 1.7 + m2 + vec2(0, e)) * 0.7;
		n = normalize(vec3(-(ax - a) / e * s, 1.0, -(ay - a) / e * s)); foam = 0.0;
	}
	if (rain > 0.01) {      // rings from raindrops
		vec2 g = wp.xz * 2.2; vec2 id = floor(g); float ph = fract(t * 1.3 + hash(id)); vec2 c = vec2(hash(id + 3.1), hash(id + 5.7)) * 0.5 + 0.25; vec2 o = fract(g) - c; float d = length(o);
		n = normalize(n + vec3(o.x, 0.0, o.y) / max(d, 0.01) * smoothstep(0.05, 0.0, abs(d - ph * 0.4)) * (1.0 - ph) * 0.8 * rain * far);
	}
	// the edge: a thin moving line of foam, then clear water, then dark
	float lap = rough(wp.xz * 1.4 + vec2(t * 0.15, -t * 0.1)); float edge = smoothstep(0.16, 0.02, depth + (lap - 0.5) * 0.12) * (0.35 + 0.45 * creek);
	foam = clamp(max(foam, edge * smoothstep(0.35, 0.6, lap + 0.1)), 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0); float k = smoothstep(0.05, 1.35, depth);
	vec3 body = mix(vec3(0.27, 0.29, 0.19), vec3(0.035, 0.105, 0.105), k);
	ALBEDO = mix(mix(body, vec3(0.2, 0.29, 0.34), f * 0.8), vec3(0.86, 0.9, 0.88), foam * 0.85);
	float al = mix(mix(0.34, 0.93, smoothstep(0.0, 1.1, depth)), 0.95, f);
	ALPHA = clamp(max(al, foam * 0.9) * smoothstep(-0.03, 0.09, depth), 0.0, 1.0) * mix(1.0, COLOR.b * smoothstep(1.0, 0.9, COLOR.a), creek);
	ROUGHNESS = mix(0.07, 0.7, foam); SPECULAR = 0.42;
}
