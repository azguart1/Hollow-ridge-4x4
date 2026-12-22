shader_type spatial;
// Bark and cut wood. Vertex colour: red is bare wood, green is moss, blue is shade, alpha 0 is root.
uniform sampler2D bark_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_t : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(1.0);
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	vec3 bark = texture(bark_t, UV).rgb; float f = dot(bark, vec3(0.34));
	vec3 c = bark * tint * 1.15; vec3 wood = texture(wood_t, UV2).rgb;
	float n = texture(moss_t, op.xz * 0.45 + op.yx * 0.3).g;
	float moss = smoothstep(0.35, 0.75, COLOR.g + (n - 0.5) * 1.1);
	c = mix(c, mix(vec3(0.13, 0.17, 0.06), vec3(0.27, 0.31, 0.12), clamp(n * 1.3, 0.0, 1.0)), moss * 0.9);
	c = mix(vec3(0.17, 0.115, 0.075) * (0.6 + f), c, COLOR.a);      // roots and soil are brown on every kind of tree
	c = mix(c, wood, COLOR.r) * COLOR.b;
	ALBEDO = c; ROUGHNESS = 0.95; SPECULAR = 0.15;
	// bumps, from how the picture changes across the screen
	vec3 px = dFdx(VERTEX); vec3 py = dFdy(VERTEX); vec3 r1 = cross(py, NORMAL); vec3 r2 = cross(NORMAL, px); float det = dot(px, r1);
	vec3 g = sign(det) * (dFdx(f) * r1 + dFdy(f) * r2);
	NORMAL = normalize(abs(det) * NORMAL - g * 0.028 * (1.0 - COLOR.r) * clamp(1.0 - length(VERTEX) / 30.0, 0.0, 1.0));
}
