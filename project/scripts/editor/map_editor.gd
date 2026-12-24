class_name MapEditor
extends Node
## The map editor: a free camera, tools that put things down or paint, undo for everything, and a test drive.
## It changes one map pack through MapLayer (map_layer.gd), so the world you see is the world players get. The buttons and panels are in editor_ui.gd, brushes in map_brush.gd, the checker in map_check.gd.
## While it is open main.editor is set and the player's save is never written. leave() puts the save, the truck and the original map back.

const TOOLS := ["pick", "rock", "log", "tire", "sign", "tree", "build", "stamp", "ground", "mud", "water", "trail"]
const KEYS := {"pick": KEY_1, "rock": KEY_2, "log": KEY_3, "tire": KEY_4, "sign": KEY_5, "stamp": KEY_6, "ground": KEY_7, "mud": KEY_8, "water": KEY_9, "trail": KEY_0, "tree": KEY_V, "build": KEY_Y}
const NAMES := {"pick": "Move", "rock": "Rock", "log": "Log", "tire": "Tire", "sign": "Sign", "tree": "Tree", "build": "Building", "stamp": "Stamp", "ground": "Ground", "mud": "Mud", "water": "Water", "trail": "Trail"}
const ABOUT := {"pick": "Click a thing to choose it, then drag it. Things of the map too: they can be moved, turned and deleted.", "rock": "Click to put down a rock.", "log": "Click to put down a log.", "tire": "Click to put down a tire.", "sign": "Click to put up a sign.", "tree": "Click to plant a tree.", "build": "Click to put one down. Cabins, fences, barrels and more.", "stamp": "Click to put down many things at once.", "ground": "Hold the button to shape the ground.", "mud": "Hold the button to paint mud.", "water": "Hold the button to dig a pond.", "trail": "Click points on the ground. The trail runs through them."}
const BRUSHES := ["ground", "mud", "water"]
const SNAPS := [0.0, 0.5, 1.0, 2.0]
const MOST_UNDO := 300
const AUTOSAVE := 45.0
const SIGNS := ["Keep right", "Slow down", "Steep hill", "Dead end", "Deep mud", "Use 4L", "Start", "Finish", "Built trucks only", "Go around", "Good luck", "Lookout"]
const TRAIL_NAMES := ["Backyard Loop", "Rusty Nail", "Goat Path", "Slippery Slope", "Hidden Hollow", "Bent Axle", "Crow's Nest", "Mud Alley", "Stone Steps", "Wrong Turn", "Timber Cut", "Last Light"]
var main
var layer: MapLayer
var ui: EditorUi
var brush: MapBrush
var pose: MapPose               # turning, and pushing into the ground
var info := {}                  # id, name, author, about of the pack
var tool := "pick"
var opt := {"shape": "any", "size": 1.0, "tall": 1.0, "turn": 0.0, "fixed": true, "look": "pine", "length": 5.0, "thick": 0.22, "root": false, "log": "mid", "soft": true, "tire": "tractor", "flat": true, "text": "Keep right", "planked": true, "planks": [PlankSign.fresh()], "plank": 0,
	"stamp": "rocks", "stamp_size": 5.0, "many": 0.5, "high": 0.22, "ground": "up", "ground_size": 10.0, "power": 0.5, "mud": true, "mud_size": 5.0, "mud_deep": 0.3, "mud_kind": "mud", "water": true, "water_size": 7.0, "water_deep": 0.7, "stars": 2, "width": 3.2, "trail_name": "", "built": true,
	"tip": 0.0, "roll": 0.0, "under": {"rock": 0.22, "log": 0.08, "tire": 0.03, "sign": 0.0, "tree": 0.025, "build": 0.0}, "wild": 1, "stamp_wild": false,
	"plant": "one", "tree": "pine", "tree_size": 1.0, "tree_brush": 8.0, "gap": 4.0, "full": 0.7, "tree_all": false, "group": "build", "prop": "cabin", "prop_size": 1.0, "join": true,
	"rub": {"rocks": true, "stones": true, "logs": true, "tires": true, "trees": true, "signs": false, "mine": false}, "rub_size": 5.0}
var snap := 0
var sel: Array = []             # numbers of the chosen things
var trail := 0                  # the trail being worked on
var draft: Array = []           # the first point of a new trail, before it is one
var spot := -1                  # the point of it that is held
var undo: Array = []
var redo: Array = []
var saved_at = 0                # the number of the last step when it was saved
var testing := false
var closed := false
var eye := Vector3.ZERO
var yaw := 0.0
var pitch := -0.5
var fast := false
var looking := false
var hold := false               # the main button is down
var aim := {"ok": false, "thing": 0}        # what is under the pointer: {ok, pos, thing}
var ghost: Node3D
var _ghost_key := ""
var _roll := {}                 # what the next random thing will be
var _drag := {}
var _steps := 0
var _next := 1
var _auto := 0.0
var _was := {}
var _rng := RandomNumberGenerator.new()
var _pads := {}                 # held directions of the D-pad, so they repeat
var flown := 0.0                # for the guide
var drove := false
var _trees_off := false
var depth_mud := true           # show the mud depth in colours: with the Mud tool, and with all others
var depth_any := false

# ---------- in and out
## Start editing. `p` is a pack as MapPacks.read gives it.
static func open(m, p: Dictionary) -> MapEditor:
	if m.net.on or m.editor: return null
	var e := MapEditor.new(); e.main = m; e.name = "MapEditor"; e.process_mode = Node.PROCESS_MODE_ALWAYS; m.editor = e; m.add_child(e); e._start(p); return e
func _start(p: Dictionary) -> void:
	var s: Dictionary = main.save; _was = {"save": s.duplicate(true), "damage": main.truck.damage, "fuel": main.truck.fuel, "hour": main.hour, "quiet": main.jobs.quiet, "rain": main.world.weather.falling}
	_rng.randomize(); layer = main.packs; main.end_trail(); main.waypoint = null; _close_menu(); main.state = "edit"; main.jobs.quiet = true; main.jobs.wipe(); main.jobs.board.clear(); main.jobs.tracked = 0; main.jobs.visible = false
	s.trailer = {}; s.parked = {}; main.net.haul.load_rig(); main.hour = 10.5; main._daylight(); main.world.weather.rain(0.0, true); _park(true)
	layer.clear(); layer.wake(); info = {"id": p.id, "name": p.name, "author": p.author, "about": p.about}; layer.add_packs([p]); _next = layer.things.size() + layer.trails.size() + 1; layer.tile(true)
	brush = MapBrush.new(); brush.ed = self; pose = MapPose.new(); pose.ed = self; brush.count_all(); _roll_next()
	var c: Array = main.world.data.camp; var to := Vector3(c[0], c[1], c[2] + 40.0)
	if p.trails.size() > 0: to = Vector3(p.trails[0].pts[0][0], 0, p.trails[0].pts[0][1])
	elif p.things.size() > 0: to = Vector3(p.things[0].at[0], 0, p.things[0].at[2])
	to.y = layer.top(to.x, to.z); look_from(to + Vector3(0, 14, 20), to); main.world.tree_mat.set_shader_parameter("target", Vector3(0, -9999, 0))
	ui = EditorUi.new(); ui.ed = self; ui.main = main; main.menu.get_parent().add_child(ui); use("rock" if p.things.is_empty() and p.trails.is_empty() else "pick")
func _close_menu() -> void:
	var m: Menu = main.menu; m.page = ""
	if m.holder: m.holder.queue_free(); m.holder = null
	get_tree().paused = false
## The truck sleeps while we edit.
func _park(yes: bool) -> void: var t: Truck = main.truck; t.visible = not yes; t.freeze = yes; t.process_mode = Node.PROCESS_MODE_DISABLED if yes else Node.PROCESS_MODE_PAUSABLE; main.dust.emitting = false
func leave() -> void:
	if closed: return
	closed = true; _auto_wait()
	if testing: stop_drive()
	drop_ghost(); _drop_red(); layer.hide_trees(false); layer.clear(); ui.queue_free(); main.editor = null; main.save = _was.save; main.hour = _was.hour; _park(false); main.truck.damage = _was.damage; main._tank(); main.respawn_truck(true); main.truck.damage = _was.damage
	for i in main.world.crate_nodes.size(): main.world.crate_nodes[i].visible = not (main.save.crates.has(float(i)) or main.save.crates.has(i))
	main.net.haul.load_rig(); main.jobs.visible = true; main.jobs.quiet = _was.quiet; main.jobs.load_board(); main.world.weather.rain(_was.rain, true); layer.play(); if layer.loaded.is_empty(): layer._tell()
	main.state = "title"; main.menu.show_maps(); queue_free()
func dirty() -> bool: return _top() != saved_at
func _top() -> int: return 0 if undo.is_empty() else undo[-1].n
## Write the pack. Returns "" or what went wrong.
func save() -> String:
	brush.finish(); _end_drag(); _auto_wait(); var bad := MapPacks.write(layer.pack(info))
	if bad == "": saved_at = _top(); MapPacks.erase(info.id, MapPacks.AUTO); ui.note("Saved")
	else: ui.note("Not saved: " + bad)
	_auto = 0.0; ui.fresh(); return bad
