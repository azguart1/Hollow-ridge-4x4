shader_type spatial;
// Everything built by craft.gd: planks, logs, stone, iron, cloth, lamps, all in one material. Vertex colour is the paint, its alpha how clean it is (0 is down in the dirt).
// UV is metres, V along the grain. UV2.x says what it is made of (the K_ numbers in craft.gd), UV2.y how worn it is.
uniform sampler2D bark_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float glow = 0.0;      // 0 by day, 1 at night
varying float up;
varying flat float kind;
varying flat float wear;
void vertex() {
	kind = floor(UV2.x + 0.5); wear = UV2.y; up = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
	if (kind == 10.0) { float t = TIME * 3.3 + MODEL_MATRIX[3].x; VERTEX.z += sin(t + UV.x * 5.5) * UV.x * 0.11; VERTEX.y += sin(t * 0.7 + UV.x * 3.0) * UV.x * 0.03; }
}
void fragment() {
	vec3 raw = pow(COLOR.rgb, vec3(1.45)); vec3 paint = raw; paint = mix(vec3(dot(paint, vec3(0.333))), paint, 0.86) * 1.04; bool wood = kind == 1.0; bool bark = kind == 2.0;
	vec2 g = wood ? vec2(UV.x * 1.7, UV.y * 0.22) : bark ? vec2(UV.x * 0.9, UV.y * 0.5) : UV * 0.6;
	vec3 b = texture(bark_t, g).rgb; vec3 s = texture(stone_t, UV * (kind == 3.0 ? 0.8 : 0.45)).rgb; float f = dot(b, vec3(0.34)); float n = dot(s, vec3(0.34)); float big = dot(texture(stone_t, UV * 0.11 + 0.37).rgb, vec3(0.34));
	f /= 0.284; n /= 0.41; big /= 0.41;      // now all three are 1 on average, and calmer far away so nothing flickers
	float calm = smoothstep(14.0, 90.0, length(VERTEX)); f = mix(f, 1.0, calm * 0.85); n = mix(n, 1.0, calm * 0.7);
	float blot = smoothstep(0.7, 1.35, big); vec3 c = paint; float rough = 0.85; float metal = 0.0; float shine = 0.3; vec3 light = vec3(0.0); vec3 rot = vec3(0.22, 0.17, 0.125);
	float mossy = smoothstep(0.95, 1.35, wear + (big - 1.0) * 0.8 + (n - 1.0) * 0.2) * 0.85; vec3 green = vec3(0.155, 0.19, 0.08) * (0.45 + 0.55 * n);
	if (wood) {
		c = paint * 1.3 * (0.58 + 0.42 * f) * mix(0.86, 1.12, blot); c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.06, 1.03, 0.98), wear * 0.5); c = mix(c, green, mossy * smoothstep(0.35, 0.9, up)); rough = 0.93; shine = 0.18;
	} else if (bark) { c = paint * (0.3 + 0.7 * f); c = mix(c, green, mossy * smoothstep(0.2, 0.9, up)); rough = 0.96; shine = 0.12;
	} else if (kind == 3.0) { c = paint * 1.3 * (0.4 + 0.6 * n) * mix(0.84, 1.14, blot); c = mix(c, green, mossy * smoothstep(0.3, 0.9, up)); rough = 0.94; shine = 0.2;
	} else if (kind == 4.0) {      // iron and zinc: streaks of rust where it is worn
		float rust = smoothstep(0.85, 1.2, wear + (n - 1.0) * 0.55 + (big - 1.0) * 0.6); c = paint * mix(0.86, 1.1, blot); c = mix(c, vec3(0.3, 0.15, 0.08) * (0.5 + 0.5 * f), rust); metal = mix(0.32, 0.0, rust); rough = mix(0.5, 0.92, rust);
	} else if (kind == 5.0 || kind == 10.0) { c = paint * (0.75 + 0.25 * n) * mix(1.0, mix(0.68, 1.08, blot), wear); rough = 0.97; shine = 0.1; if (kind == 10.0) light = paint * 0.12;
	} else if (kind == 6.0) { float on = max(glow, wear); c = mix(vec3(0.03, 0.04, 0.05), raw * 0.5, on); light = raw * 1.6 * on; rough = 0.2; shine = 0.6;
	} else if (kind == 7.0) { c = paint; rough = 0.08; metal = 0.35; shine = 0.7;
	} else if (kind == 8.0) { c = texture(wood_t, UV).rgb * paint * 1.5; rough = 0.95; shine = 0.1;
	} else if (kind == 9.0) { rough = 0.95; shine = 0.15;
	} else {      // paint: it flakes off where it is worn
		float bare = smoothstep(1.0, 1.06, wear + (n - 1.0) * 0.4 + (f - 1.0) * 0.12 + (big - 1.0) * 0.35); c = paint * mix(0.9, 1.07, blot); c = mix(c, rot * (0.5 + 0.5 * f), bare); rough = mix(0.5, 0.95, bare);
	}
	float low = kind == 6.0 || kind == 7.0 ? 0.0 : 1.0 - COLOR.a; c = mix(c, vec3(0.265, 0.21, 0.15) * (0.5 + 0.5 * n), low * smoothstep(0.35, 1.0, n * 0.6 + low * 0.6) * (kind == 3.0 ? 0.4 : 0.8));
	ALBEDO = c; ROUGHNESS = rough; METALLIC = metal; SPECULAR = shine; EMISSION = light;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
