extends Node3D
## Ties it all together: menus, trails, money, saving, camera and sound.

const SLOTS := 5
const SETTINGS := "user://settings.json"
const ONE_SAVE := "user://hollowridge.json"        # version 0.3 kept a single save here
const OLD_SAVE := "Backridge 4x4/backridge.json"   # from before the game was renamed
static var PAINTS: Array = [Color(0.72, 0.03, 0.07), Color(0.85, 0.83, 0.78), Color(0.12, 0.25, 0.5), Color(0.15, 0.33, 0.2), Color(0.82, 0.5, 0.12), Color(0.09, 0.09, 0.1), Color(0.55, 0.58, 0.6), Color(0.72, 0.6, 0.38)] + JobLibrary.paints()      # the last ones have to be earned: see mastery.json
var world: World
var truck: Truck
var hud: Hud
var menu: Menu
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var sky: ProceduralSkyMaterial
var save := fresh()
var map_id := ""               # the map this game runs on, "" for the normal one
var slot := 1                   # which save is being played; 0 is for tests, so they never touch a real one
var settings := {"slot": 1, "rumble": true, "fuel": true, "name": "Driver", "address": "", "radio": 2, "guide": true, "tag": "", "sound": {}, "manual": false, "pedals": {}}
var state := "title"
var hour := 9.0
var trail := -1                 # the trail being driven
var gate := 0
var gates: Array = []
var trail_time := 0.0
var trail_hurt := 0.0
var trail_help := 0
var waypoint = null
var gate_node: Node3D
var next_node: Node3D
var starts: Array = []
var cam_mode := 0
var cam_yaw := 0.0
var cam_pitch := 0.0
var cam_idle := 9.0
var cam_pos := Vector3.ZERO
var cam_look := Vector3.ZERO
var cable: MeshInstance3D
var snd := {}
var noise: TruckSounds
var warm: Warmup
var dust: CPUParticles3D
var bot: TestDriver
var packs: MapLayer             # what map packs add to the map (editor/map_layer.gd)
var editor: MapEditor           # the map editor, while it is open. Nothing is saved then
var net: Net
var updater: Updater
var upkeep := Upkeep.new()
var vehedit := VehicleEditor.new()      # scripts/editor. While `state` is "test" its test drive is on: nothing is saved or paid
var obstacles: Obstacles        # rocks and logs
var look: BigLook              # only on a bare map: flying and jumping around
var pen: TrailPen               # and drawing a trail by driving it
var roads: RoadEditor            # only on a bare map: drawing roads
var side: SideTrails            # the narrow trails through the hills
var signs: TrailSigns           # tags, posts and boards along all trails, and the guide under the compass
var jobs: Jobs                  # what there is to do out there: jobs.gd
var twist := ""                 # the trail being driven is done differently: job_twist.gd
var twist_ok := true
var rev := false                # driving the trail from its end to its start
var trail_towing := false
var wet: WetFx                  # mud and water: dirt, spray, ruts, sounds and hints
var flip_time := 0.0
var _sure := 0
var pad := 0                     # the controller that was used last
var using_pad := false          # true while the player is on a controller, so hints show its buttons

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; upkeep.main = self
	_startup()
	_sky()
	if _first and TestDriver.option("bigtrails") != "": World.map_folder = TestDriver.option("map"); (World as GDScript).set("drawing", false)      # test drives over built side trails
	obstacles = Obstacles.new(); obstacles.main = self; obstacles.read()
	if _first and (TestDriver.option("bigmap") + TestDriver.option("bigroads") != "" or BigLook.OWN) and World.map_folder == "": World.map_folder = TestDriver.option("map") if TestDriver.option("map") != "" else BigWorld.MAP
	if _first and (TestDriver.option("trails2") + TestDriver.option("trails3") != "" or TestDriver.option("bigplay") not in ["", "join", "hostsmall", "normal"]): World.map_folder = TestDriver.option("map") if TestDriver.option("map") != "" else BigWorld.MAP; World.drawing = false
	_first = false; world = World.new(); JobLibrary.use()
	if World.map_folder != "":
		var big := BigWorld.new()
		if BigWorld.exists(World.map_folder) and big.load_map(World.map_folder):
			world.free(); world = big; obstacles.forget("" if World.drawing else World.map_folder, big.half)
			if not World.drawing: JobLibrary.use(World.map_folder, big.half)
			look = BigLook.new(); look.main = self; add_child(look)
		else: big.free(); World.map_folder = ""; push_warning("That map could not be read, so this is the normal one")
	map_id = MapSave.id(); _load()      # after the map is known: a save keeps things for each map
	world.process_mode = Node.PROCESS_MODE_PAUSABLE; world.obstacles = obstacles; add_child(world); world.build()
	truck = Truck.new(); truck.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(truck); truck.crashed.connect(_on_crash)
	Input.joy_connection_changed.connect(_on_pad_change)
	cam = Camera3D.new(); cam.far = 3200 if not world.big else 7500; cam.near = 0.12; cam.fov = 68; add_child(cam)
	cable = MeshInstance3D.new(); cable.mesh = ImmediateMesh.new(); cable.material_override = TruckModel.mat(Color(0.1, 0.1, 0.1)); add_child(cable)
	_sounds(); _dust(); _trail_boards()
	gate_node = _buoy(Color(1, 0.42, 0.06), 1.0); next_node = _buoy(Color(0.9, 0.85, 0.7), 0.35)
	net = Net.new(); net.main = self; add_child(net)
	wet = WetFx.new(); wet.main = self; add_child(wet)
	add_child(obstacles); obstacles.build()
	side = SideTrails.new(); side.main = self; side.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(side); side.start(); signs = TrailSigns.new(); signs.main = self; add_child(signs); signs.start()
	packs = MapLayer.new(); add_child(packs); packs.setup(self)
	if not world.big: packs.play()      # map packs are made for the normal map
	if world.big and not world.bare: var play_ := BigPlay.new(); play_.main = self; add_child(play_); world.watch = [truck]
	if world.bare: look.begin()
	respawn_truck(true)
	if world.big and not world.bare: world.settle(truck.global_position)
	net.haul.load_rig(); jobs.load_board()
	var layer := CanvasLayer.new(); add_child(layer)
	hud = Hud.new(); hud.main = self; layer.add_child(hud)
	menu = Menu.new(); menu.main = self; layer.add_child(menu)
	vehedit.main = self; add_child(vehedit)
	if world.big: roads = RoadEditor.new(); add_child(roads); roads.begin(self); pen = TrailPen.new(); hud.get_parent().add_child(pen); hud.get_parent().move_child(pen, hud.get_index() + 1); pen.begin(self)
	menu.show_title()
	updater = Updater.new(); updater.main = self; add_child(updater)
	bot = TestDriver.new(); bot.main = self; add_child(bot)
	if DisplayServer.get_name() != "headless" and (OS.get_cmdline_user_args().is_empty() or bot.arg("perf") != "" or bot.arg("bigroads") in ["1", "late"]): warm = Warmup.new(); warm.main = self; add_child(warm); warm.run.call_deferred()
	if world.bare and (_to_roads or bot.arg("bigroads") == "1"): _to_roads = false; _open_roads.call_deferred()
	elif world.big and _to_wheel: _to_wheel = false; _start_wheel.call_deferred()
	if Net.again != "": net.rejoin.call_deferred()