func autosave() -> void:
	_auto = 0.0
	if dirty(): _auto_wait(); var p := layer.pack(info); _auto_task = WorkerThreadPool.add_task(func(): MapPacks.write(p, MapPacks.AUTO)); ui.note("Kept a safety copy", true)      # in the background: a big pack takes a moment to write
var _auto_task := -1
func _auto_wait() -> void: if _auto_task >= 0: WorkerThreadPool.wait_for_task_completion(_auto_task); _auto_task = -1
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not closed and layer: autosave(); _auto_wait()

# ---------- undo
## Remember one step. ch: {things: {number: [before, after]}, trails: same, ground: [points, before, after], mud: same, water: {square: [before, after]}}. Steps with the same key close together become one.
var sliding := false            # a slider is held: all of it is one step
func slid(on: bool) -> void: sliding = on; if undo.size() > 0: undo[-1].key = ""      # and the next one is another
func did(label: String, ch: Dictionary, key := "") -> void:
	redo.clear(); var now := Time.get_ticks_msec()
	if key != "" and undo.size() > 0 and undo[-1].key == key and (sliding or now - undo[-1].t < 1200) and undo[-1].n != saved_at:
		for part in ["things", "trails"]:
			for k in ch.get(part, {}):
				if undo[-1].ch[part].has(k): undo[-1].ch[part][k][1] = ch[part][k][1]
				else: undo[-1].ch[part][k] = ch[part][k]
		if ch.has("gone"): undo[-1].ch.gone = [undo[-1].ch.gone[0] if undo[-1].ch.has("gone") else ch.gone[0], ch.gone[1]]
		undo[-1].t = now
	else:
		_steps += 1; undo.append({"label": label, "ch": ch, "key": key, "t": now, "n": _steps})
		if undo.size() > MOST_UNDO: undo.pop_front()
	if ui: ui.fresh()
func step(back: bool) -> void:
	brush.finish(); _end_drag(); var from := undo if back else redo; var to := redo if back else undo
	if from.is_empty(): ui.note("Nothing to undo" if back else "Nothing to redo"); return
	var s: Dictionary = from.pop_back(); s.t = 0; to.append(s); apply(s.ch, 0 if back else 1); sel = sel.filter(func(k): return layer.things.has(k)); loan.clear(); draft = []; spot = -1
	if not layer.trails.has(trail): trail = 0
	ui.note(("Undone: " if back else "Done again: ") + s.label); ui.build(); ui.fresh()
## Put one side of a step into the world: 0 before, 1 after.
func apply(ch: Dictionary, i: int) -> void:
	for k in ch.get("things", {}): layer.put(k, ch.things[k][i])
	for k in ch.get("trails", {}): layer.put_trail(k, ch.trails[k][i])
	if ch.has("water"):
		for c in ch.water:
			if ch.water[c][i] == null: layer.water.erase(c)
			else: layer.water[c] = ch.water[c][i]
	for c in ch.get("kinds", {}):
		if ch.kinds[c][i] == null: layer.mud_kinds.erase(c)
		else: layer.mud_kinds[c] = ch.kinds[c][i]
	if ch.has("bare"): layer.set_bare(ch.bare[i])
	if ch.has("gone"): layer.set_gone(ch.gone[i]); _red_due = true
	brush.put_back(ch, i)
	if ch.get("trails", {}).size() > 0: layer.draw_trails()
	layer.settle()
## Change things and remember it. ch: {number: new thing or null}
func change(label: String, now: Dictionary, key := "") -> void:
	var ch := {}; var away := {}
	if not fits(now): return
	for k in now:
		var was = layer.things.get(k)
		if loan.has(k):
			if now[k] != null and now[k] == loan[k].o: continue
			away[k] = true
		elif was == now[k]: continue
		if was != now[k]: ch[k] = [was, now[k]]; layer.put(k, now[k])
	if ch.is_empty() and away.is_empty(): return
	var all := {"things": ch, "trails": {}}
	if away.size() > 0: all.gone = take_over(away.keys())
	layer.settle(); did(label, all, key)

# ---------- things of the map itself
# Choosing one lends it a number, so all tools work on it. The moment something really changes, the map's own one is gone and the changed copy belongs to this pack.
var loan := {}                  # number -> {e: entry of map_own.gd, o: it as a thing of a pack}
var ghosts := false             # show what was deleted, in red, to bring it back
var _red := {}                  # name -> its red ghost
var _red_from := Vector3.INF
func thing(k: int) -> Dictionary: return loan[k].o if loan.has(k) else layer.things[k]
func lend(e: Dictionary) -> int:
	for k in loan: if loan[k].e.key == e.key: return k
	var k := number(); loan[k] = {"e": e, "o": layer.own.thing(e)}; return k
## Is there room for the copies this change would make?
func fits(now: Dictionary) -> bool:
	var n := {}
	for k in now: if loan.has(k): n.gone = n.get("gone", 0) + 1; if now[k] != null and now[k].k != "board": n[now[k].k] = n.get(now[k].k, 0) + 1
	for q in n: if room(q) < n[q]: ui.note("There is no room for that: a pack can have %d %s" % [MapPacks.LIMITS[q], MapPacks.WORDS[q]]); return false
	return true
## The map's own ones go. Returns before and after, for undo.
func take_over(ks: Array) -> Array:
	var was := layer.gone; var now := was.duplicate()
	for k in ks: if loan.has(k): now[loan[k].e.key] = loan[k].e.id; loan.erase(k)
	layer.set_gone(now); return [was, now]
## The thing of the map that a line from the camera meets first: {e, far}, or {}.
func own_hit(from: Vector3, d: Vector3, most: float) -> Dictionary:
	var cells := {}; var out := {}; var far := most
	for i in int(minf(most, 160.0) / 14.0) + 2: var p := from + d * i * 14.0; for q in [[0, 0], [7, 0], [-7, 0], [0, 7], [0, -7]]: cells[MapLayer._c64(p.x + q[0], p.z + q[1])] = true
	for c in cells:
		for e in layer.own.here(c):
			var p := Vector2(e.id[2] - from.x, e.id[3] - from.z); var t := p.dot(Vector2(d.x, d.z)) / maxf(Vector2(d.x, d.z).length_squared(), 0.02); var tall: bool = e.id[0] in ["tree", "board"]
			if (p - Vector2(d.x, d.z) * t).length() > (2.0 if tall and e.r > 2.0 else e.r) + 0.3 or t < -e.r or t > far + e.r + 4.0 or not layer.own.there(e): continue
			if e.id[0] == "tree" and layer.no_trees: continue
			var h := thing_hit(from, d, {1: layer.own.thing(e)})
			if h[0] != 0 and h[1] < far: far = h[1]; out = {"e": e, "far": far}
	return out
## Why the thing under this line has to stay, or "".
func why_not(from: Vector3, d: Vector3, most: float) -> String:
	var near := most + 6.0; var out := ""
	for f in layer.own.fixed_places():
		var t: float = (f[0] - from).dot(d); if t > 0.0 and t < near and (from + d * t).distance_to(f[0]) < f[1]: near = t; out = f[2]
	return out
func show_ghosts(yes: bool) -> void:
	ghosts = yes; _red_from = Vector3.INF
	if yes: use("pick"); ui.note("Red is what you deleted. Click one to bring it back" if layer.gone.size() > 0 else "Nothing of the map is deleted")
	else: _drop_red()
	ui.build(); ui.fresh()
func _drop_red() -> void:
	for k in _red: _red[k].queue_free()
	_red.clear()
## Red ghosts of the nearest deleted things.
func _show_red() -> void:
	if not ghosts or testing:
		if _red.size() > 0: _drop_red()
		return
	if _red_from.distance_to(eye) < 25.0 and not _red_due: return
	_red_from = eye; _red_due = false; var near := []
	for k in layer.gone: var g: Array = layer.gone[k]; var far := Vector2(g[2] - eye.x, g[3] - eye.z).length(); if far < 160.0: near.append([far, k])
	near.sort_custom(func(a, b): return a[0] < b[0]); var want := {}
	for q in near.slice(0, 250): want[q[1]] = true
	for k in _red.keys(): if not want.has(k): _red[k].queue_free(); _red.erase(k)
	for k in want:
		if _red.has(k): continue
		var e = layer.own.find(layer.gone[k])
		if e == null: continue
		var o := layer.own.thing(e); var n := _look_of(o) if o.k != "board" else MapLayer.sign_board(str(e.id[1])); main.world.add_child(n); n.global_transform = layer.place_of(o); n.set_meta("o", o); _red[k] = n
		for c in n.get_children(): if c is MeshInstance3D: c.material_override = MapLayer.red(); c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
var _red_due := false
func bring_back(ks: Array) -> void:
	if ks.is_empty(): return
	var was := layer.gone; var now := was.duplicate()
	for k in ks: now.erase(k)
	layer.set_gone(now); layer.settle(); _red_due = true; did("bring back", {"things": {}, "trails": {}, "gone": [was, now]}); ui.note("Brought back %d" % ks.size() if ks.size() > 1 else "Brought back"); ui.build()
