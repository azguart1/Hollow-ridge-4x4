class_name PackCombine
## Makes one map pack out of two or more: for people who build on the same map, each in a pack of their own.
## Things, trails, water and places without trees are put together, ground and mud add up. What is exactly the same in both (because one began as a copy of the other) is taken once.
## Where two packs changed the same spot, look() finds it and the player chooses whose work stays there. The packs themselves are only read.

const N := World.N
const SQ := 4                   # spots are made of squares of 4 x 4 points of the ground, 8 m wide
const CLOSE := 3.0              # things of two packs closer than this are in each other's way
const SOFT := 5                 # so many points around a spot, the ground that had to go fades out, so there is no cliff
const BOTH := -1

const REACH := 16.0             # the biggest building there can be, from its middle
## How far a building reaches past the space every thing gets.
static func _reach(o: Dictionary) -> float: return maxf(0.0, Vector2(MapProps.baked(o.t).half.x, MapProps.baked(o.t).half.z).length() * float(o.s[0]) - 1.0) if o.k == "prop" else 0.0
static func in_order(packs: Array) -> Array: var p := packs.duplicate(); p.sort_custom(func(a, b): return a.id < b.id); return p
static func _at(o: Dictionary) -> Vector2i: return Vector2i(int((o.at[0] + World.HALF) / World.S) / SQ, int((o.at[2] + World.HALF) / World.S) / SQ)
## Every spot where packs meet: {squares: {square: true}, at: [x, z], wide: metres, who: [numbers in packs], what: ["ground", "mud", "water", "things"]}. Biggest first. `packs` must be in_order().
static func look(packs: Array) -> Array:
	var hit := {}      # square -> {who, what}
	var mark := func(k: Vector2i, what: String, a: int, b: int) -> void:
		if not hit.has(k): hit[k] = {"who": {}, "what": {}}
		hit[k].who[a] = true; hit[k].who[b] = true; hit[k].what[what] = true
	var big := packs.map(func(p): return p.things.any(func(o): return _reach(o) > 0.0)); var grid := []      # for each pack: 4 m square -> its things
	for p in packs:
		var g := {}
		for o in p.things: g.get_or_add(Vector2i(floori(o.at[0] / 4.0), floori(o.at[2] / 4.0)), []).append(o)
		grid.append(g)
	for a in packs.size():
		for b in range(a + 1, packs.size()):
			for part in ["ground", "mud"]:
				for k in packs[a][part]:
					if not packs[b][part].has(k): continue
					var u: PackedInt32Array = packs[a][part][k]; var v: PackedInt32Array = packs[b][part][k]
					if u == v: continue
					for q in 256: if u[q] != 0 and v[q] != 0 and u[q] != v[q]: mark.call(Vector2i((k.x * 16 + q % 16) / SQ, (k.y * 16 + q / 16) / SQ), part, a, b)
			for k in packs[a].water: if packs[b].water.has(k) and packs[b].water[k] != packs[a].water[k]: mark.call(k / SQ, "water", a, b)
			for k in packs[a].get("mud_kinds", {}): if packs[b].get("mud_kinds", {}).get(k, packs[a].mud_kinds[k]) != packs[a].mud_kinds[k]: mark.call(k / SQ, "mud", a, b)
			for c in grid[a]:
				for o in grid[a][c]:
					var wide := ceili((CLOSE + _reach(o) + (REACH if big[b] else 0.0)) / 4.0)      # buildings are in the way of more
					for dx in range(-wide, wide + 1): for dz in range(-wide, wide + 1): for e in grid[b].get(c + Vector2i(dx, dz), []):
						if o != e and Vector2(o.at[0] - e.at[0], o.at[2] - e.at[2]).length() < CLOSE + _reach(o) + _reach(e): mark.call(_at(o), "things", a, b); mark.call(_at(e), "things", a, b)
			for w in [[a, b], [b, a]]:      # a thing of one on a trail of the other
				for t in packs[w[0]].trails:
					for p in MapPacks.curve(t.pts):
						var wide := 1 + int(big[w[1]]) * 4
						for dx in range(-wide, wide + 1): for dz in range(-wide, wide + 1): for e in grid[w[1]].get(Vector2i(floori(p.x / 4.0) + dx, floori(p.y / 4.0) + dz), []):
							if e.k != "sign" and Vector2(e.at[0] - p.x, e.at[2] - p.y).length() < t.width * 0.5 + 0.8 + _reach(e) and not packs[w[0]].things.has(e): mark.call(_at(e), "things", a, b)
	var out := []; var left := hit.duplicate()
	for k in hit:
		if not left.has(k): continue
		var s := {"squares": {}, "who": {}, "what": {}}; var todo := [k]; left.erase(k); var lo: Vector2i = k; var hi: Vector2i = k
		while todo.size() > 0:
			var c: Vector2i = todo.pop_back(); s.squares[c] = true; s.who.merge(hit[c].who); s.what.merge(hit[c].what); lo = lo.min(c); hi = hi.max(c)
			for dx in [-1, 0, 1]: for dz in [-1, 0, 1]: var n := c + Vector2i(dx, dz); if left.has(n): left.erase(n); todo.append(n)
		var wide := maxi(hi.x - lo.x, hi.y - lo.y) + 1; var who: Array = s.who.keys(); who.sort(); var m := Vector2(lo + hi + Vector2i.ONE) * 0.5 * SQ * World.S - Vector2.ONE * World.HALF
		out.append({"squares": s.squares, "who": who, "what": ["ground", "mud", "water", "things"].filter(func(w): return s.what.has(w)), "at": [m.x, m.y], "wide": wide * SQ * World.S})
	out.sort_custom(func(a, b): return a.squares.size() > b.squares.size() or a.squares.size() == b.squares.size() and [a.at[0], a.at[1]] < [b.at[0], b.at[1]]); return out