# ---------- saving
func fresh() -> Dictionary:
	return {"money": int(Pay.D.start), "truck": "ridgeback", "owned": ["ridgeback"], "up": {}, "have": {}, "paint": {}, "found": [], "crates": [], "trails": {}, "sides": {}, "ways": {}, "damage": 0.0, "hour": 9.0, "kits": 1, "cans": 1, "fuel": {}, "trailer": {}, "trailers": [], "parked": {},
		"recent": [], "paid": [], "jobs": {}, "mastery": {}, "earned": 0, "flags": [], "board": [],      # objectives: pay.gd
		"maps": {}}      # what was done on other maps: map_save.gd
func path(n: int) -> String: return "user://save%d.json" % n
const SPARE := ".bak"           # the save as it was one save earlier, for when the PC goes off in the middle of writing
func used(n: int) -> bool: return FileAccess.file_exists(path(n)) or FileAccess.file_exists(path(n) + SPARE)
func peek(n: int) -> Dictionary: return _read(n)
## A save as it is on the disk, on top of a new game. A damaged file gives the one before it, and anything in it that cannot be is left out.
func _read(n: int) -> Dictionary:
	var s := fresh()
	for end in ["", SPARE]:
		var d = VehicleFiles.json(FileAccess.get_file_as_string(path(n) + end)) if FileAccess.file_exists(path(n) + end) else null
		if d is Dictionary: s.merge(_sound(d), true); break
	for m in s.maps: if s.maps[m] is Dictionary: s.maps[m] = _sound(s.maps[m])
	MapSave.enter(s, map_id, fresh())
	s.truck = Truck.known(s.truck); return s
func _sound(d: Dictionary) -> Dictionary:
	var plain := fresh(); var out := {}; var num := func(v) -> bool: return JobLibrary.whole(v)
	for k in d: if not plain.has(k) or typeof(d[k]) == typeof(plain[k]) or num.call(d[k]) and num.call(plain[k]): out[k] = d[k]
	var keep := func(k: String, good: Callable) -> void:      # only the entries that are what they should be
		if out.get(k) is Array: out[k] = out[k].filter(good)
		elif out.get(k) is Dictionary: for q in out[k].keys(): if not good.call(out[k][q]): out[k].erase(q)
	for k in ["paint", "fuel", "jobs", "mastery", "sides", "crates", "paid"]: keep.call(k, num)
	for k in ["trails", "ways"]: keep.call(k, func(v): return v is Dictionary)
	for k in ["up", "have"]: keep.call(k, func(v): return v is Dictionary and v.values().all(num))
	for k in ["owned", "trailers", "found", "flags"]: keep.call(k, func(v): return v is String)
	keep.call("recent", func(v): return v is Array and v.size() == 2); return out
func keep_settings() -> void:
	settings.slot = slot
	if slot == 0: return
	var f := FileAccess.open(SETTINGS, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(settings))
## A save that was whole beside the old one when the game stopped, just before it took its place.
func _rescue() -> void:
	for n in range(1, SLOTS + 1):
		var f := path(n) + ".new"
		if FileAccess.file_exists(f) and not FileAccess.file_exists(path(n)) and VehicleFiles.json(FileAccess.get_file_as_string(f)) is Dictionary: DirAccess.rename_absolute(f, path(n))
## First start: read the settings, or bring the one old save over as Save 1.
func _startup() -> void:
	if OS.get_cmdline_user_args().size() > 0:
		slot = 0
		if _first: for end in ["", SPARE]: DirAccess.remove_absolute(path(0) + end)      # tests start clean, whatever the last one left behind
		return
	_rescue()
	if FileAccess.file_exists(SETTINGS):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS))
		if d is Dictionary: settings.merge(d, true)
		slot = clampi(int(settings.slot), 1, SLOTS)
	else:
		for old in [ProjectSettings.globalize_path(ONE_SAVE), OS.get_user_data_dir().get_base_dir().path_join(OLD_SAVE)]:
			if not used(1) and FileAccess.file_exists(old): DirAccess.copy_absolute(old, ProjectSettings.globalize_path(path(1)))
		keep_settings()
## Switch to a save, or start a new game in an empty slot.
func open_slot(n: int) -> void:
	slot = n; end_trail(); waypoint = null; signs.guide.follow(-1); truck.lights_on = false; truck.locked = false; truck.mode = 1
	if used(n):
		_load(); truck.damage = float(save.damage); _tank()
		for i in world.crate_nodes.size(): world.crate_nodes[i].visible = not (save.crates.has(float(i)) or save.crates.has(i))
		respawn_truck(true); net.haul.load_rig(); jobs.load_board()
	else: new_game()
	keep_settings()
func delete_slot(n: int) -> void:
	for end in ["", SPARE, ".new"]: if FileAccess.file_exists(path(n) + end): DirAccess.remove_absolute(ProjectSettings.globalize_path(path(n) + end))
	if n != slot: return
	for k in range(1, SLOTS + 1):
		if used(k): open_slot(k); return
func _load() -> void:
	if FileAccess.file_exists(path(slot)) and not VehicleFiles.json(FileAccess.get_file_as_string(path(slot))) is Dictionary: DirAccess.copy_absolute(path(slot), path(slot) + ".damaged")      # the next save would write over it
	save = _read(slot); Shop.tidy(save)
	hour = save.hour
func store() -> void:
	if bot and bot.active or editor or world.bare: return      # looking at a bare map changes nothing in the save
	save.damage = truck.damage; save.hour = hour; save.fuel[truck.id] = truck.fuel; net.haul.keep(save); save.board = jobs.keep()
	var p := path(slot); var text := JSON.stringify(MapSave.disk(save, map_id)); var f := FileAccess.open(p + ".new", FileAccess.WRITE)      # whole or not at all: the old one stays until the new one is there
	if f: f.store_string(text); f.close()
	if FileAccess.get_file_as_string(p + ".new") != text: push_warning("The game could not be saved"); return
	if FileAccess.file_exists(p): DirAccess.rename_absolute(p, p + SPARE)
	DirAccess.rename_absolute(p + ".new", p)
