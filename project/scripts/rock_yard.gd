class_name RockYard
extends Node3D
## The proving ground: 47 rows, 40 feet long, the tire and mud pits 60 (the log wall is still 20) and two of 100 for finding the exact degree a truck stops, flips, slides or rolls at, from easy to impossible, for finding out what every truck can do. A map of its own, opened from the title screen or the dev tools (F9).
## Ground, rocks, tires and logs are the map pack maps/rock_yard (made by rock_yard_test.gd). The bare rock ramps, the boards and the score are made here.
## While it is open you drive test trucks and nothing goes into the save. The score lands in user://proving_ground.json and, to read, in SHEET next to the game.
const MAP := "res://maps/proving_ground"      # what World.map_folder says here. There is no such folder: World makes this map level by itself
const PACK := "rock_yard"
const SHEET := "Proving ground results.txt"
const SCORES := "user://proving_ground_2.json"
const FIRST := ["user://proving_ground.json", "Proving ground results, 20 feet.txt"]      # what was scored when the rows were 20 feet: kept, never written again
const LONG := 12.2               # metres, 40 feet
const DOWN := 30.0               # how steep it goes down again behind a climb
const FOOT := 0.62               # half the length of the rounded foot of a ramp
const PITS := [17, 18, 19, 22, 23, 28, 29, 30, 31, 43, 44, 45]      # 60 feet long and wider
const PIT_LONG := 18.3
const CHANGED := [[33, [20]], [34, [44, 45, 46]]]      # rows that became other ones, and in which version: older scores do not count there
const WALL := 25                 # the log wall, as it was
const MID := Vector2(21, -54)    # the middle of the lane between the first two banks
const BANKS := [      # where its rows begin, which way they go, the middle of the first row, how far apart, the rows from left to right
	[-63.0, -1.0, -31.0, 8.0, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13]],
	[-45.0, 1.0, 72.0, 8.0, [14, 15, 16, 20, 21, 24, 25, 26, 27]], [-45.0, 1.0, -4.0, 14.0, [17, 18, 19]],
	[0.0, 1.0, 56.0, 14.0, [22, 23, 28, 29, 30, 31]], [0.0, 1.0, -33.0, 8.0, [32]], [0.0, 1.0, 70.0, 8.0, [33]],
	[62.0, 1.0, 86.0, 10.0, [34, 35, 36, 37, 38, 39, 40, 41, 42]], [62.0, 1.0, -8.0, 14.0, [43, 44, 45, 46]]]
const HUGE := 30.5               # metres, 100 feet
const STEEP := [30.0, 75.0]      # the long ramp bends from one to the other
const ROWS := [      # name, kind, how big, how hard I think it is
	["Boulders, 1 foot", "boulders", 0.32, 0], ["Boulders, 2 feet", "boulders", 0.62, 1], ["Jagged rocks, 3 feet", "blocks", 0.92, 1], ["Jagged rocks, 5 feet", "blocks", 1.52, 3], ["Jagged rocks, 7 feet", "blocks", 2.13, 4],
	["25 degrees, 2 foot rocks", "climb", 25.0, 2, 0.6], ["35 degrees, 2 foot rocks", "climb", 35.0, 3, 0.6], ["35 degrees, 3 foot rocks", "climb", 35.0, 3, 0.92], ["45 degrees, 2 foot rocks", "climb", 45.0, 4, 0.6],
	["Rock stairs, 2 foot steps", "stairs", 0.6, 2], ["Rock stairs, 2 1/2 foot", "stairs", 0.78, 3], ["Rock ramp, 50 degrees", "ramp", 50.0, 2], ["Rock ramp, 55 degrees", "ramp", 55.0, 3], ["Rock ramp, 60 degrees", "ramp", 60.0, 4],
	["Buried car tires", "tires", 1, 0], ["Tire field", "tires", 2, 1], ["Standing tractor tires", "tires", 3, 2], ["Tire pit, 3 feet", "tires", 4, 2], ["Tire pit, 4 1/2 feet", "tires", 5, 3], ["Loader tires, loose", "tires", 6, 4],
	["Small logs", "logs", 1, 0], ["Crossed logs", "logs", 2, 1], ["Log trap in mud", "logs", 3, 1], ["Deep log trap", "logs", 4, 3], ["Log hill", "logs", 5, 3], ["Log wall", "logs", 6, 4],
	["V gully with boulders", "gully", 0.7, 1], ["Boulder pile, 5 feet", "pile", 1.5, 2],
	["Mud, 1 foot", "mud", 0.3, 1], ["Mud, 2 feet", "mud", 0.6, 2], ["Sticky mud, 2 feet", "mud", 0.64, 3], ["Mud hole, 5 feet", "mud", 1.5, 4],
	["How steep? 30 to 75 degrees", "steep", 30.0, 4], ["Sideways, 0 to 75 degrees", "tilt", 75.0, 4],
	# from here on made from what the owner could and could not do: 58 degrees is the most a K10 crawls up, 60 the most for anybody, 55 sideways is where they roll
	["50 degrees, 3 foot rocks", "climb", 50.0, 3, 0.92], ["55 degrees, 2 foot rocks", "climb", 55.0, 4, 0.6], ["Rock ledges, 5 foot", "stairs", 1.52, 2, 3, 4.2], ["Rock ledges, 7 foot", "stairs", 2.13, 3, 2, 5.6],
	["Boulders, 9 feet", "blocks", 2.75, 4], ["Side hill, 35 degrees, rocks", "side", 35.0, 3, 0.6], ["Side hill, 45 degrees, rocks", "side", 45.0, 4, 0.45], ["Twister, 5 feet", "twist", 1.5, 1], ["Twister, 6 1/2 feet", "twist", 1.98, 3],
	["Mud logs for the K10", "logs", 7, 4], ["Mud logs for the Cherokee", "logs", 8, 4], ["Mud logs for the Wrangler", "logs", 9, 4], ["The gauntlet, 100 feet", "gauntlet", 1.0, 4]]
