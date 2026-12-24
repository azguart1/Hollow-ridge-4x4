class_name LooksPics
extends Node
## Pictures of every place, truck, trailer and piece of cargo where they stand in the world: -- --lookpics=FOLDER [--items=cabin,truck:oldmule] [--views=all] [--night=1]
var main
var bot
var cam: Camera3D
## item: [what to look at (from its middle), metres away, yaw, pitch]
const PLACES := {"cabin": [Vector3(0, 1.4, 0.5), 13.0, -0.62, 0.22], "tower": [Vector3(0, 7, 0), 24.0, 0.65, 0.0], "flag": [Vector3(3, 4.2, 0), 11.0, 0.5, 0.15], "mine": [Vector3(0, 1.6, 1.0), 12.5, 1.0, 0.24], "plane": [Vector3(0.5, 0.6, 0), 11.5, 2.0, 0.62], "mast": [Vector3(1.5, 10, 0), 32.0, 0.5, 0.0], "wagon": [Vector3(0, 0.9, 0), 7.5, 2.2, 0.2], "stones": [Vector3(0, 0.6, 0), 21.0, 2.4, 0.72],
	"bigtree": [Vector3(0, 12, 0), 38.0, 3.6, 0.12], "dock": [Vector3(0.6, 0.3, -6), 15.0, 0.9, 0.28], "tents": [Vector3(0, 0.8, 1.8), 12.0, 0.35, 0.28], "mill": [Vector3(0.8, 0.8, 1.0), 14.0, -0.1, 0.34], "garage": [Vector3(1.5, 2.4, -10), 20.0, 0.38, 0.12], "crate": [Vector3(0.2, 1.1, 0), 5.0, 0.6, 0.2]}
const ART := {"trailboard": [Vector3(0, 1.4, 0), 5.5], "playboard": [Vector3(0, 1.3, 0), 5.5], "sideboard": [Vector3(0, 1.3, 0), 4.2], "ford": [Vector3(-0.4, 1.1, 0), 5.0], "typed": [Vector3(0, 1.4, 0), 5.0], "post": [Vector3(0.8, 1.3, 0), 6.5], "flag": [Vector3(0.4, 1.4, 0), 5.0], "pallet": [Vector3(0, 0.1, 0), 3.5], "camera": [Vector3(3.6, 1.1, 0), 4.2], "ribbon": [Vector3(0.3, 1.1, 0), 4.0], "trunk": [Vector3.ZERO, 6.0], "rack": [Vector3.ZERO, 3.5], "sacks": [Vector3(0, 0.2, 0), 3.0], "person": [Vector3(0, 0.5, 0), 2.6]}
func run(dir: String) -> void:
	for k in 20: await get_tree().process_frame
	main.menu.visible = false; main.hud.visible = false; main.truck.visible = false; main.set_process(false); cam = Camera3D.new(); cam.fov = 45; cam.near = 0.12; cam.far = 3200; main.add_child(cam); cam.make_current(); get_viewport().size = Vector2i(1600, 900)
	var items := Array(bot.arg("items").split(",", false)); var night: bool = bot.arg("night") != ""; var all_: bool = bot.arg("views") == "all"
	if items.is_empty():
		items = PLACES.keys(); for t in ["homesteader", "oldmule"]: items.append_array(["truck:" + t, "truck+:" + t])
		for t in Trailer.TRAILERS: items.append("trailer:" + t)
		for a in ART: items.append("art:" + a)
		for c in JobLibrary.CARGO: items.append("cargo:" + c)
	main.hour = 21.5 if night else float(bot.arg("hour")) if bot.arg("hour") != "" else 13.0
	for s: String in items: await one(dir, s, night, all_)
	var z := ZIPPacker.new(); z.open(dir + "/all.zip")      # one file is quicker to fetch
	for f in DirAccess.get_files_at(dir): if f.ends_with(".jpg"): z.start_file(f); z.write_file(FileAccess.get_file_as_bytes(dir + "/" + f)); z.close_file()
	z.close(); print("LOOKPICS DONE"); get_tree().quit()