func new_game() -> void:
	save = fresh(); MapSave.enter(save, map_id, fresh())
	hour = 9.0; truck.damage = 0.0; _tank(); end_trail(); waypoint = null
	for c in world.crate_nodes: c.visible = true
	respawn_truck(true); net.haul.load_rig(); jobs.load_board(); store()
func upgrades(id: String) -> Dictionary:
	if not save.up.has(id): save.up[id] = {}
	return save.up[id]

# ---------- the scene
func _sky() -> void:
	sun = DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_max_distance = 220; sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.6; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; add_child(sun)
	sky = ProceduralSkyMaterial.new(); sky.sun_angle_max = 12; sky.sun_curve = 0.08
	env = Environment.new(); env.background_mode = Environment.BG_SKY; env.sky = Sky.new(); env.sky.sky_material = sky; env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL; env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 1.7
	env.fog_enabled = true; env.fog_density = 0.0007; env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new(); we.environment = env; add_child(we); _daylight()

func _daylight() -> void:
	var a := (hour - 6.0) / 12.0 * PI
	var up := sin(a)
	var day := smoothstep(-0.08, 0.3, up); var gold := (1.0 - smoothstep(0.1, 0.55, up)) * smoothstep(-0.12, 0.05, up)
	if up > -0.03:
		sun.rotation = Vector3(-clampf(asin(clampf(up, 0.05, 1.0)) * 0.72, 0.06, 1.1), lerpf(1.9, -1.2, clampf((hour - 6.0) / 12.0, 0, 1)), 0)
		sun.light_color = Color(1, 0.96, 0.89).lerp(Color(1, 0.6, 0.33), gold); sun.light_energy = 1.15 * smoothstep(-0.03, 0.2, up) + 0.05
	else:
		sun.rotation = Vector3(-0.8, 0.6, 0); sun.light_color = Color(0.55, 0.66, 0.95); sun.light_energy = 0.3
	sky.sky_top_color = Color(0.03, 0.045, 0.1).lerp(Color(0.24, 0.43, 0.72), day)
	sky.sky_horizon_color = Color(0.07, 0.09, 0.15).lerp(Color(0.7, 0.78, 0.84), day).lerp(Color(0.95, 0.6, 0.38), gold * 0.75)
	sky.ground_horizon_color = sky.sky_horizon_color; sky.ground_bottom_color = sky.sky_horizon_color * 0.5
	env.fog_light_color = sky.sky_horizon_color * lerpf(0.55, 0.95, day); env.ambient_light_color = Color(0.2, 0.26, 0.4).lerp(Color(0.62, 0.66, 0.7), day); env.ambient_light_sky_contribution = 0.45; env.ambient_light_energy = lerpf(0.75, 0.95, day); Craft.night(1.0 - day)

func _sounds() -> void:
	for k in ["chime", "fanfare", "click", "radio", "shutter"]:
		var p := AudioStreamPlayer.new(); p.stream = load("res://sfx/%s.wav" % k); p.bus = Volume.bus("Menu"); p.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(p); snd[k] = p
	Volume.apply(settings); noise = TruckSounds.new(); noise.main = self; add_child(noise)      # everything else you hear

func _dust() -> void:
	dust = CPUParticles3D.new(); dust.amount = 70; dust.lifetime = 1.5; dust.local_coords = false; dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX; dust.emission_box_extents = Vector3(0.9, 0.1, 0.3)
	dust.direction = Vector3(0, 1, 0.4); dust.spread = 40; dust.initial_velocity_min = 0.6; dust.initial_velocity_max = 2.2; dust.gravity = Vector3(0, -0.4, 0); dust.scale_amount_min = 0.5; dust.scale_amount_max = 1.6
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0.3)); g.set_color(1, Color(1, 1, 1, 0)); dust.color_ramp = g
	var gt := GradientTexture2D.new(); gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(0.5, 0.5); gt.fill_to = Vector2(1.0, 0.5); var gg := Gradient.new(); gg.set_color(0, Color.WHITE); gg.set_color(1, Color(1, 1, 1, 0)); gt.gradient = gg
	var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.vertex_color_use_as_albedo = true; m.albedo_texture = gt; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.albedo_color = Color(0.6, 0.5, 0.36)
	var q := QuadMesh.new(); q.size = Vector2(1.1, 1.1); q.material = m; dust.mesh = q; dust.emitting = false; add_child(dust)

func _buoy(c: Color, power: float) -> Node3D:
	var n := Node3D.new(); var m := TruckModel.mat(c, 0.4); m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 0.6 * power
	for s in [-1.0, 1.0]:
		TruckModel.rod(n, Vector3(s * 4.6, -1, 0), Vector3(s * 4.6, 2.6, 0), 0.05, TruckModel.mat(Color(0.9, 0.9, 0.88)))
		var b := SphereMesh.new(); b.radius = 0.45; b.height = 0.9; b.material = m; var i := MeshInstance3D.new(); i.mesh = b; i.position = Vector3(s * 4.6, 2.8, 0); n.add_child(i)
	var cy := CylinderMesh.new(); cy.top_radius = 0.5; cy.bottom_radius = 0.5; cy.height = 90; cy.cap_top = false; cy.cap_bottom = false
	var bm := StandardMaterial3D.new(); bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; bm.albedo_color = Color(c.r, c.g, c.b, 0.26 * power); bm.cull_mode = BaseMaterial3D.CULL_DISABLED; bm.disable_fog = true; cy.material = bm
	var bi := MeshInstance3D.new(); bi.mesh = cy; bi.position.y = 45; bi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(bi)
	n.visible = false; add_child(n)
	return n

func pt(t: int, i: int) -> Vector3:
	var a: Array = world.data.trails[t].pts[clampi(i, 0, world.data.trails[t].pts.size() - 1)]
	return Vector3(a[0], a[1], a[2])

func _trail_boards() -> void:
	for t in world.data.trails.size():
		var i: int = 7 + (t % 3) * 3 if t in [0, 1] else 7
		var p := pt(t, i); var d := (pt(t, i + 2) - pt(t, i - 2)).normalized(); var sd := d.cross(Vector3.UP).normalized()
		starts.append(p)
		var n := Node3D.new(); var b := p + sd * 5.2; b.y = world.height(b.x, b.z); n.position = b; add_child(n); n.look_at(b - Vector3(d.x, 0, d.z) + sd * -0.0 + Vector3(0, 0, 0.0001), Vector3.UP); n.rotate_y(PI)
		Boards.big(n, 1.2, 1.9, 2.5)
		for s in [1.0, -1.0]:
			var l := Label3D.new(); l.text = "%s\n%s" % [world.data.trails[t].name.to_upper(), "★".repeat(int(world.data.trails[t].stars)) + "☆".repeat(4 - int(world.data.trails[t].stars))]; l.font_size = 72; l.pixel_size = 0.0042; l.outline_size = 10; l.modulate = Color(1, 0.9, 0.68); l.position = Vector3(0, 1.9, 0.07 * s); l.rotation.y = 0.0 if s > 0 else PI; n.add_child(l)

