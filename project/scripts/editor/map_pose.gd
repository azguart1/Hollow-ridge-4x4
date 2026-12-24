class_name MapPose
extends RefCounted
## How things stand in the map editor: pushed into the ground or raised, and turned around X (red), Y (green, straight up) and Z (blue).
## Works the same for everything that can be put down. What a pack keeps is what it always kept, a height and a turn, so older packs and older games fit.
## Also the coloured rings and the arrow around what is chosen.

const MOST := 0.95              # so much of a thing may be in the ground. Never all of it
const MOST_SIGN := 0.55         # a sign has to stay readable
const LOOSE := 0.05             # metres. Loose things only stand on the ground: deeper, it would throw them out when a truck wakes them
const AXES := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
const COLORS := [Color(1.0, 0.4, 0.35), Color(0.45, 0.95, 0.45), Color(0.45, 0.7, 1.0)]
const NAMES := ["X", "Y", "Z"]
const ARROW := Color(1.0, 0.85, 0.3)
var ed: MapEditor
var over := -1                  # what the pointer is on: 0 1 2 a ring, 3 the arrow, -1 nothing
var ang := {}                   # number -> [degrees around X Y Z, the turn they belong to]: so a slider never jumps to other numbers for the same turn
var home := {}                  # number -> how it was when it was chosen

static func basis_of(o: Dictionary) -> Basis: return Basis(Quaternion(o.q[0], o.q[1], o.q[2], o.q[3]).normalized())
## Points on the outside of a thing, in its own directions.
func points(o: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	match o.k:
		"rock":
			var s := Vector3(o.s[0], o.s[1], o.s[2])
			for p in RockModel.all()[MapPacks.shapes()[o.t]].hull: out.append(p * s)
			return out
		"tree": var r: float = 0.24 * o.s[0]; return PackedVector3Array([Vector3(-r, 0, 0), Vector3(r, 0, 0), Vector3(0, 0, -r), Vector3(0, 0, r), Vector3(0, 10.0 * o.s[0], 0)])
		"board": return PackedVector3Array([Vector3.ZERO, Vector3.UP * 2.3])
		"prop":
			var b: Array = ed.box(o)
			for i in 8: out.append(b[1] + b[0] * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1))
			return out
		"sign": var h := PlankSign.high(o) - 0.02; var w := 0.08 if o.has("planks") else 1.35; return PackedVector3Array([Vector3(-w, 0, 0), Vector3(w, 0, 0), Vector3(-1.35, h, 0), Vector3(1.35, h, 0)])
	var b: Vector3 = ed.box(o)[0]; var tire: bool = b.y == b.z      # a tire has its axle along x, a log lies along z
	for i in 12:
		var a := TAU * i / 12
		for e in [-1.0, 1.0]: out.append(Vector3(b.x * e, cos(a) * b.y, sin(a) * b.y) if tire else Vector3(cos(a) * b.x, sin(a) * b.x, b.z * e))
	return out
## How high its lowest and its highest point are above the ground right under them. The first is below zero when it is in the ground.
func gaps(o: Dictionary) -> Vector2:
	var L := ed.layer; var b := basis_of(o); var y: float = L.top(o.at[0], o.at[2]) + o.at[1]; var lo := 1e9; var hi := -1e9
	for p in points(o): var w := b * p; var g := y + w.y - L.top(o.at[0] + w.x, o.at[2] + w.z); lo = minf(lo, g); hi = maxf(hi, g)
	return Vector2(lo, hi)
## Which part of it is in the ground, 0 to 1. Below zero: it hangs that much of its own height above it.
func share(o: Dictionary) -> float: var g := gaps(o); return -g.x / maxf(g.y - g.x, 0.01)
static func most(o: Dictionary) -> float: return MOST_SIGN if o.k in ["sign", "tree", "board"] else MOST
func put_share(o: Dictionary, s: float) -> void: var g := gaps(o); o.at[1] += -minf(s, most(o)) * (g.y - g.x) - g.x; keep_out(o)
## Lift it when it is deeper in the ground than it may be.
func keep_out(o: Dictionary) -> void:
	var g := gaps(o); var deep := LOOSE if o.k == "loose" else most(o) * (g.y - g.x)
	if -g.x > deep: o.at[1] += -g.x - deep
