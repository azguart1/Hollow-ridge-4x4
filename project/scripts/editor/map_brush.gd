class_name MapBrush
extends RefCounted
## Brushes of the map editor: shape the ground, paint mud, dig ponds. A stroke works in metres while the button is down and is kept in whole centimetres after, exactly as it is saved.

const N := World.N
const S := World.S
const HALF := World.HALF
const CAMP := 30.0              # the ground at camp stays as it is, so trucks and trailers always find their place
const LOW := 12.5               # nobody digs below the lake: there would be water that nothing draws
var ed: MapEditor
var on := false
var live := {}                  # point of the ground -> metres above the map's own
var mud0 := {}                  # point -> mud before the stroke
var kind0 := {}                 # point -> kind of mud before the stroke, null for none
var water0 := {}                # square -> water before the stroke, null for none
var rect := Rect2i()
var part := Rect2i()            # what changed since mud was last shown
var level := 0.0                # flatten: this height. Water: how high it stands
var tick := 0.0
var wet := false
var said := false
var bare0 = null                # places without trees before the stroke, when it changes them
var ground_count := {}          # ground.bin square -> changed points in it
var mud_count := {}             # 16 m square -> points with new mud
func _l() -> MapLayer: return ed.layer

## Count what a pack that was just opened uses.
func count_all() -> void:
	ground_count.clear(); mud_count.clear(); var p := _l().pack({})
	for k in p.ground: ground_count[k] = 256 - p.ground[k].count(0)
	for k in p.mud: for q in 256: if p.mud[k][q] > 0: var c := Vector2i((k.x * 16 + q % 16) / 8, (k.y * 16 + q / 16) / 8); mud_count[c] = mud_count.get(c, 0) + 1
static func _count(into: Dictionary, k: Vector2i, by: int) -> void:
	if by == 0: return
	into[k] = into.get(k, 0) + by
	if into[k] <= 0: into.erase(k)
func top0(i: int) -> float: return _l().h0[i] + _l().b0[i * _l().mud.step + 1] / 255.0 * _l().mud.full
func up(i: int) -> float: return live[i] if live.has(i) else _l().dq[i] * 0.01
## 0 where the ground may not be changed, 1 where it may.
var _free := false              # the whole brush is far from camp and from the edge: no need to ask for every point
func guard(x: float, z: float) -> float:
	if _free: return 1.0
	var c: Array = ed.main.world.data.camp; var g := smoothstep(CAMP, CAMP + 8.0, Vector2(x - c[0], z - c[2]).length()) * smoothstep(0.0, 8.0, MapPacks.EDGE - maxf(absf(x), absf(z)))
	return g

func start() -> void:
	_met = false; on = true; live = {}; mud0 = {}; kind0 = {}; water0 = {}; rect = Rect2i(); part = Rect2i(); bare0 = null; tick = 0.0; said = false; wet = false; var p: Vector3 = ed.aim.pos; level = _l().top(p.x, p.z)
	if ed.tool == "water":
		var k := _square(p.x, p.z)
		if _l().water_at(k) != null: level = _l().water_at(k)      # go on with a pond that is there
		else: level = snappedf(_rim(p, ed.opt.water_size) - 0.08, 0.01)
	paint(0.03)
static func _square(x: float, z: float) -> Vector2i: return Vector2i(clampi(int((x + HALF) / S), 0, N - 2), clampi(int((z + HALF) / S), 0, N - 2))
## The lowest ground in a wide band around a circle: water in it can stand that high and no higher. The band is wider than a square of ground, so nothing leaks through between two points.
func _rim(p: Vector3, r: float) -> float:
	var low := 1e9
	for q in [0.0, 1.5, 3.0]: for k in 48: var a := TAU * k / 48; low = minf(low, _l().top(p.x + cos(a) * (r + q), p.z + sin(a) * (r + q)))
	return low