## The delete brush: everything of the ticked kinds in the circle.
var _rub := {}
func rub() -> void:
	if not aim.ok: return
	var p: Vector3 = aim.ground if aim.has("ground") else aim.pos; var r := rub_r(); var kinds := rub_kinds()
	if _rub.is_empty(): _rub = {"gone": layer.gone, "things": {}}
	var now := layer.gone.duplicate(); var n := now.size(); var full_ := false
	for x in range(floori((p.x - r) / 64.0), floori((p.x + r) / 64.0) + 1): for z in range(floori((p.z - r) / 64.0), floori((p.z + r) / 64.0) + 1):
		for e in layer.own.here(Vector2i(x, z)):
			if not e.id[0] in kinds or Vector2(e.id[2] - p.x, e.id[3] - p.z).length() > r or not layer.own.there(e): continue
			if now.size() >= MapPacks.LIMITS.gone: full_ = true; break
			now[e.key] = e.id
	if now.size() != n: layer.set_gone(now)
	if opt.rub.mine or tool == "tree":
		for k in layer.things.keys(): var o: Dictionary = layer.things[k]; if (tool != "tree" or o.k == "tree") and Vector2(o.at[0] - p.x, o.at[2] - p.z).length() < r: _rub.things[k] = [o, null]; layer.put(k, null)
	layer.settle(); _rub.count = now.size() - _rub.gone.size() + _rub.things.size()
	if full_: ui.note("A pack can delete %d things of the map. That is full" % MapPacks.LIMITS.gone)
func wiping() -> bool: return tool == "stamp" and opt.stamp == "erase" or tool == "tree" and opt.plant == "erase"
func rub_r() -> float: return opt.tree_brush if tool == "tree" else opt.rub_size
func rub_kinds() -> Array:
	if tool == "tree": return ["tree"] if opt.tree_all else []
	var out := []; for g in MapOwn.GROUPS: if opt.rub[g]: out += MapOwn.GROUPS[g]
	return out
func _end_rub() -> void:
	if _rub.is_empty(): return
	var g := _rub; _rub = {}
	if g.get("count", 0) <= 0: return
	did("delete %d things" % g.count, {"things": g.things, "trails": {}, "gone": [g.gone, layer.gone]}); ui.note("Deleted %d. Undo brings them back" % g.count); ui.build()
## The tree brush. Places come from a grid as wide as the space between trees, a bit out of line, so wiping twice over the same ground plants nothing twice.
var _sow := {}
func sowing() -> bool: return tool == "tree" and opt.plant == "paint"
func sow() -> void:
	if not aim.ok: return
	if _sow.is_empty(): _sow = {"things": {}, "seen": {}, "seed": _rng.randi() % 9999, "left": room("tree"), "full": false}; layer.dragging = true
	var p: Vector3 = aim.ground if aim.has("ground") else aim.pos; var r: float = opt.tree_brush; var gap: float = opt.gap; var g := RandomNumberGenerator.new()
	for i in range(floori((p.x - r) / gap) - 1, ceili((p.x + r) / gap) + 1):
		for j in range(floori((p.z - r) / gap), ceili((p.z + r) / gap) + 1):
			var c := Vector2i(i, j)
			if _sow.seen.has(c): continue
			g.seed = hash([i, j, _sow.seed]); var x := (i + 0.5 * absi(j % 2) + g.randf_range(-0.25, 0.25)) * gap; var z := (j + g.randf_range(-0.25, 0.25)) * gap
			if Vector2(x - p.x, z - p.z).length() > r: continue
			_sow.seen[c] = true
			if g.randf() > float(opt.full) or absf(x) > MapPacks.EDGE or absf(z) > MapPacks.EDGE or not tree_fits(x, z, gap * 0.6): continue
			if _sow.left <= 0:
				if not _sow.full: _sow.full = true; ui.note("That is the most trees a pack can have (%d)" % MapPacks.LIMITS.tree)
				continue
			var o := {"k": "tree", "t": opt.tree if opt.tree != "both" else MapOwn.TREES[int(g.randf() < 0.35)], "at": [x, 0.0, z], "q": quat(Basis(Vector3.UP, g.randf() * TAU)), "s": [clampf(float(opt.tree_size) * g.randf_range(0.8, 1.25), 0.3, 2.5)]}; pose.put_share(o, 0.025); o = tidy(o)
			var k := number(); _sow.things[k] = [null, o]; _sow.left -= 1; layer.put(k, o)
	layer.settle()
func _end_sow() -> void:
	if _sow.is_empty(): return
	var s := _sow; _sow = {}; layer.dragging = false; layer.settle(); var n: int = s.things.size()
	if n == 0:
		if not s.full: ui.note("No room for a tree here. Trails, water, camp and other trees keep their space")
		return
	did("plant %d trees" % n if n > 1 else "plant a tree", {"things": s.things, "trails": {}}); main.snd.click.play()
	if not s.full: ui.note("Planted %d. One undo takes them away" % n)
## Is there room for a painted tree? Not on trails, in water, on cliffs, at camp or against something that stands there.
func tree_fits(x: float, z: float, room_: float) -> bool:
	var w: World = main.world; var c := Vector2i(floori(x / 128.0), floori(z / 128.0)); var T := w.trees; var camp: Array = w.data.camp
	if Vector2(x - camp[0], z - camp[2]).length() < 30.0 or layer.in_lane(x, z, 0.8) or w.path_at(Vector3(x, 0, z)) > 0.35 or w.normal(x, z).y < 0.7 or w.water_depth(Vector3(x, layer.top(x, z), z)) > 0.05: return false
	for dx in [-1, 0, 1]: for dz in [-1, 0, 1]:      # the map's own, only in squares that are near enough
		var e := Vector2i(floori((x + dx * room_) / 128.0), floori((z + dz * room_) / 128.0))
		if dx == 0 and dz == 0 or e != c and (dx == 0 or dz == 0): for i in w.tree_cells.get(e, []): if T[i + 4] < 5.0 and absf(T[i] - x) < room_ and absf(T[i + 2] - z) < room_ and Vector2(T[i] - x, T[i + 2] - z).length() < room_: return false
	var a := Vector2i(floori(x / 32.0), floori(z / 32.0))
	for dx in [-1, 0, 1]: for dz in [-1, 0, 1]: for k in layer._still.get(a + Vector2i(dx, dz), {}):
		var o: Dictionary = layer._thing(k)
		if o.k == "tree":
			if Vector2(o.at[0] - x, o.at[2] - z).length() < room_: return false
		else: var b := size_of(o); var l: Vector3 = layer.place_of(o).affine_inverse() * Vector3(x, layer.top(x, z), z) - b[1]; if absf(l.x) < b[0].x + 1.2 and absf(l.z) < b[0].z + 1.2: return false
	return true
func change_trail(label: String, k: int, t, key := "") -> void:
	var was = layer.trails.get(k); layer.put_trail(k, t); layer.draw_trails(); layer.settle(); did(label, {"things": {}, "trails": {k: [was, t]}}, key)
func number() -> int: _next += 1; return _next - 1
func room(kind: String) -> int: return MapPacks.LIMITS[kind] - used(kind)
func used(kind: String) -> int:
	match kind:
		"clear": return layer.bare.size()
		"gone": return layer.gone.size()
		"trail": return layer.trails.size()
		"water": return layer.water.size()
		"mud": return brush.mud_count.size()
		"mud_kind": return layer.mud_kinds.size()
		"ground": return brush.ground_count.size()
	var n := 0
	for k in layer.things: n += int(layer.things[k].k == kind)
	return n
## How full the pack is, 0 to 1, and of what.
func full() -> Array:
	var n := {}; for k in layer.things: n[layer.things[k].k] = n.get(layer.things[k].k, 0) + 1
	for k in ["trail", "clear", "gone", "water", "mud", "mud_kind", "ground"]: n[k] = used(k)
	var most := 0.0; var what := ""
	for k in n: if float(n[k]) / MapPacks.LIMITS[k] > most: most = float(n[k]) / MapPacks.LIMITS[k]; what = MapPacks.WORDS[k]
	return [most, what]

# ---------- looking around
func look_from(p: Vector3, to: Vector3) -> void: var d := (to - p).normalized(); eye = p; yaw = atan2(-d.x, -d.z); pitch = asin(clampf(d.y, -0.99, 0.99))
func way() -> Vector3: return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
func _fly(dt: float) -> void:
	var v := Vector3.ZERO; var free := not ui.busy() and not Input.is_key_pressed(KEY_CTRL)
	if free: v = Vector3(float(main.key(KEY_D) or main.key(KEY_RIGHT)) - float(main.key(KEY_A) or main.key(KEY_LEFT)), float(main.key(KEY_SPACE)) - float(main.key(KEY_C)), float(main.key(KEY_S) or main.key(KEY_DOWN)) - float(main.key(KEY_W) or main.key(KEY_UP)))
	if not ui.busy():
		v += Vector3(main.axis(JOY_AXIS_LEFT_X, 0.15), main.axis(JOY_AXIS_TRIGGER_RIGHT, 0.08) - main.axis(JOY_AXIS_TRIGGER_LEFT, 0.08), main.axis(JOY_AXIS_LEFT_Y, 0.15))
		var j := Vector2(main.axis(JOY_AXIS_RIGHT_X, 0.15), main.axis(JOY_AXIS_RIGHT_Y, 0.15)); yaw -= j.x * absf(j.x) * dt * 2.4; pitch -= j.y * absf(j.y) * dt * 1.8
	pitch = clampf(pitch, -1.5, 1.2); v = v.limit_length(1.0); var high := eye.y - layer.top(eye.x, eye.z)
	var speed := (12.0 + clampf(high, 0.0, 120.0) * 0.35) * (4.0 if fast or free and Input.is_key_pressed(KEY_SHIFT) else 1.0)
	var go := (Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.z) + Vector3.UP * v.y) * speed * dt; eye += go; flown += go.length()
	eye.x = clampf(eye.x, -1000, 1000); eye.z = clampf(eye.z, -1000, 1000); eye.y = clampf(eye.y, layer.top(eye.x, eye.z) + 1.2, 620.0)
	main.cam.fov = 68; main.cam.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), eye)
