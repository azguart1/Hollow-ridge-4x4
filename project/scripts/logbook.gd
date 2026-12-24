class_name Logbook
## The page in the pause menu with everything you have done. Nothing here can be lost, and nothing runs out.

const GOLD := Color(1, 0.82, 0.35); const DIM := Color(0.62, 0.62, 0.57)
const MEDALS := [Color(0.3, 0.32, 0.3), Color(0.72, 0.45, 0.25), Color(0.78, 0.8, 0.82), Color(1, 0.8, 0.3)]
## How many of the mastery paints this truck has.
static func paints_for(save: Dictionary, id: String) -> int:
	var n := 0
	for l in JobLibrary.MASTERY: n += int(not l.paint.is_empty() and int(save.mastery.get(id, 0)) >= l.at)
	return n
const PARTS := [["Trails", "Medals for every big trail, in every truck."], ["Objectives", "What you have done out there, and how pay works."], ["Trucks", "Every job counts for the truck you did it in."], ["Places", "Places, supply crates and hill flags."], ["Side trails", "Narrow ways through the hills, both ways."]]
static func _open_page(m: Menu, p: int) -> void: if m.page == "log": m.log_page = p; m.show_log()

static func show(m: Menu) -> void:
	var save: Dictionary = m.main.save; var all := 0
	for k in save.jobs: all += int(save.jobs[k])
	var a := PausePage._strip(m, "log", "Logbook", "%d jobs done, $%d earned" % [all, int(save.earned)]); MenuKit.tabs(m, a, PARTS, m.log_page, func(i): _open_page(m, i)); PausePage._gap(a[0], 14); PausePage._add(m, a, "Back", "To the pause menu.", m.back)
	MenuKit.relight(m, a[2], m.log_page)
	var r := MenuKit.card(m, MenuKit.WIDEST, 40.0)
	match m.log_page:
		0: _trails(m, r, save)
		1: _objectives(m, r, save)
		2: _trucks(m, r, save)
		3: _places(m, r, save)
		4: _sides(m, r)
	MenuKit.link(m)
static func _grid(p: Node, cols: int, gap := 34) -> GridContainer: var g := GridContainer.new(); g.columns = cols; g.add_theme_constant_override("h_separation", gap); g.add_theme_constant_override("v_separation", 13); p.add_child(g); return g
static func _medal(m: Menu, g: Node, n: int) -> void:
	var c := CenterContainer.new(); c.custom_minimum_size = Vector2(98, 30); g.add_child(c); m._label(c, "●" if n > 0 else "○", 28, MEDALS[n])
static func _trails(m: Menu, r: Node, save: Dictionary) -> void:
	if m.main.world.data.trails.is_empty(): m._label(r, "Medals", 30, MenuKit.TITLE); MenuKit.para(m, r, "No big trails on this map yet. The other pages show what there is to do here.", 19, DIM); return
	m._label(r, "Medals", 30, MenuKit.TITLE); var trucks: Array = VehicleFiles.game.keys().filter(func(t): return not Secrets.hidden(save, t)).slice(0, 6); var g := _grid(r, 4 + trucks.size(), 6); m._label(g, ""); m._label(g, ""); m._label(g, ""); m._label(g, "Best", 17, DIM)
	for t in trucks: var l := m._label(g, Truck.TRUCKS[t].name, 15, Color(0.96, 0.93, 0.85) if save.owned.has(t) else DIM); l.custom_minimum_size.x = 98; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.autowrap_mode = TextServer.AUTOWRAP_WORD
	for t in m.main.world.data.trails:
		var d: Dictionary = save.trails.get(t.name, {}); g.add_child(m.main.signs.icon(m.main.signs.find(t.name), 34.0)); m._label(g, t.name, 20).custom_minimum_size.x = 156; m._label(g, "★".repeat(int(t.stars)), 18, Color(1, 0.7, 0.35)).custom_minimum_size.x = 76
		m._label(g, "%d:%02d" % [int(d.time) / 60, int(d.time) % 60] if not d.is_empty() and float(d.time) < 1e8 else "", 18, DIM).custom_minimum_size.x = 62; var by: Dictionary = d.get("by", {})
		for k in trucks: _medal(m, g, clampi(int(by.get(k, 0)), 0, 3))
	var older: Array = m.main.world.data.trails.filter(func(t): return save.trails.has(t.name) and not save.trails[t.name].has("by"))
	if older.size() > 0: MenuKit.para(m, r, "From before trucks were counted: " + ", ".join(older.map(func(t): return "%s %s" % [t.name, ["", "bronze", "silver", "gold"][clampi(int(save.trails[t.name].medal), 0, 3)]])), 17, DIM)
	var key := HBoxContainer.new(); key.add_theme_constant_override("separation", 10); r.add_child(key)
	for i in [1, 2, 3]: m._label(key, "●", 24, MEDALS[i]); m._label(key, ["", "Bronze: finished", "Silver: a little help or damage", "Gold: clean run"][i] + "     ", 17, DIM)
