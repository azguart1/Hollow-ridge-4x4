class_name RoadPlan
extends RefCounted
## A drawing of roads: the same data, rules and file as the page Draw_roads.html, so either one opens what the other saved. tools/bigmap_roads.py reads it.

const FILE := "hollow_ridge_roads.json"
# good: green up to this rise over run, ok: yellow up to this, above that red. The same numbers are in tools/bigmap_page.html and tools/bigmap_roads.py
const KIND := {
	"highway": {"name": "Highway", "long": "Gravel highway", "w": 9.0, "c": Color(0.953, 0.89, 0.722), "good": 0.08, "ok": 0.12},
	"dirt": {"name": "Dirt road", "long": "Dirt road", "w": 6.0, "c": Color(0.843, 0.604, 0.333), "good": 0.12, "ok": 0.18},
	"trail": {"name": "Trail", "long": "Trail", "w": 4.0, "c": Color(0.80, 0.52, 0.30), "good": 0.20, "ok": 0.32},
	"climb": {"name": "Hill climb", "long": "Hill climb", "w": 6.0, "c": Color(1.0, 0.478, 0.235), "good": 0.58, "ok": 0.84}}
const PLACES := {"Town": Color(1, 0.85, 0.54), "Camp": Color(0.61, 0.88, 0.54), "Gas": Color(1, 0.56, 0.48), "Garage": Color(1, 0.7, 0.28), "Mine": Color(0.79, 0.71, 1), "Lookout": Color(0.56, 0.86, 1), "Cabin": Color(0.89, 0.71, 0.54), "Start": Color.WHITE, "Finish": Color.WHITE, "Other": Color(0.85, 0.86, 0.8)}
var world: BigWorld
var lines: Array = []            # {id, kind, name, points: [[x, z], ...]}
var crossings: Array = []        # {id, kind: bridge or ford, x, z}
var places: Array = []           # {id, type, name, x, z}
var notes: Array = []            # {id, text, x, z}

func _init(w: BigWorld) -> void: world = w
func inside(v: float) -> float: return snappedf(clampf(v, -world.half + 4.0, world.half - 4.0), 0.1)
static func fresh_id() -> String: return "r%x%x" % [Time.get_ticks_usec(), randi() & 0xffff]

## A smooth curve through the points, one spot about every 6 m. Catmull-Rom, exactly as on the page.
static func curve(p: Array) -> PackedVector2Array:
	var o := PackedVector2Array(); var v := PackedVector2Array()
	for q in p: v.append(Vector2(q[0], q[1]))
	for i in v.size() - 1:
		var a := v[maxi(i - 1, 0)]; var b := v[i]; var c := v[i + 1]; var d := v[mini(i + 2, v.size() - 1)]; var n := maxi(1, ceili(b.distance_to(c) / 6.0))
		for k in n: var t := float(k) / n; o.append(0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t))
	if v.size() > 0: o.append(v[-1])
	return o