func pointer() -> Vector2:
	var s: Vector2 = ui.size
	return s * 0.5 if main.using_pad or looking else ui.get_global_mouse_position()
## Where a line from the camera meets the ground, or null. Things and trees are looked through.
func ground_hit(from: Vector3, d: Vector3):
	var t := 0.0; var was := 0.0
	while t < 900.0:
		var p := from + d * t; var gap := p.y - layer.top(p.x, p.z)
		if gap < 0.0:
			var a := was; var b := t
			for k in 14:
				var m := (a + b) * 0.5; var q := from + d * m
				if q.y - layer.top(q.x, q.z) < 0.0: b = m
				else: a = m
			return from + d * b if absf((from + d * b).x) < MapPacks.EDGE and absf((from + d * b).z) < MapPacks.EDGE else null
		was = t; t += maxf(0.4, gap * 0.45)
	return null
## Half the size of a thing, and its middle, in its own directions.
func box(o: Dictionary) -> Array: return size_of(o)
static func size_of(o: Dictionary) -> Array:
	match o.k:
		"rock": var a: AABB = RockModel.shape(MapPacks.shapes()[o.t]).mesh.get_aabb(); var s := Vector3(o.s[0], o.s[1], o.s[2]); return [a.size * s * 0.5, a.get_center() * s]
		"log": return [Vector3(o.s[0], o.s[0], o.s[1] * 0.5), Vector3.ZERO]
		"sign": var h := PlankSign.high(o) * 0.5; return [Vector3(1.4, h, 0.12), Vector3(0, h, 0)]
		"tree": return [Vector3(1.1, 5.2, 1.1) * o.s[0], Vector3(0, 5.1, 0) * o.s[0]]
		"prop": var p := MapProps.baked(o.t); return [p.half * o.s[0], p.mid * o.s[0]]
		"board": return [Vector3(0.9, 1.2, 0.9), Vector3(0, 1.2, 0)]
	var T := MapPacks.types()
	if T.logs.has(o.t): return [Vector3(T.logs[o.t].radius, T.logs[o.t].radius, T.logs[o.t].length * 0.5), Vector3.ZERO]
	return [Vector3(T.tires[o.t].width * 0.5, T.tires[o.t].radius, T.tires[o.t].radius), Vector3.ZERO]
## The thing a line from the camera meets first: [number, how far], or [0, far].
func thing_hit(from: Vector3, d: Vector3, all := layer.things) -> Array:
	var best := 0; var far := 1e9
	for k in all:
		var o: Dictionary = all[k]; var p := Vector3(o.at[0], from.y, o.at[2]); var side_ := p - from
		if side_.length_squared() > 160000.0 or o.k == "tree" and layer.no_trees: continue
		var at := layer.place_of(o); var c := at.origin - from; var t := c.dot(d)
		if t < 0.0 or (c - d * t).length_squared() > (60.0 if o.k != "prop" else maxf(60.0, 4.0 * MapProps.baked(o.t).half.length_squared() * o.s[0] * o.s[0])): continue
		var b := box(o); var inv := at.affine_inverse(); var l: Vector3 = inv * from - b[1]; var e: Vector3 = inv.basis * d; var lo := 0.0; var hi := 1e9; var half: Vector3 = b[0] + Vector3.ONE * (0.03 + t * 0.002)
		for i in 3:
			if absf(e[i]) < 1e-6:
				if absf(l[i]) > half[i]: lo = 1.0; hi = 0.0
				continue
			var u := (-half[i] - l[i]) / e[i]; var w := (half[i] - l[i]) / e[i]; lo = maxf(lo, minf(u, w)); hi = minf(hi, maxf(u, w))
		if lo <= hi and lo < far: far = lo; best = k
	return [best, far]
var _own_now := {}
func _aim(now := false) -> void:
	var was: int = aim.thing; aim = {"ok": false, "thing": 0}
	if ui.over_panel() and not hold: return
	var q := pointer(); var from: Vector3 = main.cam.project_ray_origin(q); var d: Vector3 = main.cam.project_ray_normal(q); var g = ground_hit(from, d)
	if g != null: aim.ok = true; aim.pos = g; aim.ground = g
	if tool == "pick" and _drag.is_empty():
		if layer.things.size() > 300 and not now and Engine.get_process_frames() % 4 != 0:      # many things: looking a few times a second is enough
			aim.thing = was
			if not _own_now.is_empty(): aim.own = _own_now
			return
		var h := thing_hit(from, d)
		var most: float = from.distance_to(g) + 1.0 if g != null else 400.0
		if h[0] != 0 and h[1] < most: aim.thing = h[0]; most = h[1]
		if now or Engine.get_process_frames() % 3 == 0: var m := own_hit(from, d, most); _own_now = m.get("e", {})
		if not _own_now.is_empty(): aim.own = _own_now; aim.thing = 0
	elif tool in ["rock", "log", "tire", "stamp"]:      # on top of what is there already
		var r := PhysicsRayQueryParameters3D.create(from, from + d * 500.0, 1); var hit: Dictionary = main.world.get_world_3d().direct_space_state.intersect_ray(r)
		if hit and hit.collider.has_meta("kind") and absf(hit.position.x) < MapPacks.EDGE and absf(hit.position.z) < MapPacks.EDGE and hit.normal.y > 0.15: aim.ok = true; aim.pos = hit.position
	if aim.ok and SNAPS[snap] > 0.0 and not tool in BRUSHES:
		var s: float = SNAPS[snap]; var p: Vector3 = aim.pos; var up := p.y - layer.top(p.x, p.z); aim.pos = Vector3(snappedf(p.x, s), 0, snappedf(p.z, s)); aim.pos.y = layer.top(aim.pos.x, aim.pos.z) + (up if up > 0.1 else 0.0)

# ---------- every frame
func _process(dt: float) -> void:
	if closed or ui == null: return
	if testing: return
	_fly(dt); _auto += dt
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if main.using_pad else Input.MOUSE_MODE_CAPTURED if looking else Input.MOUSE_MODE_VISIBLE
	if ui.page != "": drop_ghost(); return
	_aim(); _repeat(dt)
	var see := Vector3(0, -9999, 0)      # trees between the camera and the pointer, or what is chosen, fade out
	if sel.size() > 0 and tool == "pick": see = middle(); see.y = layer.top(see.x, see.z) + 0.6
	elif aim.ok: see = aim.pos + Vector3.UP * 0.6
	main.world.tree_mat.set_shader_parameter("target", see)
	if hold:
		if tool in BRUSHES: brush.paint(dt)
		elif not _drag.is_empty(): _do_drag()
		elif wiping(): rub()
		elif sowing(): sow()
	if tool == "pick" and _drag.is_empty(): pose.hover(Vector2(-999, -999) if ui.over_panel() or looking else pointer())
	_show_ghost(); _show_red()
	if _auto > AUTOSAVE and dirty() and not hold and _drag.is_empty() and not layer.busy(): autosave()
	elif not dirty(): _auto = 0.0
## Packs of others, to look at while building: seen in blue, never changed, never saved with ours.
var others: Array = []          # their ids
func show_others(ids: Array) -> void:
	brush.finish(); _end_drag(); others = ids.filter(func(i): return i != info.id); var list := []
	for i in others: var got := MapPacks.read(MapPacks.dir_of(i)); if got.wrong == "": list.append(got.pack)
	layer.show_theirs(list); ui.fresh()
func flip_others() -> void:
	if layer.theirs.size() > 0: _last_others = others; show_others([]); ui.note("Other packs are hidden"); return
	var want: Array = _last_others if _last_others.size() > 0 else MapPacks.on().filter(func(i): return i != info.id)
	if want.is_empty(): ui.other_packs()
	else: show_others(want); ui.note("Blue is the work of others. You can see it, not change it")
var _last_others: Array = []
func their_name(x: float, z: float) -> String:
	var a := clampi(roundi((x + World.HALF) / 2.0), 0, 1023); var b := clampi(roundi((z + World.HALF) / 2.0), 0, 1023); var k := Vector2i(a / 16, b / 16); var q := (b % 16) * 16 + a % 16
	for p in layer.theirs: if p.ground.has(k) and p.ground[k][q] != 0 or p.mud.has(k) and p.mud[k][q] != 0 or p.water.has(Vector2i(a, b)): return "\"%s\"" % p.name
	return "another pack"
func depth_on() -> bool: return depth_mud if tool == "mud" else depth_any
func depth() -> void:
	if tool == "mud": depth_mud = not depth_mud; depth_any = depth_mud
	else: depth_any = not depth_any
	layer.show_depth(depth_on()); ui.fresh(); ui.note("Colours show how deep the mud is" if depth_on() else "Mud colours off")