static func _objectives(m: Menu, r: Node, save: Dictionary) -> void:
	m._label(r, "Objectives", 30, MenuKit.TITLE); var g := _grid(r, 3); g.add_theme_constant_override("v_separation", 7)
	for id in JobLibrary.TYPES:
		var t: Dictionary = JobLibrary.TYPES[id]
		if t.logic == "twist": continue
		m._label(g, "●", 24, t.color); m._label(g, t.name, 22).custom_minimum_size.x = 220; var n := int(save.jobs.get(id, 0)); m._label(g, "%d" % n if n > 0 else "none yet.  The first one pays $%d extra" % int(Pay.D.first_of_type), 22 if n > 0 else 18, Color(0.96, 0.93, 0.85) if n > 0 else DIM)
	m._label(g, "●", 24, Color(0.3, 0.8, 0.35)); m._label(g, "Side trails done both ways", 22); var sn := m.main.side.count() as int; m._label(g, "%d of %d" % [sn, m.main.side.list.size()], 22, Color(0.96, 0.93, 0.85) if sn > 0 else DIM)
	m._label(g, "●", 24, Color(1, 0.42, 0.06)); m._label(g, "Trail runs", 22); var n := int(save.jobs.get("trail", 0)); m._label(g, "%d" % n if n > 0 else "none yet", 22 if n > 0 else 18, Color(0.96, 0.93, 0.85) if n > 0 else DIM)
	PausePage._gap(r, 6); m._label(r, "How pay works", 24, Color(1, 0.7, 0.35))
	for s in ["Longer and harder jobs pay more. Time never matters.", "A trail is done when you have driven it both ways. The harder way pays %d%%, the easier way %d%%." % [roundi(Pay.D.ways.right * 100), roundi(Pay.D.ways.wrong * 100)], "Something different from your last two jobs pays %d%% more." % roundi((Pay.D.fresh - 1.0) * 100), "The same one again pays %d%%, until you have done two other things." % roundi(Pay.D.repeat * 100), "Night, rain and a trailer behind you all add to it.", "In a group everyone is paid in full. Helping a friend adds %d%% for everybody." % roundi(Pay.D.help_share * 100)]: MenuKit.para(m, r, s, 18, Color(0.85, 0.85, 0.78))
static func _trucks(m: Menu, r: Node, save: Dictionary) -> void:
	m._label(r, "Trucks", 30, MenuKit.TITLE); var g := _grid(r, 4, 40)
	for id in VehicleFiles.game.keys().filter(func(t): return not Secrets.hidden(save, t)) + Truck.TRUCKS.keys().filter(func(t): return Truck.TRUCKS[t].has("own") and save.owned.has(t)).slice(0, 4):
		var n := int(save.mastery.get(id, 0)); var lv := Pay.level(n); var own: bool = save.owned.has(id); m._label(g, Truck.TRUCKS[id].name, 22, Color(0.96, 0.93, 0.85) if own else DIM).custom_minimum_size.x = 210
		var box := HBoxContainer.new(); box.add_theme_constant_override("separation", 6); g.add_child(box)
		var most: int = JobLibrary.MASTERY[-1].at if JobLibrary.MASTERY.size() > 0 else 1; var next: int = JobLibrary.MASTERY[mini(lv, JobLibrary.MASTERY.size() - 1)].at if JobLibrary.MASTERY.size() > 0 else most; var bar := ProgressBar.new(); bar.custom_minimum_size = Vector2(230, 22); bar.max_value = next; bar.value = mini(n, next); bar.show_percentage = false; bar.focus_mode = Control.FOCUS_NONE; bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var a := StyleBoxFlat.new(); a.bg_color = Color(1, 1, 1, 0.09); a.set_corner_radius_all(4); var b := StyleBoxFlat.new(); b.bg_color = Color(0.86, 0.5, 0.15); b.set_corner_radius_all(4); bar.add_theme_stylebox_override("background", a); bar.add_theme_stylebox_override("fill", b); box.add_child(bar)
		m._label(g, "%d of %d" % [n, next] if n < next else "%d jobs" % n, 19); m._label(g, Pay.title(n) if n > 0 and lv > 0 else "not yours yet" if not own else "", 20, GOLD if lv > 0 else DIM)
	PausePage._gap(r, 10); m._label(r, "What jobs in one truck bring", 24, Color(1, 0.7, 0.35))
	for l in JobLibrary.MASTERY:
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12); r.add_child(row); m._label(row, "%d jobs:  %s" % [l.at, l.title], 20, GOLD)
		if not l.paint.is_empty(): var s := Panel.new(); var f := StyleBoxFlat.new(); f.bg_color = l.paint.color; f.set_corner_radius_all(4); f.set_border_width_all(1); f.border_color = Color(1, 1, 1, 0.4); s.add_theme_stylebox_override("panel", f); s.custom_minimum_size = Vector2(44, 24); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(s); m._label(row, "%s paint for that truck" % l.paint.name, 18, DIM)