## All there is to know about a line: c its curve, y smoothed heights, s metres along, g steepness of each piece, long, top, up, red, water.
func facts(l: Dictionary) -> Dictionary:
	var c := curve(l.points); var n := c.size(); var k: Dictionary = KIND[l.kind]; var s := PackedFloat32Array(); var raw := PackedFloat32Array(); var y := PackedFloat32Array(); var g := PackedFloat32Array(); s.resize(n); raw.resize(n); y.resize(n)
	for i in n: raw[i] = world.height(c[i].x, c[i].y); s[i] = s[i - 1] + c[i].distance_to(c[i - 1]) if i > 0 else 0.0
	var r := 1 if l.kind == "climb" else 3
	for i in n:
		var a := 0.0
		for q in range(-r, r + 1): a += raw[clampi(i + q, 0, n - 1)]
		y[i] = a / (2 * r + 1)
	if n > 0: y[0] = raw[0]; y[n - 1] = raw[n - 1]
	var top := 0.0; var up := 0.0; var red := 0.0
	for i in n - 1:
		var a := maxi(0, i - 1); var b := mini(n - 1, i + 2); var v := absf(y[b] - y[a]) / maxf(1.0, s[b] - s[a]); g.append(v); top = maxf(top, v); up += maxf(0.0, y[i + 1] - y[i])
		if v > k.ok: red += s[i + 1] - s[i]
	var water := []; var from := -1; var last := -1; var deep := 0.0; var at := Vector2.ZERO
	for i in n:
		var w := world.water_depth(Vector3(c[i].x, raw[i], c[i].y))
		if w > 0.12:
			if from < 0: from = i; deep = 0.0
			last = i
			if w > deep: deep = w; at = c[i]
		if from >= 0 and (s[i] - s[last] > 18.0 or i == n - 1): water.append({"at": at, "deep": deep, "long": s[last] - s[from] + 6.0}); from = -1
	return {"c": c, "raw": raw, "y": y, "s": s, "g": g, "long": s[n - 1] if n > 0 else 0.0, "top": top, "up": up, "red": red, "water": water}
static func tint(v: float, k: Dictionary) -> Color: return Color(0.35, 0.82, 0.41) if v <= k.good else Color(1, 0.83, 0.3) if v <= k.ok else Color(1, 0.29, 0.22)
static func metres(m: float) -> String: return "%.2f km" % (m / 1000.0) if m >= 1000.0 else "%d m" % roundi(m)

# ---------- the file
func state() -> String: return JSON.stringify([lines, crossings, places, notes])
func put(s: String) -> void: var a: Array = JSON.parse_string(s); lines = a[0]; crossings = a[1]; places = a[2]; notes = a[3]
## `known` gives the facts of a line that were worked out before: with many trails, working all of them out again takes long enough to feel.
func text(known := facts) -> String:
	var L := []
	for l in lines: var f: Dictionary = known.call(l); L.append(_whose({"id": l.id, "kind": l.kind, "name": l.name, "points": l.points, "width": KIND[l.kind].w, "length": roundi(f.long), "steepest": snappedf(f.top, 0.001)}, l))
	return JSON.stringify({"format": "hollow_ridge_roads", "version": 1, "map": world.info.id, "units": "metres, x east, z south, 0,0 in the middle", "lines": L, "crossings": crossings, "places": places, "notes": notes}, " ", false)
## Reads a drawing. False when it is something else; then nothing changes.
func take(s: String) -> bool:
	var j := JSON.new()
	if j.parse(s) != OK or not j.data is Dictionary or j.data.get("format", "") is not String or j.data.get("format", "") != "hollow_ridge_roads" or not j.data.get("lines") is Array: return false
	var d: Dictionary = j.data; var L := []; var C := []; var P := []; var N := []
	for l in d.lines:
		if not l is Dictionary or not KIND.has(l.get("kind")) or not l.get("points") is Array: continue
		var p := []
		for q in l.points: if q is Array and q.size() >= 2 and _num(q[0]) and _num(q[1]): p.append([inside(q[0]), inside(q[1])])
		if p.size() > 1: L.append(_whose({"id": _str(l.get("id"), 40) if l.get("id") else fresh_id(), "kind": l.kind, "name": _str(l.get("name")), "points": p}, l))
	for o in _list(d, "crossings"): C.append(_whose({"kind": "bridge" if o.get("kind") == "bridge" else "ford", "x": inside(o.x), "z": inside(o.z)}, o))
	for o in _list(d, "places"): P.append(_whose({"type": o.type if PLACES.has(o.get("type")) else "Other", "name": _str(o.get("name")), "x": inside(o.x), "z": inside(o.z)}, o))
	for o in _list(d, "notes"): if o.get("text"): N.append(_whose({"text": _str(o.text), "x": inside(o.x), "z": inside(o.z)}, o))
	for q in [[C, _list(d, "crossings")], [P, _list(d, "places")], [N, _list(d, "notes").filter(func(o): return o.get("text"))]]: _number(q[0], q[1])
	lines = L; crossings = C; places = P; notes = N; return true