func _box(p: Vector3, r: float) -> Rect2i: var a := Vector2i(floori((p.x - r + HALF) / S), floori((p.z - r + HALF) / S)); var b := Vector2i(ceili((p.x + r + HALF) / S), ceili((p.z + r + HALF) / S)); return Rect2i(a, b - a + Vector2i.ONE).intersection(Rect2i(1, 1, N - 2, N - 2))
func paint(dt: float) -> void:
	if not on or not ed.aim.ok: return
	var p: Vector3 = ed.aim.pos; dt = minf(dt, 0.05)
	var c: Array = ed.main.world.data.camp; _free = false; var far: float = ed.opt[ed.tool + "_size"] + 4.0
	if not said and guard(p.x, p.z) < 0.5: said = true; ed.ui.note("The ground at camp and at the edge of the map stays as it is")
	if not _met: _meet(p, ed.opt[ed.tool + "_size"])
	_free = Vector2(p.x - c[0], p.z - c[2]).length() > CAMP + 8.0 + far and maxf(absf(p.x), absf(p.z)) < MapPacks.EDGE - 8.0 - far
	match ed.tool:
		"ground": _shape(p, dt)
		"mud": _mud(p, dt)
		"water": _water(p, dt)
	_free = false; _carry -= dt; _carried = _box(p, ed.opt[ed.tool + "_size"] + 2.0) if _carried.size == Vector2i.ZERO else _carried.merge(_box(p, ed.opt[ed.tool + "_size"] + 2.0))
	if _carry < 0.0 and not _l().busy() and not live.is_empty(): _carry = 0.35; _l().stroke = live; _l().touch(_carried); _l().settle(); _carried = Rect2i()      # trees and rocks ride along
var _met := false
## Say once in a stroke that a pack of somebody else changed the ground here too.
func _meet(p: Vector3, r: float) -> void:
	if _l().theirs.is_empty(): return
	for i in 13:
		var a := TAU * i / 6; var d := 0.0 if i == 12 else r * (0.45 if i < 6 else 0.85); var x := p.x + cos(a) * d; var z := p.z + sin(a) * d
		if _l().theirs_at(x, z): _met = true; ed.ui.note("Careful: %s changed the ground here too. Both changes add up" % ed.their_name(x, z)); return
var _carry := 0.0; var _carried := Rect2i()
func _grow(b: Rect2i) -> void: rect = b if rect.size == Vector2i.ZERO else rect.merge(b)
func _set_up(i: int, v: float) -> void: var own := top0(i); live[i] = clampf(maxf(v, minf(0.0, LOW - own)), -MapPacks.HIGH * 0.01, MapPacks.HIGH * 0.01)
func _shape(p: Vector3, dt: float) -> void:
	var r: float = ed.opt.ground_size; var b := _box(p, r); var power: float = ed.opt.power; var mode: String = ed.opt.ground; var new := {}
	for z in range(b.position.y, b.end.y):
		for x in range(b.position.x, b.end.x):
			var wx := x * S - HALF; var wz := z * S - HALF; var d := Vector2(wx - p.x, wz - p.z).length()
			if d >= r: continue
			var f := (1.0 - smoothstep(0.2, 1.0, d / r)) * guard(wx, wz); var i := z * N + x; var v := up(i)
			if f <= 0.0: continue
			match mode:
				"up": v += f * dt * lerpf(0.8, 9.0, power)
				"down": v -= f * dt * lerpf(0.8, 9.0, power)
				"smooth": var a := 0.0; for q in [-1, 1, -N, N]: a += top0(i + q) + up(i + q); v = lerpf(v, a * 0.25 - top0(i), clampf(f * dt * lerpf(4.0, 22.0, power), 0.0, 1.0))
				"flat": v = lerpf(v, level - top0(i), clampf(f * dt * lerpf(2.0, 16.0, power) * 1.6, 0.0, 1.0))
				"back": v = move_toward(v, 0.0, (absf(v) * 4.0 + 0.6) * dt * f * lerpf(0.8, 3.0, power)); if d < r * 0.6: _set_mud(i, 0); wet = true
			new[i] = v
	for i in new: _set_up(i, new[i])
	if mode == "back":
		for z in range(b.position.y, b.end.y): for x in range(b.position.x, b.end.x): if Vector2(x * S - HALF - p.x, z * S - HALF - p.z).length() < r * 0.6: _set_water(Vector2i(x, z), null)
	if mode == "back" and _l().bare.any(func(c): return Vector2(c[0] - p.x, c[1] - p.z).length() < r):
		if bare0 == null: bare0 = _l().bare
		_l().set_bare(_l().bare.filter(func(c): return Vector2(c[0] - p.x, c[1] - p.z).length() >= r))
	_grow(b); _l().reshape(b, live)
	if mode == "back": tick -= dt; if tick <= 0.0: tick = 0.12; _l().wet_ground(b); _l().fill_water()
