class_name JobLibrary
## Reads and checks everything in data/jobs: objective types, cargo, places, hill spots, pay and mastery. What each field means is in data/jobs/README.md.
## The same rule as for trucks: a bad file or entry is skipped with a printed reason and can never stop the game.

const ROOTS := ["res://data/jobs"]
const MOST_TYPES := 32
const MARKS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
static var LOGIC := {"rescue": JobRescue, "supply": JobSupply, "reach": JobReach, "clear": JobClear, "scout": JobScout, "twist": JobTwist, "side": JobSide}      # what a type can be built on
static var map := ""            # the folder of a big map, or "" for the normal one
static var reach := 1000.0      # how far from the middle a place may be
static var BOARD: Dictionary = board()
static var MASTERY: Array = mastery()
static var TYPES: Dictionary = types()
static var CARGO: Dictionary = cargo()
static var PLACES: Dictionary = places()
static var SPOTS: Dictionary = spots()
## Another map: its own places, hill spots and numbers, from the files in its jobs folder. They are the same kind of files as here. What it has no file for stays as it is here, except places: those belong to a map.
static func use(folder := "", half := 1023.0) -> void:
	if folder == map: return
	map = folder; reach = 1000.0 if folder == "" else half - 23.0; BOARD = board(); TYPES = types(); PLACES = places(); SPOTS = spots()
static func _own(file: String) -> Dictionary: return {} if map == "" or not FileAccess.file_exists(map + "/jobs/" + file) else read(map + "/jobs/" + file)

static func read(file: String) -> Dictionary:
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null or f.get_length() > 131072: print("Objectives: %s is missing or too big" % file); return {}
	var js := JSON.new()
	if js.parse(f.get_as_text()) != OK or not js.data is Dictionary: print("Objectives: %s has a mistake on line %d" % [file, js.get_error_line() + 1]); return {}
	return js.data
static func colour(r: TruckLibrary.Reader, d: Dictionary, k := "color") -> Color: var v := r.vec(d, k, 0.0, 1.0); return Color(v.x, v.y, v.z)
static func words(r: TruckLibrary.Reader, d: Dictionary, k: String, most := 160) -> Array:
	var out := []
	for x in r.list(d, k, 12, 1):
		if x is String and x.strip_edges() != "" and x.length() <= most: out.append(x.replace("\n", " "))
		else: r.no("\"%s\" must be lines of text" % k)
	return out

static func money() -> Dictionary:
	var d := read(ROOTS[0] + "/money.json"); var r := TruckLibrary.Reader.new(); var o := {}
	for k in [["multiplier", 0.0, 100.0, 1.0], ["round", 1, 1000, 50], ["condition_cap", 0.0, 5.0, 0.5], ["fresh", 0.1, 5.0, 1.25], ["repeat", 0.0, 1.0, 0.5], ["first_of_type", 0, 100000, 100], ["start", 0, 100000, 200], ["place", 0, 100000, 200], ["crate", 0, 100000, 100], ["help_share", 0.0, 1.0, 0.1], ["help_most", 0, 100000, 150], ["give_back", 0, 10, 2]]: o[k[0]] = r.num(d, k[0], k[1], k[2], k[3])
	o.rate = d.get("rate", []); o.grades = d.get("grades", [])
	if not (o.rate is Array and o.rate.size() == 4 and o.rate.all(func(x): return x is float and x >= 0.0)): r.no("\"rate\" needs four numbers"); o.rate = [70.0, 110.0, 175.0, 260.0]
	for k in [["first_finish", [150.0, 450.0, 1100.0, 2000.0]], ["first_gold", [100.0, 250.0, 600.0, 1000.0]]]:      # by stars: easy trails pay little, hard ones a lot
		o[k[0]] = d.get(k[0], [])
		if not (o[k[0]] is Array and o[k[0]].size() == 4 and o[k[0]].all(func(x): return x is float and x >= 0.0)): r.no("\"%s\" needs four numbers" % k[0]); o[k[0]] = k[1]
	if not (o.grades is Array and o.grades.size() == 3 and o.grades.all(func(x): return x is float and x >= 0.0)): r.no("\"grades\" needs three numbers"); o.grades = [0.6, 0.8, 1.0]
	o.conditions = {}; var c := r.group(d, "conditions")
	for k in c: o.conditions[k] = r.num(c, k, 0.0, 5.0)
	var y := r.group(d, "ways"); o.ways = {"right": r.num(y, "right", 0.0, 5.0, 0.7), "wrong": r.num(y, "wrong", 0.0, 5.0, 0.5), "both_from": r.num(y, "both_from", 1, 9, 3), "both_climb": r.num(y, "both_climb", 0.0, 1.0, 0.5)}
	o.trail_par = {}; var t := r.group(d, "trail_par")
	for k in t: o.trail_par[k] = r.num(t, k, 1.0, 36000.0)
	var p := r.group(d, "par"); o.par = {"speed": r.num(p, "speed", 0.5, 50.0, 5.0), "slack": r.num(p, "slack", 0.1, 10.0, 1.25), "tow_speed": r.num(p, "tow_speed", 0.5, 50.0, 3.0), "stop": r.num(p, "stop", 0.0, 60.0, 0.5), "road": {}}; var ro := r.group(p, "road")
	for k in ro: o.par.road[k] = r.num(ro, k, 0.5, 50.0)
	if r.wrong != "": print("money.json: %s. Using a safe number there" % r.wrong)
	return o