# ---------- truck
func paint_of(id: String) -> int: return int(save.paint.get(id, mini(Truck.TRUCKS[id].paint, PAINTS.size() - 1)))
## Each truck keeps its own tank. This one reads ours from the save that was just opened.
func _tank() -> void: truck.id = save.truck; truck.fuel = clampf(float(save.fuel.get(save.truck, 1.0)), 0.0, 1.0)
func respawn_truck(at_camp := false) -> void:
	var id: String = Truck.known(save.truck); save.truck = id
	if truck.wheels.is_empty(): _tank()
	elif truck.id != id: save.fuel[truck.id] = truck.fuel; _tank()
	truck.setup(self, id, upgrades(id), PAINTS[paint_of(id)], truck.damage if truck.wheels.size() else float(save.damage))
	if at_camp: to_camp()
	net.push_info()
func ground_at(p): return world.ground_at(p)
func water_depth(p): return world.water_depth(p)
func find_anchor(a, b): return world.find_anchor(a, b)
func to_camp() -> void:
	var c: Array = world.data.camp
	truck.place(Vector3(c[0], c[1] + (truck.stands() if get_tree().paused else 1.1), c[2] + 1.0), PI)      # in the garage it cannot drop onto its wheels, so it is put down
	cam_pos = truck.global_position + Vector3(0, 3, -8)
func at_camp() -> bool:
	var c: Array = world.data.camp
	return Vector2(truck.global_position.x - c[0], truck.global_position.z - c[2]).length() < 26.0
func recover() -> void:
	if world.bare: look.jump(truck.global_position.x, truck.global_position.z); return
	var p := truck.global_position; var yaw := truck.global_rotation.y
	if truck.flooded or world.water_depth(p - Vector3.UP * 0.5) > 0.3:
		# back to the nearest dry trail
		var best := 1e9; var q := p
		for t in world.data.trails + world.roads():
			for i in range(0, t.pts.size(), 2):
				var a := Vector3(t.pts[i][0], t.pts[i][1], t.pts[i][2]); var d := a.distance_squared_to(p)
				if d < best and world.water_depth(a) < 0.1: best = d; q = a
		p = q
	var n := world.normal(p.x, p.z)
	p.y = world.height(p.x, p.z) + 1.3
	truck.place(p, yaw, n)
	trail_help += 1; net.helped(); jobs.fell()
	hud.toast("Truck recovered", "Costs you a clean run" if trail >= 0 else "")

func _on_crash(s: float) -> void:
	snd.crash.volume_db = clampf(-19 + s * 2.6, -19, -3); snd.crash.play()
	jobs.hit(s); rumble(clampf(s * 0.1, 0.1, 0.8), clampf(s * 0.16, 0.2, 1.0), 0.25)

# ---------- trails
func near_start() -> int:
	if trail >= 0: return -1
	for t in starts.size():
		if starts[t].distance_to(truck.global_position) < 9.0: return t
	for t in starts.size(): if at_end(t): return t
	return -1
## Are we at the far end of a trail? From there it is driven the other way.
func at_end(t: int) -> bool:
	if t < 0 or trail >= 0 or starts[t].distance_to(truck.global_position) < 9.0: return false
	var n: int = world.data.trails[t].pts.size(); for i in range(n - 17, n): if pt(t, i).distance_to(truck.global_position) < 9.0: return true
	return false
func how_here(t: int) -> String: return "reverse" if at_end(t) else jobs.twist_for(t, jobs.me())
func gates_of(t: int) -> Array:
	var n: int = world.data.trails[t].pts.size(); var out := []
	for i in range(30, n - 14, 27): out.append(i)
	out.append(n - 5)
	return out
## Side by side in rows of two, facing down the trail. k is the player's place in line.
func _row(t: int, i: int, k: int) -> void:
	if net.haul.riding(): return      # strapped on a friend's trailer: they bring us along
	var p := rp(t, i); var d := rp(t, i + 2) - rp(t, i - 2); d.y = 0; d = d.normalized()
	p += d.cross(Vector3.UP) * (2.0 if k % 2 else -2.0); p.y = world.height(p.x, p.z) + 1.1
	truck.place(p, atan2(-d.x, -d.z), world.normal(p.x, p.z)); cam_pos = p - d * 8 + Vector3.UP * 3; cam_look = p; cam_yaw = 0.0
## A point along the trail in the direction it is being driven.
func rp(t: int, i: int) -> Vector3: return pt(t, world.data.trails[t].pts.size() - 1 - i if rev else i)
func line_up(t: int, k: int, how := "") -> void: rev = how == "reverse"; _row(t, 12 - k / 2 * net.haul.row(), k)
## Back to the last gate that was cleared, or to the start.
func to_checkpoint(g := gate, k := 0) -> void:
	if trail >= 0: _row(trail, (gates[g - 1] if g > 0 else 12) - k / 2 * net.haul.row(), k)
func use_checkpoint() -> void:
	jobs.towed(); net.haul.placed(truck)      # off a friend's trailer first
	to_checkpoint(gate, maxi(net.run.who.find(net.me()), 0) if net.racing() else 0); trail_help += 1; net.helped(); jobs.fell()
	hud.toast("Back at the checkpoint", "Costs %s the gold medal" % ("the group" if net.racing() else "you"))
func set_gate(g: int) -> void:
	gate = g; snd.chime.play(); _place_gates(); hud.toast("Checkpoint %d of %d" % [gate, gates.size()], "")
## The player chose to stop. In a group, only they drop out.
func quit_trail() -> void:
	if net.in_run(): net.leave_run()
	else: end_trail()
func begin_trail(t: int, how := "") -> void:
	twist = how; twist_ok = true; rev = how == "reverse"; trail_towing = net.haul.mine != null and net.haul.mine.tow == truck; jobs.begin_twist(how)
	if how == "night" and not net.on: net.set_hour(21.0)
	trail = t; gate = 0; trail_time = 0.0; trail_hurt = truck.damage; trail_help = 0; waypoint = null; gates = gates_of(t)
	_place_gates(); snd.chime.play()
	hud.toast(world.data.trails[t].name + jobs.twist_name(how), "%d checkpoints. No timer, just make it through.  Pays up to $%d" % [gates.size(), Pay.trail(world, save, t, 3, trail_conds())], 5.0)