const RUN_UP := 4.2              # past the hole, the last tire or the last log
const MARK := ["Easy", "Medium", "Hard", "Extreme", "I bet you can't"]
const TRUCKS := [["ridgeback", "K10"], ["xj", "Cherokee"], ["yj", "Wrangler"]]
static var open: RockYard
var main
var built := true                # every upgrade on, or none
var row := -1                    # the row we are trying
var time := 0.0; var lean := 0.0; var far := 0.0; var roped := false; var over := 0.0; var left := 0.0
var scores := {}                 # "row|truck|built" -> {tries, made, best, winch, far, lean}
var deg := 0.0; var how := ""    # on the two long ones: how steep it got, and what happened then
var _live: Label
var _boards: Array[Label3D] = []

# ---------- places
static var _place := {}
static func place(k: int) -> Array:      # [middle, where it begins, which way]
	if _place.is_empty(): for q in BANKS: for i in q[4].size(): _place[q[4][i]] = [q[2] - i * q[3] * q[1], q[0], q[1]]
	return _place[k]
static func side(k: int) -> float: return place(k)[2]
static func lane_x(k: int) -> float: return place(k)[0]
static var _bend := []           # the long ramp: [onward, height, degrees], every half metre along it
static func bend() -> Array:
	if _bend.is_empty():
		var d := 0.0; var y := 0.0; _bend.append([0.0, 0.0, 0.0])
		for i in 4: var a := deg_to_rad(6.0 + 6.0 * i); d += cos(a) * 0.45; y += sin(a) * 0.45; _bend.append([d, y, 6.0 + 6.0 * i])      # a rounded foot
		for i in 61: var g := lerpf(STEEP[0], STEEP[1], i / 60.0); d += cos(deg_to_rad(g)) * 0.5; y += sin(deg_to_rad(g)) * 0.5; _bend.append([d, y, g])
	return _bend
## How steep, or how far tipped sideways, it is there.
static func degrees(k: int, d: float) -> float:
	if ROWS[k][1] == "tilt": return clampf(d / HUGE, 0.0, 1.0) * ROWS[k][2]
	var b := bend(); if d <= 0.0: return 0.0
	for q in b: if q[0] >= d: return q[2]
	return b[-1][2]