## Put a building down so that all of its foot touches the ground: on a slope it goes in on the high side. `more` pushes it further in, or below zero lifts it.
func rest(o: Dictionary, more := 0.0) -> void:
	var b: Array = ed.box(o); var turn := basis_of(o); var L := ed.layer; var y: float = L.top(o.at[0], o.at[2]) + o.at[1]; var hi := -1e9
	if turn.y.y < 0.7: put_share(o, maxf(more, 0.0)); return      # lying on its side
	for x in [-1.0, 1.0]: for z in [-1.0, 1.0]: var w: Vector3 = turn * (b[1] + b[0] * Vector3(x, -1, z)); hi = maxf(hi, y + w.y - L.top(o.at[0] + w.x, o.at[2] + w.z))
	o.at[1] -= hi + more * b[0].y * 2.0; keep_out(o)
func words(o: Dictionary) -> String:
	var g := gaps(o); var s := -g.x / maxf(g.y - g.x, 0.01)
	return "%d%% in, %d cm" % [roundi(s * 100.0), roundi(-g.x * 100.0)] if s > 0.004 else "raised %d cm" % roundi(g.x * 100.0) if g.x > 0.005 else "on the ground"

# ---------- turning
static func round_to(d: float) -> float: var w := wrapf(d, -180.0, 180.0); return 180.0 if w == -180.0 else w
static func from_angles(e: Vector3) -> Basis: return Basis.from_euler(Vector3(deg_to_rad(e.x), deg_to_rad(e.y), deg_to_rad(e.z)))
func angles(k: int) -> Vector3:
	var o: Dictionary = ed.thing(k)
	if ang.has(k) and ang[k][1] == o.q: return ang[k][0]
	var e := basis_of(o).get_euler(); return Vector3(round_to(roundf(rad_to_deg(e.x))), round_to(roundf(rad_to_deg(e.y))), round_to(roundf(rad_to_deg(e.z))))
## The slider: the first chosen thing gets this angle, the others turn as much, each in its place.
func put_angle(axis: int, deg: float) -> void:
	if ed.sel.is_empty(): return
	var by := deg - angles(ed.sel[0])[axis]; var now := {}
	for k in ed.sel:
		var e := angles(k); e[axis] = round_to(e[axis] + by); var o: Dictionary = ed.thing(k).duplicate(true); o.q = MapEditor.quat(from_angles(e)); keep_out(o); now[k] = MapEditor.tidy(o); ang[k] = [e, now[k].q]
	ed.change("turn", now, "angle%d%s" % [axis, ed.sel]); ed.ui.fresh()
## Turn around a line through the world. Around Y a group turns as one; around X and Z each thing turns in its place, or half of them would leave the ground.
func rolled(o: Dictionary, axis: int, rad: float, c: Vector3) -> void:
	var r := Basis(AXES[axis], rad); o.q = MapEditor.quat(r * basis_of(o))
	if axis == 1: var p := r * Vector3(o.at[0] - c.x, 0, o.at[2] - c.z); o.at[0] = c.x + p.x; o.at[2] = c.z + p.z
	keep_out(o)
func roll(axis: int, deg: float) -> void: var c := ed.middle(); ed._each("turn", func(o): rolled(o, axis, deg_to_rad(deg), c), "roll%d" % axis)
## Upright again, or lying straight: only the turn around Y stays.
static func level(o: Dictionary) -> void:
	var b := basis_of(o); var flat := func(v: Vector3) -> Vector3: v.y = 0.0; return v.normalized() if v.length() > 0.05 else Vector3.BACK
	if o.has("t") and (o.k == "tire" or MapPacks.types().tires.has(o.t)) and o.k != "rock" and o.k != "log":      # flat or standing, whichever is closer
		if absf(b.x.y) > 0.7: var z: Vector3 = flat.call(b.z); var x := Vector3.UP * signf(b.x.y); o.q = MapEditor.quat(Basis(x, z.cross(x), z))
		else: var x: Vector3 = flat.call(b.x); o.q = MapEditor.quat(Basis(x, Vector3.UP, x.cross(Vector3.UP)))
	else: var z: Vector3 = flat.call(b.z); o.q = MapEditor.quat(Basis(Vector3.UP.cross(z), Vector3.UP, z))
