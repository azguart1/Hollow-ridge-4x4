class_name WorldPics
extends Node
## Pictures of how the world looks, always from the same spots, and what each costs to draw: -- --worldpics=FOLDER (needs a window)
## The big map has its own list: -- --bigworldpics=FOLDER. --only=n1,x3 takes some.
var main
var bot: TestDriver
## name: [camera x, z, metres up, look at x, z, metres up, hour, rain]. With "trail" or "road" a truck stands there and the camera is behind it.
const SPOTS := {
	"n1_forest_morning": {"trail": [1, 120], "hour": 10.0, "yaw": 0.35}, "n2_lake_sunrise": {"from": [-40, 40, 5], "to": [150, 190, 4], "hour": 6.7}, "n3_muddy_creek_midday": {"trail": [2, 128], "hour": 12.5, "yaw": -0.3},
	"n4_summit_afternoon": {"from": [-250, -390, 34], "to": [-437, -571, 10], "hour": 15.0}, "n5_ridge_night": {"trail": [4, 420], "hour": 21.0, "yaw": 0.25, "lamps": true},
	"x1_ground_close": {"from": [40, -96, 1.5], "to": [47, -84, 0.0], "hour": 10.5}, "x2_bog": {"truck": [-323, 39, -334, 42], "hour": 11.0, "yaw": 0.5}, "x3_bog_rain": {"truck": [-323, 39, -334, 42], "hour": 11.0, "yaw": 0.5, "rain": 1.0}, "x4_side_trail": {"side": 12, "hour": 14.0, "yaw": 0.0}, "x5_ridge_dusk": {"trail": [4, 420], "hour": 17.9, "yaw": 1.1},
	"x6_creek_ford": {"from": [-528, 118, 5.0], "to": [-540, 101, 0], "hour": 13.0}, "x7_rocks": {"trail": [3, 200], "hour": 16.5, "yaw": 0.4}, "x8_dust": {"trail": [0, 40], "hour": 16.0, "yaw": 2.6, "gas": 3.2}, "x9_mud_spray": {"truck": [-323, 39, -334, 42], "hour": 11.0, "yaw": 2.5, "gas": 1.6}, "xa_lake_noon": {"from": [90, 150, 3], "to": [40, 60, 0], "hour": 12.0}}
const BIG := {
	"b1_home_valley_morning": {"from": [-420, 700, 60], "to": [250, -900, 40], "hour": 8.0}, "b2_red_rock_sunset": {"from": [1290, 560, 75], "to": [1650, 200, 0], "hour": 17.2}, "b3_road_midday": {"road": [0, 0.35], "hour": 12.0, "yaw": 0.25},
	"b4_granite_lake_dusk": {"from": [-1150, -1250, 40], "to": [-1650, -1800, 0], "hour": 18.0}, "b5_north_ridge_midday": {"from": [900, -2750, 45], "to": [1300, -1950, 60], "hour": 11.0},
	"y1_road_edge": {"road": [3, 0.5], "hour": 9.5, "yaw": 0.6}, "y2_sand": {"from": [1750, 1950, 14], "to": [2350, 2150, 5], "hour": 16.0}, "y3_swamp": {"from": [560, 1900, 24], "to": [330, 2190, 0], "hour": 8.5}, "y4_creek": {"from": [-470, 1130, 16], "to": [-330, 1330, 0], "hour": 10.0}, "y5_road_rain": {"road": [0, 0.35], "hour": 12.0, "yaw": 0.25, "rain": 1.0}, "y6_road_night": {"road": [0, 0.35], "hour": 21.5, "yaw": 0.1, "lamps": true}}
func frames(k: int) -> void:
	for i in k: await get_tree().process_frame
func ticks(k: int) -> void:
	for i in k: await get_tree().physics_frame

func run(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir); var w: World = main.world; var list: Dictionary = BIG if w.bare else SPOTS; var only := bot.arg("only"); seed(7)
	main.menu._go(); bot.active = true; main.save.up = {"ridgeback": {"lift": 1, "tires": 1, "lights": 1}}; main.respawn_truck(true); main.hud.visible = false; main.hud.set_process(false); main.jobs.quiet = true; if main.pen: main.pen.visible = false; main.pen.set_process(false)
	main.jobs.wipe(); await frames(3)
	for k in list:
		if only != "" and not Array(only.split(",")).any(func(o): return k.begins_with(o)): continue
		await one(k, list[k], dir)
	print("WORLD PICTURES DONE"); get_tree().quit()