static func side_at(k: int, d: float) -> float: return minf(clampf(d / 4.5, 0.0, 1.0), clampf((18.3 - d) / 4.5, 0.0, 1.0)) * float(ROWS[k][2])
static func measured(k: int) -> bool: return ROWS[k][1] in ["steep", "tilt"]
static func long_of(k: int) -> float: return HUGE if ROWS[k][1] == "tilt" else bend()[-1][0] if ROWS[k][1] == "steep" else PIT_LONG if k in PITS else LONG * 0.5 if k == WALL else HUGE if ROWS[k][1] == "gauntlet" else 18.3 if ROWS[k][1] == "side" else float(ROWS[k][4]) * ROWS[k][5] if ROWS[k][1] == "stairs" and ROWS[k].size() > 5 else LONG
static func wide(k: int) -> float: return 4.2 if k in PITS else 4.0 if ROWS[k][1] == "steep" else 3.0      # half a row
## A place in a row: u to the right, d onward from its start.
static func spot(k: int, u: float, d: float) -> Vector2: return Vector2(lane_x(k) - u * side(k), place(k)[1] + side(k) * d)
static func yaw_of(k: int) -> float: return 0.0 if side(k) < 0.0 else PI
static func in_row(k: int, p: Vector3) -> Vector2: return Vector2(-(p.x - lane_x(k)) * side(k), (p.z - place(k)[1]) * side(k))
## How far you have to get.
static func goal(k: int) -> float:
	match ROWS[k][1]:
		"ramp", "climb": return cos(deg_to_rad(ROWS[k][2])) * long_of(k) + 2.3
		"stairs": return long_of(k) + 1.2
		"gauntlet": return long_of(k) + 4.0
		"steep", "tilt": return long_of(k) - 1.0
	return long_of(k) + (RUN_UP if ROWS[k][1] in ["tires", "logs", "mud"] else 3.0)

# ---------- opening and leaving
static func start(m: Node) -> String:      # "" when it worked, or why not
	if m.net.on: return "Leave the game with your friend first. Then one of you opens the proving ground and hosts, and the other joins."
	if m.trail >= 0: m.quit_trail()
	m.change_map(MAP, false, true, true); return ""
## The map is loaded: put everything on it.
static func begin(m: Node) -> void: open = RockYard.new(); open.main = m; m.add_child(open); open._begin(); open.drive("ridgeback", true)
func _begin() -> void:
	main.save = main.save.duplicate(true); main.save.trailer = {}; main.save.parked = {}; _scores_in()
	for k in ROWS.size(): _shape(k); _board(k)
	_fill(); var over_all := CanvasLayer.new(); over_all.layer = 5; add_child(over_all); _live = Label.new(); _live.add_theme_font_size_override("font_size", 34); _live.add_theme_color_override("font_outline_color", Color.BLACK); _live.add_theme_constant_override("outline_size", 10); _live.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); _live.grow_horizontal = Control.GROW_DIRECTION_BOTH; _live.offset_top = 74; _live.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; over_all.add_child(_live)
func _scores_in() -> void:
	scores = {}; _first()
	var f := FileAccess.open(SCORES, FileAccess.READ); var d = JSON.parse_string(f.get_as_text()) if f and f.get_length() < 200000 else null
	if d is Dictionary: for k in d: if d[k] is Dictionary and str(k).split("|").size() == 3: scores[str(k)] = {"tries": int(d[k].get("tries", 0)), "made": int(d[k].get("made", 0)), "best": float(d[k].get("best", 0.0)), "winch": d[k].get("winch") == true, "far": float(d[k].get("far", 0.0)), "lean": float(d[k].get("lean", 0.0)), "deg": float(d[k].get("deg", 0.0)), "how": str(d[k].get("how", ""))}
	var made_for: int = int(d["made for"].get("version", 0)) if d is Dictionary and d.get("made for") is Dictionary else 0
	for q in CHANGED: if made_for < q[0]: for k in scores.keys(): if int(str(k).get_slice("|", 0)) in q[1]: scores.erase(k)
## The scores of the 20 foot rows stay in a file of their own. The log wall is still the same, so its scores go on.
func _first() -> void:
	if FileAccess.file_exists(SCORES) or not FileAccess.file_exists(FIRST[0]): return
	var was := _next_to_us(SHEET); if FileAccess.file_exists(was) and not FileAccess.file_exists(_next_to_us(FIRST[1])): DirAccess.copy_absolute(was, _next_to_us(FIRST[1]))
	var f := FileAccess.open(FIRST[0], FileAccess.READ); var d = JSON.parse_string(f.get_as_text()) if f and f.get_length() < 200000 else null; var out := {}
	if d is Dictionary: for k in d: if str(k).begins_with("%d|" % (WALL + 1)): out[k] = d[k]
	f = FileAccess.open(SCORES, FileAccess.WRITE); if f: f.store_string(JSON.stringify(out.merged({"made for": {"version": CHANGED[-1][0]}})))
