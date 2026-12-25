shader_type spatial;
// A pack of leaf springs that really bends. UV.x says how far along it a point lies, -1 at the front eye, 1 at the shackle; VERTEX holds its place across the pack.
render_mode diffuse_burley, specular_schlick_ggx;
uniform float arch = 0.12;      // how high the eyes stand over the middle
uniform float chord = 1.2;      // from eye to eye
uniform float roll = 0.0;       // the axle's lean: the middle turns with it, the eyes do not
uniform float wrap = 0.0;       // the axle turning the middle, when it pulls hard
uniform float tip = 0.0;        // the shackle end lies this much higher
uniform float across = 0.0;     // the eyes lie this much further out than the middle
uniform vec3 steel : source_color = vec3(0.075, 0.078, 0.085);
void vertex() {
	float u = UV.x; float m = 1.0 - u * u; float up = max(u, 0.0);
	float c = cos(roll * m), s = sin(roll * m);
	vec2 q = vec2(VERTEX.x * c - VERTEX.y * s, VERTEX.x * s + VERTEX.y * c);
	float slope = (2.0 * arch * u + 2.0 * tip * up) / (chord * 0.5) - wrap * (1.0 - 3.0 * u * u);
	float a = atan(slope), ca = cos(a), sa = sin(a);
	float along = VERTEX.z;
	VERTEX = vec3(q.x + across * u * u, arch * u * u + tip * up * up - wrap * u * m * chord * 0.5 + q.y * ca + along * sa, u * chord * 0.5 - q.y * sa + along * ca);
	vec3 n = vec3(NORMAL.x * c - NORMAL.y * s, NORMAL.x * s + NORMAL.y * c, NORMAL.z);
	NORMAL = normalize(vec3(n.x, n.y * ca + n.z * sa, -n.y * sa + n.z * ca));
}
void fragment() { ALBEDO = steel * (0.8 + 0.4 * UV.y); ROUGHNESS = 0.5; METALLIC = 0.45; SPECULAR = 0.5; }
