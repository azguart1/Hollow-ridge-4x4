shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float push = 0.0;
varying float up;
void vertex() { float t = TIME * 7.0; up = UV.y; VERTEX.y *= 0.9 + 0.08 * sin(t + UV.x * 9.0) + 0.05 * sin(t * 1.7 - UV.x * 15.0); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 q = vec2(UV.x * 22.0, UV.y * 5.0 - TIME * 3.5); float n = noise(q) * 0.6 + noise(q * 2.1) * 0.4; float crest = smoothstep(0.5, 0.0, abs(UV.y - 0.5)); float f = smoothstep(0.62 - crest * 0.3, 0.85 - crest * 0.25, n + push * 0.12);
	float ends = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x) * smoothstep(1.0, 0.7, UV.y) * smoothstep(0.0, 0.2, UV.y);
	ALBEDO = mix(vec3(0.22, 0.3, 0.27), vec3(0.88, 0.92, 0.9), f); ALPHA = mix(0.5, 0.92, f) * ends * smoothstep(0.03, 0.25, push); ROUGHNESS = mix(0.1, 0.8, f); SPECULAR = 0.5;
}