static func _next_to_us(file: String) -> String: return (OS.get_executable_path().get_base_dir() if OS.has_feature("template") else ProjectSettings.globalize_path("user://")).path_join(file)
func leave() -> String:
	if main.net.on: return "Leave the game with your friend first."
	open = null; main.change_map("", false, true, true); return ""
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
	for k in ROWS.size(): var q := in_row(k, p); if absf(q.x) < wide(k) + 1.0 and q.y > -9.0 and q.y < goal(k) + 10.0: return k
	return -1
func to_row(k: int) -> void:
	var p := spot(k, 0.0, -4.6); row = -1; _put(p.x, p.y, yaw_of(k))
	if not main.net.on: main.obstacles.scatter_logs(main.obstacles.round_)      # tires and logs that were pushed away go back
var glass_on := false
func glassy() -> void: glass_on = not glass_on; main.truck.see_through(glass_on); main.hud.toast("See-through body" if glass_on else "Normal body", "Press 5 again to switch back" if glass_on else "", 3.0)
func go_to(k: int) -> void:      # from the page
	if row >= 0: _end(false)
	to_row(k); main.hud.toast("Row %d: %s" % [k + 1, ROWS[k][0]], MARK[ROWS[k][3]], 4.0)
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
	_live.visible = row >= 0 and measured(row) and main.state == "play"
	if row < 0:
		var k := near(p); if k < 0: return
		var q := in_row(k, p); if absf(q.x) < wide(k) and q.y > -2.6 and q.y < -0.6 and t.speed() > 0.15 and (-t.global_basis.z).z * side(k) > 0.5: row = k; time = 0.0; lean = 0.0; far = 0.0; roped = false; over = 0.0; left = 0.0; deg = 0.0; how = ""
		return
	var at := in_row(row, p); time += dt; lean = maxf(lean, rad_to_deg(acos(clampf(t.global_basis.y.y, -1.0, 1.0)))); far = maxf(far, at.y / goal(row)); roped = roped or t.winching; over = over + dt if t.global_basis.y.y < 0.2 else 0.0; left = left + dt if absf(at.x) > wide(row) + 0.9 else 0.0
	if measured(row):
		var side_on: bool = ROWS[row][1] == "tilt"; var off := absf(at.x) > wide(row) + 0.2 or t.wheels.filter(func(w): return w.grounded).size() < 2; var here := degrees(row, at.y)
		if over == 0.0 and left == 0.0 and not off: deg = maxf(deg, here)
		_live.text = "%s %d degrees     Most %d" % ["Tipped" if side_on else "Slope", roundi(here if not off else 0.0), roundi(deg)]
		left = left + dt if absf(at.x) > wide(row) + 0.2 else maxf(left, 0.0001) if left > 0.0 else 0.0
		if over > 0.5: how = "slid off, then rolled" if left > 0.4 else "rolled over" if side_on else "flipped over"; _end(false)
		elif left > 2.5: how = "slid off" if side_on else "went off the side"; _end(false)
		elif at.y < -3.6: how = "turned back" if side_on else "stopped climbing"; _end(false)
		elif at.y > goal(row) and left == 0.0: how = "made it to the end"; _end(true)
		return
	if at.y > goal(row) and absf(at.x) < wide(row) + 0.9 and t.global_basis.y.y > 0.3: _end(true)
	elif at.y < -3.6 or left > 0.7 or over > 2.0 or at.y > goal(row) + 14.0: _end(false)
func key_of(k: int, id: String, all: bool) -> String: return "%d|%s|%s" % [k + 1, id, "built" if all else "stock"]
func _end(made: bool) -> void:
	var k := row; row = -1
	if not made and far < 0.02: return      # only looked at it
	var id: String = main.save.truck; var s: Dictionary = scores.get_or_add(key_of(k, id, built), {"tries": 0, "made": 0, "best": 0.0, "winch": false, "far": 0.0, "lean": 0.0, "deg": 0.0, "how": ""}); s.tries += 1; s.far = maxf(s.far, clampf(far, 0.0, 1.0)); s.lean = maxf(s.lean, lean)
	if measured(k) and deg > s.deg: s.deg = snappedf(deg, 0.1); s.how = how if how != "" else "stopped"
	if made:
		if s.made == 0 or s.winch and not roped or (s.winch == roped and time < s.best): s.best = snappedf(time, 0.1); s.winch = roped
		s.made += 1; s.far = 1.0; main.snd.chime.play()
	if measured(k): main.hud.toast("Row %d: %d degrees" % [k + 1, roundi(deg)], "%s %s.  Best so far: %d degrees, %s" % [name_of(id), how if how != "" else "stopped", roundi(s.deg), s.how], 7.0)
	else: main.hud.toast("Row %d: %s" % [k + 1, "made it%s" % (" with the winch" if roped else "") if made else "not this time"], "%s, %.0f seconds, try %d.  %s" % [name_of(id), time, s.tries, ROWS[k][0]] if made else "%s got %d%% of the way, try %d.  R starts it again" % [name_of(id), roundi(far * 100.0), s.tries], 5.0)
	_fill(); keep()
