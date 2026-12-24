shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Grass and small plants that go along with the camera. Each plant owns a spot in a square; the square is laid out again and again over the land, and the copy nearest to the
// camera is the one drawn. So nothing is made or thrown away while driving. Where the ground is no place for this kind, the plant folds up to nothing.
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/land.gdshaderinc"
uniform sampler2D heights : filter_linear, repeat_disable;
uniform sampler2D splat : filter_linear, repeat_disable;       // normal map: road, mud, snow
uniform sampler2D paths : filter_linear, repeat_disable;       // its side trails
uniform sampler2D surface : filter_linear, repeat_disable;     // big map: kind, trees, road
uniform sampler2D flow : filter_linear, repeat_disable;        // its water
uniform sampler2D bald : filter_linear, repeat_disable;        // 1 where people keep the ground clear
uniform float big = 0.0;
uniform float cells = 1024.0;
uniform float square = 34.0;         // how big the square is
uniform float reach = 16.0;          // and how far from the camera they still stand
uniform int kind = 0;                // 0 grass, 1 fern, 2 flowers, 3 dry bush, 4 reeds, 5 pebbles
uniform vec3 truck = vec3(0.0, -9999.0, 0.0);
uniform vec3 truck_way = vec3(0.0, 0.0, 1.0);
varying float up;
float h_at(vec2 xz) { return textureLod(heights, xz / (cells * 2.0) + 0.5, 0.0).r; }
float is(float k, float want) { return step(abs(k - want), 0.5); }
void vertex() {
	vec4 dice = INSTANCE_CUSTOM; vec2 cam = CAMERA_POSITION_WORLD.xz; vec2 xz = MODEL_MATRIX[3].xz; xz += floor((cam - xz) / square + 0.5) * square; float d = distance(xz, cam);
	vec2 uv = xz / (cells * 2.0) + 0.5; float y = h_at(xz); float e = 1.5; vec3 n = normalize(vec3(h_at(xz - vec2(e, 0)) - h_at(xz + vec2(e, 0)), 2.0 * e, h_at(xz - vec2(0, e)) - h_at(xz + vec2(0, e))));
	float patch_ = textureLod(noise_t, xz * 0.013 + 0.4, 0.0).b; float wide = textureLod(noise_t, xz * 0.0051, 0.0).r; float flat_ = smoothstep(0.76, 0.88, n.y); float many = 0.0; float short_ = 1.0;
	float grass; float wood; float dry; float shore; float road; float stony;
	if (big > 0.5) {
		vec3 s = texelFetch(surface, clamp(ivec2(round(uv * cells - 0.5)), ivec2(0), ivec2(int(cells) - 1)), 0).rgb; float k = floor(s.r * 255.0 + 0.5); road = textureLod(surface, uv, 0.0).b; float water = textureLod(flow, uv, 0.0).a;
		grass = is(k, 0.0); wood = is(k, 1.0) + is(k, 6.0); dry = is(k, 3.0) + is(k, 7.0) * 0.22 + is(k, 4.0) * 0.16; stony = is(k, 8.0) + is(k, 2.0) * 0.5 + is(k, 3.0) * 0.7 + is(k, 7.0) * 0.5; shore = (smoothstep(0.02, 0.10, water) * smoothstep(0.42, 0.30, water) + is(k, 6.0) * 0.5) * (1.0 - is(k, 7.0)) * (1.0 - is(k, 2.0));
		float dryland = smoothstep(0.42, 0.30, water); grass *= dryland; wood *= dryland; dry *= dryland; stony *= dryland;
	} else {
		vec3 s = textureLod(splat, uv, 0.0).rgb; float off = (1.0 - textureLod(paths, uv, 0.0).r) * 4.0; road = max(s.r, smoothstep(2.6, 1.7, off)); float high = smoothstep(150.0, 225.0, y); float ok = (1.0 - smoothstep(0.15, 0.4, s.b)) * step(s.g, 0.012);
		float land = smoothstep(12.05, 12.35, y); grass = ok * land * (1.0 - high * 0.85); wood = ok * land * smoothstep(0.42, 0.58, wide) * (1.0 - high); dry = ok * land * (0.12 + 0.5 * high); stony = ok * land * (0.18 + 0.6 * high + 0.8 * (1.0 - flat_)); shore = ok * smoothstep(11.55, 11.85, y) * smoothstep(12.9, 12.4, y);
	}
	float clear_ = 1.0 - textureLod(bald, uv, 0.0).r; float edge = smoothstep(0.34, 0.12, road); grass *= edge; wood *= edge; dry *= edge; shore *= edge;
	if (kind == 0) { many = (grass + wood * 0.34 + dry * 0.12 + shore * 0.5) * flat_ * (0.42 + 0.85 * patch_); short_ = mix(0.6, 1.15, patch_) * (0.75 + 0.5 * smoothstep(0.02, 0.10, road)); }      // longer along the edge of a road, where nobody drives
	else if (kind == 1) many = wood * flat_ * smoothstep(0.42, 0.72, patch_) * 0.9;
	else if (kind == 2) many = grass * flat_ * smoothstep(0.52, 0.74, patch_) * smoothstep(0.62, 0.45, wide) * 0.85;
	else if (kind == 3) many = dry * smoothstep(0.62, 0.80, n.y) * (0.25 + 0.6 * patch_);
	else if (kind == 4) many = shore * smoothstep(0.35, 0.60, patch_) * 0.95;
	else many = (stony * 0.6 + smoothstep(0.10, 0.30, road) * smoothstep(0.75, 0.42, road) * 0.85 + road * 0.05) * step(0.02, stony + road) * (0.3 + 0.7 * patch_);
	many *= clear_; float size = smoothstep(dice.x, dice.x + 0.16, many) * smoothstep(reach, reach * 0.72, d + dice.y * reach * 0.18);
	vec2 to = xz - truck.xz; float along = dot(to, truck_way.xz); float across = dot(to, vec2(truck_way.z, -truck_way.x)); float under = smoothstep(1.35, 0.95, abs(across)) * smoothstep(2.9, 2.3, abs(along)) * step(abs(y - truck.y), 2.5);      // pressed flat under the truck
	if (kind != 5) short_ *= 1.0 - 0.9 * under;
	up = max(VERTEX.y, 0.0);
	if (size < 0.03) { VERTEX = vec3(xz.x, y - 3.0, xz.y); NORMAL = vec3(0.0, 1.0, 0.0); }
	else {
		float turn = dice.z * 6.283; mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))); float s = size * (0.7 + 0.6 * dice.w); vec3 v = VERTEX * s; v.xz = spin * v.xz; v.y *= short_;
		if (kind != 5) { vec2 w = gust(xz + v.xz * 0.6); v.xz += w * v.y * v.y * (kind == 3 ? 0.06 : 0.30); }
		vec2 foot = xz + v.xz; VERTEX = vec3(foot.x, h_at(foot) + v.y - 0.02, foot.y); vec2 nx = spin * NORMAL.xz; vec3 own = vec3(nx.x, NORMAL.y, nx.y); NORMAL = kind == 5 ? own : normalize(n + own * 0.45);
	}
	VERTEX -= MODEL_MATRIX[3].xyz;      // the engine adds it back
	vec3 tone = land_tone_v(xz); vec3 c = COLOR.rgb; c *= kind == 5 ? vec3(0.8 + 0.4 * dice.w) : tone * (0.84 + 0.32 * dice.w); if (kind == 2 && COLOR.a < 0.5) c = mix(dice.w < 0.36 ? vec3(0.52, 0.36, 0.055) : dice.w < 0.7 ? vec3(0.27, 0.15, 0.40) : vec3(0.46, 0.15, 0.10), c, 0.12);      // blossoms: yellow, violet or red, never white
	COLOR.rgb = c * cloud_shade(xz);
}
void fragment() { ALBEDO = COLOR.rgb; ROUGHNESS = 1.0; if (!FRONT_FACING) { NORMAL = -NORMAL; } }
void light() {      // blades let light through: no side is black
	float d = dot(NORMAL, LIGHT); float thin = kind == 5 ? 0.0 : 0.55; float l = mix(max(d, 0.0), (d * 0.5 + 0.5) * (d * 0.5 + 0.5), thin); DIFFUSE_LIGHT += (l + thin * 0.6 * pow(max(dot(-VIEW, LIGHT), 0.0), 4.0)) * ATTENUATION * LIGHT_COLOR / PI;
}
