shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
// Dried and wet mud on top of a truck's own paint. It climbs from the bottom up as the truck gets dirtier.
#include "res://shaders/mud_look.gdshaderinc"
uniform mat4 to_truck;
uniform float dirt = 0.0;
uniform float gloss = 0.0;
uniform float wheel = 0.0;
uniform float cake = 0.0;      // mud packed into the tread: it stands out from the tire
varying vec3 p;
varying vec3 pn;
void vertex() {
	p = wheel > 0.5 ? VERTEX : (to_truck * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; pn = wheel > 0.5 ? NORMAL : (to_truck * MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; VERTEX += (eye - VERTEX) * 0.0025 ; if (wheel > 0.5) VERTEX += NORMAL * cake * 0.028 * smoothstep(0.35, 0.6, mlump(p.xy * 6.0 + p.zz * 5.0));      // a hair closer to the camera than the paint, or the two would flicker
}
float tri(vec3 q, vec3 a) { return mlump(q.zy) * a.x + mlump(q.xz) * a.y + mlump(q.xy) * a.z; }
void fragment() {
	vec3 a = pow(abs(normalize(pn)), vec3(3.0)); a /= a.x + a.y + a.z;
	float big = tri(p * 0.9, a); float fine = tri(p * 5.0 + 3.0, a); float dots = tri(p * 11.0, a); float cover;
	if (wheel > 0.5) cover = smoothstep(0.75, 0.35, fine * 0.7 + big * 0.3 + (1.0 - dirt) * 0.7) * 0.93;
	else {
		float reach = mix(-0.35, 1.25, dirt) - (p.z < 0.0 ? 0.12 : 0.0);      // the back gets more
		cover = smoothstep(0.22, -0.3, p.y - reach + (big - 0.5) * 0.55 + (fine - 0.5) * 0.35) * smoothstep(0.0, 0.12, dirt);
		cover = max(cover * (0.93 + 0.07 * fine), smoothstep(0.68, 0.74, dots + (reach - p.y) * 0.12) * smoothstep(0.75, 0.0, p.y - reach) * smoothstep(0.05, 0.3, dirt));
	}
	ALBEDO = mix(vec3(0.27, 0.19, 0.115), vec3(0.115, 0.075, 0.045), max(gloss * 0.8, 1.0 - cover)) * (0.75 + 0.5 * fine); ALPHA = cover * 0.98; ROUGHNESS = mix(0.95, 0.35, gloss); SPECULAR = 0.35;
}