func keep() -> void:
	var f := FileAccess.open(SCORES, FileAccess.WRITE); if f: f.store_string(JSON.stringify(scores.merged({"made for": {"version": CHANGED[-1][0]}})))
	f = FileAccess.open(_next_to_us(SHEET), FileAccess.WRITE); if f: f.store_string(sheet().replace("\n", "\r\n"))
func short(k: int, id: String, all: bool) -> String:
	var s: Dictionary = scores.get(key_of(k, id, all), {}); if s.is_empty(): return "-"
	if measured(k): return "%d deg, %s" % [roundi(s.get("deg", 0.0)), s.get("how", "")]
	return "YES %.0f s%s" % [s.best, " winch" if s.winch else ""] if s.made > 0 else "no, %d%%" % roundi(s.far * 100.0)
func sheet() -> String:
	var out := "HOLLOW RIDGE 4x4, PROVING GROUND\nRows are 40 feet long, the tire and mud pits 60, the log wall 20, the last two 100.\nPlayer: %s\nYES = made it, with the best time. no = how far it got. In ( ): how many tries, and how far the truck leaned at most.\n" % str(main.settings.get("name", ""))
	for all in [true, false]:
		out += "\n%s\n%-4s%-28s%-17s" % ["FULLY BUILT" if all else "STOCK", "Row", "What", "How hard I guess"]
		for q in TRUCKS: out += "%-42s" % q[1]
		for k in ROWS.size():
			out += "\n%-4d%-28s%-17s" % [k + 1, ROWS[k][0], MARK[ROWS[k][3]]]
			for q in TRUCKS: var s: Dictionary = scores.get(key_of(k, q[0], all), {}); out += "%-42s" % (short(k, q[0], all) + ("" if s.is_empty() else "  (%d, %d deg)" % [s.tries, roundi(s.lean)]))
		out += "\n"
	return out
func _fill() -> void:
	for k in _boards.size():
		var s := ""
		for q in TRUCKS: s += "%s  %s\n" % [q[1], short(k, q[0], true)]
		_boards[k].text = s.strip_edges()

# ---------- what is built here
func _board(k: int) -> void:
	var n := Node3D.new(); var p := spot(k, -wide(k) - 1.0, -1.2); n.position = Vector3(p.x, main.world.height(p.x, p.y), p.y); n.rotation.y = yaw_of(k); n.scale = Vector3.ONE * 0.82; add_child(n); Boards.big(n, 1.5, 1.75, 2.6)
	var put := func(text: String, y: float, size: int, c: Color) -> Label3D: var l := Label3D.new(); l.text = text; l.font_size = size; l.pixel_size = 0.0042; l.outline_size = 10; l.modulate = c; l.position = Vector3(0, y, 0.08); n.add_child(l); return l
	put.call("%d" % (k + 1), 2.17, 110, Color(1, 0.9, 0.68)); put.call(ROWS[k][0], 1.87, 44, Color(1, 0.95, 0.85)); put.call(MARK[ROWS[k][3]], 1.68, 36, [Color(0.5, 0.95, 0.5), Color(1, 0.9, 0.3), Color(1, 0.62, 0.2), Color(1, 0.4, 0.35), Color(0.95, 0.45, 1)][ROWS[k][3]]); _boards.append(put.call("", 1.33, 34, Color(0.9, 0.95, 1)))
