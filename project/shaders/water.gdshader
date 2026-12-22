shader_type spatial;
render_mode blend_mix, cull_disabled, shadows_disabled;
uniform float flow = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float w(vec2 p, float t) { return sin(p.x * 0.9 + t) + sin(p.y * 1.3 - t * 1.2) + sin((p.x + p.y) * 2.1 + t * 1.7) * 0.5 + sin((p.x * 1.7 - p.y * 0.8) * 3.0 + t * 2.3) * 0.3; }
void fragment() {
	float t = TIME * 1.1; vec2 p = wp.xz * 0.7; float e = 0.08;
	float a = w(p, t); float s = mix(0.05, 0.12, flow) * clamp(30.0 / max(-VERTEX.z, 1.0), 0.06, 1.0);
	vec3 n = normalize(vec3(-(w(p + vec2(e, 0), t) - a) / e * s, 1.0, -(w(p + vec2(0, e), t) - a) / e * s));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(vec3(0.07, 0.17, 0.18), vec3(0.42, 0.55, 0.62), f); ALPHA = mix(0.72, 0.95, f); ROUGHNESS = 0.08; SPECULAR = 0.6;
}
