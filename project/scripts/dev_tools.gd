class_name DevTools
## Shortcuts for testing: money, the No-Roll trucks and going anywhere at once. Pause menu, or F9 while driving.
## Set ON to false to take all of it out of a release.
const ON := true
const MONEY := [1000, 10000, 100000]
const MOST_MONEY := 99999999
static var _was := []            # where we stood before the last jump: [place, which way]
static var _all := 0             # which list the page shows

static func show(m: Menu) -> void:
	var main: Node = m.main; var was := m._open("dev"); m._shade(0.8); var save: Dictionary = main.save
	var v := m._col(60, 40, 440); m._label(v, "Dev tools", 44, Color(1, 0.86, 0.6)); m._label(v, "$%d" % int(save.money), 28, Color(0.75, 0.9, 0.6))
	if not main.world.bare and not main.world.big:
		var Y := RockYard.open; m._label(v, "Proving ground", 23, Color(1, 0.7, 0.35))
		if Y == null: m._btn(v, "Go there: 47 rows to test trucks on", func(): var no := RockYard.start(main); m.shut(); if no != "": main.hud.toast("Not now", no, 7.0))
		else:
			for all in [true, false]:
				var g := HBoxContainer.new(); g.add_theme_constant_override("separation", 6); v.add_child(g); m._label(g, "Built" if all else "Stock", 17).custom_minimum_size.x = 60
				for q in RockYard.TRUCKS: var b := m._btn(g, q[1], func(): Y.drive(q[0], all); m.shut(), not (save.truck == q[0] and Y.built == all)); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_theme_font_size_override("font_size", 18)
			m._label(v, "Keys 1, 2, 3 change the truck, 4 built or stock, 5 see-through body, R starts the row again", 15, Color(0.75, 0.85, 0.65))
			m._label(v, "Go to row", 17); var rows := GridContainer.new(); rows.columns = 10; rows.add_theme_constant_override("h_separation", 5); rows.add_theme_constant_override("v_separation", 5); v.add_child(rows)
			for k in RockYard.ROWS.size():
				var b := m._btn(rows, str(k + 1), func(): Y.go_to(k); m.shut()); b.tooltip_text = RockYard.ROWS[k][0]; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.add_theme_font_size_override("font_size", 16)
			m._btn(v, "Leave the proving ground", func(): var no := Y.leave(); m.shut(); if no != "": main.hud.toast("Not now", no, 7.0))
			m._btn(v, "Close", m.shut).grab_focus.call_deferred(); return
	m._label(v, "Money", 23, Color(1, 0.7, 0.35)); var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); v.add_child(h)
	for n in MONEY: m._btn(h, "+$%s" % _commas(n), func(): money(main, n); show(m)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m._btn(v, "Back to $0", func(): main.save.money = 0; main.store(); show(m))
	m._label(v, "Trucks", 23, Color(1, 0.7, 0.35))
	for id in secret_trucks():
		var here: bool = save.truck == id; m._btn(v, "%s   %s" % [Truck.TRUCKS[id].name, "Driving now" if here else "Drive it now"], func(): drive(main, id); m.shut(), not here)
	m._label(v, "It stays in your garage. Switch back there.", 15, Color(0.75, 0.85, 0.65))
	m._label(v, "Teleport", 23, Color(1, 0.7, 0.35)); m._btn(v, "Pick a spot on the map", func(): on_map(m)); m._btn(v, "Camp", func(): jump(main, _camp(main), PI); m.shut())
	m._btn(v, "Back to where I was", func(): back(main); m.shut(), not _was.is_empty())
	m._btn(v, "Close", m.shut)
	var r := m._col(560, 48, 980); m._label(r, "Teleport to", 30, Color(1, 0.7, 0.35)); h = HBoxContainer.new(); h.add_theme_constant_override("separation", 8); r.add_child(h)
	for k in 3: var b := m._btn(h, ["Roads" if main.world.big else "Trails", "Side trails", "Places"][k], func(): _all = k; show(m)); if k == _all: b.add_theme_color_override("font_color", Color(1, 0.7, 0.35))
	var s := ScrollContainer.new(); s.custom_minimum_size = Vector2(960, 700); s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; s.follow_focus = true; r.add_child(s); var l := GridContainer.new(); l.columns = 2; l.add_theme_constant_override("h_separation", 22); l.add_theme_constant_override("v_separation", 6); s.add_child(l)
	for q in spots(main, _all):
		var row := HBoxContainer.new(); row.custom_minimum_size.x = 455; row.add_theme_constant_override("separation", 6); l.add_child(row)
		if q.tag >= 0: row.add_child(main.signs.icon(q.tag, 30.0))
		var n := m._label(row, q.name, 19); n.size_flags_horizontal = Control.SIZE_EXPAND_FILL; n.clip_text = true
		for g in q.go: m._btn(row, g[0], func(): jump(main, g[1], g[2], _all < 2); m.shut()).add_theme_font_size_override("font_size", 17)
	if was >= 0: m._refocus(was)
	else: h.get_child(_all).grab_focus()

static func _commas(n: int) -> String: return "%d,000" % (n / 1000)
static func money(main: Node, n: int) -> void: main.save.money = mini(int(main.save.money) + n, MOST_MONEY); main.store()
static func secret_trucks() -> Array: return Truck.TRUCKS.keys().filter(func(id): return Truck.TRUCKS[id].get("secret", false))
## Puts a truck in the garage and swaps to it right here.
static func drive(main: Node, id: String) -> void:
	if not main.save.owned.has(id): main.save.owned.append(id)
	var p: Vector3 = main.truck.global_position; var yaw: float = main.truck.global_rotation.y; if main.net.haul.parked and main.net.haul.parked.id == id: main.net.haul.put_away()      # it was waiting outside: there is only one of it
	main.save.truck = id; main.respawn_truck(false); _stand(main, p, yaw); main.store(); main.hud.toast(Truck.TRUCKS[id].name, "It is in your garage too")

# ---------- going places
static func _camp(main: Node) -> Vector3: var c: Array = main.world.data.camp; return Vector3(c[0], c[1], c[2] + 1.0)
## What the page lists: [{name, tag, go: [[button, place, which way]]}].
static func spots(main: Node, which: int) -> Array:
	var W: Dictionary = main.world.data; var out := []
	if main.world.big and which != 1:      # the big map: its roads, and its regions and places
		if which == 0: for r in main.world.info.get("roads", []): var a: Array = r.pts[0]; var b: Array = r.pts[-1]; out.append({"name": r.name, "tag": -1, "go": [["Start", Vector3(a[0], a[1], a[2]), 0.0], ["End", Vector3(b[0], b[1], b[2]), 0.0]]})
		if which == 2: for r in main.world.info.regions: out.append({"name": r.name, "tag": -1, "go": [["Go", Vector3(r.at[0], 0, r.at[1]), 0.0]]})
		if which == 0 or W.landmarks.is_empty(): return out
	if which == 2:
		if main.net and not main.net.on or MapPacks.on().has(YARD): out.append({"name": "Mud test yard", "tag": -1, "go": [["Go", YARD_AT, PI]]})      # it is a map pack, switched on by going there
		for q in W.landmarks: out.append({"name": q.name, "tag": -1, "go": [["Go", Vector3(q.pos[0], q.pos[1], q.pos[2]), 0.0]]})
		return out
	for t in (W.trails if which == 0 else main.side.list):
		var n: int = t.pts.size(); var at := func(i: int) -> Vector3: return Vector3(t.pts[i][0], t.pts[i][1], t.pts[i][2])
		# on the board of a big trail, and at the far end where it starts the other way
		var a := mini(10, n / 4) if which == 0 else 0; var b := n - 1 - (12 if which == 0 else 0)
		if which == 0:      # as near the start board as the game wants for starting it
			var s: Vector3 = main.starts[out.size()]; for i in range(1, n / 4): if at.call(i).distance_to(s) < at.call(a).distance_to(s): a = i
		out.append({"name": t.name, "tag": main.signs.find(t.name), "go": [["Start", at.call(a), _look(at.call(a), at.call(a + 2))], ["End", at.call(b), _look(at.call(b), at.call(b - 2))]]})
	return out
static func _look(a: Vector3, b: Vector3) -> float: return atan2(a.x - b.x, a.z - b.z)
static func on_map(m: Menu) -> void: m.show_map(); m.map_rect.jumping = true
static func jump(main: Node, p: Vector3, yaw: float, on_trail := false) -> void:
	if main.net.haul.riding(): main.hud.toast("You are strapped on a trailer", "Get off it first"); return
	if main.trail >= 0 or main.net.in_run(): main.quit_trail()
	if p == YARD_AT and not yard(main): main.hud.toast("That did not work", "The mud yard pack is missing"); return
	_was = [main.truck.global_position, main.truck.global_rotation.y]
	if main.world.big: main.look.jump(p.x, p.z); return
	_stand(main, good(main, p, on_trail), yaw); main.hud.toast("Teleported", "")
## Six pits next to each other behind camp, one for each kind of mud: maps/mud_yard. It stays until it is switched off on the Map editor page.
const YARD := "mud_yard"
const YARD_AT := Vector3(21, 17, -86)
static func yard(main: Node) -> bool:
	if MapPacks.on().has(YARD): return true
	if main.net.on or MapPacks.dir_of(YARD) == "": return false
	MapPacks.set_on("penny_loop", false); MapPacks.set_on(YARD, true); main.packs.play(); return main.packs.awake      # Penny Loop lies in the same field
static func back(main: Node) -> void: if not _was.is_empty(): jump(main, _was[0], _was[1])
static func _stand(main: Node, p: Vector3, yaw: float) -> void:
	var t: Truck = main.truck; var q := Vector3(p.x, maxf(main.world.height(p.x, p.z), p.y - 1.0) + 1.2, p.z); t.place(q, yaw, main.world.normal(p.x, p.z)); main.cam_pos = q + Vector3(sin(yaw), 0, cos(yaw)) * 8.0 + Vector3.UP * 3.0; main.cam_look = q; main.cam_yaw = 0.0
## The nearest place to p where a truck can stand: not under water, not on a wall, nothing in the way. A trail itself may be steeper.
static func good(main: Node, p: Vector3, on_trail := false) -> Vector3:
	var W: World = main.world; var edge: float = main.world.half - 60.0; var x := clampf(p.x, -edge, edge); var z := clampf(p.z, -edge, edge)
	for far in [0.0, 3.0, 6.0, 10.0, 15.0, 22.0, 30.0, 45.0, 65.0, 90.0, 130.0]:
		for k in (1 if far == 0.0 else 12):
			var a: float = k * TAU / 12.0; var qx := clampf(x + sin(a) * far, -edge, edge); var qz := clampf(z + cos(a) * far, -edge, edge); var q := Vector3(qx, W.height(qx, qz), qz)
			if W.water_depth(q) < 0.4 and W.normal(qx, qz).y > (0.8 if far == 0.0 and on_trail else 0.9) and _open(main, q): return q
	return Vector3(x, W.height(x, z), z)
static func _open(main: Node, q: Vector3) -> bool:
	var shape := SphereShape3D.new(); shape.radius = 1.3; var a := PhysicsShapeQueryParameters3D.new(); a.shape = shape; a.collision_mask = 1; a.exclude = [main.truck.get_rid()]
	# clear of the ground itself, on a slope too
	a.transform = Transform3D(Basis.IDENTITY, q + main.world.normal(q.x, q.z) * 1.75); return main.get_world_3d().direct_space_state.intersect_shape(a, 1).is_empty()