func one(nm: String, v: Dictionary, dir: String) -> void:
	var w: World = main.world; var t: Truck = main.truck; main.set_process(false); main.hour = v.hour; main.state = "play"; w.weather.rain(v.get("rain", 0.0), true); t.throttle = 0.0; t.handbrake = true; var cam: Camera3D = main.cam; var aim := Vector3(0, -9999, 0)
	if v.has("from"):
		var a := Vector3(v.from[0], maxf(w.height(v.from[0], v.from[1]), w.water) + v.from[2], v.from[1]); cam.global_position = a; cam.look_at(Vector3(v.to[0], w.height(v.to[0], v.to[1]) + v.to[2], v.to[1]))
		if w is BigWorld: w.settle(a)
	else:
		var p: Vector3; var q: Vector3
		if v.has("trail"): p = main.pt(v.trail[0], v.trail[1]); q = main.pt(v.trail[0], v.trail[1] + 2)
		elif v.has("side"): p = main.side.point(v.side, 20); q = main.side.point(v.side, 22)
		elif v.has("road"):
			var r: Array = _roads()[v.road[0]]; var i := int(r.size() * float(v.road[1])); q = Vector3(r[i + 1][0], 0, r[i + 1][1]); p = Vector3(r[i][0], 0, r[i][1]).lerp(q, 0.4)
		else: p = Vector3(v.truck[0], 0, v.truck[1]); q = Vector3(v.truck[2], 0, v.truck[3])
		p.y = w.height(p.x, p.z); t.global_position = p + Vector3.UP
		if w is BigWorld: w.settle(p)
		t.place(p + Vector3.UP * (0.9 + (w.mud.thick(p.x, p.z) if not w.bare else 0.0)), atan2(p.x - q.x, p.z - q.z), w.normal(p.x, p.z)); t.lights_on = v.has("lamps"); await ticks(100)
		if v.has("gas"): main.set_process(true); t.handbrake = false; t.mode = 1; t.throttle = 1.0; main.cam_yaw = v.yaw; main.cam_idle = 0.0; await ticks(int(v.gas * 120.0)); main.set_process(false); t.throttle = 1.0
		p = t.global_position; var f := -t.global_basis.z; f.y = 0.0; f = f.normalized(); var e := p - f.rotated(Vector3.UP, v.yaw) * 7.2 + Vector3.UP * 2.7; e.y = maxf(e.y, w.height(e.x, e.z) + 1.0); cam.global_position = e; cam.look_at(p + Vector3.UP + f * 1.2); aim = p + Vector3.UP * 0.9
		if w is BigWorld: w.settle(e)
	w.tree_mat.set_shader_parameter("target", aim); cam.make_current(); main._daylight(); w.weather.dim(main.sun, main.sky, main.env)
	if not v.has("gas"): await frames(14)
	else: await frames(2)
	await RenderingServer.frame_post_draw; main.get_viewport().get_texture().get_image().save_png(dir + "/" + nm + ".png")
	var tri := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME); var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME); var gpu := 0.0; var view: RID = main.get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(view, true); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); await frames(6); var t0 := Time.get_ticks_usec(); const MANY := 60
	for k in MANY: await get_tree().process_frame; gpu += RenderingServer.viewport_get_measured_render_time_gpu(view) / MANY
	var whole := (Time.get_ticks_usec() - t0) / 1000.0 / MANY; RenderingServer.viewport_set_measure_render_time(view, false)
	print("PIC %s  triangles %d  draw calls %d  graphics card %.2f ms  whole frame %.2f ms" % [nm, tri, calls, gpu, whole]); main.set_process(true); t.throttle = 0.0
func _roads() -> Array:
	var d = JSON.parse_string(FileAccess.get_file_as_string(BigWorld.MAP + "/main_roads.json")); return d.lines.map(func(l): return l.points)