static func board() -> Dictionary:
	var d := read(ROOTS[0] + "/board.json"); d.merge(_own("board.json"), true); var r := TruckLibrary.Reader.new(); var o := {}
	for k in [["live", 1, 12, 6], ["near", 100, 3000, 500], ["every", 1, 3600, 25], ["first", 0, 600, 6], ["stale", 30, 36000, 900], ["forgotten", 60, 72000, 2400], ["gap", 20, 1000, 130], ["radio_gap", 0, 3600, 90], ["nearby", 0, 3000, 700]]: o[k[0]] = r.num(d, k[0], k[1], k[2], k[3])
	var w := r.group(d, "showers"); o.showers = {"every": [700.0, 1300.0], "last": [200.0, 360.0], "water": r.num(w, "water", 0.0, 0.4, 0.2), "radio": words(r, w, "radio") if w.has("radio") else []}
	for k in ["every", "last"]: if w.get(k) is Array and w[k].size() == 2 and w[k].all(func(x): return x is float and x > 10.0 and x < 36000.0): o.showers[k] = w[k]
	for k in [["close", 130, 450], ["far", 450, 1500]]:
		var v = d.get(k[0]); o[k[0]] = v if v is Array and v.size() == 2 and v.all(func(x): return x is float and x > 0 and x < 3000) and v[0] < v[1] else [k[1], k[2]]
	return o
static func mastery() -> Array:
	var out := []; var r := TruckLibrary.Reader.new()
	for l in r.things(read(ROOTS[0] + "/mastery.json"), "levels", 10):
		var o := {"at": int(r.num(l, "at", 1, 100000)), "title": r.text(l, "title", 40), "paint": {}}
		if l.get("paint") is Dictionary: o.paint = {"name": r.text(l.paint, "name", 24), "color": colour(r, l.paint)}
		if r.wrong == "": out.append(o)
	if r.wrong != "": print("mastery.json: ", r.wrong)
	return out
## The colours that come with mastery, put after the ordinary ones.
static func paints() -> Array: return MASTERY.filter(func(l): return not l.paint.is_empty()).map(func(l): return l.paint.color)

static func types() -> Dictionary:
	var out := {}; var other = _own("board.json").get("types", {})      # a map may change some numbers of a type
	for root in ROOTS:
		var dir: String = root + "/types"
		for file in (DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray()):
			if not file.ends_with(".json"): continue
			var d := read(dir + "/" + file); var r := TruckLibrary.Reader.new()
			if other is Dictionary and other.get(d.get("id")) is Dictionary: var o_: Dictionary = other[d.id].duplicate(); o_.erase("id"); o_.erase("logic"); d.merge(o_, true)
			var o := {"id": r.word(d, "id"), "logic": r.word(d, "logic"), "name": r.text(d, "name", 32), "order": r.num(d, "order", 0, 1000, 100), "weight": r.num(d, "weight", 0.0, 100.0, 1.0), "most": int(r.num(d, "most", 1, 6, 1)), "stars": int(r.num(d, "stars", 1, 4, 1)), "color": colour(r, d), "mark": r.text(d, "mark", 1), "radio": [], "kinds": []}
			if r.wrong == "" and not LOGIC.has(o.logic): r.no("there is no logic called \"%s\"" % o.logic)
			if r.wrong == "" and not o.mark in MARKS: r.no("\"mark\" must be one capital letter")
			if d.has("radio"): o.radio = words(r, d, "radio")
			if r.wrong == "": LOGIC[o.logic].read(r, d, o)
			if r.wrong == "" and out.has(o.id): r.no("the id is already used")
			if r.wrong != "" or out.size() >= MOST_TYPES: print("Objective type %s skipped: %s" % [file, r.wrong if r.wrong != "" else "too many types"])
			else: out[o.id] = o
	var ids := out.keys(); ids.sort_custom(func(a, b): return [out[a].order, a] < [out[b].order, b]); var sorted := {}
	for id in ids: sorted[id] = out[id]
	return sorted
