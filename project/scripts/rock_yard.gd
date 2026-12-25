class_name RockYard
extends Node3D
## The proving ground: 28 rows, each 20 feet long, from easy to impossible, for finding out what every truck can do. Opened from the dev tools (F9).
## Ground, rocks, tires and logs are the map pack maps/rock_yard (made by rock_yard_test.gd). The bare rock ramps, the boards and the score are made here.
## While it is open you drive test trucks and nothing goes into the save. The score lands in user://proving_ground.json and, to read, in SHEET next to the game.
const PACK := "rock_yard"
const SHEET := "Proving ground results.txt"
const SCORES := "user://proving_ground.json"
const LONG := 6.1                # metres, 20 feet
const FOOT := 0.62               # half the length of the rounded foot of a ramp
const WIDE := 3.0                # half a row
const MID := Vector2(21, -64)    # the middle of the lane between the two sides
const START := 9.0               # how far from there a row begins
const ROWS := [      # name, kind, how big, how hard I think it is
	["Boulders, 1 foot", "boulders", 0.32, 0], ["Boulders, 2 feet", "boulders", 0.62, 1], ["Jagged rocks, 3 feet", "blocks", 0.92, 1], ["Jagged rocks, 5 feet", "blocks", 1.52, 3], ["Jagged rocks, 7 feet", "blocks", 2.13, 4],
	["25 degrees, 2 foot rocks", "climb", 25.0, 2, 0.6], ["35 degrees, 2 foot rocks", "climb", 35.0, 3, 0.6], ["35 degrees, 3 foot rocks", "climb", 35.0, 3, 0.92], ["45 degrees, 2 foot rocks", "climb", 45.0, 4, 0.6],
	["Rock stairs, 2 foot steps", "stairs", 0.6, 2], ["Rock stairs, 2 1/2 foot", "stairs", 0.78, 3], ["Rock ramp, 50 degrees", "ramp", 50.0, 2], ["Rock ramp, 55 degrees", "ramp", 55.0, 3], ["Rock ramp, 60 degrees", "ramp", 60.0, 4],
	["Buried car tires", "tires", 1, 0], ["Tire field", "tires", 2, 1], ["Standing tractor tires", "tires", 3, 2], ["Tire pit, 3 feet", "tires", 4, 2], ["Tire pit, 4 1/2 feet", "tires", 5, 3], ["Loader tire hole", "tires", 6, 4],
	["Small logs", "logs", 1, 0], ["Crossed logs", "logs", 2, 1], ["Log trap in mud", "logs", 3, 1], ["Deep log trap", "logs", 4, 3], ["Log hill", "logs", 5, 3], ["Log wall", "logs", 6, 4],
	["V gully with boulders", "gully", 0.7, 1], ["Boulder pile, 5 feet", "pile", 1.5, 2]]
const HALF := 14                 # rows on each side
const RUN_UP := {"tires": 4.2, "logs": 4.2}      # past the hole or the last log
const MARK := ["Easy", "Medium", "Hard", "Extreme", "I bet you can't"]
const TRUCKS := [["ridgeback", "K10"], ["xj", "Cherokee"], ["yj", "Wrangler"]]
static var open: RockYard
var main
var built := true                # every upgrade on, or none
var row := -1                    # the row we are trying
var time := 0.0; var lean := 0.0; var far := 0.0; var roped := false; var over := 0.0; var left := 0.0
var scores := {}                 # "row|truck|built" -> {tries, made, best, winch, far, lean}
var _stash := {}
var _boards: Array[Label3D] = []

# ---------- places
static func side(k: int) -> float: return -1.0 if k < HALF else 1.0
static func lane_x(k: int) -> float: return MID.x + (float(k % HALF) - (HALF - 1) * 0.5) * 8.0 * -side(k)      # counted from the left as you look at them
## A place in a row: u to the right, d onward from its start.
static func spot(k: int, u: float, d: float) -> Vector2: return Vector2(lane_x(k) - u * side(k), MID.y + side(k) * (START + d))
static func yaw_of(k: int) -> float: return 0.0 if side(k) < 0.0 else PI
static func in_row(k: int, p: Vector3) -> Vector2: return Vector2(-(p.x - lane_x(k)) * side(k), (p.z - MID.y) * side(k) - START)
## How far you have to get.
static func goal(k: int) -> float:
	match ROWS[k][1]:
		"ramp", "climb": return cos(deg_to_rad(ROWS[k][2])) * LONG + 2.3
		"stairs": return LONG + 1.2
	return LONG + 3.0 if not ROWS[k][1] in RUN_UP else LONG + 4.2

