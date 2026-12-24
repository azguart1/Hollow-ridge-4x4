class_name Weather
extends Node3D
## Rain: streaks around the camera, a darker sky, shiny ground, and mud that gets deeper and more slippery.
## Useful from outside: rain(0 to 1), wetness. The host can set it for a group; every PC eases to it by itself.

var world: World
var rules: Dictionary
var falling := 0.0              # how hard it rains now, 0 to 1
var wetness := 0.0              # how wet the ground is. It follows the rain slowly
var _want := 0.0
var _streaks: MeshInstance3D
var _mat: ShaderMaterial
var _snd: AudioStreamPlayer
var _shown := -1.0

func setup(w: World, r: Dictionary) -> void: world = w; rules = r
func _ready() -> void:
	# two tubes around the camera with falling streaks drawn on them: no particles, so it costs next to nothing
	_mat = ShaderMaterial.new(); _mat.shader = load("res://shaders/rain.gdshader"); _streaks = MeshInstance3D.new(); var am := ArrayMesh.new()
	for r in [2.2, 5.5]:
		var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = r * 3.0; c.radial_segments = 20; c.rings = 0; c.cap_top = false; c.cap_bottom = false
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, c.get_mesh_arrays()); am.surface_set_material(am.get_surface_count() - 1, _mat)
	_streaks.mesh = am; _streaks.visible = false; _streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _streaks.extra_cull_margin = 50.0; add_child(_streaks)
	_snd = AudioStreamPlayer.new(); _snd.stream = SoundBank.loop("outside", "rain"); _snd.volume_db = -60.0; _snd.bus = SoundBank.bus("Outside"); add_child(_snd)
## Make it rain, 0 to 1. `now` skips the slow change, for tests and for joining a game where it already rains.
func rain(amount: float, now := false) -> void:
	_want = clampf(amount, 0.0, 1.0)
	if now: falling = _want; wetness = _want; _show()
func _process(dt: float) -> void:
	if falling != _want or wetness != _want:
		falling = move_toward(falling, _want, dt / 8.0); wetness = move_toward(wetness, _want, dt / float(rules.wet_secs if _want > wetness else rules.dry_secs)); _show()
	if _streaks.visible:
		var c := get_viewport().get_camera_3d()
		if c: _streaks.global_position = c.global_position; _snd.volume_db = lerpf(-34.0, -15.0, falling)
func _show() -> void:
	world.mud.wetness = wetness; _streaks.visible = falling > 0.01; _mat.set_shader_parameter("amount", falling)
	if _streaks.visible != _snd.playing:
		if _streaks.visible: _snd.play()
		else: _snd.stop()
	if absf(wetness - _shown) > 0.004 or wetness == _want:
		_shown = wetness; world.mud.show_wet()
		for m in world.mats + [RockModel.mat()]: m.set_shader_parameter("wet", wetness)
	for m in world.river.mats: m.set_shader_parameter("rain", falling)
## Called right after the daylight is set each frame: clouds take the color and the shadows out.
func dim(sun: DirectionalLight3D, sky: SkyPaint, env: Environment) -> void:
	env.fog_density = lerpf(world.fog * world.obstacles.main.day.thick, 0.0032, falling); sun.light_specular = 1.0 - 0.9 * falling
	if falling <= 0.0: return
	var k := falling * 0.85
	for q in ["sky_top_color", "sky_horizon_color", "ground_horizon_color"]:
		var c: Color = sky.get(q); var g := c.get_luminance() * 0.62; sky.set(q, c.lerp(Color(g * 0.94, g, g * 1.07), k))
	var f := env.fog_light_color; var l := f.get_luminance() * 0.62; env.fog_light_color = f.lerp(Color(l * 0.94, l, l * 1.07), k); sun.light_energy *= 1.0 - 0.72 * k; env.ambient_light_energy *= 1.0 - 0.12 * k; world.obstacles.main.day.grey(k, sky)