static func words(s: Dictionary) -> String: return ", ".join(s.what).capitalize().left(1) + ", ".join(s.what).substr(1) + ", %d m wide" % roundi(s.wide)

## The new pack. keep[i] says whose work stays at spots[i]: a number in packs, or BOTH. Returns {pack, wrong: what does not fit, in plain words}.
static func make(packs: Array, spots: Array, keep: Array, name_ := "") -> Dictionary:
	var out := MapPacks.fresh(name_ if name_ != "" else " + ".join(packs.map(func(p): return p.name)).left(32)); var wrong := []; var by := []; var names := {}; var fades := []
	for p in packs: for n in str(p.author).split(" and ", false): if not by.has(n): by.append(n)
	out.author = MapPacks.text(" and ".join(by), 60); out.about = MapPacks.text("Made of %s. " % " and ".join(packs.map(func(p): return p.name)) + " ".join(packs.map(func(p): return p.about)), 200)
	for i in packs.size():
		var p: Dictionary = packs[i]; var gone := {}      # squares where this one has to go
		for s in spots.size(): if keep[s] != BOTH and keep[s] != i and spots[s].who.has(i): gone.merge(spots[s].squares)
		var fade := _fade(gone); fades.append(fade)
		for part in ["ground", "mud"]:
			for k in p[part]:
				var v: PackedInt32Array = p[part][k]; var into: PackedInt32Array = out[part][k] if out[part].has(k) else PackedInt32Array()
				if into.is_empty(): into.resize(256)
				for q in 256:
					if v[q] == 0: continue
					var share: float = fade[k][q] if fade.has(k) else 1.0; var there := 0.0      # what an earlier pack has the very same of comes once
					for j in i: if packs[j][part].has(k) and packs[j][part][k][q] == v[q]: there = maxf(there, fades[j][k][q] if fades[j].has(k) else 1.0)
					into[q] += roundi(v[q] * maxf(share - there, 0.0))
				out[part][k] = into
		var had := {}
		for o in out.things: had[_key(o)] = true
		for o in p.things: if not gone.has(_at(o)) and not had.has(_key(o)): out.things.append(o.duplicate(true))
		for t in p.trails:
			if out.trails.any(func(u): return u == t): continue
			var c: Dictionary = t.duplicate(true); var n := 2
			while names.has(c.name): c.name = "%s %d" % [str(t.name).left(21), n]; n += 1
			names[c.name] = true; out.trails.append(c)
		for g in p.gone: if not gone.has(Vector2i(int((g[2] + World.HALF) / World.S) / SQ, int((g[3] + World.HALF) / World.S) / SQ)) and not out.gone.any(func(q): return q == g): out.gone.append(g.duplicate())      # gone in one is gone, unless the other one's work stays there
		for c in p.clear: if not out.clear.has(c): out.clear.append(c.duplicate())
		var dry := _ponds(p.water, gone)
		for k in p.water: if not dry.has(k): out.water[k] = p.water[k]
		for k in p.get("mud_kinds", {}): if not gone.has(k / SQ): out.mud_kinds[k] = p.mud_kinds[k]
	for part in [["ground", MapPacks.HIGH], ["mud", 255]]:
		for k in out[part[0]].keys():
			var v: PackedInt32Array = out[part[0]][k]; var any := false
			for q in 256: v[q] = clampi(v[q], -part[1], part[1]); any = any or v[q] != 0
			if any: out[part[0]][k] = v
			else: out[part[0]].erase(k)
	var n := {"trail": out.trails.size(), "clear": out.clear.size(), "gone": out.gone.size(), "water": out.water.size(), "ground": out.ground.size(), "mud": MapPacks.mud_squares(out), "mud_kind": out.mud_kinds.size()}
	for o in out.things: n[o.k] = n.get(o.k, 0) + 1
	for k in n:
		if n[k] <= MapPacks.LIMITS[k]: continue
		if k in ["water", "mud", "ground"]: wrong.append("Together they have %d%% of the %s one pack can hold. Take some out of one of them first." % [ceili(100.0 * n[k] / MapPacks.LIMITS[k]), MapPacks.WORDS[k]])
		else: wrong.append("Together they have %d %s, and one pack can hold %d. Take %d out first." % [n[k], MapPacks.WORDS[k], MapPacks.LIMITS[k], n[k] - MapPacks.LIMITS[k]])
	out.gone.sort_custom(func(a, b): return MapOwn.key(a) < MapOwn.key(b)); return {"pack": out, "wrong": wrong}