## The outline of what has to be solid rock: [onward, height] from the start of the row, or nothing.
static func outline(k: int) -> Array:
	var v: float = float(ROWS[k][2])
	match ROWS[k][1]:
		"ramp", "climb": var a := deg_to_rad(v); var x := cos(a) * long_of(k); var y := sin(a) * long_of(k); var r := FOOT * tan(a * 0.36); var r2 := r + FOOT * tan(a * 0.7); var o2 := FOOT * 2.0 - r2 / tan(a); x += o2; return [[0.0, 0.0], [FOOT, r], [FOOT * 2.0, r2], [x, y], [x + 3.6, y], [x + 3.6 + y / tan(deg_to_rad(DOWN)), 0.0]]      # a rounded foot, so the tail does not dig in
		"stairs":
			var many: int = ROWS[k][4] if ROWS[k].size() > 5 else 6; var deep: float = ROWS[k][5] if ROWS[k].size() > 5 else 2.0; var end := long_of(k) + 2.4
			var out := [[0.0, 0.0]]; for i in many: out.append_array([[i * deep + 0.12, v * (i + 1)], [i * deep + deep, v * (i + 1)]])
			out[-1][0] = end; out.append([end + v * many / tan(deg_to_rad(DOWN)), 0.0]); return out
		"gauntlet": return [[0.0, 0.0], [9.0, 0.0], [9.12, 1.0], [13.0, 1.0], [13.12, 2.0], [16.5, 2.0], [18.5, 0.0], [23.5, 0.0], [23.9, 0.2], [24.3, 0.5], [27.4, 4.45], [31.0, 4.45], [31.0 + 4.45 / tan(deg_to_rad(DOWN)), 0.0]]      # rocks, two ledges, logs in the dip, 52 degrees up
		"steep": return bend().map(func(q): return [q[0], q[1]])
		"pile": return [[0.0, 0.0], [2.1, v - 0.35], [LONG - 2.1, v - 0.35], [LONG, 0.0]]
	return []
static func level_at(k: int, d: float) -> float:
	var o := outline(k)
	for i in o.size() - 1: if d >= o[i][0] and d <= o[i + 1][0]: return lerpf(o[i][1], o[i + 1][1], (d - o[i][0]) / maxf(o[i + 1][0] - o[i][0], 0.001))
	return 0.0
func _shape(k: int) -> void:
	var o := outline(k); var ob: Obstacles = main.obstacles; var c := spot(k, 0.0, 0.0); var g: float = main.world.height(c.x, c.y); var org := Vector3(c.x, g, c.y)
	if ROWS[k][1] == "gully":
		for s in [-1.0, 1.0]: _solid(k, org, [Vector3(s * 0.25, -0.4, 0), Vector3(s * 3.6, -0.4, 0), Vector3(s * 3.6, 0.0, 0), Vector3(s * 0.25, 0.0, 0)], [Vector3(s * 0.25, -0.4, 1.6), Vector3(s * 3.6, -0.4, 1.6), Vector3(s * 3.6, 2.3, 1.6), Vector3(s * 0.25, 0.05, 1.6)]); _solid(k, org, [Vector3(s * 0.25, -0.4, 1.6), Vector3(s * 3.6, -0.4, 1.6), Vector3(s * 3.6, 2.3, 1.6), Vector3(s * 0.25, 0.05, 1.6)], [Vector3(s * 0.25, -0.4, LONG + 1.0), Vector3(s * 3.6, -0.4, LONG + 1.0), Vector3(s * 3.6, 2.3, LONG + 1.0), Vector3(s * 0.25, 0.05, LONG + 1.0)])
	var huge: bool = ROWS[k][1] == "steep"; var half := 4.0 if huge else 2.7; var low := func(q: Array) -> float: return maxf(q[1] - 5.0, -0.5) if huge else -0.5
	if ROWS[k][1] == "tilt":      # a road that tips over more and more. Its left edge stays on the ground, so you slide off, not down a cliff
		var cut := func(d: float) -> Array: var a := deg_to_rad(degrees(k, d)); return [Vector3(-3.0, -0.5, d), Vector3(-3.0 + 6.0 * cos(a), -0.5, d), Vector3(-3.0 + 6.0 * cos(a), 6.0 * sin(a), d), Vector3(-3.0, 0.0, d)]
		for i in 30: _solid(k, org, cut.call(i * HUGE / 30.0), cut.call((i + 1) * HUGE / 30.0))
	if ROWS[k][1] == "side":      # the same, but it stays at one angle, and it lets you down again
		var cut := func(d: float) -> Array: var a := deg_to_rad(side_at(k, d)); return [Vector3(-3.0, -0.5, d), Vector3(-3.0 + 6.0 * cos(a), -0.5, d), Vector3(-3.0 + 6.0 * cos(a), 6.0 * sin(a), d), Vector3(-3.0, 0.0, d)]
		for i in 18: _solid(k, org, cut.call(i * 18.3 / 18.0), cut.call((i + 1) * 18.3 / 18.0))
	if ROWS[k][1] == "twist":      # humps left and right by turns, half a wheelbase apart, so one front and one rear wheel hang in the air
		for i in 8:
			var u0 := -2.7 if i % 2 else 0.15; var u1 := -0.15 if i % 2 else 2.7; var d := 0.4 + i * 1.42; var top: float = ROWS[k][2]
			var at := func(q: float, y: float) -> Array: return [Vector3(u0, -0.4, q), Vector3(u1, -0.4, q), Vector3(u1, y, q), Vector3(u0, y, q)]
			_solid(k, org, at.call(d, 0.0), at.call(d + 1.0, top)); _solid(k, org, at.call(d + 1.0, top), at.call(d + 1.5, top)); _solid(k, org, at.call(d + 1.5, top), at.call(d + 2.5, 0.0))
	if measured(k): _marks(k, org)
	for i in o.size() - 1:
		var a: Array = o[i]; var b: Array = o[i + 1]; if b[0] - a[0] < 0.01: continue
		_solid(k, org, [Vector3(-half, low.call(a), a[0]), Vector3(half, low.call(a), a[0]), Vector3(half, a[1], a[0]), Vector3(-half, a[1], a[0])], [Vector3(-half, low.call(b), b[0]), Vector3(half, low.call(b), b[0]), Vector3(half, b[1], b[0]), Vector3(-half, b[1], b[0])])
	if not o.is_empty() or ROWS[k][1] in ["gully", "tilt", "side", "twist"]:
		for d in range(-3, 45, 3): var p := spot(k, 0.0, d); ob.mark(Vector3(p.x, 0, p.y), 5.0)
