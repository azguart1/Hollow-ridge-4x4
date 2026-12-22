shader_type spatial;
render_mode cull_disabled;
uniform float sway = 0.02;
uniform float fade = 0.0;
void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	VERTEX.x += sin(TIME * 1.3 + o.x * 0.21 + o.z * 0.17) * sway * h * h * 0.1;
	VERTEX.z += cos(TIME * 1.1 + o.x * 0.13) * sway * h * h * 0.07;
	COLOR.rgb *= 0.82 + 0.36 * fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
}
void fragment() { ALBEDO = COLOR.rgb; ROUGHNESS = 0.95; SPECULAR = 0.1; if (!FRONT_FACING) { NORMAL = -NORMAL; } BACKLIGHT = vec3(fade); }
