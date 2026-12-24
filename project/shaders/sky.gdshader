shader_type sky;
// The sky without its clouds: colour from the horizon up, a warm glow around a low sun, a soft sun, and at night a moon and stars.
// Nothing here moves by itself, so the light it throws on the land is only worked out again when the hour has changed (sky_paint.gd).
uniform vec3 sky_top_color : source_color = vec3(0.24, 0.43, 0.72);
uniform vec3 sky_horizon_color : source_color = vec3(0.7, 0.78, 0.84);
uniform vec3 ground_horizon_color : source_color = vec3(0.7, 0.78, 0.84);
uniform vec3 ground_bottom_color : source_color = vec3(0.35, 0.39, 0.42);
uniform vec3 glow : source_color = vec3(0.0);      // around the sun
uniform vec3 rose : source_color = vec3(0.0);      // the band across from a low sun
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_tint : source_color = vec3(1.0, 0.93, 0.78);
uniform float night = 0.0;
uniform float cover = 0.0;                         // rain clouds, 0 to 1
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
void sky() {
	float up = EYEDIR.y; float near = dot(EYEDIR, sun_dir); float side = dot(normalize(EYEDIR.xz + 0.0001), normalize(sun_dir.xz + 0.0001)) * 0.5 + 0.5;
	vec3 c;
	if (up > 0.0) {
		c = mix(sky_horizon_color, sky_top_color, 1.0 - exp(-up * 3.4)); c = mix(c, sky_top_color * 0.86, smoothstep(0.35, 1.0, up));
		c += glow * (pow(side, 3.0) * exp(-up * 5.5) * 0.75 + pow(max(near, 0.0), 14.0) * 0.5) * (1.0 - cover);
		c = mix(c, rose, (1.0 - side) * (1.0 - side) * exp(-pow((up - 0.13) * 7.5, 2.0)) * 0.55 * step(0.001, rose.r) * (1.0 - cover));
	} else c = mix(ground_horizon_color + glow * pow(side, 3.0) * 0.75 * (1.0 - cover), ground_bottom_color, 1.0 - exp(up * 7.0));
	if (!AT_CUBEMAP_PASS) {
		float disc = smoothstep(0.99955, 0.99975, near); c = mix(c, sun_tint, disc * (1.0 - cover) * (1.0 - night) * smoothstep(-0.02, 0.01, up));
		if (night > 0.01 && up > 0.0) {
			vec3 q = EYEDIR * 170.0; vec3 id = floor(q); float h = hash(id); float d = length(fract(q) - 0.5); c += vec3(0.72, 0.78, 0.9) * step(0.9915, h) * smoothstep(0.42, 0.05, d) * (0.25 + 0.75 * fract(h * 917.0)) * night * (1.0 - cover) * smoothstep(0.02, 0.25, up) * 0.8;
			vec3 m = normalize(cross(sun_dir, vec3(0.0, 1.0, 0.0))); vec2 f = vec2(dot(EYEDIR, m), dot(EYEDIR, cross(m, sun_dir))) * 38.0; float moon = smoothstep(1.0, 0.93, length(f)) * step(0.0, near);
			float spots = smoothstep(0.55, 0.2, length(f - vec2(-0.25, 0.3))) * 0.16 + smoothstep(0.4, 0.15, length(f - vec2(0.35, -0.2))) * 0.13 + smoothstep(0.3, 0.1, length(f - vec2(-0.1, -0.5))) * 0.1;
			c = mix(c, vec3(0.70, 0.72, 0.72) * (1.0 - spots), moon * night * (1.0 - cover)); c += vec3(0.05, 0.065, 0.1) * pow(max(near, 0.0), 40.0) * night * (1.0 - cover);
		}
	}
	COLOR = c;
}
