shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
// One patch of foam on the water, growing and breaking up. INSTANCE_CUSTOM: age 0 to 1, a number to make each one different.
varying vec2 info;
void vertex() { info = INSTANCE_CUSTOM.xy; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 u = UV * 2.0 - 1.0; float d = length(u); vec2 q = UV * 7.0 + info.y * 90.0; float n = noise(q) * 0.55 + noise(q * 2.3) * 0.45; float k = info.x;
	float web = 1.0 - abs(n - 0.5) * 5.0; float a = max(smoothstep(0.35 + k * 0.4, 0.75 + k * 0.3, n + 0.2), web * 0.8) * smoothstep(1.0, 0.5, d + (n - 0.5) * 0.5);
	ALBEDO = vec3(0.88, 0.92, 0.9); ALPHA = clamp(a, 0.0, 1.0) * 0.62 * (1.0 - k) * smoothstep(0.0, 0.08, k); ROUGHNESS = 0.8; NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