## What is under the pointer: {mud, was, after, sink, water}, in metres. was = before this stroke, after = what the brush will make of it.
func depth_info(p: Vector3) -> Dictionary:
	var m: Mud = main.world.mud; var d := m.hole(p.x, p.z) / (1.0 + float(m.rules.rain_deeper) * m.wetness); var w: float = main.world.water_depth(Vector3(p.x, layer.top(p.x, p.z), p.z)); var out := {"mud": d, "was": d, "after": d, "water": w, "kind": Mud.NAMES[m.points.get(Vector2i(roundi((p.x + World.HALF) / World.S), roundi((p.z + World.HALF) / World.S)), 0)]}
	if tool == "mud":
		if brush.on: out.was = brush.mud_was(p.x, p.z)
		out.after = maxf(d, float(opt.mud_deep)) if opt.mud else 0.0
	var k: Dictionary = Truck.TRUCKS.ridgeback; out.radius = float(k.radius); out.sink = m.parked(float(k.mass) * 9.81 / 4.0, d) if out.kind == "mud" else m.parked_at(float(k.mass) * 9.81 / 4.0, p.x, p.z); return out
## Hide or show all trees, to see the ground between them.
func trees() -> void: layer.hide_trees(not layer.no_trees); ui.fresh(); ui.note("Trees are hidden while you edit. They are still there" if layer.no_trees else "Trees are shown")
func use(t: String) -> void:
	brush.finish(); _end_drag(); hold = false; tool = t; trail = 0; draft = []; spot = -1
	if t != "pick": sel = []; loan.clear()
	if t != "pick" and ghosts: ghosts = false
	_end_rub()
	if t == "tree" and layer.no_trees: layer.hide_trees(false)      # or you would not see what you plant
	opt.tip = 0.0; opt.roll = 0.0
	layer.show_depth(depth_on()); drop_ghost(); ui.build(); ui.fresh()
func _input(e: InputEvent) -> void:
	if closed or ui == null: return
	if testing:      # one key back
		if not main.menu.is_open() and (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE or e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_START): get_viewport().set_input_as_handled(); stop_drive()
		return
	if e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE and ui.page == "" and ui.typing(): get_viewport().set_input_as_handled(); ui.let_go(); return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT: looking = e.pressed and ui.page == "" and not ui.over_panel()
	if e is InputEventMouseMotion and looking: yaw -= e.relative.x * 0.0032; pitch = clampf(pitch - e.relative.y * 0.0032, -1.5, 1.2)
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and hold: release()
	if e is InputEventJoypadButton and ui.page == "": _pad(e); get_viewport().set_input_as_handled()
	elif e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]: get_viewport().set_input_as_handled(); ui.shut()
func _unhandled_input(e: InputEvent) -> void:
	if closed or testing or ui == null: return
	if e is InputEventMouseButton and e.pressed and ui.page == "":
		ui.let_go()
		if e.button_index == MOUSE_BUTTON_LEFT: press(e.shift_pressed or Input.is_key_pressed(KEY_SHIFT))
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: grow(1.1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1)
	if e is InputEventKey and e.pressed and not ui.typing(): _key(e)
func _key(e: InputEventKey) -> void:
	var k := e.physical_keycode
	if k == KEY_F11: return      # full screen: main.gd does that
	get_viewport().set_input_as_handled()
	if ui.page != "":
		if k == KEY_ESCAPE and not e.echo: ui.shut()
		return
	if e.ctrl_pressed:
		match k:
			KEY_Z: step(not e.shift_pressed)
			KEY_Y: step(false)
			KEY_S: if not e.echo: save()
			KEY_D, KEY_C, KEY_V: if not e.echo: copy()
			KEY_A: if tool == "pick": sel = layer.things.keys(); pose.chosen(); ui.build()
		return
	var fine := 3.0 if e.shift_pressed else 15.0
	match k:
		KEY_Q: spin(fine)
		KEY_E: spin(-fine)
		KEY_Z: spin(fine, 0)
		KEY_X: spin(-fine, 0)
		KEY_N: spin(fine, 2)
		KEY_M: spin(-fine, 2)
		KEY_J: random_turn()
		KEY_U: if not e.echo: show_ghosts(not ghosts)
		KEY_L: level()
		KEY_K: drop()
		KEY_R, KEY_PAGEUP: raise(0.02 if e.shift_pressed else 0.1)
		KEY_F, KEY_PAGEDOWN: raise(-0.02 if e.shift_pressed else -0.1)
		KEY_EQUAL, KEY_KP_ADD: grow(1.1)
		KEY_MINUS, KEY_KP_SUBTRACT: grow(1.0 / 1.1)
		KEY_DELETE, KEY_BACKSPACE: remove()
		KEY_G: if not e.echo: snap = (snap + 1) % SNAPS.size(); ui.fresh(); ui.note("Grid off" if snap == 0 else "Grid %s m" % SNAPS[snap])
		KEY_P: if not e.echo: drive()
		KEY_T: if not e.echo: trees()
		KEY_B: if not e.echo: depth()
		KEY_O: if not e.echo: flip_others()
		KEY_H, KEY_F1: ui.guide(0)
		KEY_TAB: ui.next_step()
		KEY_ENTER, KEY_KP_ENTER: cancel()
		KEY_ESCAPE:
			if e.echo: pass
			elif sel.size() > 0 or trail != 0 or draft.size() > 0: cancel()
			else: ui.menu()
		_: if KEYS.values().has(k) and not e.echo: use(KEYS.find_key(k))
func _pad(e: InputEventJoypadButton) -> void:
	var b := e.button_index
	if b == JOY_BUTTON_A:
		if e.pressed: press(false)
		elif hold: release()
		return
	if b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		if e.pressed: ui.dpad(b); _pads = {"b": b, "t": 0.45}
		else: _pads = {}
		return
	if not e.pressed: return
	match b:
		JOY_BUTTON_START: ui.menu()
		JOY_BUTTON_LEFT_SHOULDER: use(TOOLS[(TOOLS.find(tool) + TOOLS.size() - 1) % TOOLS.size()])
		JOY_BUTTON_RIGHT_SHOULDER: use(TOOLS[(TOOLS.find(tool) + 1) % TOOLS.size()])
		JOY_BUTTON_B: cancel()
		JOY_BUTTON_X: ui.press_row()
		JOY_BUTTON_Y: step(true)
		JOY_BUTTON_BACK: remove()
		JOY_BUTTON_LEFT_STICK:
			if ui.guiding(): ui.next_step()
			else: step(false)
		JOY_BUTTON_RIGHT_STICK: fast = not fast; ui.note("Fast" if fast else "Normal speed")
func _repeat(dt: float) -> void:
	if _pads.is_empty(): return
	_pads.t -= dt
	if _pads.t < 0.0: _pads.t = 0.07; ui.dpad(_pads.b)

# ---------- the main button
func press(more: bool) -> void:
	if tool == "pick" and sel.size() > 0 and not more and not ui.over_panel():      # a ring or the arrow comes first
		var g := pose.grab(pointer())
		if not g.is_empty(): hold = true; _drag = g; layer.dragging = true; return
	_aim(true)
	if not aim.ok and aim.thing == 0 and not aim.has("own"): return
	hold = true
	match tool:
		"pick": _pick(more)
		"rock", "log", "tire", "sign", "build": _put_one()
		"tree":
			if wiping(): rub()
			elif sowing(): sow()
			else: _put_one()
		"stamp":
			if opt.stamp == "erase": rub()
			else: _stamp()
		"trail": _trail_press()
		_: brush.start()
func release() -> void: hold = false; brush.finish(); _end_drag(); _end_rub()
func cancel() -> void: _end_drag(); sel = []; loan.clear(); trail = 0; draft = []; spot = -1; ui.build(); ui.fresh()
func _pick(more: bool) -> void:
	var k: int = aim.thing; var from: Vector3 = main.cam.project_ray_origin(pointer()); var d: Vector3 = main.cam.project_ray_normal(pointer())
	if ghosts:      # a red one comes back
		var all := {}; var names := _red.keys()
		for i in names.size(): all[i + 1] = _red[names[i]].get_meta("o")
		var h := thing_hit(from, d, all)
		if h[0] != 0: hold = false; bring_back([names[h[0] - 1]]); return
	if k == 0 and aim.has("own"): k = lend(aim.own)
	if k == 0:
		if not more: var why := why_not(from, d, from.distance_to(aim.ground) if aim.has("ground") else 200.0); if why != "": ui.note(why)
		if not more: sel = []
		if layer.their_things.size() > 0: var h := thing_hit(main.cam.project_ray_origin(pointer()), main.cam.project_ray_normal(pointer()), layer.their_things); if h[0] != 0 and (not aim.ok or h[1] < eye.distance_to(aim.pos) + 1.0): ui.note("That belongs to another pack. You can only see it")
	elif more and sel.has(k): sel.erase(k)
	elif more: sel.append(k)
	elif not sel.has(k): sel = [k]
	for q in loan.keys(): if not sel.has(q): loan.erase(q)
	if k != 0 and sel.has(k) and aim.ok: _drag = {"from": aim.ground if aim.has("ground") else aim.pos, "was": {}}; layer.dragging = true; for q in sel: _drag.was[q] = thing(q)
	pose.chosen(); ui.build(); ui.fresh()
