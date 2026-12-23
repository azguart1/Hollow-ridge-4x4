shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform float amount = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float layer(vec2 uv, float cols, float rows, float speed) {
	float c = floor(uv.x * cols); float r = hash(vec2(c, cols)); float y = uv.y * rows - TIME * speed * (0.8 + 0.4 * r) + r * 17.0; float n = hash(vec2(c, floor(y)));
	float x = abs(fract(uv.x * cols) - 0.5 - (n - 0.5) * 0.5); float f = 1.0 - fract(y);      // the drop first, its tail above it
	return step(1.0 - 0.55 * amount, n) * smoothstep(0.09, 0.0, x) * smoothstep(0.0, 0.1, f) * smoothstep(0.42, 0.1, f);
}
void fragment() {
	float a = layer(vec2(UV.x, UV.y), 130.0, 3.0, 5.5) + layer(vec2(UV.x + 0.31, UV.y), 210.0, 5.0, 7.5) * 0.7;
	ALBEDO = vec3(0.72, 0.77, 0.82); ALPHA = clamp(a, 0.0, 1.0) * 0.32 * amount * smoothstep(0.0, 0.2, UV.y) * smoothstep(1.0, 0.8, UV.y);
}
