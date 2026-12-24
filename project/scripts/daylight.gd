class_name Daylight
extends MeshInstance3D
## Light and air by the hour: sun, moon, sky, clouds and the haze far away. main.gd calls show_hour, weather.gd then takes the colour out when it rains.
## This node is the dome the clouds are drawn on. It goes where the camera goes.

# hour colours: top of the sky, horizon, haze, light from the shadows' side. Night, a low sun, day
const TOP := [Color(0.022, 0.034, 0.078), Color(0.20, 0.27, 0.46), Color(0.19, 0.37, 0.62)]
const LOW := [Color(0.060, 0.082, 0.135), Color(0.70, 0.52, 0.45), Color(0.62, 0.71, 0.77)]
const HAZE := [Color(0.036, 0.050, 0.086), Color(0.58, 0.44, 0.40), Color(0.56, 0.655, 0.735)]
const SHADE := [Color(0.23, 0.31, 0.48), Color(0.47, 0.46, 0.60), Color(0.56, 0.63, 0.74)]
const LIT := [Color(0.13, 0.155, 0.215), Color(0.88, 0.63, 0.49), Color(0.85, 0.845, 0.825)]
const DARK := [Color(0.050, 0.065, 0.105), Color(0.46, 0.40, 0.49), Color(0.56, 0.62, 0.69)]
var thick := 1.0                # the haze is a bit thicker early and late: weather.gd multiplies with it
var clouds: ShaderMaterial
var _said := {}

func _init() -> void:
	var s := SphereMesh.new(); s.radius = 100.0; s.height = 200.0; s.radial_segments = 24; s.rings = 12; mesh = s; clouds = ShaderMaterial.new(); clouds.shader = load("res://shaders/clouds.gdshader"); clouds.render_priority = -100; clouds.set_shader_parameter("noise_t", load("res://tex/noise.png")); material_override = clouds
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; process_mode = Node.PROCESS_MODE_ALWAYS; process_priority = 100
func _process(_dt: float) -> void:
	var c := get_viewport().get_camera_3d()
	if c: global_transform = Transform3D(Basis.from_scale(Vector3.ONE * c.far * 0.0088), c.global_position)
static func mix3(a: Array, day: float, gold: float) -> Color: return (a[0] as Color).lerp(a[2], day).lerp(a[1], gold)

func show_hour(hour: float, sun: DirectionalLight3D, sky: SkyPaint, env: Environment) -> void:
	var a := (hour - 6.0) / 12.0 * PI; var up := sin(a); var day := smoothstep(-0.12, 0.3, up); var gold := (1.0 - smoothstep(0.1, 0.52, up)) * smoothstep(-0.2, 0.02, up); var dark := 1.0 - smoothstep(-0.26, -0.05, up)
	if up > -0.03:
		sun.rotation = Vector3(-clampf(asin(clampf(up, 0.05, 1.0)) * 0.72, 0.06, 1.1), lerpf(1.9, -1.2, clampf((hour - 6.0) / 12.0, 0, 1)), 0)
		sun.light_color = Color(1.0, 0.945, 0.85).lerp(Color(1.0, 0.60, 0.34), gold); sun.light_energy = 1.22 * smoothstep(-0.03, 0.22, up)
	else:      # the moon comes up slowly, so nothing jumps when the sun is gone
		sun.rotation = Vector3(-0.62, 0.6, 0); sun.light_color = Color(0.55, 0.68, 0.95); sun.light_energy = 0.34 * smoothstep(-0.03, -0.24, up)
	sky.night = dark; sky.sun_dir = sun.basis.z; sky.sun_tint = Color(0.98, 0.93, 0.80).lerp(Color(1.0, 0.70, 0.42), gold); sky.glow = Color(0.62, 0.30, 0.10) * gold * (1.0 - dark) + Color(0.10, 0.09, 0.06) * day * (1.0 - gold); sky.rose = mix3([Color.BLACK, Color(0.60, 0.42, 0.50), Color.BLACK], 0.0, gold)
	sky.sky_top_color = mix3(TOP, day, gold * 0.8); sky.sky_horizon_color = mix3(LOW, day, gold * 0.85); sky.ground_horizon_color = sky.sky_horizon_color; sky.ground_bottom_color = sky.sky_horizon_color * 0.45; sky.cover = 0.0
	env.fog_light_color = mix3(HAZE, day, gold * 0.85); env.fog_sun_scatter = 0.08 + 0.11 * gold * (1.0 - dark); thick = 0.85 + 0.45 * gold
	env.ambient_light_color = mix3(SHADE, day, gold * 0.75); env.ambient_light_sky_contribution = 0.4; env.ambient_light_energy = lerpf(0.72, 0.90, day)
	Craft.night(1.0 - smoothstep(-0.08, 0.3, up))      # windows and lanterns
	_say("lit", mix3(LIT, day, gold * 0.9)); _say("dark", mix3(DARK, day, gold * 0.9)); _say("sun_dir", sun.basis.z); _say("cover", 0.0)
## Rain clouds: k is how much of the colour is gone.
func grey(k: float, sky: SkyPaint) -> void:
	sky.cover = k; _say("cover", k); var l := sky.sky_horizon_color.get_luminance()
	for q in [["lit", 0.86], ["dark", 0.60]]: _say(q[0], (_said[q[0]] as Color).lerp(Color(0.95, 1.0, 1.06) * l * q[1], k))
func _say(k: String, v) -> void:
	if _said.get(k) != v: _said[k] = v; clouds.set_shader_parameter(k, v)