func _do_drag() -> void:
	if _drag.has("part"): pose.pull(_drag, pointer(), Input.is_key_pressed(KEY_CTRL)); return
	if not aim.ok: return
	if _drag.has("point"):
		var p: Vector3 = aim.pos; draft = [p.x, p.z]; return
	var d: Vector3 = aim.pos - _drag.from
	if not _drag.has("moved") and Vector2(d.x, d.z).length() < 0.12: return
	if not borrow(_drag): return
	_drag.moved = true
	for k in _drag.was: var o: Dictionary = _drag.was[k].duplicate(true); o.at[0] = _on_map(o.at[0] + d.x); o.at[2] = _on_map(o.at[2] + d.z); layer.put(k, o)
	layer.settle()
## The first real move of a drag: things of the map become ours. False when there is no room, or it cannot be moved.
func borrow(g: Dictionary) -> bool:
	if g.has("moved") or g.has("gone") or not g.was.keys().any(func(k): return loan.has(k)): return true
	if g.was.keys().any(func(k): return thing(k).k == "board"): ui.note("Ford markers can only be deleted, not moved"); _drag = {}; layer.dragging = false; hold = false; return false
	if not fits(g.was): _drag = {}; layer.dragging = false; hold = false; return false
	g.lent = g.was.keys().filter(func(k): return loan.has(k)); g.gone = take_over(g.lent); return true
func _end_drag() -> void:
	_end_sow()
	if _drag.is_empty(): return
	var g := _drag; _drag = {}; layer.dragging = false; layer.settle()
	if g.has("point"):
		var t: Dictionary = layer.trails[trail].duplicate(true); var was: Array = t.pts[g.point]; var now := draft; draft = []; spot = -1
		if now.size() == 2 and (absf(now[0] - was[0]) > 0.05 or absf(now[1] - was[1]) > 0.05): t.pts[g.point] = [snappedf(now[0], 0.01), snappedf(now[1], 0.01)]; if trail_ok(t): change_trail("move a point", trail, t)
		return
	if not g.has("moved"): return
	var ch := {}
	for k in g.was: ch[k] = [null if g.has("lent") and g.lent.has(k) else g.was[k], layer.things[k]]
	did(g.get("label", "move"), {"things": ch, "trails": {}}.merged({"gone": g.gone} if g.has("gone") else {})); ui.build(); ui.fresh()
static func _on_map(v: float) -> float: return snappedf(clampf(v, -MapPacks.EDGE, MapPacks.EDGE), 0.001)
## One number, clean enough to keep: what is written is what is in the world.
static func tidy(o: Dictionary) -> Dictionary:
	o.at = [_on_map(o.at[0]), snappedf(clampf(o.at[1], -8.0, 30.0), 0.001), _on_map(o.at[2])]; o.q = o.q.map(func(v): return snappedf(v, 0.0001))
	if o.has("s"): o.s = o.s.map(func(v): return snappedf(v, 0.001))
	if o.get("x", {}).has("notch"): o.x.notch = o.x.notch.map(func(v): return snappedf(v, 0.001))
	return o
static func quat(b: Basis) -> Array: var q := b.get_rotation_quaternion(); return [q.x, q.y, q.z, q.w]
func _roll_next() -> void: var names := MapPacks.shapes().keys(); _roll = {"shape": names[_rng.randi() % names.size()], "yaw": _rng.randf() * 360.0 if SNAPS[snap] == 0.0 else 0.0, "tilt": _rng.randf_range(-0.14, 0.14), "seed": float(_rng.randi() % 9999)}
## The thing the tool would put at p: turned as the panel says, and as deep in the ground.
func make(p: Vector3) -> Dictionary:
	var yaw_ := deg_to_rad(float(opt.turn)); var o := {"k": tool, "at": [p.x, 0.0, p.z]}; var T: Dictionary = main.obstacles.types; var frame := Basis(Vector3.UP, yaw_); var own := Basis(); var wild: int = opt.wild
	var turned := Basis(Vector3.RIGHT, deg_to_rad(float(opt.tip))) * Basis(Vector3.BACK, deg_to_rad(float(opt.roll)))
	match tool:
		"rock":
			var s: float = opt.size; o.t = _roll.shape if opt.shape == "any" else opt.shape; o.s = [s, clampf(s * float(opt.tall), 0.05, 6.0), s]
			if wild == 1: frame = Basis(Vector3.UP, yaw_ + deg_to_rad(_roll.yaw)); own = Basis(Vector3.RIGHT, _roll.tilt)
		"log":
			var l: float = opt.length
			if not opt.fixed: o.k = "loose"; o.t = opt.log; l = T.logs[opt.log].length
			else: o.t = opt.look; o.s = [opt.thick, l]; o.root = opt.root; o.seed = _roll.seed
			var d := Vector3(sin(yaw_), 0, cos(yaw_)) * l * 0.42; var a := p - d; var b := p + d; a.y = layer.top(a.x, a.z); b.y = layer.top(b.x, b.z); var z := (b - a).normalized(); var x := Vector3.UP.cross(z).normalized(); frame = Basis(x, z.cross(x), z)      # lies on the slope
		"tire":
			o.k = "tire" if opt.soft else "loose"; o.t = opt.tire
			if opt.flat: frame = Basis(Quaternion(Vector3.UP, ground_normal(p))) * frame; own = Basis(Vector3.BACK, PI * 0.5)
		"sign":
			o.text = opt.text
			if opt.planked: o.text = ""; o.planks = opt.planks.duplicate(true); frame = Basis(Vector3.UP, yaw_ + snappedf(yaw, PI / 12.0))      # it looks at you, so left is left
		"tree": o.t = opt.tree if opt.tree != "both" else MapOwn.TREES[int(_roll.seed) % 2]; o.s = [opt.tree_size]
		"build": o.k = "prop"; o.t = opt.prop; o.s = [opt.prop_size]; frame = _stand(o, frame, p); p = Vector3(o.at[0], layer.top(o.at[0], o.at[2]), o.at[2])
	o.q = quat(frame * turned * own)
	if wild == 2 and not on_rail(): var r := RandomNumberGenerator.new(); r.seed = int(_roll.seed); pose.wild(o, r)      # the same number gives the same turn, so what you see is what you get
	elif tool == "build": pose.rest(o, float(opt.under.build))
	else: pose.put_share(o, minf(float(opt.under[tool]), 0.0) if o.k == "loose" else float(opt.under[tool]))
	o.at[1] += p.y - layer.top(p.x, p.z); return tidy(o)
## How a building or prop stands at p: upright, along the slope, or for a fence from end to end, joined to the one that is there.
func _stand(o: Dictionary, frame: Basis, p: Vector3) -> Basis:
	var how: Dictionary = MapProps.KINDS[o.t]
	if how.stand == "up": return frame
	if how.stand == "lie": return Basis(Quaternion(Vector3.UP, ground_normal(p))) * frame
	var long: float = how.long * o.s[0]; var d := frame.x; var from = fence_end(p) if opt.join else null; var a := Vector2(p.x, p.z)
	if from != null:
		if a.distance_to(from) > 0.4: var v: Vector2 = (a - from).normalized(); d = Vector3(v.x, 0, v.y)
		a = from
	var rise := 0.0; var flat := long
	for i in 3: var e := a + Vector2(d.x, d.z) * flat * (1.0 if from != null else 0.5); var s := a - Vector2(d.x, d.z) * flat * (0.0 if from != null else 0.5); rise = layer.top(e.x, e.y) - layer.top(s.x, s.y); flat = long * long / sqrt(long * long + rise * rise)
	if from != null: a += Vector2(d.x, d.z) * flat * 0.5
	o.at[0] = a.x; o.at[2] = a.y; var x := (d * flat + Vector3.UP * rise).normalized(); var z := x.cross(Vector3.UP).normalized(); return Basis(x, z.cross(x), z)
func on_rail() -> bool: return tool == "build" and MapProps.KINDS[opt.prop].has("long")
## The free end of a fence near this place, or null.
func fence_end(p: Vector3):
	var ends := []; var c := Vector2i(floori(p.x / 32.0), floori(p.z / 32.0)); var here := Vector2(p.x, p.z); var best = null; var near := 6.0
	for dx in [-1, 0, 1]: for dz in [-1, 0, 1]: for k in layer._still.get(c + Vector2i(dx, dz), {}):
		if k < 0 or layer.things[k].k != "prop" or not MapProps.KINDS[layer.things[k].t].has("long"): continue
		var o: Dictionary = layer.things[k]; var x: Vector3 = MapPose.basis_of(o).x * float(MapProps.KINDS[o.t].long) * o.s[0] * 0.5
		for s in [-1.0, 1.0]: ends.append(Vector2(o.at[0] + x.x * s, o.at[2] + x.z * s))
	for i in ends.size():
		if ends[i].distance_to(here) < near and not range(ends.size()).any(func(j): return j != i and ends[j].distance_to(ends[i]) < 0.3): near = ends[i].distance_to(here); best = ends[i]
	return best
func ground_normal(p: Vector3) -> Vector3: return Vector3(layer.top(p.x - 0.8, p.z) - layer.top(p.x + 0.8, p.z), 1.6, layer.top(p.x, p.z - 0.8) - layer.top(p.x, p.z + 0.8)).normalized()
## For what is chosen, or in the panel for what comes next.
func random_turn() -> void:
	if tool == "pick": pose.random()
	else: opt.wild = 2 if opt.wild != 2 else 1; ui.build(); ui.note("Every one is turned another way" if opt.wild == 2 else "Turned a little")
