shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Standing muddy water: brown, you cannot see the bottom, slow ripples and bits floating in it.
uniform sampler2D heights : filter_linear, repeat_disable;
uniform float depth_view = 0.0;      // map editor: see the mud under the water
varying vec3 wp;
uniform float N = 1024.0; const float S = 2.0;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	float depth = wp.y - texture(heights, wp.xz / (N * S) + 0.5).r; if (depth < 0.0) discard;
	vec2 p = wp.xz * 2.4; float t = TIME * 0.35; float e = 0.15; float a = noise(p + t) + noise(p * 1.9 - t * 1.3) * 0.6; float ax = noise(p + vec2(e, 0) + t) + noise((p + vec2(e, 0)) * 1.9 - t * 1.3) * 0.6; float ay = noise(p + vec2(0, e) + t) + noise((p + vec2(0, e)) * 1.9 - t * 1.3) * 0.6;
	vec3 n = normalize(vec3(-(ax - a) * 0.22, 1.0, -(ay - a) * 0.22)); NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float scum = smoothstep(0.62, 0.8, noise(wp.xz * 1.3 + 3.0) * 0.7 + noise(wp.xz * 5.0) * 0.4);
	ALBEDO = mix(mix(vec3(0.25, 0.165, 0.085), vec3(0.15, 0.095, 0.05), smoothstep(0.05, 0.5, depth)), vec3(0.27, 0.21, 0.13), scum * 0.6);
	ROUGHNESS = mix(0.38, 0.75, scum); SPECULAR = 0.22; ALPHA = smoothstep(0.0, 0.07, depth) * mix(0.94, 0.3, depth_view);
}
