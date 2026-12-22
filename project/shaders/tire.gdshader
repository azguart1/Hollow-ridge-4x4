shader_type spatial;
render_mode cull_disabled;
// A worn old tire: tread blocks, a bit of dirt, and it gives way where something presses on it.
uniform sampler2D dirt_t : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float lugs = 24.0;
uniform vec2 size = vec2(0.5, 0.3);      // radius, width
uniform float hole = 0.55;
uniform vec3 press_at = vec3(0.0);
uniform vec3 press_way = vec3(0.0, 1.0, 0.0);
uniform float press = 0.0;
varying vec3 wp; varying vec3 lp;
void vertex() {
	lp = VERTEX;
	if (abs(press) > 0.0005) {
		float reach = size.x * 0.85; vec3 d = VERTEX - press_at; float along = dot(d, press_way); vec3 flat_ = d - press_way * along;
		float near = exp(-dot(flat_, flat_) / (reach * reach)); float top = clamp(1.0 + along / (size.x * 1.6), 0.0, 1.0);      // the side it rests on stays put
		VERTEX -= press_way * press * near * top * 1.05;
		VERTEX += flat_ * press * near * top * (1.0 - top) * 2.2;                 // the middle bulges out
		VERTEX.x += sign(VERTEX.x) * press * near * 0.28 * (1.0 - abs(press_way.x));      // and the side walls fold outward
	}
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float r = length(lp.yz) / size.x; float side = lp.x / (size.y * 0.5); float turn = atan(lp.z, lp.y) / 6.2831853;
	float tread = smoothstep(0.955, 0.985, r); float rows = turn * lugs + abs(side) * 0.9;
	float block = smoothstep(0.08, 0.16, abs(fract(rows) - 0.5)) * smoothstep(0.04, 0.12, abs(side)) ;
	float shoulder = smoothstep(0.84, 0.9, r) * (1.0 - tread); float cut = smoothstep(0.1, 0.18, abs(fract(turn * lugs + 0.9) - 0.5));
	vec3 rubber = vec3(0.095, 0.095, 0.1); vec3 c = rubber * mix(1.0, mix(0.35, 1.25, block), tread) * mix(1.0, mix(0.5, 1.15, cut), shoulder);
	float ring = smoothstep(0.01, 0.0, abs(r - mix(hole, 1.0, 0.45)) - 0.006) + smoothstep(0.01, 0.0, abs(r - mix(hole, 1.0, 0.2)) - 0.005); c *= 1.0 + ring * 0.6 * (1.0 - tread);
	vec3 n = normalize(cross(dFdx(wp), dFdy(wp))); float up = abs(n.y);
	vec3 di = texture(dirt_t, wp.xz * 0.5 + wp.y * 0.3).rgb; float dust = smoothstep(0.35, 0.75, di.g + up * 0.25) * 0.55 + 0.2 + (1.0 - block) * tread * 0.3; c = mix(c, di * 0.75, clamp(dust, 0.0, 0.75));
	ALBEDO = c; ROUGHNESS = 0.86; SPECULAR = 0.25; if (!FRONT_FACING) { NORMAL = -NORMAL; ALBEDO *= 0.6; }
}