func level_all() -> void:
	ed._each("level", func(o):
		var s := share(o); level(o); put_share(o, minf(s, 0.0) if o.k == "loose" else s))
func drop() -> void:
	ed._each("put on the ground", func(o):
		if o.k == "prop": rest(o)
		else: put_share(o, 0.0 if o.k in ["sign", "loose"] else 0.025 if o.k == "tree" else 0.05))
## As nature leaves it: turned any way and partly in the ground.
func wild(o: Dictionary, r: RandomNumberGenerator) -> void:
	var yaw := Basis(Vector3.UP, r.randf() * TAU); var b := basis_of(o)
	match o.k:
		"rock": o.q = MapEditor.quat(Basis(Quaternion(r.randfn(), r.randfn(), r.randfn(), r.randfn() + 0.001).normalized()))
		"tree": o.q = MapEditor.quat(yaw * Basis(Vector3.RIGHT, r.randfn(0.0, 0.07)))
		"prop": o.q = MapEditor.quat(yaw * b); rest(o); return
		"sign": o.q = MapEditor.quat(Basis(Vector3.UP, r.randf_range(-0.3, 0.3)) * b * Basis(Vector3.BACK, r.randf_range(-0.14, 0.14)) * Basis(Vector3.RIGHT, r.randf_range(-0.1, 0.1)))
		_: level(o); b = basis_of(o); o.q = MapEditor.quat(yaw * Basis(Vector3.RIGHT, r.randf_range(-0.16, 0.16)) * Basis(Vector3.BACK, r.randf_range(-0.16, 0.16)) * b * (Basis(Vector3.BACK, r.randf() * TAU) if o.k == "log" else Basis()))
	put_share(o, 0.0 if o.k in ["sign", "loose"] else 0.03 if o.k == "tree" else r.randf_range(0.12, 0.5) if o.k == "rock" else r.randf_range(0.05, 0.35))
func random() -> void: ed._each("random turn", func(o): wild(o, ed._rng)); ed.ui.note("Press again for another")
func put_back() -> void:
	var now := {}
	for k in ed.sel: if home.has(k) and not ed.loan.has(k): now[k] = home[k].duplicate(true)
	ed.change("put it back", now); ed.ui.fresh()
## Remember how the chosen things are, for "Put it back".
func chosen() -> void:
	for k in home.keys(): if not ed.sel.has(k): home.erase(k); ang.erase(k)
	for k in ed.sel: if not home.has(k): home[k] = ed.thing(k).duplicate(true)

# ---------- rings and arrow
func middle() -> Vector3:
	var c := ed.middle(); var y := 0.0
	for k in ed.sel: y += ed.layer.place_of(ed.thing(k)).origin.y / ed.sel.size()
	return Vector3(c.x, y, c.z)
func radius(c: Vector3) -> float:
	var r := 0.4
	if ed.sel.size() == 1: var b: Array = ed.box(ed.thing(ed.sel[0])); r = minf(b[0].length(), 3.0)
	else:
		for k in ed.sel.slice(0, 60): var o: Dictionary = ed.thing(k); r = maxf(r, Vector2(o.at[0] - c.x, o.at[2] - c.z).length() + 0.5)
	return clampf(r * 1.2, ed.eye.distance_to(c) * 0.085, ed.eye.distance_to(c) * 0.3)      # never too small to grab, never bigger than the screen
func ring(axis: int, c: Vector3, r: float) -> PackedVector3Array:
	var u: Vector3 = AXES[(axis + 1) % 3]; var v: Vector3 = AXES[(axis + 2) % 3]; var out := PackedVector3Array()
	for i in 48: var a := TAU * i / 48; out.append(c + (u * cos(a) + v * sin(a)) * r)
	return out
