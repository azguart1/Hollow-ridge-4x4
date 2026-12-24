shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Trees. Light goes a little way through the leaves, so the side in the shade stays soft and leaves glow against a low sun.
// What stands between the camera and the truck fades out, so the truck can always be seen in tight woods.
#include "res://shaders/air.gdshaderinc"
uniform float sway = 0.02;
uniform vec3 target = vec3(0.0, -9999.0, 0.0);      // the truck
uniform float snow_at = 240.0;      // metres above the sea where snow starts to lie on the branches
uniform float ghost = 0.0;      // map editor: thin grey trees, so the colours of the mud show through
varying vec3 wp;
varying float leaf;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float h = clamp(VERTEX.y, 0.0, 14.0);      // very tall ones do not swing further
	 leaf = step(0.3, COLOR.a); float design = 1.0 - step(0.95, COLOR.a);
	float r1 = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453); float r2 = fract(r1 * 57.31 + 0.17); float r3 = fract(r1 * 131.7 + 0.61);
	// no two alike: a bit wider or slimmer higher up, and a small lean
	float bend = h * h * 0.0016; VERTEX.xz *= 1.0 + (r2 - 0.5) * 0.30 * leaf * smoothstep(1.0, 8.0, h); VERTEX.xz += (vec2(r1, r3) - 0.5) * bend * 2.4;
	// the whole tree leans with the wind, and the tips of the branches follow late
	if (sway > 0.0) { vec2 g = gust(o.xz); float out_ = length(VERTEX.xz); VERTEX.xz += (g * bend * 1.3 + g.yx * vec2(0.05, -0.05) * out_ * leaf * sin(TIME * 1.7 + VERTEX.y * 1.3 + r1 * 40.0)) * sway * 50.0; VERTEX.y += sin(TIME * 1.4 + r1 * 30.0 + VERTEX.x * 0.9 + VERTEX.z * 1.1) * out_ * leaf * 0.018; }
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 tone = mix(mix(vec3(0.86, 0.98, 1.10), vec3(1.16, 1.02, 0.74), r2), vec3(1.0), 0.35 + 0.4 * design) * (0.78 + 0.42 * r3);
	if (design < 0.5 && COLOR.r > COLOR.g * 0.85 && COLOR.g > COLOR.b * 1.6) tone *= mix(vec3(0.66, 1.0, 0.95), vec3(1.10, 0.86, 0.74), smoothstep(0.25, 0.95, r1));      // trees with leaves: from still green to autumn
	COLOR.rgb *= mix(vec3(0.85 + 0.3 * r3), tone, leaf); COLOR.rgb = mix(COLOR.rgb, vec3(0.56, 0.60, 0.63), smoothstep(snow_at, snow_at + 34.0, o.y + r2 * 16.0) * leaf * smoothstep(0.42, 1.05, NORMAL.y + 0.3 * r1) * 0.70); COLOR.rgb *= cloud_shade(o.xz);
}
void fragment() {
	if (ghost > 0.5 && (IN_SHADOW_PASS || fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) > 0.3)) discard;
	if (!IN_SHADOW_PASS && target.y > -9000.0) {
		vec3 a = CAMERA_POSITION_WORLD; vec3 ab = target - a; float len2 = max(dot(ab, ab), 0.01); float t = dot(wp - a, ab) / len2;
		if (t < 0.96) {
			float d = distance(wp, a + ab * max(t, 0.0)); float keep = smoothstep(1.3, 3.0, d - max(t, 0.0) * 0.9);
			float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
			if (keep < grain * 0.9 + 0.05 && keep < 0.999) discard;
		}
	}
	ALBEDO = mix(COLOR.rgb, vec3(dot(COLOR.rgb, vec3(0.33))), ghost * 0.7); ROUGHNESS = 1.0; if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
void light() {
	float d = dot(NORMAL, LIGHT); float round_ = d * 0.5 + 0.5; float soft = mix(max(d, 0.0), round_ * round_, leaf * 0.85);
	float through = pow(max(dot(-VIEW, LIGHT), 0.0), 4.0) * leaf * 0.55;      // the sun behind the leaves
	DIFFUSE_LIGHT += (soft * mix(1.0, ATTENUATION, LIGHT_IS_DIRECTIONAL ? mix(1.0, 0.82, leaf) : 1.0) + through * ATTENUATION) * LIGHT_COLOR / PI;
}