# ---------- opening and leaving
static func start(m: Node) -> String:      # "" when it worked, or why not
	if m.world.big: return "The proving ground is on the normal map. Go back to that one first."
	if m.net.on: return "Leave the game with your friend first. Both of you open the proving ground, then one hosts and the other joins."
	if m.trail >= 0: m.quit_trail()
	m.net.haul.put_away() if m.net.haul.parked else null
	for id in ["penny_loop", DevTools.YARD]: MapPacks.set_on(id, false)
	if MapPacks.dir_of(PACK) == "" or not MapPacks.set_on(PACK, true): return "The proving ground is missing from this copy of the game."
	m.packs.play()
	if not m.packs.awake: return "The proving ground could not be opened."
	if open == null: open = RockYard.new(); open.main = m; m.add_child(open); open._begin()
	open.drive("ridgeback", true); return ""
func _begin() -> void:
	main.store(); _stash = main.save.duplicate(true); main.save = main.save.duplicate(true); main.save.trailer = {}; main.save.parked = {}
	var f := FileAccess.open(SCORES, FileAccess.READ); var d = JSON.parse_string(f.get_as_text()) if f and f.get_length() < 200000 else null
	if d is Dictionary: for k in d: if d[k] is Dictionary and str(k).split("|").size() == 3: scores[str(k)] = {"tries": int(d[k].get("tries", 0)), "made": int(d[k].get("made", 0)), "best": float(d[k].get("best", 0.0)), "winch": d[k].get("winch") == true, "far": float(d[k].get("far", 0.0)), "lean": float(d[k].get("lean", 0.0))}
	for k in ROWS.size(): _shape(k); _board(k)
	_fill()
func leave() -> String:
	if main.net.on: return "Leave the game with your friend first."
	open = null; main.save = _stash; MapPacks.set_on(PACK, false); main.packs.play(); main.truck.damage = 0.0; main.respawn_truck(true); queue_free(); main.hud.toast("Back at camp", "Your own truck and money are as they were"); return ""
func _exit_tree() -> void: if open == self: open = null
## A test truck, in front of the rows or where the last one stood.
func drive(id: String, all: bool) -> void:
	built = all; row = -1; main.save.truck = id; main.save.up[id] = TruckLibrary.UPGRADES.duplicate() if all else {}; main.truck.damage = 0.0; main.respawn_truck(false); var p: Vector3 = main.truck.global_position; var k := near(p)
	if k >= 0: to_row(k)
	else: _put(MID.x, MID.y, PI * 0.5)
	main.truck.mode = 2; main.truck.locked = true; main.truck.fuel = 1.0; main.hud.toast("%s, %s" % [name_of(id), "fully built" if all else "stock"], "F9 changes the truck.  R starts the row again", 5.0)
static func name_of(id: String) -> String:
	for q in TRUCKS: if q[0] == id: return q[1]
	return id
func near(p: Vector3) -> int:
	for k in ROWS.size(): var q := in_row(k, p); if absf(q.x) < 4.0 and q.y > -9.0 and q.y < 26.0: return k
	return -1
func to_row(k: int) -> void:
	var p := spot(k, 0.0, -4.6); row = -1; _put(p.x, p.y, yaw_of(k))
	if not main.net.on: main.obstacles.scatter_logs(main.obstacles.round_)      # tires and logs that were pushed away go back
func _put(x: float, z: float, yaw: float) -> void:
	var t: Truck = main.truck; DevTools._stand(main, Vector3(x, main.world.height(x, z), z), yaw); t.damage = 0.0