static func _sides(m: Menu, r: Node) -> void:
	if m.main.side.list.is_empty(): m._label(r, "Side trails", 30, MenuKit.TITLE); MenuKit.para(m, r, "No side trails on this map yet. They come once they are drawn and built.", 19, DIM); return
	var S: SideTrails = m.main.side; m._label(r, "Side trails   %d of %d" % [S.count(), S.list.size()], 30, MenuKit.TITLE); MenuKit.para(m, r, "Drive each one both ways. The harder way and the first time pay more. Here is how long each one is, and how steep.", 17, DIM)
	var g := _grid(r, 9, 8); g.add_theme_constant_override("v_separation", 7)
	for i in S.list.size():
		var a: Dictionary = S.list[i]; var n := S.done(i); g.add_child(m.main.signs.icon(m.main.signs.num(false, i), 27.0)); var b := Control.new(); b.custom_minimum_size = Vector2(22, 24); g.add_child(b); var p := Polygon2D.new(); p.polygon = Transform2D(0.0, Vector2.ONE * 8.0, 0.0, Vector2(11, 14)) * SideTrails.shape(int(a.stars)); p.color = SideTrails.COLOR[int(a.stars)].lightened(0.15 if int(a.stars) == 3 else 0.0); b.add_child(p)
		m._label(g, "%s   %s" % [a.name, "%d m, %d°" % [roundi(S.length(i) / 10.0) * 10, int(a.steep)] if n == 0 else "both ways" if S.both(i) else "one way"], 16, Color(0.6, 0.95, 1) if S.both(i) else Color(1, 0.8, 0.45) if n > 0 else DIM).custom_minimum_size.x = 236
	var key := HBoxContainer.new(); key.add_theme_constant_override("separation", 12); r.add_child(key)
	for k in [1, 2, 3, 4]: var c := Control.new(); c.custom_minimum_size = Vector2(22, 26); key.add_child(c); var p := Polygon2D.new(); p.polygon = Transform2D(0.0, Vector2.ONE * 8.0, 0.0, Vector2(11, 15)) * SideTrails.shape(k); p.color = SideTrails.COLOR[k].lightened(0.15 if k == 3 else 0.0); c.add_child(p); m._label(key, SideTrails.GRADE[k] + ("  (needs a built truck)" if k == 4 else "") + "     ", 17, DIM)
static func _places(m: Menu, r: Node, save: Dictionary) -> void:
	var all: Array = m.main.world.data.landmarks; m._label(r, "Places   %d of %d" % [save.found.size(), all.size()], 30, MenuKit.TITLE); var g := _grid(r, 3, 24); g.add_theme_constant_override("v_separation", 7)
	for l in all: var on: bool = save.found.has(l.name); m._label(g, l.name if on else "?   not found yet", 20, Color(0.6, 0.95, 1) if on else DIM).custom_minimum_size.x = 290
	PausePage._gap(r, 8); m._label(r, "Supply crates: %d of %d" % [save.crates.size(), m.main.world.crate_nodes.size()], 24, Color(1, 0.7, 0.35)); m._label(r, "Little flags on wooden boxes. $150 each.", 18, DIM)
	var flags: Array = save.get("flags", []); PausePage._gap(r, 8); m._label(r, "Hill flags: %d of %d" % [flags.size(), JobLibrary.SPOTS.size()], 24, Color(1, 0.7, 0.35))
	if flags.size() > 0:
		var h := _grid(r, 4, 24); h.add_theme_constant_override("v_separation", 7)
		for f in flags: if JobLibrary.SPOTS.has(f): m._label(h, JobLibrary.SPOTS[f].name, 19, Color(0.65, 0.95, 0.65))
