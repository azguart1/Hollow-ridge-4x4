class_name BigLook
extends Node
## Looking around on a bare map: fly with F8, or click on the map to put the truck there. Nothing here is saved. While playing on a big map only jump() is used, by the dev tools and the drawing screen.
static var OWN: bool = str(ProjectSettings.get_setting("application/config/name")).contains("Big Map")      # the build that is only for the big map starts there
var main
var flying := false
var speed := 60.0
var _yaw := 0.0
var _pitch := -0.3

const RIG := "ridgeback"        # the K10. On the drawing map it is the test truck, with every upgrade on
func begin() -> void:      # no trailer and nothing parked
	main.save = main.save.duplicate(true); main.save.trailer = {}; main.save.parked = {}; main.save.damage = 0.0
	main.save.truck = RIG; main.save.up[RIG] = TruckLibrary.UPGRADES.duplicate()      # only here: a bare map never writes the save
	if not main.save.owned.has(RIG): main.save.owned.append(RIG)
	main.world.watch = [main.truck]; var c: Array = main.world.data.camp; main.truck.global_position = Vector3(c[0], c[1] + 1.0, c[2]); main.world.settle(main.truck.global_position)
func _process(_dt: float) -> void: if main.world.bare: main.truck.fuel = 1.0      # nobody runs dry here
func jump(x: float, z: float) -> void:
	var lim: float = main.world.half - 90.0; x = clampf(x, -lim, lim); z = clampf(z, -lim, lim); var best := Vector3(x, 0, z); var score := 1e9
	var w: BigWorld = main.world
	for r in 30:      # the flattest dry spot close by, with room between the trees
		for k in 8 if r > 0 else 1:
			var p := Vector3(x + cos(k * TAU / 8) * r * 5.0, 0, z + sin(k * TAU / 8) * r * 5.0)
			if absf(p.x) > lim or absf(p.z) > lim: continue
			p.y = w.height(p.x, p.z); var lean := 0.0
			for q in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]: lean = maxf(lean, absf(w.height(p.x + q.x, p.z + q.y) - p.y) / 3.0)
			var s: float = lean * 60.0 + w.water_depth(p) * 40.0 + r * 0.35 + (0.0 if lean < 0.35 else 25.0)
			if s < score and not w.trees_in(p.x - 6.0, p.z - 6.0, 12.0).any(func(t): return Vector2(t[0] - p.x, t[2] - p.z).length() < 2.7): score = s; best = p
	best.y = main.world.height(best.x, best.z); flying = false; main.truck.global_position = best + Vector3.UP; main.world.settle(best)
	main.truck.place(best + Vector3.UP * 1.1, main.truck.global_rotation.y, main.world.normal(best.x, best.z)); main.cam_pos = best + Vector3(0, 4, 8); main.cam_look = best
func toggle() -> void:
	flying = not flying
	if flying: var e: Vector3 = main.cam.global_rotation; _yaw = e.y; _pitch = e.x; main.world.tree_mat.set_shader_parameter("target", Vector3(0, -9999, 0)); main.hud.toast("Flying", "W A S D and the mouse. E up, Q down, wheel for speed. F8 puts the truck down here", 6.0)
	else: var p: Vector3 = main.cam.global_position; jump(p.x, p.z); main.cam_idle = 9.0
func fly(dt: float) -> void:
	var v := Vector3(float(main.key(KEY_D)) - float(main.key(KEY_A)) + main.axis(JOY_AXIS_LEFT_X, 0.15), float(main.key(KEY_E)) - float(main.key(KEY_Q)) + main.axis(JOY_AXIS_TRIGGER_RIGHT, 0.06) - main.axis(JOY_AXIS_TRIGGER_LEFT, 0.06), float(main.key(KEY_S)) - float(main.key(KEY_W)) + main.axis(JOY_AXIS_LEFT_Y, 0.15))
	_yaw -= main.axis(JOY_AXIS_RIGHT_X, 0.15) * dt * 2.0; _pitch = clampf(_pitch - main.axis(JOY_AXIS_RIGHT_Y, 0.15) * dt * 1.5, -1.5, 1.4)
	var c: Camera3D = main.cam; c.global_basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch); var p: Vector3 = c.global_position + c.global_basis * Vector3(v.x, 0, v.z) * speed * dt * (3.0 if main.key(KEY_SHIFT) else 1.0) + Vector3.UP * v.y * speed * dt
	var lim: float = main.world.half - 5.0; p.x = clampf(p.x, -lim, lim); p.z = clampf(p.z, -lim, lim); p.y = clampf(p.y, main.world.height(p.x, p.z) + 1.5, 1600.0); c.global_position = p
func _input(e: InputEvent) -> void:
	if not flying or main.menu.is_open(): return
	if e is InputEventMouseMotion: _yaw -= e.relative.x * 0.003; _pitch = clampf(_pitch - e.relative.y * 0.003, -1.5, 1.4)
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: speed = clampf(speed * (1.25 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8), 5.0, 400.0)