func _set_mud(i: int, v: int) -> void:      # v is how much more than the map's own
	if v == _l().dm[i]: return
	if not mud0.has(i): mud0[i] = _l().dm[i]
	_l().dm[i] = v
	if v <= 0 and _l().mud_kinds.has(Vector2i(i % N, i / N)): _set_kind(i, null)
func _set_kind(i: int, v) -> void:      # null: as the map has it
	var k := Vector2i(i % N, i / N); var was = _l().mud_kinds.get(k)
	if was == v: return
	if not kind0.has(k): kind0[k] = was
	if v == null: _l().mud_kinds.erase(k)
	else: _l().mud_kinds[k] = v
## How deep the mud was here before this stroke, metres.
func mud_was(x: float, z: float) -> float:
	var L := _l(); var fx := clampf((x + HALF) / S, 0.0, N - 1.001); var fz := clampf((z + HALF) / S, 0.0, N - 1.001); var i := int(fz) * N + int(fx); fx -= int(fx); fz -= int(fz); var v := []
	for q in [i, i + 1, i + N, i + N + 1]: v.append(float(L.b0[q * L.mud.step + 1] + int(mud0.get(q, L.dm[q]))))
	return lerpf(lerpf(v[0], v[1], fx), lerpf(v[2], v[3], fx), fz) / 255.0 * L.mud.full
func _mud(p: Vector3, dt: float) -> void:
	var r: float = ed.opt.mud_size; var b := _box(p, r); var L := _l(); var most := clampi(roundi(float(ed.opt.mud_deep) / L.mud.full * 255.0), 0, 255); var any := false
	for z in range(b.position.y, b.end.y):
		for x in range(b.position.x, b.end.x):
			var wx := x * S - HALF; var wz := z * S - HALF; var d := Vector2(wx - p.x, wz - p.z).length(); var f := (1.0 - smoothstep(0.55, 1.0, d / r)) * guard(wx, wz)
			if f <= 0.02: continue
			var i := z * N + x; var own := L.b0[i * L.mud.step + 1]; var now := own + L.dm[i]; var v := maxi(now, roundi(most * f)) if ed.opt.mud else mini(now, roundi(now * (1.0 - f)))
			if v < 6: v = 0
			if v != now: _set_mud(i, v - own); any = true
			if ed.opt.mud and v > 0: var kind: int = Mud.NAMES.find(ed.opt.mud_kind); var had := kind0.size(); _set_kind(i, null if kind == L.mud.home(Vector2i(x, z)) else kind); any = any or kind0.size() != had
	_grow(b); part = b if part.size == Vector2i.ZERO else part.merge(b); tick -= dt; wet = wet or any
	if wet and tick <= 0.0: tick = 0.1; wet = false; L.reshape(part, live); L.wet_ground(part); part = Rect2i()
func _set_water(k: Vector2i, v) -> void:
	var was = _l().water.get(k)
	if was == v: return
	if not water0.has(k): water0[k] = was
	if v == null: _l().water.erase(k)
	else: _l().water[k] = v
