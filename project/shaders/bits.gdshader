shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Clods, spray, drips and steam: soft or ragged blobs that face the camera.
uniform vec4 tint : source_color = vec4(1.0);
uniform float ragged = 0.0;
uniform float cloud = 0.0;      // 1 for dust: comes slowly, goes slowly
uniform float slick = 0.0;      // wet mud shines a little
varying float seed; varying float age;
void vertex() {
	seed = fract(sin(dot(MODEL_MATRIX[0].xyz, vec3(12.9, 78.2, 37.7)) + float(INSTANCE_ID) * 1.37) * 437.58); age = INSTANCE_CUSTOM.y;
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)); float r = float(INSTANCE_ID) * 2.4; vec2 v = mat2(vec2(cos(r), sin(r)), vec2(-sin(r), cos(r))) * VERTEX.xy;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s.x, INV_VIEW_MATRIX[1] * s.y, INV_VIEW_MATRIX[2] * s.z, MODEL_MATRIX[3]); MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX); VERTEX = vec3(v, 0.0); NORMAL = vec3(0.0, 0.0, 1.0);
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 u = UV * 2.0 - 1.0; float d = length(u); float n = noise(UV * 5.0 + seed * 40.0) * 0.65 + noise(UV * 11.0 + seed * 71.0) * 0.35;
	float a = mix(smoothstep(1.0, 0.1, d), smoothstep(0.42, 0.55, (1.0 - d) * 0.75 + n * 0.5), ragged); float round_ = sqrt(max(1.0 - d * d, 0.0));
	ALBEDO = tint.rgb * (0.8 + 0.4 * n) * mix(1.14, 0.80, UV.y); ALPHA = a * tint.a * mix(smoothstep(1.0, 0.65, age), smoothstep(0.0, 0.14, age) * (1.0 - age) * (1.0 - age * 0.4), cloud); ROUGHNESS = mix(1.0, 0.42, slick); SPECULAR = 0.35 * slick;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(u.x, -u.y, 0.0) * 0.7 + vec3(0.0, 0.0, 0.25 + 0.5 * round_));      // round, not flat: light on top, darker below
}