func ground(x: float, z: float) -> float: return main.world.height(x, z)
func one(dir: String, s: String, night: bool, all_: bool) -> void:
	var made: Node3D = null; var at := Transform3D(); var look := Vector3.ZERO; var far := 8.0; var yaw := 0.45; var pitch := 0.2; var W: World = main.world; var id := s.get_slice(":", 1) if ":" in s else s; var kind := s.get_slice(":", 0) if ":" in s else "place"
	var c := Vector3(W.data.camp[0], 0, W.data.camp[2]) + Vector3(-1, 0, 0); c.y = ground(c.x, c.z)
	if kind == "place":
		var v: Array = PLACES[id]; look = v[0]; far = v[1]; yaw = v[2]; pitch = v[3]
		if id == "garage": at = W.camp_node.transform
		elif id == "crate": at = W.crate_nodes[0].transform
		else: for i in W.data.landmarks.size(): if W.data.landmarks[i].kind == id: at = W.landmark_nodes[i].transform
	elif kind.begins_with("truck"):
		var up := {}; for u in Truck.UPGRADES: up[u] = mini(9 if "+" in kind else 0, Truck.UPGRADES[u].costs.size())
		var t := Truck.new(); t.freeze = true; main.add_child(t); t.setup(null, id, up, main.PAINTS[Truck.TRUCKS[id].paint], 0.7 if "!" in kind else 0.0); t.lights_on = night
		for w in t.wheels: w.length = t.travel * 0.58
		made = t; at = Transform3D(Basis(), c + Vector3(0, t.stands(), 0)); look = Vector3(0, 0.0, 0); far = 7.4 if id != "oldmule" else 9.4; yaw = 3.75; pitch = 0.16
	elif kind == "trailer":
		var t := Trailer.new(); main.add_child(t); t.setup(null, id, true); t.set_process(false); made = t; at = Transform3D(Basis(), c + Vector3(0, t.radius + 0.14 - t.hard, 0)); look = Vector3(0, 0.4, 0); far = 8.8 if t.long > 2.5 else 6.6; yaw = 3.8; pitch = 0.33
		for w in t.wheels: w.node.position = w.at - Vector3(0, 0.14, 0)
	elif kind == "cargo": made = JobArt.cargo(JobLibrary.CARGO[id]); var z: Vector3 = JobLibrary.CARGO[id].size; look = Vector3(0, z.y * 0.5, 0); far = z.length() * 1.7 + 0.8; at.origin = c; yaw = 0.6; pitch = 0.3
	elif kind == "art": made = art(id); at.origin = c + Vector3(0, {"trunk": 0.28, "rack": 0.5, "person": 0.5}.get(id, 0.0), 0); look = ART[id][0]; far = ART[id][1]
	if made: if not made.is_inside_tree(): main.add_child(made)
	if made: made.transform = at
	main._daylight(); W.tree_mat.set_shader_parameter("target", at * look); var views := [[yaw, pitch, far, "", look]]
	if all_: views.append_array([[yaw + 1.6, pitch, far, "_b", look], [yaw + 3.1, pitch + 0.1, far, "_c", look], [yaw + 4.7, pitch, far, "_d", look], [yaw + 0.3, pitch, far * 0.45, "_e", look], [yaw + 2.0, 0.75, far * 0.9, "_f", look]])
	if all_ and made is Truck: views.append_array([[0.0, 0.0, 0.0, "_eye", look], [PI * 0.5, 0.02, far, "_side", look], [PI, 0.05, far, "_front", look], [0.0, 0.05, far, "_rear", look]])
	var sheet: Image = null
	for v in views:
		var p: Vector3 = at * (v[4] as Vector3); var b := at.basis.orthonormalized() if kind == "place" and id != "crate" else Basis(); cam.position = p + b * (Vector3(sin(v[0]) * cos(v[1]), sin(v[1]), cos(v[0]) * cos(v[1])) * v[2]); cam.position.y = maxf(cam.position.y, maxf(ground(cam.position.x, cam.position.z), W.water_level(cam.position) if W.water_depth(cam.position) > 0.0 else -99.0) + 1.0)
		cam.fov = 45.0
		if v[3] == "_eye": cam.global_transform = made.global_transform * Transform3D(Basis(Vector3.RIGHT, -0.06), made.spec.eye); cam.fov = 74.0
		else: cam.look_at(p)
		for k in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw; var pic := get_viewport().get_texture().get_image(); var nm := "%s/%s" % [dir, s.replace(":", "_").replace("+", "_built").replace("!", "_hurt")]
		if not all_: pic.save_jpg("%s%s.jpg" % [nm, "_night" if night else ""], 0.93); continue
		if sheet == null: var rows := ceili(views.size() / 2.0); sheet = Image.create(1920, 540 * rows, false, Image.FORMAT_RGB8)      # all sides on one sheet
		pic.convert(Image.FORMAT_RGB8); pic.resize(960, 540, Image.INTERPOLATE_LANCZOS); var q := views.find(v); sheet.blit_rect(pic, Rect2i(0, 0, 960, 540), Vector2i(q % 2 * 960, q / 2 * 540))
		if q == views.size() - 1: sheet.save_jpg("%s_sheet%s.jpg" % [nm, "_night" if night else ""], 0.88)
	if made: made.free()
