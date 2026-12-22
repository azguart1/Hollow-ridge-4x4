shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
// Bare, stony soil laid over the grass of a playground. Fades out toward its edge.
uniform sampler2D dirt_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 middle; uniform float radius = 20.0;
varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; }
void fragment() {
	vec3 d = texture(dirt_t, wp.xz * 0.23).rgb; float n = texture(stone_t, wp.xz * 0.035).g; float f = texture(stone_t, wp.xz * 0.3).g;
	float e = length(wp.xz - middle) / radius + (0.42 - n) * 2.2 + (0.42 - f) * 0.5;
	ALBEDO = mix(d * vec3(0.92, 0.88, 0.82), texture(stone_t, wp.xz * 0.4).rgb * vec3(1.25, 1.18, 1.05), smoothstep(0.42, 0.52, n)); ALPHA = 1.0 - smoothstep(0.72, 1.0, e); ROUGHNESS = 0.95; SPECULAR = 0.1;
}
