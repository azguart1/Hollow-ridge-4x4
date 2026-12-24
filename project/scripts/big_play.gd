class_name BigPlay
extends Node
## What makes a big map (big_world.gd) one to play on: reads its places and trails, clears the trees where things stand, and keeps the ground solid under everything that moves.
## The files are in the map's folder, in the same form as the ones in data/: play.json (camp, landmarks, crates, made by tools/bigmap_places.py), world.json and side.json (trails),
## obstacles.json, rocks.bin and mud.bin (rocks, logs and mud), jobs/ (places, hill spots, numbers). Any of them may be missing. maps/README.md has the rules.

const MOST := {"trails": 40, "paths": 400, "landmarks": 80, "crates": 200, "pools": 400, "mud_blocks": 6000}
const PTS := 6000               # points one trail may have
var main

# ---------- reading
static func _json(f: String) -> Dictionary:
	if not FileAccess.file_exists(f): return {}
	var js := JSON.new()
	if js.parse(FileAccess.get_file_as_string(f)) != OK or not js.data is Dictionary: push_warning("%s cannot be read" % f); return {}
	return js.data
static func _nums(a, n: int, most := 1e6) -> bool:
	if not a is Array or a.size() < n: return false
	for k in n: if not (a[k] is float or a[k] is int) or not is_finite(a[k]) or absf(a[k]) > most: return false
	return true
static func _list(d: Dictionary, k: String, good: Callable) -> Array: var v = d.get(k, []); return v.slice(0, MOST.get(k, 1000)).filter(good) if v is Array else []
static func _trail(half: float, least: int) -> Callable: return func(t): return t is Dictionary and t.get("name") is String and JobLibrary.whole(t.get("stars")) and t.stars >= 1 and t.stars <= 4 and t.get("pts") is Array and t.pts.size() >= least and t.pts.size() <= PTS and t.pts.all(func(p): return _nums(p, 3, half))
## Everything World.data holds for this map. Heights come from the ground, so nothing floats after the ground was made again; only a dock keeps its own.
static func read(w: World, folder: String, info: Dictionary) -> Dictionary:
	var a := _json(folder + "/play.json"); var b := _json(folder + "/world.json"); var half := w.half; var s: Array = info.start
	var out := {"camp": [s[0], 0.0, s[1]], "trails": [], "paths": [], "landmarks": [], "crates": [], "creek": [], "fords": [], "pools": [], "mud_blocks": [], "mud_full": 0.64, "water": -999.0}
	if _nums(a.get("camp"), 3, half - 100.0): out.camp = a.camp
	var seen := {}
	for l in _list(b, "landmarks", func(x): return x is Dictionary) + _list(a, "landmarks", func(x): return x is Dictionary):
		if not l.get("name") is String or not l.get("kind") is String or not _nums(l.get("pos"), 3, half) or seen.has(l.name): continue
		seen[l.name] = true; l.pos = l.pos.duplicate(); if l.kind != "dock": l.pos[1] = w.height(l.pos[0], l.pos[2])
		if not JobLibrary.whole(l.get("rot", 0.0)): l.erase("rot")
		out.landmarks.append(l)
	for c in _list(a, "crates", func(x): return _nums(x, 3, half)) + _list(b, "crates", func(x): return _nums(x, 3, half)): out.crates.append([c[0], w.height(c[0], c[2]), c[2]])
	out.trails = _list(b, "trails", _trail(half, 60)); out.paths = _list(b, "paths", _trail(half, 12))
	for t in out.paths:      # what side_trails.gd expects to be there
		if not JobLibrary.whole(t.get("steep")): t.steep = 0
		for k in ["mud", "pits", "to"]: if not t.get(k) is Array: t[k] = []
	out.pools = _list(b, "pools", func(p): return p is Dictionary and _nums(p.get("pos"), 3) and _nums(p.get("way"), 2, 1.01) and JobLibrary.whole(p.get("long")) and JobLibrary.whole(p.get("wide")))
	var most := int(half / 8.0); out.mud_blocks = _list(b, "mud_blocks", func(k): return _nums(k, 2) and k[0] >= 0 and k[1] >= 0 and k[0] < most and k[1] < most) if FileAccess.file_exists(folder + "/mud.bin") else []
	out.mud_kinds = b.get("mud_kinds") if b.get("mud_kinds") is Array else []      # mud.gd checks each one
	if JobLibrary.whole(b.get("mud_full")): out.mud_full = clampf(b.mud_full, 0.1, 2.0)
	out.camp = [out.camp[0], w.height(out.camp[0], out.camp[2]), out.camp[2]]; return out
## Rocks and logs of this map, checked. Without the file there are none.
static func obstacles(folder: String, types: Dictionary, half: float) -> Dictionary:
	var d := _json(folder + "/obstacles.json"); var out := {}; var turned := func(o) -> bool: return o is Dictionary and _nums(o.get("pos"), 3, half) and _nums(o.get("rot"), 4, 1.01) and JobLibrary.whole(o.get("radius")) and o.radius > 0.01 and o.radius < 3.0 and JobLibrary.whole(o.get("length")) and o.length > 0.3 and o.length < 20.0 and o.get("ends") is Array and o.ends.size() == 2
	var many := func(k: String, good: Callable, most: int) -> void: var v = d.get(k, []); out[k] = v.slice(0, most).filter(good) if v is Array else []
	many.call("rocks", func(r): return _nums(r, 11, half) and r[0] >= 0, 120000); many.call("fixed", turned, 20000)
	many.call("spots", func(s): return s is Dictionary and _nums(s.get("pos"), 2, half) and JobLibrary.whole(s.get("yaw")) and s.get("types") is Array and s.types.size() > 0 and s.types.all(func(t): return t is String), 350)
	for k in ["tires", "loose"]: many.call(k, func(t): return t is Array and t.size() >= 8 and t[0] is String and _nums(t.slice(1), 7, half), 6000 if k == "tires" else 3000)
	many.call("clear", func(c): return _nums(c, 3, half) and c[2] < 80.0, 60); many.call("gardens", func(g): return g is Dictionary and _nums([g.get("trail"), g.get("start"), g.get("end"), g.get("stars")], 4), 2000)
	many.call("places", func(p): return p is Dictionary and p.get("name") is String and _nums(p.get("pos"), 3, half) and JobLibrary.whole(p.get("radius")) and p.radius < 80.0 and (not p.has("sign") or _nums(p.sign, 3, half)), 40); return out
## Which map this is, for playing together: the same text only when both games have exactly the same one.
static func stamp(folder: String) -> String:
	if folder == "": return ""
	var s := ""
	for f in ["map.json", "surface.bin", "height.bin", "play.json", "world.json", "side.json", "obstacles.json", "rocks.bin", "mud.bin", "jobs/places.json", "jobs/spots.json", "jobs/board.json"]:
		var p: String = folder + "/" + f; s += FileAccess.get_md5(p) if FileAccess.file_exists(p) else "-"
	return s.md5_text()

# ---------- while playing
## The ground of a big map is only solid close to what is in this list. Our truck comes first and gets the most; for the rest the ground they stand on is enough.
var _turn := 0
func _physics_process(_dt: float) -> void:
	main.world.watch = [main.truck]; _turn += 1
	if _turn % 4 == 0: main.world.stand = loose()
func loose() -> Array:
	var out := []; var h: Haul = main.net.haul
	for b in [h.parked, h.mine] + main.jobs.victims.values(): if b != null and not b.freeze: out.append(b)
	for l in main.obstacles.logs.values(): if l.ours: out.append(l)
	return out