## R: back to the start of this row.
func again() -> bool:
	var k := near(main.truck.global_position)
	if k < 0: return false
	if row >= 0: _end(false)
	to_row(k); return true

# ---------- the score
func _physics_process(dt: float) -> void:
	var t: Truck = main.truck; if t == null or t.wheels.is_empty(): return
	t.fuel = 1.0; var p := t.global_position
	if row < 0:
		var k := near(p); if k < 0: return
		var q := in_row(k, p); if absf(q.x) < WIDE and q.y > -2.6 and q.y < -0.6 and t.speed() > 0.15 and (-t.global_basis.z).z * side(k) > 0.5: row = k; time = 0.0; lean = 0.0; far = 0.0; roped = false; over = 0.0; left = 0.0
		return
	var at := in_row(row, p); time += dt; lean = maxf(lean, rad_to_deg(acos(clampf(t.global_basis.y.y, -1.0, 1.0)))); far = maxf(far, at.y / goal(row)); roped = roped or t.winching; over = over + dt if t.global_basis.y.y < 0.2 else 0.0; left = left + dt if absf(at.x) > WIDE + 0.9 else 0.0
	if at.y > goal(row) and absf(at.x) < WIDE + 0.9 and t.global_basis.y.y > 0.3: _end(true)
	elif at.y < -3.6 or left > 0.7 or over > 2.0 or at.y > 24.0: _end(false)
func key_of(k: int, id: String, all: bool) -> String: return "%d|%s|%s" % [k + 1, id, "built" if all else "stock"]
func _end(made: bool) -> void:
	var k := row; row = -1
	if not made and far < 0.02: return      # only looked at it
	var id: String = main.save.truck; var s: Dictionary = scores.get_or_add(key_of(k, id, built), {"tries": 0, "made": 0, "best": 0.0, "winch": false, "far": 0.0, "lean": 0.0}); s.tries += 1; s.far = maxf(s.far, clampf(far, 0.0, 1.0)); s.lean = maxf(s.lean, lean)
	if made:
		if s.made == 0 or s.winch and not roped or (s.winch == roped and time < s.best): s.best = snappedf(time, 0.1); s.winch = roped
		s.made += 1; s.far = 1.0; main.snd.chime.play()
	main.hud.toast("Row %d: %s" % [k + 1, "made it%s" % (" with the winch" if roped else "") if made else "not this time"], "%s, %.0f seconds, try %d.  %s" % [name_of(id), time, s.tries, ROWS[k][0]] if made else "%s got %d%% of the way, try %d.  R starts it again" % [name_of(id), roundi(far * 100.0), s.tries], 5.0)
	_fill(); keep()
func keep() -> void:
	var f := FileAccess.open(SCORES, FileAccess.WRITE); if f: f.store_string(JSON.stringify(scores))
	f = FileAccess.open((OS.get_executable_path().get_base_dir() if OS.has_feature("template") else ProjectSettings.globalize_path("user://")).path_join(SHEET), FileAccess.WRITE); if f: f.store_string(sheet().replace("\n", "\r\n"))
func short(k: int, id: String, all: bool) -> String:
	var s: Dictionary = scores.get(key_of(k, id, all), {}); if s.is_empty(): return "-"
	return "YES %.0f s%s" % [s.best, " winch" if s.winch else ""] if s.made > 0 else "no, %d%%" % roundi(s.far * 100.0)
func sheet() -> String:
	var out := "HOLLOW RIDGE 4x4, PROVING GROUND\nPlayer: %s\nYES = made it, with the best time. no = how far it got. In ( ): how many tries, and how far the truck leaned at most.\n" % str(main.settings.get("name", ""))
	for all in [true, false]:
		out += "\n%s\n%-4s%-26s%-17s" % ["FULLY BUILT" if all else "STOCK", "Row", "What", "How hard I guess"]
		for q in TRUCKS: out += "%-30s" % q[1]
		for k in ROWS.size():
			out += "\n%-4d%-26s%-17s" % [k + 1, ROWS[k][0], MARK[ROWS[k][3]]]
			for q in TRUCKS: var s: Dictionary = scores.get(key_of(k, q[0], all), {}); out += "%-30s" % (short(k, q[0], all) + ("" if s.is_empty() else "  (%d, %d deg)" % [s.tries, roundi(s.lean)]))
		out += "\n"
	return out