static func cargo() -> Dictionary:
	var out := {}
	for root in ROOTS:
		var list := TruckLibrary.Reader.new().things(read(root + "/cargo.json"), "cargo", 64)
		for c in list:
			var r := TruckLibrary.Reader.new(); var o := {"id": r.word(c, "id"), "name": r.text(c, "name", 48), "piece": r.text(c, "piece", 32), "look": r.word(c, "look"), "color": colour(r, c), "size": r.vec(c, "size", 0.05, 6.5), "pieces": int(r.num(c, "pieces", 1, 8, 1)), "kg": r.num(c, "kg", 1, 3000), "fragile": r.num(c, "fragile", 0.0, 3.0, 0.2), "stars": int(r.num(c, "stars", 1, 4, 1)), "trailer": c.get("trailer", false) == true, "note": r.text(c, "note", 80, "")}
			if r.wrong == "" and out.has(o.id): r.no("the id is already used")
			if r.wrong != "": print("Cargo skipped: ", r.wrong)
			else: out[o.id] = o
	return out
static func places() -> Dictionary:
	var o := {"landmarks": {}, "posts": [], "regions": []}
	for root in ROOTS if map == "" else [map + "/jobs"]:
		var d := read(root + "/places.json"); var r := TruckLibrary.Reader.new(); var l := r.group(d, "landmarks")
		for k in l:
			if l[k] is Dictionary: o.landmarks[k] = {"id": r.word(l[k], "id"), "near": r.text(l[k], "near", 60), "stop": l[k].get("stop", false) == true}
		for p in r.things(d, "posts", 64):
			var at = p.get("at"); var q := TruckLibrary.Reader.new(); var e := {"id": q.word(p, "id"), "name": q.text(p, "name", 32), "near": q.text(p, "near", 60), "say": q.text(p, "say", 32, str(p.get("name", "")))}
			if not (at is Array and at.size() == 2 and at.all(func(x): return x is float and absf(x) < reach)): q.no("\"at\" must be two numbers on the map")
			if q.wrong != "": print("Place skipped: ", q.wrong)
			else: e.at = Vector2(at[0], at[1]); o.posts.append(e)
		var regions := words(r, d, "regions") if d.has("regions") or map == "" else []
		if regions.size() == 8: o.regions = regions
		if r.wrong != "": print("places.json: ", r.wrong)
	return o
static func spots() -> Dictionary:
	var out := {}
	for root in ROOTS if map == "" else [map + "/jobs"]:
		for s in TruckLibrary.Reader.new().things(read(root + "/spots.json"), "spots", 128):
			var r := TruckLibrary.Reader.new(); var at = s.get("at"); var o := {"id": r.word(s, "id"), "name": r.text(s, "name", 32), "about": r.text(s, "about", 90, ""), "stars": int(r.num(s, "stars", 1, 4, 2)), "secs": r.num(s, "secs", 0, 3600, 90), "built": s.get("built", false) == true}
			if not (at is Array and at.size() == 2 and at.all(func(x): return x is float and absf(x) < reach)): r.no("\"at\" must be two numbers on the map")
			if r.wrong == "" and out.has(o.id): r.no("the id is already used")
			if r.wrong != "": print("Hill spot skipped: ", r.wrong)
			else: o.at = Vector2(at[0], at[1]); out[o.id] = o
	return out

# ---------- one objective, as it is sent around and saved
static func whole(v) -> bool: return (v is int or v is float) and is_finite(v)
static func point(v) -> Array: return [float(v[0]), float(v[1]), float(v[2])] if (v is Array or v is PackedFloat32Array) and v.size() == 3 and whole(v[0]) and whole(v[1]) and whole(v[2]) and absf(v[0]) < reach + 100.0 and absf(v[1]) < 1000 and absf(v[2]) < reach + 100.0 else []
static func tags(v) -> Array:
	var out := []
	if v is Array:
		for x in v.slice(0, 16):
			if x is String and x.length() <= 16: out.append(x)
	return out
## A clean copy of an objective from the network or a save, or {} when anything about it is off.
static func clean(d) -> Dictionary:
	if not d is Dictionary or not (d.get("type") is String) or not TYPES.has(d.type): return {}
	for k in ["id", "par", "stars", "seed", "step", "helps"]:
		if not whole(d.get(k)): return {}
	var o := {"id": int(d.id), "type": d.type, "kind": str(d.get("kind", "")).left(24), "at": point(d.get("at")), "to": point(d.get("to")), "from": str(d.get("from", "")).left(24), "dest": str(d.get("dest", "")).left(40), "par": clampf(d.par, 0.0, 240.0), "stars": clampi(int(d.stars), 1, 4), "seed": int(d.seed), "step": clampi(int(d.step), 0, 9), "helps": clampi(int(d.helps), 0, 99), "assist": d.get("assist") == true, "done": d.get("done") == true, "who": tags(d.get("who")), "eyes": tags(d.get("eyes")), "conds": [], "data": {}}
	if o.id <= 0 or o.at.is_empty() or o.to.is_empty() or not d.get("data") is Dictionary: return {}
	for c in tags(d.get("conds")):
		if Pay.D.conditions.has(c): o.conds.append(c)
	return o if LOGIC[TYPES[d.type].logic].clean(d.data, o) else {}