func level() -> void:
	if tool == "pick": pose.level_all()
	else: opt.tip = 0.0; opt.roll = 0.0; ui.fresh()
func drop() -> void:
	if tool == "pick": pose.drop()
	elif opt.under.has(tool): opt.under[tool] = 0.0 if tool in ["sign", "build"] else 0.025 if tool == "tree" else 0.05; ui.fresh()
func _put_one() -> void:
	var o := make(aim.pos)
	if room(o.k) <= 0: ui.note("That is the most %s a pack can have (%d)" % [MapPacks.WORDS[o.k], MapPacks.LIMITS[o.k]]); hold = false; return
	change("put down a %s" % (NAMES[tool] if o.k != "prop" else MapProps.named(o.t)).to_lower(), {number(): o}); main.snd.click.play(); _roll_next(); _ghost_key = ""
## Many at once. How many follows the density slider, the circle and what still fits in the pack.
func _stamp() -> void:
	if opt.stamp == "clear":
		if room("clear") <= 0: ui.note("A pack can have %d places without trees" % MapPacks.LIMITS.clear); return
		var was := layer.bare; var p: Vector3 = aim.ground if aim.has("ground") else aim.pos; layer.set_bare(was + [[snappedf(p.x, 0.01), snappedf(p.z, 0.01), snappedf(opt.stamp_size, 0.01)]]); layer.settle(); did("clear trees", {"things": {}, "trails": {}, "bare": [was, layer.bare]}); main.snd.click.play(); return
	var c: Vector3 = aim.pos; var R: float = opt.stamp_size; var many: float = opt.many; var now := {}; var spots := []; var names := MapPacks.shapes().keys(); var T: Dictionary = main.obstacles.types.tires; var kind: String = opt.stamp; var tires: bool = kind in ["tires", "loose"]; var k: Dictionary = T[opt.tire]
	var gap: float = lerpf(2.3, 0.85, many) if kind == "rocks" else lerpf(5.0, 2.0, many) if kind == "boulders" else k.radius * 2.0 * lerpf(1.7, 1.02, many); var left := mini(room({"rocks": "rock", "boulders": "rock", "tires": "tire", "loose": "loose"}[kind]), 160 if not tires else 60 if kind == "tires" else 24)
	for a in range(ceili(PI * R * R / (gap * gap) * 14.0)):      # places that keep their distance, tried at random
		if spots.size() >= left: break
		var f := _rng.randf() * TAU; var q := Vector2(cos(f), sin(f)) * sqrt(_rng.randf()) * R
		if spots.all(func(s): return s.distance_to(q) >= gap * 0.86): spots.append(q)
	var layers := 1 + int(many * 2.2) if tires else 1
	for h in layers:
		for q in spots:
			if now.size() >= left or h > 0 and (q.length() > R * (1.0 - h * 0.3) or _rng.randf() < 0.25): continue
			var x: float = c.x + q.x + h * _rng.randf_range(-0.3, 0.3); var z: float = c.z + q.y + h * _rng.randf_range(-0.3, 0.3); var turn := Basis(Vector3.UP, _rng.randf() * TAU)
			if absf(x) > MapPacks.EDGE or absf(z) > MapPacks.EDGE: continue
			if tires:
				var n := ground_normal(Vector3(x, 0, z)); var b := Basis(Quaternion(Vector3.UP, n)) * turn * Basis(Vector3.RIGHT, _rng.randf_range(-0.12, 0.12) * (1 + h)) * Basis(Vector3.BACK, PI * 0.5)
				now[number()] = tidy({"k": "tire" if kind == "tires" else "loose", "t": opt.tire, "at": [x, k.width * (0.46 + h * 0.97), z], "q": quat(b)}); continue
			var high: float = float(opt.high) * _rng.randf_range(0.6, 1.1) * clampf((R - q.length()) / (R * 0.35) + 0.4, 0.4, 1.0); var wide := clampf(high * _rng.randf_range(1.3, 2.2) + 0.13, 0.22, 0.8); var s := high * 1.15 + 0.12
			if kind == "boulders": wide = _rng.randf_range(0.6, 1.3) * (0.7 + float(opt.high)); s = wide * _rng.randf_range(0.7, 1.1); high = s * 0.75
			var nm: String = names[_rng.randi() % names.size()]; var top_: float = RockModel.shape(MapPacks.shapes()[nm]).mesh.get_aabb().end.y * s
			now[number()] = tidy({"k": "rock", "t": nm, "at": [x, high - top_, z], "q": quat(turn * Basis(Vector3.RIGHT, _rng.randf_range(-0.12, 0.12))), "s": [wide, s, wide * _rng.randf_range(0.8, 1.2)]}); var last: Dictionary = now[now.keys()[-1]]
			if opt.stamp_wild:
				pose.wild(last, _rng); var g := pose.gaps(last); last.at[1] += high - g.y; pose.keep_out(last)
				if pose.share(last) < 0.1: pose.put_share(last, 0.1)      # any way up, sunk so that the asked height sticks out
			tidy(last)
	if now.is_empty(): ui.note("There is no room left for more of these" if left <= 0 else "Make the circle bigger"); return
	change("stamp %d %s" % [now.size(), "tires" if tires else "rocks"], now); main.snd.click.play()

# ---------- changing what is chosen
func _each(label: String, f: Callable, key := "") -> void:
	var now := {}
	if sel.any(func(k): return thing(k).k == "board"): ui.note("Ford markers can only be deleted, not changed"); return
	for k in sel: var o: Dictionary = thing(k).duplicate(true); f.call(o); now[k] = tidy(o)
	change(label, now, key + str(sel) if key != "" else "")
	ui.fresh()
## Turn around X, Y or Z: what is chosen, or what will be put down next.
func spin(deg: float, axis := 1) -> void:
	if tool != "pick": var k: String = ["tip", "turn", "roll"][axis]; opt[k] = MapPose.round_to(float(opt[k]) + deg) if axis != 1 else fposmod(float(opt[k]) + deg, 360.0); ui.fresh()
	elif sel.size() > 0: pose.roll(axis, deg)
func raise(m: float) -> void:
	if opt.under.has(tool): opt.under[tool] = clampf(float(opt.under[tool]) - m * 0.5, -1.0, MapPose.MOST_SIGN if tool in ["sign", "tree"] else MapPose.MOST); ui.fresh()
	elif sel.size() > 0: _each("raise or lower", func(o): o.at[1] += m; pose.keep_out(o), "raise")
func grow(f: float) -> void:
	match tool:
		"pick": _each("size", func(o): _scale(o, f), "size")
		"rock": opt.size = clampf(float(opt.size) * f, 0.15, 4.0)
		"log": opt.length = clampf(float(opt.length) * f, 1.0, 12.0)
		"tree":
			if opt.plant == "one": opt.tree_size = clampf(float(opt.tree_size) * f, 0.4, 2.0)
			else: opt.tree_brush = clampf(float(opt.tree_brush) * f, 2.0, 25.0)
		"build": opt.prop_size = clampf(float(opt.prop_size) * f, MapProps.SMALL, MapProps.BIG)
		"stamp":
			if opt.stamp == "erase": opt.rub_size = clampf(float(opt.rub_size) * f, 1.0, 30.0)
			else: opt.stamp_size = clampf(float(opt.stamp_size) * f, 1.5, 15.0)
		"ground": opt.ground_size = clampf(float(opt.ground_size) * f, 3.0, 40.0)
		"mud": opt.mud_size = clampf(float(opt.mud_size) * f, 2.5, 20.0)
		"water": opt.water_size = clampf(float(opt.water_size) * f, 4.0, 25.0)
	ui.fresh()
func _scale(o: Dictionary, f: float) -> void:      # stays as deep in the ground as it was
	var deep := pose.share(o)
	if o.k == "rock": var g := clampf(f, 0.05 / o.s.min(), 6.0 / o.s.max()); o.s = o.s.map(func(v): return v * g)
	elif o.k == "log":
		o.s = [clampf(o.s[0] * f, 0.08, 0.7), clampf(o.s[1] * f, 1.0, 14.0)]
		if o.get("x", {}).has("notch"): o.x.notch = [clampf(o.x.notch[0] * f, -o.s[1] * 0.5, 7.0), minf(o.x.notch[1] * f, o.s[1] * 0.5), o.x.notch[2]]
	elif o.k == "tree": o.s = [clampf(o.s[0] * f, 0.3, 2.5)]
	elif o.k == "prop": o.s = [clampf(o.s[0] * f, MapProps.SMALL, MapProps.BIG)]
	else: return
	pose.put_share(o, deep)
func middle() -> Vector3:
	var c := Vector3.ZERO
	for k in sel: var o := thing(k); c += Vector3(o.at[0], 0, o.at[2]) / sel.size()
	return c