func _place_gates() -> void:
	for k in 2:
		var node: Node3D = [gate_node, next_node][k]; var g := gate + k
		node.visible = trail >= 0 and g < gates.size()
		if node.visible:
			var i: int = gates[g]; var p := rp(trail, i); var d := rp(trail, i + 2) - rp(trail, i - 2); node.position = p; node.rotation.y = atan2(d.x, d.z)
func end_trail() -> void:
	trail = -1; _told = -1; twist = ""; rev = false; jobs.sandbags = 0.0; gate_node.visible = false; next_node.visible = false
var _told := -1                 # the gate we already told the host about
func _run_trail(dt: float) -> void:
	if trail < 0: return
	trail_time += dt
	if twist == "no_winch" and twist_ok and truck.winching: twist_ok = false; hud.toast("Winch used", "That is fine, it just pays like a normal run now")
	var p := rp(trail, gates[gate])
	if Vector2(p.x - truck.global_position.x, p.z - truck.global_position.z).length() < 6.5:
		if net.racing():
			if not net.run.here.has(net.me()) and net.run.gate == gate and _told != gate + trail * 100: _told = gate + trail * 100; net.at_gate(gate)
			return
		gate += 1
		if gate >= gates.size(): _finish()
		else:
			snd.chime.play(); _place_gates(); hud.toast("Checkpoint %d of %d" % [gate, gates.size()], "")
func _finish(crew := 1, share := 1.0, id := 0, assist := false) -> void:
	var t := trail; var hurt := truck.damage - trail_hurt; var time := trail_time; var helps := trail_help
	var medal := 1
	if trail_help <= crew and hurt < 0.3: medal = 2
	if trail_help == 0 and hurt < 0.08: medal = 3
	var conds := trail_conds(); var done := twist if twist_ok else ""; end_trail(); jobs.twist_done(t, done)
	trail_pay(t, medal, conds, share, id if id > 0 else randi() & 0x3fffffff | 1, assist and helps == 0, "   Damage taken %d%%   Recoveries %d" % [roundi(maxf(hurt, 0) * 100), helps], time)
## What makes this run worth more: the twist, a trailer the whole way, the night, the weather.
func trail_conds() -> Array:
	var out := [twist] if twist != "" and twist_ok else []
	if trail_towing and net.haul.mine and net.haul.mine.tow == truck: out.append("trailer")
	for c in jobs.sky_conds(): if not out.has(c): out.append(c)
	return out
func trail_pay(t: int, medal: int, conds: Array, share: float, id: int, assist: bool, note: String, time := 1e9) -> void:
	if Pay.was_paid(save, id): return
	var info: Dictionary = world.data.trails[t]; var old: Dictionary = save.trails.get(info.name, {}); var full := share >= 0.5
	var back := conds.has("reverse"); var first := int(Pay.trail_first(save, info.name, int(info.stars), medal, back) * Pay.trail_way(world, t, back)) if full else 0; var pay := Pay.trail(world, save, t, medal, conds, share); var plus := Pay.help(pay) if assist else 0
	if full:
		var by: Dictionary = old.get("by", {}); by[save.truck] = maxi(medal, int(by.get(save.truck, 0)))
		save.trails[info.name] = {"medal": maxi(medal, int(old.get("medal", 0))), "time": minf(1e9 if back else time, float(old.get("time", 1e9))), "by": by, "ways": {"on": maxi(Pay.medal_of(save, info.name, false), 0 if back else medal), "back": maxi(Pay.medal_of(save, info.name, true), medal if back else 0)}}
	Pay.book(save, id, "trail", Pay.dest(info.name, back), pay + plus); snd.fanfare.play()
	var small := "+$%d" % (pay + plus)
	if share < 1.0: small += "   For your %d%% of the trail" % roundi(share * 100)
	elif first > 0: small += "   First time bonus: $%d of that" % first
	hud.toast("%s complete: %s" % [info.name, ["", "Bronze", "Silver", "Gold"][medal]], small + note, 6.0)
	if full: jobs.news.append(["%s: %s" % [info.name, "done both ways" if Pay.both_done(save, info.name) else "one way done"], "That trail is finished" if Pay.both_done(save, info.name) else "Drive it %s to finish it. Pays up to $%d" % ["from its start" if back else "back the other way", Pay.trail(world, save, t, 3, [] if back else ["reverse"])]])
	jobs.paid_up()

func _discover() -> void:
	var p: Vector3 = net.haul.focus().global_position
	for i in world.data.landmarks.size():
		var l: Dictionary = world.data.landmarks[i]
		if not save.found.has(l.name) and Vector2(l.pos[0] - p.x, l.pos[2] - p.z).length() < 24.0:
			save.found.append(l.name); save.money += int(Pay.D.place); snd.fanfare.play(); hud.toast("Discovered: " + l.name, "+$%d   %d of %d places found" % [int(Pay.D.place), save.found.size(), world.data.landmarks.size()], 5.0); store()
	for i in world.crate_nodes.size():
		var c: Node3D = world.crate_nodes[i]
		if c.visible and save.crates.has(float(i)) or save.crates.has(i): c.visible = false
		elif c.visible and c.position.distance_to(p) < 4.5:
			c.visible = false; save.crates.append(i); save.money += int(Pay.D.crate); snd.chime.play(); hud.toast("Supply crate", "+$%d   %d of %d crates" % [int(Pay.D.crate), save.crates.size(), world.crate_nodes.size()]); store()

func target():
	if trail >= 0: return rp(trail, gates[gate])
	return waypoint if waypoint != null or jobs.tracked == 0 else jobs.goal_at()

# ---------- controller
## Picks the right button name for whatever the player is holding.
func say(keyboard: String, button: String) -> String:
	if not using_pad: return keyboard
	var n := Input.get_joy_name(pad).to_lower()
	if "ps4" in n or "ps5" in n or "dualshock" in n or "dualsense" in n or "sony" in n or "playstation" in n:
		return {"A": "Cross", "B": "Circle", "X": "Square", "Y": "Triangle", "Back": "Share"}.get(button, button)
	return button
func rumble(weak: float, strong: float, secs: float) -> void:
	if using_pad and settings.rumble and not get_tree().paused: Input.start_joy_vibration(pad, weak, strong, secs)
