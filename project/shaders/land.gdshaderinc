// What the ground of both maps and the plants on it share, so grass has the colour of the ground it stands on. Needs air.gdshaderinc.
// Dry gold to deep green over wide ground.
vec3 land_tone(vec2 xz) { float a = texture(noise_t, xz * 0.0029).r; float b = texture(noise_t, xz * 0.0193 + 0.31).g; return mix(vec3(1.22, 1.06, 0.90), vec3(0.96, 1.00, 0.88), smoothstep(0.30, 0.66, a * 0.66 + b * 0.34)) * mix(0.93, 1.10, b); }
vec3 land_tone_v(vec2 xz) { float a = textureLod(noise_t, xz * 0.0029, 0.0).r; float b = textureLod(noise_t, xz * 0.0193 + 0.31, 0.0).g; return mix(vec3(1.22, 1.06, 0.90), vec3(0.96, 1.00, 0.88), smoothstep(0.30, 0.66, a * 0.66 + b * 0.34)) * mix(0.93, 1.10, b); }
// One ground grows over another: the higher bits of the new one come through first. t: how much of the new one there should be.
float over(float t, float under, float top) { return smoothstep(0.32, 0.68, t + (top - under) * 0.42 * (1.0 - abs(t * 2.0 - 1.0))); }
// Small bumps from a picture's height, by how it changes across the screen: no extra pictures needed.
vec3 bumped(vec3 n, vec3 pos, float h, float strong) {
	vec3 px = dFdx(pos); vec3 py = dFdy(pos); vec3 r1 = cross(py, n); vec3 r2 = cross(n, px); float det = dot(px, r1); strong *= smoothstep(0.7, 0.35, max(length(px), length(py)));      // not on the hidden walls between tiles
	if (abs(det) < 1e-9) return n;

	return normalize(abs(det) * n - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * strong);
}
