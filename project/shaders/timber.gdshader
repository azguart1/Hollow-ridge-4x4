shader_type spatial;
// The new logs (tools/stones.py). Colours and switches come from StoneModel.WOOD. Vertex colour: red is bare wood, green is moss, blue is shade, alpha is 0 soil and roots, 0.5 along the grain, 1 sawn end.
uniform sampler2D bark_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_t : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 bark = vec3(1.0);
uniform vec3 wood = vec3(0.5, 0.25, 0.1);
uniform vec3 heart = vec3(0.25, 0.1, 0.03);
uniform float rough = 1.0;      // how deep the bark is
uniform float wide = 1.0;       // how big its furrows are
uniform float peeled = 0.0;     // no bark: smooth wood with long cracks
uniform float char = 0.0;       // burnt: black scales, grey ash on top
uniform float rot = 0.0;
varying vec3 op;
varying vec3 up;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { op = VERTEX; up = normalize(mat3(MODEL_MATRIX) * NORMAL); }
float scales(vec2 p) {      // how far from the cracks between burnt scales
	vec2 i = floor(p); vec2 q = fract(p); float a = 9.0; float b = 9.0;
	for (int x = -1; x < 2; x++) for (int y = -1; y < 2; y++) { vec2 o = vec2(float(x), float(y)); vec2 h = vec2(hash(i + o), hash(i + o + 17.0)) * 0.7 + 0.15; float d = length(o + h - q); if (d < a) { b = a; a = d; } else b = min(b, d); }
	return b - a;
}
void fragment() {
	float third = 0.34; vec3 t = texture(bark_t, UV * vec2(1.0, 1.0) / wide).rgb; float f = dot(t, vec3(third)); float n = texture(moss_t, op.xz * 0.5 + op.yx * 0.33).g; float fine = texture(moss_t, op.zy * 1.7 + op.x).g;
	float air = COLOR.b * 1.25; vec3 c = t * bark; float high = f * rough;
	if (peeled > 0.0) { float line = texture(bark_t, vec2(UV.x * 1.3, UV.y * 0.22)).g; float gap = smoothstep(0.13, 0.07, line); c = mix(heart, wood, smoothstep(0.08, 0.42, line)) * (0.8 + 0.4 * n) * (1.0 - gap * 0.55); high = line * 0.45 - gap * 0.2; }
	if (char > 0.0) { float d = scales(vec2(UV.x * 5.0, UV.y * 7.0)); c = mix(vec3(0.006), vec3(0.055, 0.052, 0.05), smoothstep(0.03, 0.3, d)) * (0.7 + 0.6 * fine); c = mix(c, vec3(0.33, 0.32, 0.31), smoothstep(0.62, 0.95, up.y + (n - 0.42) * 2.2) * 0.6 * smoothstep(0.05, 0.3, d)); high = smoothstep(0.0, 0.35, d) * 0.9; }
	// bare wood: along the grain, or the rings of a sawn end
	float grain = texture(bark_t, vec2(UV2.x * 0.55, UV2.y * 0.16)).g; vec3 plank = mix(heart, wood, smoothstep(0.1, 0.45, grain)) * (0.85 + 0.3 * n);
	float d = length(UV2); float q = d * (1.0 + 0.05 * sin(atan(UV2.y, UV2.x) * 3.0 + 1.0)) + (n - 0.42) * 0.05; float ring = 0.5 + 0.5 * sin(q * 62.0 + sin(q * 23.0) * 2.0); float an = atan(UV2.y, UV2.x); float split = 0.0;
	for (int k = 0; k < 4; k++) { float g = abs(sin((an - float(k) * 1.63 - 0.4 - 0.09 * sin(d * 9.0 + float(k))) * 0.5)) * d; split = max(split, smoothstep(0.022 * (1.05 - d * 0.55), 0.004, g) * step(0.1, d) * step(d, 0.95 - 0.13 * float(k))); }
	vec3 end = mix(heart, wood, smoothstep(0.42, 0.62, q)) * (1.0 - 0.27 * ring) * (0.88 + 0.28 * fine); end *= 1.0 - split * 0.72; end = mix(end, end * 0.6, char);
	float isend = smoothstep(0.7, 0.9, COLOR.a); vec3 bare = mix(plank, end, isend); if (char > 0.0) bare *= 0.35;
	c = mix(c, bare, COLOR.r); high = mix(high, mix(grain * 0.8, -split * 0.5 - ring * 0.12, isend), COLOR.r);
	c = mix(c, c * vec3(0.55, 0.42, 0.33), rot * smoothstep(0.36, 0.5, n));
	vec3 dirt = mix(vec3(0.10, 0.065, 0.04), vec3(0.32, 0.215, 0.13), f * 1.4) * (0.7 + 0.7 * n); c = mix(dirt, c, smoothstep(0.1, 0.4, COLOR.a));
	float moss = smoothstep(0.38, 0.62, COLOR.g + (n - 0.42) * 1.3); c = mix(c, mix(vec3(0.07, 0.105, 0.025), vec3(0.23, 0.29, 0.07), clamp(fine * 1.9 - 0.3, 0.0, 1.0)), moss * 0.95); high = mix(high, fine * 1.2, moss);
	c *= air; vec3 px = dFdx(VERTEX); vec3 py = dFdy(VERTEX); vec3 r1 = cross(py, NORMAL); vec3 r2 = cross(NORMAL, px); float det = dot(px, r1); vec3 g = sign(det) * (dFdx(high) * r1 + dFdy(high) * r2);
	NORMAL = normalize(abs(det) * NORMAL - g * 0.035 * clamp(1.0 - length(VERTEX) / 35.0, 0.0, 1.0)); ALBEDO = c; ROUGHNESS = mix(0.95, 0.8, char); SPECULAR = 0.18; AO = clamp(air, 0.4, 1.0);
}