func _notice_device(e: InputEvent) -> void:
	var was := using_pad
	if e is InputEventJoypadButton and e.pressed or e is InputEventJoypadMotion and absf(e.axis_value) > 0.5: using_pad = true; pad = e.device
	elif e is InputEventKey and e.pressed or e is InputEventMouseButton or e is InputEventMouseMotion and e.relative.length() > 3.0: using_pad = false
	if was != using_pad: menu.pad_mode()
func _on_pad_change(device: int, connected: bool) -> void:
	if connected or device != pad or not using_pad: return
	using_pad = false; menu.pad_mode()
	if state == "play" and not menu.is_open(): menu.show_pause()      # unplugged or flat battery
func axis(a: JoyAxis, dead: float) -> float:
	var v := Input.get_joy_axis(pad, a)
	return 0.0 if absf(v) < dead else signf(v) * (absf(v) - dead) / (1.0 - dead)
func held(b: JoyButton) -> bool: return Input.is_joy_button_pressed(pad, b)

# ---------- every frame
func key(k: Key) -> bool: return Input.is_physical_key_pressed(k)
## The triggers after the Trigger feel page: x is gas, y is brake, before the "most gas" limit.
var _feet := Vector2.ZERO
func feet() -> Vector2:
	var dt := get_physics_process_delta_time()
	for k in 2: _feet[k] = Pedals.build(settings, _feet[k], Pedals.shape(settings, clampf(Input.get_joy_axis(pad, JOY_AXIS_TRIGGER_RIGHT if k == 0 else JOY_AXIS_TRIGGER_LEFT), 0.0, 1.0)), dt)
	return _feet
func _drive_input() -> void:
	if look and look.flying: truck.steer_in = 0.0; truck.throttle = 0.0; truck.brake = 0.0; truck.handbrake = true; return
	if net.held() or menu.is_open():      # lined up, or in a menu while friends keep playing
		truck.steer_in = 0.0; truck.throttle = 0.0; truck.brake = 0.0; truck.handbrake = true; truck.winching = false; return
	var foot := feet(); var most := Pedals.of(settings, "most")
	if net.haul.seat:      # on a trailer: these are its controls now
		if bot.active: return
		var sx := axis(JOY_AXIS_LEFT_X, 0.12); net.haul.drive(clampf(float(key(KEY_A) or key(KEY_LEFT)) - float(key(KEY_D) or key(KEY_RIGHT)) - sx, -1, 1), clampf(maxf(float(key(KEY_W) or key(KEY_UP)), foot.x * most) - maxf(float(key(KEY_S) or key(KEY_DOWN)), foot.y), -1, 1)); return
	if bot.active: return
	var x := axis(JOY_AXIS_LEFT_X, 0.12)
	truck.steer_in = clampf(float(key(KEY_A) or key(KEY_LEFT)) - float(key(KEY_D) or key(KEY_RIGHT)) - x * absf(x) * 0.5 - x * 0.5, -1, 1)
	truck.throttle = maxf(float(key(KEY_W) or key(KEY_UP)) * (0.45 if key(KEY_SHIFT) else 1.0), foot.x * most)
	truck.brake = maxf(float(key(KEY_S) or key(KEY_DOWN)) * (0.45 if key(KEY_SHIFT) else 1.0), foot.y)
	truck.handbrake = key(KEY_SPACE) or held(JOY_BUTTON_A)
	# low range: the pedal picks a walking speed and the truck keeps it. The trigger right down, or Ctrl, is all the power there is.
	truck.crawl = 0.0; truck.manual = settings.get("manual") == true
	if truck.mode == 2:
		var trig := pow(maxf(foot.x, foot.y), 1.0 / 1.8); var pedal := maxf(truck.throttle, truck.brake)
		if pedal > 0.05 and not key(KEY_CTRL) and trig < 0.92: truck.crawl = Truck.crawl_speed(trig) if trig > 0.05 else Truck.CRAWL_SLOW if key(KEY_SHIFT) else Truck.CRAWL_KEY
	truck.winching = truck.winch_on and (truck.hook == 0 or net.crew.reel) and not obstacles.strapped() and (key(KEY_F) or held(JOY_BUTTON_X))
	truck.steer_in = net.haul.guide(truck.steer_in)

func _physics_process(dt: float) -> void:
	if state == "test" and not get_tree().paused: _drive_input()
	if state != "play" or get_tree().paused: return
	_drive_input(); _run_trail(dt)
	if not bot.active: upkeep.step(dt, not menu.is_open() and (key(KEY_V) or held(JOY_BUTTON_RIGHT_STICK)), not menu.is_open() and (key(KEY_B) or held(JOY_BUTTON_LEFT_STICK)))
	hour = fmod(hour + dt / 75.0, 24.0)

func _process(dt: float) -> void:
	if state == "play" and not get_tree().paused:
		_discover(); _daylight(); world.weather.dim(sun, sky, env)
		if absf(truck.global_position.x) > world.half - 13.0 or absf(truck.global_position.z) > world.half - 13.0 or truck.global_position.y < -20: to_camp()
		if truck.global_basis.y.y < 0.35 and truck.linear_velocity.length() < 1.0:
			flip_time += dt
			if flip_time > 1.0 and not net.crewed(): hud.hint = "Press %s to flip back over" % say("R", "D-pad down")
		else: flip_time = 0.0
	if _bumper[0] >= 0: _bumper[1] += dt
	if _bumper[1] > 0.38: var b: int = _bumper[0]; _bumper = [-1, 0.0]; _key(KEY_T if b == JOY_BUTTON_RIGHT_SHOULDER else KEY_L)
	_camera(dt); _audio(dt); _cable()
	var spin := 0.0; var g := false
	for w in truck.wheels: spin = maxf(spin, w.slip); g = g or w.grounded
	var v := truck.linear_velocity.length()
	if spin > 3.0 and g and state == "play" and snd.crash.get_playback_position() == 0.0: rumble(clampf(spin * 0.03, 0.08, 0.3), 0.0, 0.1)
	dust.global_position = truck.global_transform * Vector3(0, -0.35, truck.spec.base * 0.5 + 0.2)
	dust.emitting = g and wet.splash <= 0.0 and world.mud.depth_at(truck.global_position) < 0.03 and world.weather.wetness < 0.3 and (v > 7.0 or spin > 2.5) and not get_tree().paused
	(dust.mesh.material as StandardMaterial3D).albedo_color = Color(0.92, 0.94, 0.97) if world.snowy(truck.global_position) else Color(0.6, 0.5, 0.36)

