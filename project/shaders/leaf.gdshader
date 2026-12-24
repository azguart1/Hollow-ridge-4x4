shader_type spatial;
render_mode cull_disabled, specular_disabled;
// The tufts of grass that have a place of their own on the map. Same colour as the ground they stand on and the plants around the camera (plants.gdshader).
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/land.gdshaderinc"
uniform float sway = 0.02;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float h = max(VERTEX.y, 0.0); VERTEX.xz += gust(o.xz + VERTEX.xz * 0.6) * h * h * sway * 0.22;
	COLOR.rgb *= land_tone_v(o.xz) * cloud_shade(o.xz) * (0.84 + 0.32 * fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453)); NORMAL = normalize(vec3(VERTEX.x * 0.5, 1.0, VERTEX.z * 0.5));
}
void fragment() { ALBEDO = COLOR.rgb; ROUGHNESS = 1.0; if (!FRONT_FACING) { NORMAL = -NORMAL; } }
void light() { float d = dot(NORMAL, LIGHT); DIFFUSE_LIGHT += (mix(max(d, 0.0), (d * 0.5 + 0.5) * (d * 0.5 + 0.5), 0.55) + 0.33 * pow(max(dot(-VIEW, LIGHT), 0.0), 4.0)) * ATTENUATION * LIGHT_COLOR / PI; }