func _fill() -> void:
	for k in _boards.size():
		var s := ""
		for q in TRUCKS: s += "%s  %s\n" % [q[1], short(k, q[0], true)]
		_boards[k].text = s.strip_edges()

# ---------- what is built here
func _board(k: int) -> void:
	var n := Node3D.new(); var p := spot(k, -4.0, -1.2); n.position = Vector3(p.x, main.world.height(p.x, p.y), p.y); n.rotation.y = yaw_of(k); n.scale = Vector3.ONE * 0.82; add_child(n); Boards.big(n, 1.5, 1.75, 2.6)
	var put := func(text: String, y: float, size: int, c: Color) -> Label3D: var l := Label3D.new(); l.text = text; l.font_size = size; l.pixel_size = 0.0042; l.outline_size = 10; l.modulate = c; l.position = Vector3(0, y, 0.08); n.add_child(l); return l
	put.call("%d" % (k + 1), 2.17, 110, Color(1, 0.9, 0.68)); put.call(ROWS[k][0], 1.87, 44, Color(1, 0.95, 0.85)); put.call(MARK[ROWS[k][3]], 1.68, 36, [Color(0.5, 0.95, 0.5), Color(1, 0.9, 0.3), Color(1, 0.62, 0.2), Color(1, 0.4, 0.35), Color(0.95, 0.45, 1)][ROWS[k][3]]); _boards.append(put.call("", 1.33, 34, Color(0.9, 0.95, 1)))
## The outline of what has to be solid rock: [onward, height] from the start of the row, or nothing.
static func outline(k: int) -> Array:
	var v: float = float(ROWS[k][2])
	match ROWS[k][1]:
		"ramp", "climb": var a := deg_to_rad(v); var x := cos(a) * LONG; var y := sin(a) * LONG; var r := FOOT * tan(a * 0.36); var r2 := r + FOOT * tan(a * 0.7); var o2 := FOOT * 2.0 - r2 / tan(a); x += o2; return [[0.0, 0.0], [FOOT, r], [FOOT * 2.0, r2], [x, y], [x + 3.6, y], [x + 3.6 + y / tan(deg_to_rad(24.0)), 0.0]]      # a rounded foot, so the tail does not dig in
		"stairs": return [[0.0, 0.0], [0.12, v], [2.0, v], [2.12, v * 2], [4.0, v * 2], [4.12, v * 3], [LONG + 2.4, v * 3], [LONG + 2.4 + v * 3 / tan(deg_to_rad(24.0)), 0.0]]
		"pile": return [[0.0, 0.0], [2.1, v - 0.35], [4.0, v - 0.35], [LONG, 0.0]]
	return []
static func level_at(k: int, d: float) -> float:
	var o := outline(k)
	for i in o.size() - 1: if d >= o[i][0] and d <= o[i + 1][0]: return lerpf(o[i][1], o[i + 1][1], (d - o[i][0]) / maxf(o[i + 1][0] - o[i][0], 0.001))
	return 0.0