func copy() -> void:
	if tool != "pick" or sel.is_empty(): ui.note("Choose something with Move first"); return
	var now := {}; var n := {}
	if sel.any(func(k): return thing(k).k == "board"): ui.note("Ford markers cannot be copied"); return
	for k in sel: n[thing(k).k] = n.get(thing(k).k, 0) + 1
	for k in n: if room(k) < n[k]: ui.note("There is no room for that many more %s" % MapPacks.WORDS[k]); return
	var r := Basis(Vector3.UP, yaw) * Vector3(1.5, 0, 0)
	for k in sel: var o: Dictionary = thing(k).duplicate(true); o.at[0] += r.x; o.at[2] += r.z; now[number()] = tidy(o)
	change("copy", now); sel = now.keys(); loan.clear(); pose.chosen(); ui.build(); ui.note("Copied. The copy is chosen: drag it where you want it")
func remove() -> void:
	if tool == "trail" and trail != 0:
		var t: Dictionary = layer.trails[trail].duplicate(true)
		if t.pts.size() <= 2: change_trail("delete the trail", trail, null); trail = 0
		else: t.pts.pop_back(); change_trail("delete a point", trail, t)
		ui.build(); return
	if tool == "trail" and draft.size() > 0: draft = []; return
	if sel.is_empty(): return
	var now := {}; for k in sel: now[k] = null
	var n := sel.size(); sel = []; change("delete", now); loan.clear(); ui.build(); ui.note("Deleted %d" % n)
# ---------- trails
func trail_ok(t: Dictionary) -> bool:
	for i in range(1, t.pts.size()):
		var d := Vector2(t.pts[i][0] - t.pts[i - 1][0], t.pts[i][1] - t.pts[i - 1][1]).length()
		if d < 1.0: ui.note("Two points are too close together"); return false
		if d > 300.0: ui.note("That is too far for one step. Click a point in between"); return false
	if t.pts.size() > 60: ui.note("A trail can have 60 points"); return false
	if MapPacks.trail_length(t.pts) > 2400.0: ui.note("A trail can be 2400 m long"); return false
	return true
## The point of a trail near the pointer: [trail, point, true] or on its line: [trail, place to put a new one, false], or [].
func near_trail() -> Array:
	var q := pointer(); var cam: Camera3D = main.cam; var best := []; var near := 22.0
	for k in ([trail] if trail != 0 else layer.trails.keys()):
		var pts: Array = layer.trails[k].pts
		for i in pts.size():
			var w := Vector3(pts[i][0], layer.top(pts[i][0], pts[i][1]), pts[i][1])
			if not cam.is_position_behind(w) and cam.unproject_position(w).distance_to(q) < near: near = cam.unproject_position(w).distance_to(q); best = [k, i, true]
	if best.size() > 0: return best
	for k in ([trail] if trail != 0 else layer.trails.keys()):
		if not layer.lines.has(k): continue
		var l: Array = layer.lines[k].pts; near = 14.0
		for i in l.size():
			var w := Vector3(l[i][0], l[i][1], l[i][2])
			if cam.is_position_behind(w) or cam.unproject_position(w).distance_to(q) > near: continue
			near = cam.unproject_position(w).distance_to(q); var pts: Array = layer.trails[k].pts; var at := 1; var least := 1e9
			for j in range(1, pts.size()):
				var d := Geometry2D.get_closest_point_to_segment(Vector2(w.x, w.z), Vector2(pts[j - 1][0], pts[j - 1][1]), Vector2(pts[j][0], pts[j][1])).distance_to(Vector2(w.x, w.z))
				if d < least: least = d; at = j
			best = [k, at, false]
	return best
func _trail_press() -> void:
	var p: Vector3 = aim.pos; var at := [snappedf(p.x, 0.01), snappedf(p.z, 0.01)]; var n := near_trail() if draft.is_empty() else []
	if n.size() > 0:
		if trail != n[0]: trail = n[0]; hold = false; ui.build(); ui.note("Chosen: %s. Click to make it longer, drag a point to move it" % layer.trails[trail].name); return
		if not n[2]:
			var t: Dictionary = layer.trails[trail].duplicate(true); t.pts.insert(n[1], at)
			if not trail_ok(t): hold = false; return
			change_trail("add a point", trail, t)
		spot = n[1]; draft = layer.trails[trail].pts[spot].duplicate(); _drag = {"point": spot}; return
	hold = false
	if trail != 0:
		var t: Dictionary = layer.trails[trail].duplicate(true); t.pts.append(at)
		if trail_ok(t): change_trail("add a point", trail, t); main.snd.click.play()
	elif draft.is_empty():
		if room("trail") <= 0: ui.note("A pack can have %d trails" % MapPacks.LIMITS.trail); return
		draft = at; main.snd.click.play(); ui.note("That is the start. Now click where it goes")
	else:
		var t := {"name": free_name(), "stars": float(opt.stars), "width": snappedf(opt.width, 0.1), "pts": [draft, at]}
		if trail_ok(t): trail = number(); draft = []; change_trail("start a trail", trail, t); main.snd.click.play(); ui.build()
	ui.fresh()
func free_name() -> String:
	var have: Array = layer.trails.values().map(func(t): return t.name) + main.side.list.map(func(t): return t.name)
	for n in TRAIL_NAMES: if not have.has(n): return n
	return "Trail %d" % (layer.trails.size() + 1)
func set_trail(k: String, v, key := "") -> void:
	var t: Dictionary = layer.trails[trail].duplicate(true); t[k] = v; change_trail("change the trail", trail, t, key + str(trail) if key != "" else ""); ui.fresh()

# ---------- what would be put down
func drop_ghost() -> void:
	if ghost: ghost.queue_free(); ghost = null
	_ghost_key = ""
func _show_ghost() -> void:
	if not tool in ["rock", "log", "tire", "sign", "tree", "build"] or tool == "tree" and opt.plant != "one" or not aim.ok or looking: drop_ghost(); return
	var o := make(aim.pos); var key := "%s %s %s %s %s %s %s" % [o.k, o.get("t"), o.get("s"), o.get("root"), o.get("seed"), o.get("text"), o.get("planks")]
	if key != _ghost_key or ghost == null: drop_ghost(); _ghost_key = key; ghost = _look_of(o); main.world.add_child(ghost)
	ghost.global_transform = layer.place_of(o)
func _look_of(o: Dictionary) -> Node3D:
	if o.k == "sign": return MapLayer.sign_of(o, main.signs)
	if o.k == "tree": return layer.tree(o)
	if o.k == "prop": return MapProps.look(o.t, o.s[0])
	var n := Node3D.new(); var i := MeshInstance3D.new(); n.add_child(i); var obs: Obstacles = main.obstacles
	if o.k == "rock": i.mesh = RockModel.shape(MapPacks.shapes()[o.t]).mesh; i.material_override = RockModel.skin(RockModel.shape(MapPacks.shapes()[o.t])); i.scale = Vector3(o.s[0], o.s[1], o.s[2])
	elif o.k == "log": i.mesh = LogModel.build(MapLayer.log_of(o), "mesh").mesh; i.material_override = LogModel.mat(o.t)
	elif obs.types.logs.has(o.t): i.mesh = obs.log_parts(o.t, 0).mesh; i.material_override = LogModel.mat(obs.types.logs[o.t].looks)
	else: i.mesh = obs.tires._shapes[o.t][2]; i.material_override = obs.tires._shapes[o.t][3]
	return n

# ---------- test drive
func drive() -> void:
	if testing: return
	brush.finish(); _end_drag(); drop_ghost(); _drop_red(); layer.finish(); _trees_off = layer.no_trees; layer.hide_trees(false); layer.show_depth(false); testing = true; looking = false; hold = false; _pads = {}; drove = true
	var p := eye + way() * 7.0; var g = ground_hit(eye, way())
	if g != null and eye.distance_to(g) < 12.0 + (eye.y - layer.top(eye.x, eye.z)) * 1.6: p = g      # where we look when we look down, right here when we look along
	p.x = clampf(p.x, -980, 980); p.z = clampf(p.z, -980, 980); var up := {}
	if opt.built: for k in Truck.UPGRADES: up[k] = mini(Truck.UPGRADES[k].costs.size(), 2)
	else: up = _was.save.up.get(main.save.truck, {})
	main.save.up[main.save.truck] = up.duplicate(); main.truck.damage = 0.0; _park(false); main.respawn_truck(false); main.truck.fuel = 1.0; main.truck.place(Vector3(p.x, layer.top(p.x, p.z) + 1.25, p.z), yaw, main.world.normal(p.x, p.z)); main.save.sides = {}
	main.play(); main.cam_yaw = 0.0; main.cam_pitch = 0.0; ui.visible = false; ui.testing(true)
	if main.world.water_depth(Vector3(p.x, layer.top(p.x, p.z), p.z)) > 0.6: main.hud.toast("That is deep water", "%s goes back to editing" % main.say("Esc", "Start"))
func stop_drive() -> void:
	if not testing: return
	testing = false; main.end_trail(); main.obstacles.let_go(); main.state = "edit"; get_tree().paused = false; Input.stop_joy_vibration(main.pad); _park(true); main.world.mud.smooth_out(); main.obstacles.scatter_logs(main.obstacles.round_); main.hour = 10.5; main._daylight(); main.world.weather.rain(0.0, true); main.world.tree_mat.set_shader_parameter("target", Vector3(0, -9999, 0)); main.hud._left = 0.0
	layer.hide_trees(_trees_off); layer.show_depth(depth_on()); ui.testing(false); ui.visible = true; ui.build(); ui.fresh(); _fly(0.0)