func arrow(c: Vector3, r: float) -> Array: return [c - Vector3.UP * r * 1.05, c + Vector3.UP * r * 1.6]
## What is under this spot of the screen: {part, at: the place on it}, or {}.
func find(q: Vector2) -> Dictionary:
	if ed.sel.is_empty() or ed.tool != "pick": return {}
	var cam: Camera3D = ed.main.cam; var c := middle(); var r := radius(c); var near := 11.0; var out := {}
	if cam.is_position_behind(c): return {}
	var seg := func(a: Vector3, b: Vector3, part: int, extra: float) -> void:
		if cam.is_position_behind(a) or cam.is_position_behind(b): return
		var s := cam.unproject_position(a); var e := cam.unproject_position(b); var m := Geometry2D.get_closest_point_to_segment(q, s, e); var d := m.distance_to(q) - extra
		if d < near: near = d; out.part = part; out.at = a.lerp(b, s.distance_to(m) / maxf(s.distance_to(e), 0.01))
	for i in 3: var p := ring(i, c, r); for k in 48: seg.call(p[k], p[(k + 1) % 48], i, 0.0)
	var l := arrow(c, r); seg.call(c + Vector3.UP * r * 1.08, l[1], 3, 5.0); seg.call(l[1] - Vector3.UP * r * 0.2, l[1], 3, 9.0)      # only the part above the rings
	return out
func hover(q: Vector2) -> void: over = int(find(q).get("part", -1))
## Take hold of a ring or the arrow. The answer is the editor's _drag.
func grab(q: Vector2) -> Dictionary:
	var f := find(q)
	if f.is_empty(): return {}
	var c := middle(); var g := {"part": f.part, "c": c, "was": {}, "sum": 0.0, "label": "turn" if f.part < 3 else "raise or lower"}
	for k in ed.sel: g.was[k] = ed.thing(k)
	if f.part < 3:
		var cam: Camera3D = ed.main.cam; var way: Vector3 = AXES[f.part].cross(f.at - c); var a := cam.unproject_position(f.at); var b := cam.unproject_position(f.at + way * 0.02)
		g.flat = absf((f.at - ed.eye).normalized().dot(AXES[f.part])) > 0.25; g.push = (b - a) / 0.02; g.last = _spot(g, q) if g.flat else q      # seen from the side a ring is a line: then pull along it
	else: g.last = _high(c, q)
	return g
func _ray(q: Vector2) -> Array: return [ed.main.cam.project_ray_origin(q), ed.main.cam.project_ray_normal(q)]
func _spot(g: Dictionary, q: Vector2):
	var r := _ray(q); var hit = Plane(AXES[g.part], g.c).intersects_ray(r[0], r[1]); return (hit - g.c).normalized() if hit != null and hit.distance_to(g.c) > 0.02 else null
## The height on the line straight up through c that is closest to the pointer.
func _high(c: Vector3, q: Vector2) -> float:
	var r := _ray(q); var d: Vector3 = r[1]; var w: Vector3 = c - r[0]; var b := d.y; var n := 1.0 - b * b
	return c.y + (b * w.dot(d) - w.y) / n if n > 0.003 else c.y
func pull(g: Dictionary, q: Vector2, snap: bool) -> void:
	if g.part < 3:
		if g.flat:
			var now = _spot(g, q)
			if now == null: return
			if g.last != null: g.sum += (g.last as Vector3).signed_angle_to(now, AXES[g.part])
			g.last = now
		else: g.sum += (q - g.last).dot(g.push) / maxf(g.push.length_squared(), 1.0); g.last = q
	else: g.sum = _high(g.c, q) - g.last
	var by: float = g.sum
	if snap: by = snappedf(by, PI / 12.0 if g.part < 3 else 0.1)
	elif g.part < 3: by = snappedf(by, PI / 180.0)
	if not g.has("moved") and absf(by) < 0.004: return
	if not ed.borrow(g): return
	g.moved = true; g.show = by
	for k in g.was:
		var o: Dictionary = g.was[k].duplicate(true)
		if g.part < 3: rolled(o, g.part, by, g.c)
		else: o.at[1] += by; keep_out(o)
		ed.layer.put(k, MapEditor.tidy(o))
	ed.layer.settle(); ed.ui.fresh_rows()