func _shape(k: int) -> void:
	var o := outline(k); var ob: Obstacles = main.obstacles; var c := spot(k, 0.0, 0.0); var g: float = main.world.height(c.x, c.y); var org := Vector3(c.x, g, c.y)
	if ROWS[k][1] == "gully":
		for s in [-1.0, 1.0]: _solid(k, org, [Vector3(s * 0.25, -0.4, 0), Vector3(s * 3.6, -0.4, 0), Vector3(s * 3.6, 0.0, 0), Vector3(s * 0.25, 0.0, 0)], [Vector3(s * 0.25, -0.4, 1.6), Vector3(s * 3.6, -0.4, 1.6), Vector3(s * 3.6, 2.3, 1.6), Vector3(s * 0.25, 0.05, 1.6)]); _solid(k, org, [Vector3(s * 0.25, -0.4, 1.6), Vector3(s * 3.6, -0.4, 1.6), Vector3(s * 3.6, 2.3, 1.6), Vector3(s * 0.25, 0.05, 1.6)], [Vector3(s * 0.25, -0.4, LONG + 1.0), Vector3(s * 3.6, -0.4, LONG + 1.0), Vector3(s * 3.6, 2.3, LONG + 1.0), Vector3(s * 0.25, 0.05, LONG + 1.0)])
	for i in o.size() - 1:
		var a: Array = o[i]; var b: Array = o[i + 1]; if b[0] - a[0] < 0.01: continue
		_solid(k, org, [Vector3(-2.7, -0.5, a[0]), Vector3(2.7, -0.5, a[0]), Vector3(2.7, a[1], a[0]), Vector3(-2.7, a[1], a[0])], [Vector3(-2.7, -0.5, b[0]), Vector3(2.7, -0.5, b[0]), Vector3(2.7, b[1], b[0]), Vector3(-2.7, b[1], b[0])])
	if not o.is_empty() or ROWS[k][1] == "gully":
		for d in range(-3, 22, 3): var p := spot(k, 0.0, d); ob.mark(Vector3(p.x, 0, p.y), 5.0)
## One piece of rock between two outlines of four corners each: right, up, onward. Solid as it is, drawn with a rough skin.
func _solid(k: int, org: Vector3, a: Array, b: Array) -> void:
	var s := side(k); var turn := func(v: Vector3) -> Vector3: return Vector3(-v.x * s, v.y, v.z * s)
	var A := a.map(turn); var B := b.map(turn); var body: StaticBody3D = main.obstacles._solid_body("rock", org); var c := ConvexPolygonShape3D.new(); c.points = PackedVector3Array(A + B); World.solid(body, c); add_child(body)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var mid := Vector3.ZERO; for v in A + B: mid += v / 8.0
	var nz := func(p: Vector3) -> float: var w := p + org; return (sin(w.x * 2.7 + w.y * 1.9) * sin(w.z * 2.3 - w.y * 2.6) + 0.6 * sin(w.x * 6.1 + w.z * 4.7 + w.y * 5.3)) * 0.022
	for q in [[A[0], A[1], A[2], A[3]], [B[0], B[1], B[2], B[3]], [A[0], A[1], B[1], B[0]], [A[1], A[2], B[2], B[1]], [A[2], A[3], B[3], B[2]], [A[3], A[0], B[0], B[3]]]:
		var n: Vector3 = (q[1] - q[0]).cross(q[3] - q[0]); if n.length() < 0.0001: n = (q[2] - q[0]).cross(q[3] - q[0])
		if n.length() < 0.0001: continue
		n = n.normalized(); if n.dot((q[0] + q[2]) * 0.5 - mid) < 0.0: n = -n
		var nu := clampi(ceili(maxf(q[0].distance_to(q[1]), q[3].distance_to(q[2])) / 0.35), 1, 24); var nv := clampi(ceili(maxf(q[0].distance_to(q[3]), q[1].distance_to(q[2])) / 0.35), 1, 40)
		var at := func(i: int, j: int) -> Vector3: var u := float(i) / nu; var v := float(j) / nv; var p: Vector3 = q[0].lerp(q[1], u).lerp(q[3].lerp(q[2], u), v); return p + n * nz.call(p)
		for i in nu:
			for j in nv:
				var f := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
				for t in [[0, 1, 2], [0, 2, 3]]:
					var w: Vector3 = (f[t[1]] - f[t[0]]).cross(f[t[2]] - f[t[0]]); if w.length() < 0.000001: continue
					var order: Array = t if w.dot(n) < 0.0 else [t[0], t[2], t[1]]      # the side you see runs clockwise
					for m in order: st.set_normal((-w if w.dot(n) < 0.0 else w).normalized().lerp(n, 0.4).normalized()); st.set_color(Color(0.25, 0, 0)); st.add_vertex(f[m])
	var i := MeshInstance3D.new(); i.mesh = st.commit(); i.material_override = RockModel.mat(); body.add_child(i)
