// Shared by everything that stands outside: slow wind, and the shade of clouds that drifts over the land. noise_t is tex/noise.png.
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
// 1 in the sun, a little less under a cloud. Slow and soft, or it would flicker.
float cloud_shade(vec2 xz) { float c = textureLod(noise_t, xz * 0.00115 + TIME * vec2(0.0042, 0.0019), 1.0).r; return mix(0.83, 1.03, smoothstep(0.62, 0.36, c)); }
// How a gust leans things over here, about -1 to 1 in x and z.
vec2 gust(vec2 xz) { float g = textureLod(noise_t, xz * 0.006 - TIME * vec2(0.024, 0.011), 1.0).g; float t = TIME * 1.15 + dot(xz, vec2(0.23, 0.17)); return vec2(0.35 + 0.65 * sin(t), 0.6 * cos(t * 0.83 + xz.x * 0.11)) * (0.35 + 1.1 * g); }