## Every five degrees, painted across the two long ones.
func _marks(k: int, org: Vector3) -> void:
	var n := Node3D.new(); n.position = org; n.rotation.y = yaw_of(k); add_child(n); var up: bool = ROWS[k][1] == "steep"
	for g in range(30 if up else 5, 76 if up else 75, 5):
		var l := Label3D.new(); l.text = "______  %d°  ______" % g; l.font_size = 120; l.pixel_size = 0.0055; l.outline_size = 22; l.modulate = Color(1, 0.9, 0.3) if g % 10 else Color(1, 1, 1); l.double_sided = false; n.add_child(l); var a := deg_to_rad(float(g))
		if up:
			var at: Array = bend()[0]; for q in bend(): if q[2] >= g - 0.4: at = q; break
			l.basis = Basis(Vector3.RIGHT, a - PI * 0.5); l.position = Vector3(0, at[1], -at[0]) + l.basis.z * 0.09
		else:
			var x := Vector3(cos(a), sin(a), 0); l.basis = Basis(x, Vector3(0, 0, -1), Vector3(-sin(a), cos(a), 0)); l.position = Vector3(-3.0, 0, -HUGE * g / float(ROWS[k][2])) + x * 3.0 + l.basis.z * 0.07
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
		var nu := clampi(ceili(maxf(q[0].distance_to(q[1]), q[3].distance_to(q[2])) / 0.35), 1, 24); var nv := clampi(ceili(maxf(q[0].distance_to(q[3]), q[1].distance_to(q[2])) / 0.35), 1, 64)
		var at := func(i: int, j: int) -> Vector3: var u := float(i) / nu; var v := float(j) / nv; var p: Vector3 = q[0].lerp(q[1], u).lerp(q[3].lerp(q[2], u), v); return p + n * nz.call(p)
		for i in nu:
			for j in nv:
				var f := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
				for t in [[0, 1, 2], [0, 2, 3]]:
					var w: Vector3 = (f[t[1]] - f[t[0]]).cross(f[t[2]] - f[t[0]]); if w.length() < 0.000001: continue
					var order: Array = t if w.dot(n) < 0.0 else [t[0], t[2], t[1]]      # the side you see runs clockwise
					for m in order: st.set_normal((-w if w.dot(n) < 0.0 else w).normalized().lerp(n, 0.4).normalized()); st.set_color(Color(0.25, 0, 0)); st.add_vertex(f[m])
	var i := MeshInstance3D.new(); i.mesh = st.commit(); i.material_override = RockModel.mat(); body.add_child(i)
