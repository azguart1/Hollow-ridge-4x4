shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, depth_test_disabled;
// A drawn road: a ribbon that never gets thinner than a few pixels. NORMAL points to the side, UV.x is the side (-1 to 1), UV.y half the width in metres.
uniform float px = 0.001;        // how wide one pixel is at one metre
uniform float least = 3.0;       // half the width in pixels, at least
uniform float hot = 0.0;         // 1 for the road that is being worked on
uniform float thin = 1.0;        // from the driver's seat a line, not a ribbon
uniform float see = 1.0;
varying float half_px;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float far = distance(w, CAMERA_POSITION_WORLD); float half_ = max(UV.y * thin, far * px * (least + hot * 1.5)); half_px = half_ / max(far * px, 0.00001);
	VERTEX += NORMAL * UV.x * half_ * 1.45; VERTEX.y += 0.35 * min(1.0, thin * 1.6) + far * 0.006 * thin;
}
void fragment() {
	float d = abs(UV.x) * 1.45; vec3 edge = mix(vec3(0.03, 0.02, 0.01), vec3(1.0), hot * step(1.22, d));
	ALBEDO = mix(COLOR.rgb, edge, smoothstep(0.98, 1.06, d)); ALPHA = see;
}