func _cable() -> void: draw_cable(truck, cable.mesh)
func draw_cable(truck: Truck, im: ImmediateMesh) -> void:
	im.clear_surfaces()
	if not truck.winch_on: return
	var a := truck.global_transform * truck.hook_from if truck.hook != 0 or truck.roped else truck.global_transform * (truck.spec.cable as Vector3); var b := truck.winch_point
	var s := (b - a).normalized().cross(Vector3.UP).normalized() * 0.022
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k in 13:
		var t := k / 12.0; var p := a.lerp(b, t) - Vector3.UP * sin(t * PI) * (0.05 if truck.winching else 0.5)
		im.surface_add_vertex(p - s); im.surface_add_vertex(p + s); 
	im.surface_end(); im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k in 13:
		var t := k / 12.0; var p := a.lerp(b, t) - Vector3.UP * sin(t * PI) * (0.05 if truck.winching else 0.5)
		im.surface_add_vertex(p - Vector3.UP * 0.022); im.surface_add_vertex(p + Vector3.UP * 0.022)
	im.surface_end()

func _camera(dt: float) -> void:
	if state == "edit": return      # the map editor moves it
	if look and look.flying: look.fly(dt); return
	if roads and roads.on: return
	var who: Node3D = net.haul.focus(); var p := who.global_position; var on: Trailer = net.haul.seat
	if state == "title":
		var a := Time.get_ticks_msec() * 0.00006 + 2.6
		cam.global_position = p + Vector3(sin(a) * 9.0, 2.6, cos(a) * 9.0); cam.global_position.y = maxf(cam.global_position.y, world.height(cam.global_position.x, cam.global_position.z) + 1.0); cam.look_at(p + Vector3.UP * 0.9); return
	var jx := axis(JOY_AXIS_RIGHT_X, 0.15); var jy := axis(JOY_AXIS_RIGHT_Y, 0.15)
	if jx != 0.0 or jy != 0.0: cam_yaw -= jx * dt * 2.5; cam_pitch = clampf(cam_pitch + jy * dt * 1.6, -0.35, 1.0); cam_idle = 0.0
	cam_idle += dt
	if cam_idle > 1.6 and absf(net.haul.show_speed()) > (1.0 if on else 2.0):
		cam_yaw = lerp_angle(cam_yaw, 0.0, 1.0 - exp(-dt * 2.0)); cam_pitch = lerpf(cam_pitch, 0.0, 1.0 - exp(-dt * 2.0))
	if cam_mode == 2:
		cam.global_transform = who.global_transform * Transform3D(Basis(Vector3.UP, cam_yaw) * Basis(Vector3.RIGHT, -0.06 - cam_pitch), on.spec.seat + Vector3(0, 0.95, -0.12) if on else truck.spec.eye); cam.fov = 74; world.tree_mat.set_shader_parameter("target", Vector3(0, -9999, 0)); return
	cam.fov = 68
	var dist: float = [7.4, 11.5][cam_mode] * (1.15 if truck.spec.kind == "army" and not on else 1.0) + (net.haul.cam_back() if not on else 0.0)
	var f := -who.global_basis.z; f.y = 0; f = f.normalized() if f.length() > 0.1 else Vector3.FORWARD
	var dir := f.rotated(Vector3.UP, cam_yaw)
	var tilt := 0.27 + cam_pitch
	var want := p - dir * dist * cos(tilt) + Vector3.UP * (0.8 + dist * sin(tilt))
	if cam_idle < 1.6: cam_pos = cam_pos.lerp(want, 1.0 - exp(-dt * 16.0))
	else: cam_pos = cam_pos.lerp(want, 1.0 - exp(-dt * 5.5))
	var flat := cam_pos - p
	if flat.length() > dist * 1.5: cam_pos = p + flat.normalized() * dist * 1.5
	cam_pos.y = maxf(cam_pos.y, world.height(cam_pos.x, cam_pos.z) + 0.9)
	cam_look = cam_look.lerp(p + Vector3.UP * 1.0 + f * 1.2, 1.0 - exp(-dt * 14.0)) if cam_look.distance_to(p) < 20 else p
	cam.global_position = cam_pos; cam.look_at(cam_look); world.tree_mat.set_shader_parameter("target", p + Vector3.UP * 0.9)

func _audio(dt: float) -> void: noise.step(dt, state in ["play", "test"] and not get_tree().paused)

func _input(e: InputEvent) -> void:
	_notice_device(e)
	if Secrets.heard(self, e): get_viewport().set_input_as_handled(); menu.back(); return
	if not state in ["play", "test"] or menu.is_open(): return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= e.relative.x * 0.0035; cam_pitch = clampf(cam_pitch + e.relative.y * 0.003, -0.35, 1.0); cam_idle = 0.0

## With the manual gearbox the bumpers are the lever: a tap changes gear, holding one does its old job (range on the right, lockers on the left).
var _bumper := [-1, 0.0]        # which one is down, and for how long
func _bumpers(e: InputEvent) -> bool:
	if not (e is InputEventJoypadButton and e.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]) or not settings.get("manual") == true or menu.is_open() or not state in ["play", "test"]: return false
	if e.pressed: _bumper = [e.button_index, 0.0]
	elif _bumper[0] == e.button_index: _bumper = [-1, 0.0]; _key(KEY_Q if e.button_index == JOY_BUTTON_RIGHT_SHOULDER else KEY_Z)
	return true