func _word(n: Node3D, t: String, px: float, at: Vector3, col := Color(1, 0.9, 0.68), fs := 72) -> void: var l := Label3D.new(); l.text = t; l.font_size = fs; l.pixel_size = px; l.outline_size = 10; l.modulate = col; l.position = at; n.add_child(l)
## Boards are put up by other scripts, so they are made here once more, with words.
func art(id: String) -> Node3D:
	var n := Node3D.new()
	match id:
		"trailboard": Boards.big(n, 1.2, 1.9, 2.5); _word(n, "TIMBER RUN\n★★☆☆", 0.0042, Vector3(0, 1.9, 0.07))
		"playboard": Boards.big(n, 0.8, 1.85, 2.3); _word(n, "TABLE ROCK", 0.0042, Vector3(0, 1.85, 0.07))
		"sideboard": n.scale = Vector3.ONE * 1.3; Boards.small(n, Vector2(1.5, 0.36), Vector3(0.12, 1.5, 0.05), 1.75); var m := MeshInstance3D.new(); m.mesh = SideTrails.badge(3); m.position = Vector3(-0.42, 1.5, 0.09); m.material_override = TruckModel.mat(SideTrails.COLOR[3], 0.6); n.add_child(m); _word(n, "Tailbone", 0.0034, Vector3(0.24, 1.5, 0.09), Color(1, 0.93, 0.75), 64)
		"ford": Boards.depth_post(n, Vector3(-0.9, 0, 0), -0.4, 0.0, true); Boards.depth_post(n, Vector3(-1.9, 0, 0.6), -0.4, 0.0, false); Boards.ford(n, Transform3D(Basis(), Vector3(0.7, 0, 0))); Boards.done(n, 320.0); _word(n, "DEEP", 0.0038, Vector3(0.7, 1.45, 0.065), Color(1, 0.55, 0.4), 64)
		"typed": n.free(); return PlankSign.build({"planks": [{"text": "Mud Hole", "arrow": "both", "tag": ""}, {"text": "Camp", "arrow": "left", "tag": ""}]}, null)
		_: n.free(); return {"post": JobArt.post.bind("Miller's Cabin"), "flag": JobArt.flag.bind(Color(1, 0.5, 0.1), 2.6), "pallet": JobArt.pallet, "camera": JobArt.camera_post.bind(Color(0.3, 0.7, 0.9)), "ribbon": JobArt.ribbon.bind(Color(0.9, 0.4, 0.1)), "trunk": JobArt.trunk.bind(4.0, 0.3), "rack": JobArt.rack.bind(Vector2(1.3, 1.6)), "sacks": JobArt.sacks, "person": TrailerModel.person}[id].call()
	return n