func _water(p: Vector3, dt: float) -> void:
	var r: float = ed.opt.water_size; var b := _box(p, r + S); var L := _l(); tick -= dt
	if not ed.opt.water:
		for z in range(b.position.y, b.end.y): for x in range(b.position.x, b.end.x): if Vector2((x + 0.5) * S - HALF - p.x, (z + 0.5) * S - HALF - p.z).length() < r: _set_water(Vector2i(x, z), null)
		if tick <= 0.0: tick = 0.1; L.fill_water()
		return
	if _rim(p, r) < level - 0.005 and not _wet_rim(p, r):
		if not said: said = true; ed.ui.note("The ground drops off here, the water would run out")
		return
	if guard(p.x, p.z) < 0.9: return
	var deep: float = ed.opt.water_deep; var any := false
	for z in range(b.position.y, b.end.y):
		for x in range(b.position.x, b.end.x):
			var wx := x * S - HALF; var wz := z * S - HALF; var f := (1.0 - smoothstep(0.35, 0.95, Vector2(wx - p.x, wz - p.z).length() / r)) * guard(wx, wz)
			if f <= 0.0: continue
			var i := z * N + x; var now := top0(i) + up(i); var want := lerpf(now, minf(now, level - deep), f)
			if want < now - 0.004 and level - now < deep * f: _set_up(i, minf(up(i), maxf(want, level - deep) - top0(i))); any = true
	if not any and tick > -0.2: return
	_grow(b); L.reshape(b, live)
	# fill what lies below the water and hangs together with the middle
	var todo := [_square(p.x, p.z)]; var seen := {}
	while todo.size() > 0:
		var k: Vector2i = todo.pop_back()
		if seen.has(k) or not b.grow(2).has_point(k) or k.x < 0 or k.y < 0 or k.x > N - 2 or k.y > N - 2: continue
		seen[k] = true; var i := k.y * N + k.x; var low := false
		for q in [i, i + 1, i + N, i + N + 1]: low = low or top0(q) + up(q) < level - 0.005
		if not low: continue
		if L.water.size() >= MapPacks.LIMITS.water and not L.water.has(k): break
		_set_water(k, level); todo.append_array([k + Vector2i(1, 0), k + Vector2i(-1, 0), k + Vector2i(0, 1), k + Vector2i(0, -1)])
	if tick <= 0.0: tick = 0.1; L.fill_water()
## Lower ground at the rim is fine where this pond already is.
func _wet_rim(p: Vector3, r: float) -> bool:
	for i in 144:
		var a := TAU * i / 48; var x := p.x + cos(a) * (r + i / 48 * 1.5); var z := p.z + sin(a) * (r + i / 48 * 1.5)
		if _l().top(x, z) < level - 0.005 and absf(float(_l().water.get(_square(x, z), _l().their_water.get(_square(x, z), -999.0))) - level) > 0.02: return false
	return true

## The button went up: keep whole centimetres, show everything properly and remember it as one step.
func finish() -> void:
	if not on: return
	on = false; _l().stroke = {}; _carried = Rect2i(); var ch := {"things": {}, "trails": {}}; var L := _l(); var pts := PackedInt32Array(); var a := PackedInt32Array(); var b := PackedInt32Array()
	for i in live:
		var v := clampi(roundi(live[i] * 100.0), -MapPacks.HIGH, MapPacks.HIGH)
		if v != L.dq[i]: pts.append(i); a.append(L.dq[i]); b.append(v); L.dq[i] = v
	ch.ground = [pts, a, b]; pts = PackedInt32Array(); a = PackedInt32Array(); b = PackedInt32Array()
	for i in mud0: if mud0[i] != L.dm[i]: pts.append(i); a.append(mud0[i]); b.append(L.dm[i])
	ch.mud = [pts, a, b]; ch.water = {}
	for k in water0: if water0[k] != L.water.get(k): ch.water[k] = [water0[k], L.water.get(k)]
	ch.kinds = {}
	for k in kind0: if kind0[k] != L.mud_kinds.get(k): ch.kinds[k] = [kind0[k], L.mud_kinds.get(k)]
	if bare0 != null: ch.bare = [bare0, L.bare]; bare0 = null
	live = {}; mud0 = {}; kind0 = {}; water0 = {}
	if ch.ground[0].is_empty() and ch.mud[0].is_empty() and ch.water.is_empty() and ch.kinds.is_empty() and not ch.has("bare"): if rect.size != Vector2i.ZERO: L.reshape(rect); return
	_tally(ch, 1); show(rect, ch); var name_: String = {"ground": {"up": "raise the ground", "down": "lower the ground", "smooth": "smooth the ground", "flat": "flatten the ground", "back": "put the ground back"}.get(ed.opt.ground), "mud": "paint mud" if ed.opt.mud else "take mud away", "water": "dig a pond" if ed.opt.water else "take water away"}.get(ed.tool, "shape the ground")
	ed.did(name_, ch)
	for k in ["ground", "mud", "mud_kind", "water"]:
		if ed.used(k) > MapPacks.LIMITS[k]: ed.step(true); ed.redo.clear(); ed.ui.note("That is too much %s for one pack, so it was taken back" % MapPacks.WORDS[k]); return
