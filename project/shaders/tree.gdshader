shader_type spatial;
render_mode cull_disabled;
// Trees. The same look as leaf.gdshader, but what stands between the camera and the truck fades out, so the truck can always be seen in tight woods.
uniform float sway = 0.02;
uniform vec3 target = vec3(0.0, -9999.0, 0.0);      // the truck
uniform float ghost = 0.0;      // map editor: thin grey trees, so the colours of the mud show through
varying vec3 wp;
void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	VERTEX.x += sin(TIME * 1.3 + o.x * 0.21 + o.z * 0.17) * sway * h * h * 0.1;
	VERTEX.z += cos(TIME * 1.1 + o.x * 0.13) * sway * h * h * 0.07;
	COLOR.rgb *= 0.82 + 0.36 * fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
	ALBEDO = mix(COLOR.rgb, vec3(dot(COLOR.rgb, vec3(0.33))), ghost * 0.7); ROUGHNESS = 0.95; SPECULAR = 0.1; if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