## Crossings, places and notes have a number too, so two drawings can tell which is which. One from an older file gets it from what it is: the same on every PC.
static func _number(to: Array, from: Array) -> void:
	var seen := {}
	for i in to.size():
		var o: Dictionary = to[i]; var id: String = _str(from[i].get("id"), 40) if from[i].get("id") is String else ""
		if id == "": id = "m" + JSON.stringify([o.get("kind", ""), o.get("type", ""), o.get("name", ""), o.get("text", ""), roundi(o.x * 10.0), roundi(o.z * 10.0)]).md5_text().left(12)
		while seen.has(id): id = id.left(38) + "+"
		seen[id] = true; o.id = id
## Who drew it: nothing for our own, a friend's number and name for his (share_plan.gd).
static func _whose(o: Dictionary, from: Dictionary) -> Dictionary:
	if from.get("who") is String and from.who != "": o.who = _str(from.who, 12); o.by = _str(from.get("by"), 24)
	return o
static func _num(v) -> bool: return (v is float or v is int) and is_finite(v)
static func _str(v, most := 200) -> String: return str(v).left(most) if v != null else ""
static func _list(d: Dictionary, k: String) -> Array: return d[k].filter(func(o): return o is Dictionary and _num(o.get("x")) and _num(o.get("z"))) if d.get(k) is Array else []
func empty() -> bool: return lines.is_empty() and crossings.is_empty() and places.is_empty() and notes.is_empty()
## Writes a file whole or not at all, so a crash never leaves half a drawing.
static func write(path: String, s: String) -> bool:
	var f := FileAccess.open(path + ".new", FileAccess.WRITE)
	if f == null: return false
	f.store_string(s); f.close()
	if FileAccess.get_file_as_string(path + ".new") != s: return false
	if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(path + ".new", path) == OK

# ---------- helpers for drawing by hand
static func near(p: Vector2, a: Vector2, b: Vector2) -> Vector2: return Geometry2D.get_closest_point_to_segment(p, a, b)
## Evens out a line drawn by hand and keeps only the points that matter. `m` is how many metres a pixel is.
func tidy(p: PackedVector2Array, m: float) -> Array:
	if p.size() < 2: return Array(p).map(func(q): return [inside(q.x), inside(q.y)])
	var k := PackedFloat32Array([0.0])
	for i in range(1, p.size()): k.append(k[i - 1] + p[i].distance_to(p[i - 1]))
	var full := k[-1]; var n := maxi(2, roundi(full / maxf(4.0, 5.0 * m))); var q := PackedVector2Array(); var j := 0
	for i in n + 1:
		var t := full * i / n
		while j < k.size() - 2 and k[j + 1] < t: j += 1
		q.append(p[j].lerp(p[j + 1], clampf((t - k[j]) / maxf(k[j + 1] - k[j], 0.001), 0.0, 1.0)))
	for r in 3:
		for i in range(1, q.size() - 1): q[i] = (q[i - 1] + q[i] * 2.0 + q[i + 1]) / 4.0
	var keep := {0: true, q.size() - 1: true}; var todo := [[0, q.size() - 1]]; var tol := maxf(1.2, 2.2 * m)
	while not todo.is_empty():
		var s: Array = todo.pop_back(); var far := 0.0; var at := -1
		for i in range(s[0] + 1, s[1]): var d := q[i].distance_to(near(q[i], q[s[0]], q[s[1]])); if d > far: far = d; at = i
		if far > tol: keep[at] = true; todo.append([s[0], at]); todo.append([at, s[1]])
	var out := []
	for i in q.size(): if keep.has(i): out.append([inside(q[i].x), inside(q[i].y)])
	return out