static func _key(o: Dictionary) -> String: return JSON.stringify(o, "", true)
## ground square -> 256 weights: 0 in the squares that go, back to 1 a few points further out.
static func _fade(gone: Dictionary) -> Dictionary:
	var far := {}; var edge := []
	for c in gone: for q in SQ * SQ: var p := Vector2i(c.x * SQ + q % SQ, c.y * SQ + q / SQ); far[p] = 0; edge.append(p)
	for step in range(1, SOFT + 1):
		var next := []
		for p in edge: for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: if not far.has(p + d): far[p + d] = step; next.append(p + d)
		edge = next
	var out := {}
	for p in far:
		if p.x < 0 or p.y < 0 or p.x >= N or p.y >= N: continue
		var k := Vector2i(p.x / 16, p.y / 16)
		if not out.has(k): var w := PackedFloat32Array(); w.resize(256); w.fill(1.0); out[k] = w
		out[k][(p.y % 16) * 16 + p.x % 16] = float(far[p]) / (SOFT + 1)
	return out
## Water that reaches into a spot that goes, goes as a whole pond.
static func _ponds(water: Dictionary, gone: Dictionary) -> Dictionary:
	var out := {}
	if gone.is_empty(): return out
	for k in water:
		if out.has(k) or not gone.has(k / SQ): continue
		var todo := [k]; out[k] = true
		while todo.size() > 0:
			var c: Vector2i = todo.pop_back()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]: if water.has(c + d) and not out.has(c + d) and water[c + d] == water[c]: out[c + d] = true; todo.append(c + d)
	return out
## The map with what each pack changed, 256 x 256: one dot for each square of 8 m.
static func picture(packs: Array, spots: Array, colors: Array) -> Image:
	var img := Image.create_empty(256, 256, false, Image.FORMAT_RGBA8)
	for i in packs.size():
		var p: Dictionary = packs[i]; var c: Color = colors[i % colors.size()]
		for part in ["ground", "mud"]: for k in p[part]: for q in 256: if p[part][k][q] != 0: img.set_pixel((k.x * 16 + q % 16) / SQ, (k.y * 16 + q / 16) / SQ, c)
		for k in p.water: img.set_pixel(k.x / SQ, k.y / SQ, c)
		for o in p.things: var k := _at(o).clampi(0, 255); img.set_pixel(k.x, k.y, c)
		for t in p.trails: for v in MapPacks.curve(t.pts): img.set_pixel(clampi(int((v.x + World.HALF) / 8.0), 0, 255), clampi(int((v.y + World.HALF) / 8.0), 0, 255), c)
	for s in spots: for k in s.squares: img.set_pixel(clampi(k.x, 0, 255), clampi(k.y, 0, 255), Color(1, 0.25, 0.2))
	return img
