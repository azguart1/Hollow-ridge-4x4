shader_type spatial;
// Trail posts, tags and arrow boards: everything on them comes from one picture that trail_signs.gd paints at load.
// COLOR.a says how much a part may grow when it is far away, so tags stay readable. UV2 is where a point sits on its own sign.
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 wp;
varying float printed;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; printed = step(0.01, COLOR.a);
	float far = clamp((distance(CAMERA_POSITION_WORLD, wp) - 9.0) / 25.0, 0.0, 1.0);
	if (!IN_SHADOW_PASS) { VERTEX += (cross(vec3(0.0, 1.0, 0.0), NORMAL) * UV2.x + vec3(0.0, UV2.y, 0.0)) * far * COLOR.a; }
}
void fragment() {
	vec4 t = texture(atlas, UV); if (printed > 0.5 && t.a < 0.5) { discard; }
	float grain = 0.9 + 0.1 * sin(wp.y * 70.0 + sin((wp.x + wp.z) * 2.3) * 2.0) * clamp(1.0 - length(VERTEX) / 25.0, 0.0, 1.0);
	ALBEDO = printed > 0.5 ? t.rgb * 0.8 : COLOR.rgb * grain; ROUGHNESS = 0.8; SPECULAR = 0.2; EMISSION = ALBEDO * printed * 0.14;
}
void light() {
	float l = max(dot(NORMAL, LIGHT), 0.0);
	if (LIGHT_IS_DIRECTIONAL) { DIFFUSE_LIGHT += mix(l, dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.45 * printed) * mix(1.0, ATTENUATION, 1.0 - 0.45 * printed) * LIGHT_COLOR / PI; }
	// like a real reflector: light goes back to where it came from, so it shines for whoever has the lamps
	else { DIFFUSE_LIGHT += (l + printed * 2.6 * pow(max(dot(VIEW, LIGHT), 0.0), 20.0)) * min(ATTENUATION * LIGHT_COLOR, vec3(1.3)) / PI; }
}
