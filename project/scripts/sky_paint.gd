class_name SkyPaint
extends ShaderMaterial
## The sky's colours. Set them as often as you like: they go to the graphics card only when they really changed, because every change makes it work out the light from the sky again.
const NAMES := ["sky_top_color", "sky_horizon_color", "ground_horizon_color", "ground_bottom_color", "glow", "rose", "sun_tint", "sun_dir", "night", "cover"]
var sky_top_color := Color.BLACK: set = _a
var sky_horizon_color := Color.BLACK: set = _b
var ground_horizon_color := Color.BLACK: set = _c
var ground_bottom_color := Color.BLACK
var glow := Color.BLACK
var rose := Color.BLACK
var sun_tint := Color.WHITE
var sun_dir := Vector3.UP
var night := 0.0
var cover := 0.0
var _sent := {}
var _waits := false
func _init() -> void: shader = load("res://shaders/sky.gdshader")
func _a(c: Color) -> void: sky_top_color = c; _soon()
func _b(c: Color) -> void: sky_horizon_color = c; _soon()
func _c(c: Color) -> void: ground_horizon_color = c; _soon()
func _soon() -> void:
	if not _waits: _waits = true; _send.call_deferred()
func _send() -> void:
	_waits = false; var far := _sent.is_empty()
	for k in NAMES: far = far or _off(get(k), _sent[k]) > 0.006
	if far: for k in NAMES: _sent[k] = get(k); set_shader_parameter(k, get(k))
static func _off(a, b) -> float:
	if a is Color: return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))
	return a.distance_to(b) if a is Vector3 else absf(a - b)
