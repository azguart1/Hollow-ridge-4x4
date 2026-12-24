class_name RoadFly
extends RefCounted
## Flying around the big map while drawing on it, with the same hands as in the map editor of the small map: W A S D, the right mouse button looks around, Space and C go up and down, Shift is fast.
## The world looks as it does while driving. The other way to see it, the map from above, is in road_editor.gd.
const REACH := 900.0             # points and names further away than this stay out of the picture
const DOTS := 220.0              # the same for the points of lines that are not picked
const TOP := 2600.0
var ed: RoadEditor
var on := TestDriver.option("bigroads") + TestDriver.option("trails2") + TestDriver.option("trails3") == "" or TestDriver.option("bigroads") in ["fly", "1", "late"]
var eye := Vector3.ZERO
var look := -0.35                # up and down. Left and right is ed.yaw, for the arrow to the north
var looking := false             # the right button is held
var fast := false
var hold := false                # A on the controller is held
var placed := false
var _grid := Vector2i(1 << 20, 0)
var moved := 0.0
func start(e: RoadEditor) -> void: ed = e
func _ground(x: float, z: float) -> float: var h := ed.world.half; var p := Vector3(clampf(x, -h, h), 0, clampf(z, -h, h)); return maxf(ed.world.height(p.x, p.z), ed.world.water_level(p))
func way() -> Vector3: return Vector3(-sin(ed.yaw) * cos(look), sin(look), -cos(ed.yaw) * cos(look))
func look_from(p: Vector3, to: Vector3) -> void: var d := (to - p).normalized(); eye = p; ed.yaw = atan2(-d.x, -d.z); look = asin(clampf(d.y, -0.99, 0.99)); placed = true
## Where the editor opens: behind and above the truck, or where we were last time.
func begin_at() -> void:
	var t: Vector3 = ed.main.truck.global_position; var b: Vector3 = ed.main.truck.global_basis.z; b.y = 0.0; b = b.normalized() if b.length() > 0.1 else Vector3.BACK
	var p := t + b * 34.0; p.y = maxf(t.y, _ground(p.x, p.z)) + 20.0; look_from(p, t - b * 16.0)
## Down from the map to this place.
func down_to(g: Vector3) -> void:
	var b := Vector3(sin(ed.yaw), 0, cos(ed.yaw)); var p := g + b * 60.0; p.y = maxf(g.y, _ground(p.x, p.z)) + 38.0; look_from(p, g)
func place() -> void:
	var c: Camera3D = ed.main.cam; c.global_transform = Transform3D(Basis(Vector3.UP, ed.yaw) * Basis(Vector3.RIGHT, look), eye); c.near = clampf((eye.y - _ground(eye.x, eye.z)) * 0.01, 0.15, 4.0); c.far = 12000.0; ed.sheet.queue_redraw()
	ed.dist = maxf(eye.y - _ground(eye.x, eye.z), 20.0); var g = ed.ground(ed.sheet.size * 0.5); ed.focus = g if g != null and g.distance_to(eye) < 2500.0 else Vector3(eye.x, _ground(eye.x, eye.z), eye.z)      # the map from above opens here
	var k := Vector2i(floori(eye.x / 150.0), floori(eye.z / 150.0))
	if k != _grid: _grid = k; ed._near.clear()
func step(dt: float) -> void:
	var m = ed.main; var free := not Input.is_key_pressed(KEY_CTRL)
	var v := Vector3(float(m.key(KEY_D) or m.key(KEY_RIGHT)) - float(m.key(KEY_A) or m.key(KEY_LEFT)), float(m.key(KEY_SPACE)) - float(m.key(KEY_C)), float(m.key(KEY_S) or m.key(KEY_DOWN)) - float(m.key(KEY_W) or m.key(KEY_UP))) if free else Vector3.ZERO
	v += Vector3(m.axis(JOY_AXIS_LEFT_X, 0.15), m.axis(JOY_AXIS_TRIGGER_RIGHT, 0.08) - m.axis(JOY_AXIS_TRIGGER_LEFT, 0.08), m.axis(JOY_AXIS_LEFT_Y, 0.15)); var j := Vector2(m.axis(JOY_AXIS_RIGHT_X, 0.15), m.axis(JOY_AXIS_RIGHT_Y, 0.15))
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if m.using_pad else Input.MOUSE_MODE_CAPTURED if looking else Input.MOUSE_MODE_VISIBLE
	ed.yaw -= j.x * absf(j.x) * dt * 2.4; look = clampf(look - j.y * absf(j.y) * dt * 1.8, -1.5, 1.2); v = v.limit_length(1.0)
	if v != Vector3.ZERO: go((Basis(Vector3.UP, ed.yaw) * Vector3(v.x, 0, v.z) + Vector3.UP * v.y) * speed(free and Input.is_key_pressed(KEY_SHIFT)) * dt)
	elif j != Vector2.ZERO: place()
	if m.using_pad: ed.mouse = ed.sheet.size * 0.5
	if v != Vector3.ZERO or j != Vector2.ZERO: ed.move(ed.mouse)      # the pointer is over other ground now: a line that is being drawn goes on
	var g = ed.ground(ed.mouse); ed.world.tree_mat.set_shader_parameter("target", g + Vector3.UP * 0.6 if g != null and g.distance_to(eye) < 220.0 else Vector3(0, -9999, 0))      # trees in front of the pointer fade out
## The higher, the faster. Shift, or a press on the right stick: four times.
func speed(more := false) -> float: return (12.0 + clampf(eye.y - _ground(eye.x, eye.z), 0.0, 900.0) * 0.5) * (4.0 if more or fast else 1.0)
func go(d: Vector3) -> void:
	eye += d; moved += d.length(); var h := ed.world.half - 5.0; eye.x = clampf(eye.x, -h, h); eye.z = clampf(eye.z, -h, h); eye.y = clampf(eye.y, _ground(eye.x, eye.z) + 1.6, TOP); place()
func turn(r: Vector2) -> void: ed.yaw -= r.x * 0.0032; look = clampf(look - r.y * 0.0032, -1.5, 1.2); place()
## The wheel goes to the pointer, or away from it.
func wheel(at: Vector2, f: float) -> void:
	var g = ed.ground(at); var d: Vector3 = ed.main.cam.project_ray_normal(at); go(d * f * clampf(g.distance_to(eye) if g != null else 60.0, 12.0, 700.0) * 0.16)
func pad(e: InputEventJoypadButton) -> void:
	var at := ed.sheet.size * 0.5; ed.mouse = at
	if e.button_index == JOY_BUTTON_A:
		if e.pressed: hold = true; ed.press(at)
		elif hold: hold = false; ed.release(at)
		return
	if not e.pressed: return
	var names := RoadEditor.TOOLS.filter(func(t): return not t.is_empty()).map(func(t): return t[0]); var i := names.find(ed.tool)
	match e.button_index:
		JOY_BUTTON_LEFT_SHOULDER: ed.pick(names[(i + names.size() - 1) % names.size()])
		JOY_BUTTON_RIGHT_SHOULDER: ed.pick(names[(i + 1) % names.size()])
		JOY_BUTTON_X: ed.finish()
		JOY_BUTTON_Y: ed.undo()
		JOY_BUTTON_B:
			if ed.cur != null: ed.back_point()
			else: ed._choose(null)
		JOY_BUTTON_RIGHT_STICK: fast = not fast; ed.say("Fast" if fast else "Normal speed", 2.0)
		JOY_BUTTON_START: ed.to_menu()
