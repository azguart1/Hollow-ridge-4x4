shader_type spatial;
// The new rocks (tools/stones.py). One shader for every kind of stone: colours and switches come from StoneModel.STONE. The colours come in already turned to light values. Vertex colour: red is a worn edge, green is open sky, blue is a cover (snow, moss, rust), alpha tells the pieces apart.
uniform sampler2D stone_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 deep = vec3(0.1);
uniform vec3 body = vec3(0.25);
uniform vec3 pale = vec3(0.45);
uniform vec3 cover = vec3(0.8);
uniform float speck = 0.0;      // salt and pepper of granite
uniform float bands = 0.0;      // layers of sandstone and slate
uniform float band_high = 0.16;
uniform float slant = 0.0;      // layers that lie at an angle
uniform float streaks = 0.0;    // dark water marks down the sides
uniform float cracks = 0.5;
uniform float moss = 0.2;
uniform float snow = 0.0;
uniform float wet = 0.0;
uniform float pits = 0.0;
varying vec3 op;
varying vec3 on;
varying vec3 wn;
varying float tone;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() {
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)); vec3 o = MODEL_MATRIX[3].xyz; float h = hash(floor(o.xz * 7.0));
	op = VERTEX * s + vec3(h * 9.0, 0.0, h * 5.0); on = normalize(NORMAL / s); wn = normalize(mat3(MODEL_MATRIX) * (NORMAL / (s * s))); tone = (COLOR.a - 0.5) * 0.3 + (h - 0.5) * 0.12;
}
vec3 tri(vec3 p, vec3 a, float s) { return texture(stone_t, p.zy * s).rgb * a.x + texture(stone_t, p.xz * s).rgb * a.y + texture(stone_t, p.xy * s).rgb * a.z; }
void fragment() {
	vec3 n = normalize(on); vec3 up = normalize(wn); vec3 a = pow(abs(n), vec3(5.0)); a /= a.x + a.y + a.z; vec3 third = vec3(0.34);
	float f = dot(tri(op, a, 0.6), third); float w = dot(tri(op + 3.7, a, 0.17), third); float s = dot(tri(op + 1.3, a, 1.9), third);
	float near = clamp(1.0 - length(VERTEX) / 40.0, 0.0, 1.0); s = mix(0.41, s, near); float high = f * 0.9 + s * 0.2;
	float r = dot(tri(op + 9.1, a, 0.12), third); float r2 = dot(tri(op + 5.2, a, 0.3), third);
	float t = clamp((f - 0.40) * 1.5 + (w - 0.41) * 2.2 + 0.5 + tone, 0.0, 1.0); vec3 c = mix(deep, body, smoothstep(0.0, 0.55, t)); c = mix(c, pale, smoothstep(0.5, 1.0, t));
	// layers
	if (bands > 0.0) {
		float y = (op.y + (op.x * 0.8 + op.z * 0.5) * slant + 0.022 * sin(op.x * 2.1 + 1.4 * sin(op.z * 1.6)) + 0.014 * sin(op.z * 4.3 + op.x * 2.7) + (f - 0.41) * 0.05) / band_high; float i = floor(y); float q = fract(y); float side = 1.0 - smoothstep(0.75, 0.97, abs(n.y));
		float k = mix(hash(vec2(i, 3.0)), hash(vec2(i + 1.0, 3.0)), smoothstep(0.86, 1.0, q)); float thin = hash(vec2(floor(y * 4.0), 7.0));
		c *= 1.0 + bands * ((k - 0.5) * 0.75 + (thin - 0.5) * 0.22 * near) * mix(0.35, 1.0, side); float line = smoothstep(0.10, 0.0, abs(q - 0.93)) * side * bands; c *= 1.0 - line * 0.5; high -= line * 0.45; high += (thin - 0.5) * 0.12 * bands * side * near;
	}
	// grains
	float g1 = hash(floor(op.zy * 130.0) * a.x + floor(op.xz * 130.0) * a.y + floor(op.xy * 130.0) * a.z); float grain = speck * clamp(1.0 - length(VERTEX) / 11.0, 0.0, 1.0);
	c *= 1.0 + grain * ((g1 > 0.88 ? -0.34 : 0.0) + (g1 < 0.1 ? 0.22 : 0.0)); c = mix(c, c * (0.75 + s * 0.65), 0.7);
	// thin cracks wander over it
	float cr = max(smoothstep(0.0025, 0.0005, abs(r - 0.405)), smoothstep(0.0045, 0.001, abs(r2 - 0.43)) * 0.35) * cracks * smoothstep(0.36, 0.44, w); c *= 1.0 - cr * 0.5; high -= cr * 0.5;
	float pit = pits * smoothstep(0.33, 0.27, s) ; c *= 1.0 - pit * 0.45; high -= pit * 0.3;
	c = mix(c, deep * 0.55, streaks * smoothstep(0.40, 0.50, dot(texture(stone_t, vec2(op.x * a.z + op.z * a.x, op.y * 0.12) * 0.4).rgb, third)) * (1.0 - abs(n.y)) * 0.75);
	// worn edges, dirt in the corners
	c = mix(c, mix(pale, vec3(dot(pale, third)), 0.25) * (0.75 + f * 0.75), COLOR.r * smoothstep(0.24, 0.42, f * 1.3 + s * 0.3 - 0.12) * 0.5);
	float air = COLOR.g; c *= mix(vec3(0.30, 0.28, 0.27), vec3(1.0), smoothstep(0.0, 0.9, air));
	// what grows or lies on it
	float m = moss * smoothstep(0.55, 0.92, up.y + (w - 0.41) * 2.4 + (f - 0.41) * 0.9 + (0.75 - air) * 0.35 + (moss - 0.5) * 0.9); vec3 green = mix(vec3(0.07, 0.105, 0.025), vec3(0.23, 0.29, 0.07), clamp(s * 1.9 - 0.3, 0.0, 1.0)); c = mix(c, green * (0.45 + 0.55 * air), clamp(m * 1.5, 0.0, 1.0)); high = mix(high, s * 1.3, clamp(m * 1.5, 0.0, 1.0));
	float sn = snow * smoothstep(0.62, 0.8, up.y + (f - 0.41) * 0.8 + (w - 0.41)); float co = max(smoothstep(0.35, 0.6, COLOR.b + (f - 0.41) * 0.8), sn); c = mix(c, cover * mix(0.86 + 0.25 * s, 0.25 + 1.6 * s * (0.4 + w * 1.3), moss) * mix(0.55, 1.0, air), co); high = mix(high, f * 0.35 + s * 0.4, co);
	c *= 1.0 - wet * 0.42 * (1.0 - co); 
	// bumps, from how all of that changes across the screen
	vec3 px = dFdx(VERTEX); vec3 py = dFdy(VERTEX); vec3 r1 = cross(py, NORMAL); vec3 r3 = cross(NORMAL, px); float det = dot(px, r1); vec3 g = sign(det) * (dFdx(high) * r1 + dFdy(high) * r3);
	NORMAL = normalize(abs(det) * NORMAL - g * 0.022 * near); ALBEDO = c; ROUGHNESS = mix(0.94, 0.28 + 0.3 * s, wet * (1.0 - m)); SPECULAR = mix(0.22, 0.5, wet); AO = mix(0.5, 1.0, air); AO_LIGHT_AFFECT = 0.25;
}