func _key(k: Key) -> void: var e := InputEventKey.new(); e.physical_keycode = k; e.pressed = true; _unhandled_input(e)
func _unhandled_input(e: InputEvent) -> void:
	if _bumpers(e): return
	var k := KEY_NONE
	if e is InputEventKey and e.pressed and not e.echo: k = e.physical_keycode
	elif e is InputEventJoypadButton and e.pressed:
		if menu.is_open(): menu.pad_button(e.button_index); return
		k = {JOY_BUTTON_START: KEY_ESCAPE, JOY_BUTTON_BACK: KEY_M, JOY_BUTTON_Y: KEY_C, JOY_BUTTON_B: KEY_E, JOY_BUTTON_X: KEY_F, JOY_BUTTON_LEFT_SHOULDER: KEY_L, JOY_BUTTON_RIGHT_SHOULDER: KEY_T, JOY_BUTTON_DPAD_UP: KEY_H, JOY_BUTTON_DPAD_DOWN: KEY_R, JOY_BUTTON_DPAD_LEFT: KEY_TAB, JOY_BUTTON_DPAD_RIGHT: KEY_LAUNCH0}.get(e.button_index, KEY_NONE)
		if k == KEY_E and truck.winch_on: k = KEY_X      # B lets go of the winch first
	if k == KEY_NONE: return
	if look and world.bare and k == KEY_F8 and state == "play" and not menu.is_open(): look.toggle(); return
	if k == KEY_F11:
		var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN); return
	if menu.is_open():
		if k == KEY_ESCAPE or (k == KEY_M and menu.page == "map") or (k == KEY_TAB and menu.page == "garage"): menu.back()
		return
	if state == "test" and not k in [KEY_C, KEY_T, KEY_L, KEY_H, KEY_F, KEY_X, KEY_Q, KEY_Z]: vehedit.test_key(k); return
	if not state in ["play", "test"]: return
	if net.haul.seat and k in [KEY_TAB, KEY_T, KEY_L, KEY_X, KEY_G, KEY_J, KEY_K, KEY_N, KEY_LAUNCH0, KEY_F]: hud.toast("You are on the trailer", "Get off first with %s" % say("E", "B")); return
	if net.haul.seat and k == KEY_R:
		var tr: Trailer = net.haul.seat
		if tr == net.haul.mine and tr.rolled(): tr.put_on_ground(tr.global_position.x, tr.global_position.z, atan2(tr.global_basis.z.x, tr.global_basis.z.z)); snd.click.play()
		return
	if pen and (k == KEY_P or k == KEY_TAB and e is InputEventJoypadButton and not (at_camp() and not world.bare)): pen.press(); return
	if pen and pen.on() and k == KEY_R: pen.back_up(); return
	match k:
		KEY_ESCAPE: menu.show_pause()
		KEY_M: menu.show_map()
		KEY_F9: if DevTools.ON: menu.show_dev()
		KEY_TAB:
			if at_camp(): menu.show_garage()
			else: hud.toast("Garage is at camp", "Open the map with %s to find your way back" % say("M", "Back"))
		KEY_C: cam_mode = (cam_mode + 1) % 3; snd.click.play()
		KEY_T: truck.mode = (truck.mode + 1) % 3; snd.click.play(); hud.tip(["2H: two wheel drive", "4H: four wheel drive", "4L: low range"][truck.mode], ["Back wheels only. For roads and easy dirt.", "All four pull. For mud, sand and hills.", "All four wheels lock together. The pedal sets a slow, steady speed, also downhill. %s" % say("Shift is slower, Ctrl is full power.", "Trigger all the way down is full power.")][truck.mode])
		KEY_L:
			if truck.mode == 2: hud.tip("4L: all four locked", "In low range the wheels are always locked together. Lockers are for high range.")
			elif truck.level("lockers") > 0: truck.locked = not truck.locked; snd.click.play(); hud.tip("Lockers " + ("on" if truck.locked else "off"), "Left and right wheels turn together, so one in the air does not stop you. Harder to steer." if truck.locked else "Wheels turn freely again. Easier to steer.")
			else: hud.tip("No lockers yet", "They keep you moving with a wheel in the air. Buy them in the garage at camp.")
		KEY_Q, KEY_Z:      # the gear lever
			if not settings.get("manual") == true: hud.tip("Automatic gearbox", "It changes gear by itself. For your own hand on the lever, switch to manual on the Controls page.")
			elif truck.shift(1 if k == KEY_Q else -1): snd.click.play()
		KEY_H: truck.lights_on = not truck.lights_on; snd.click.play()
		KEY_R:
			if net.held(): pass
			elif net.crewed():      # with friends around, getting out of trouble is their job
				if Time.get_ticks_msec() < _sure: _sure = 0; use_checkpoint()
				else: _sure = Time.get_ticks_msec() + 4000; hud.toast("A friend can pull you out", "Press %s again to go back to the checkpoint. It costs the group the gold" % say("R", "D-pad down"), 4.0)
			else: recover()
		KEY_X: truck.winch_on = false; truck.hook = 0
		KEY_G, KEY_J, KEY_K, KEY_N, KEY_LAUNCH0: net.haul.press(k)
		KEY_F:
			if net.crew.busy() and not truck.winch_on and net.crew.hook(truck): snd.click.play(); hud.toast("Winch on %s" % net.who(truck.hook) if net.crew.reel else "Tow strap on %s" % net.who(truck.hook), "")
			elif truck.winch_on: pass
			elif obstacles.hook(truck): snd.click.play(); hud.toast("Winch on a log" if obstacles.rope.reel else "Tow strap on a log", "")
			elif truck.level("winch") == 0: hud.toast("No winch yet", "Buy one in the garage")
			elif not truck.winch_on:
				if truck.winch_attach(): snd.click.play(); hud.toast("Winch hooked", "Hold %s to pull, %s to let go" % [say("F", "X"), say("X", "B")])
				else: hud.toast("Nothing to hook onto", "Point the truck at a tree or a slope")
		KEY_E:
			var t := near_start()
			if net.haul.seat and net.haul.sit_key(): pass
			elif jobs.press(): pass
			elif t < 0 and net.haul.sit_key(): pass
			elif net.press(t): pass
			elif t >= 0: begin_trail(t, how_here(t))
			elif trail >= 0: end_trail(); hud.toast("Trail left", "Come back to the board to try again")

static var _first := true
static var _to_roads := false
static var _to_wheel := false       # after the big map is loaded: straight to driving
func _start_wheel() -> void:
	while warm != null and is_instance_valid(warm) and not warm.finished: await get_tree().process_frame
	if world.bare or used(slot): menu._go()
	else: menu._play_slot(slot)
func _open_roads() -> void:
	while warm != null and is_instance_valid(warm) and not warm.finished: await get_tree().process_frame
	roads.open()
## Start over on another map. "" is the normal one. A big map is opened for drawing, or with `play_it` to play on.
func change_map(folder: String, to_roads := false, to_wheel := false, play_it := false) -> void:
	_to_roads = to_roads; _to_wheel = to_wheel
	if pen: pen.finish()
	if not world.bare and state == "play": store()
	World.map_folder = folder; World.drawing = not play_it; get_tree().paused = false; get_tree().reload_current_scene()
## From driving to the title screen. Everything is saved, and friends go on without us.
func to_title() -> void:
	if pen: pen.finish()
	quit_trail(); store(); var stop := Time.get_ticks_msec() + 700
	while net.in_run() and not net.hosting and Time.get_ticks_msec() < stop: await get_tree().process_frame      # until the host knows that we left the trail, or it would put us back on it when we join again
	net.leave(); waypoint = null; truck.steer_in = 0.0; truck.throttle = 0.0; truck.brake = 0.0; truck.handbrake = true; truck.winching = false; menu.show_title()
func play() -> void:
	state = "play"; get_tree().paused = false; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	cam_pos = truck.global_position + truck.global_basis.z * 8 + Vector3.UP * 3; cam_look = truck.global_position

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and pen: pen.finish()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and truck and state == "play": store(); net.leave()