func show(r: Rect2i, ch: Dictionary) -> void:
	var L := _l()
	if r.size != Vector2i.ZERO: L.touch(r); L.reshape(r)
	if ch.mud[0].size() > 0 or r.size != Vector2i.ZERO: L.wet_ground(r)
	elif ch.get("kinds", {}).size() > 0: L.show_kinds()
	if ch.water.size() > 0:
		L.fill_water()
		for k in ch.water: L.touch(Rect2i(k, Vector2i(2, 2)))
	L.settle()
func _tally(ch: Dictionary, i: int) -> void:      # count squares, going to side i of a step
	for q in ch.ground[0].size(): var k := Vector2i(ch.ground[0][q] % N / 16, ch.ground[0][q] / N / 16); _count(ground_count, k, int(ch.ground[1 + i][q] != 0) - int(ch.ground[2 - i][q] != 0))
	for q in ch.mud[0].size(): var k := Vector2i(ch.mud[0][q] % N / 8, ch.mud[0][q] / N / 8); _count(mud_count, k, int(ch.mud[1 + i][q] > 0) - int(ch.mud[2 - i][q] > 0))
## Undo and redo of ground and mud. The water itself was already set.
func put_back(ch: Dictionary, i: int) -> void:
	if not ch.has("ground"): return
	var L := _l(); var lo := Vector2i(N, N); var hi := Vector2i.ZERO
	for part in [[ch.ground, L.dq], [ch.mud, L.dm]]:
		var a: PackedInt32Array = part[1]
		for q in part[0][0].size(): var p: int = part[0][0][q]; a[p] = part[0][1 + i][q]; var at := Vector2i(p % N, p / N); lo = lo.min(at); hi = hi.max(at)
	_tally(ch, i); show(Rect2i(lo, hi - lo + Vector2i.ONE) if hi.x >= lo.x and hi.y >= lo.y else Rect2i(), ch)
## Make a trail level from side to side and take the bumps out of its climb, with soft banks. One step.
func level_trail(k: int) -> void:
	var L := _l(); var l: Array = L.lines[k].pts; var wide: float = L.trails[k].width * 0.5; var y := PackedFloat32Array(); on = true; live = {}; mud0 = {}; kind0 = {}; water0 = {}; rect = Rect2i(); said = false
	for p in l: y.append(L.top(p[0], p[2]))
	var ends := [y[0], y[-1]]
	for pass_ in 14: var o := y.duplicate(); for i in range(1, y.size() - 1): y[i] = (o[i - 1] + o[i] * 2.0 + o[i + 1]) * 0.25
	y[0] = ends[0]; y[-1] = ends[1]; var best := {}
	for i in l.size() - 1:
		var a := Vector2(l[i][0], l[i][2]); var e := Vector2(l[i + 1][0], l[i + 1][2]); var b := _box(Vector3(a.x, 0, a.y), wide + 8.0)
		for z in range(b.position.y, b.end.y):
			for x in range(b.position.x, b.end.x):
				var p := Vector2(x * S - HALF, z * S - HALF); var c := Geometry2D.get_closest_point_to_segment(p, a, e); var d := c.distance_to(p); var at := z * N + x
				if d < best.get(at, [99.0])[0]: best[at] = [d, lerpf(y[i], y[i + 1], a.distance_to(c) / maxf(a.distance_to(e), 0.01))]
	for at in best:
		var d: float = best[at][0]; var x: int = at % N; var z: int = at / N; var f := (1.0 - smoothstep(wide + 0.9, wide + 6.0, d)) * guard(x * S - HALF, z * S - HALF)
		if f > 0.0: var own := top0(at); _set_up(at, lerpf(up(at), float(best[at][1]) - own, f)); _grow(Rect2i(x, z, 1, 1))
	finish()
