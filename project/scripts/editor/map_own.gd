class_name MapOwn
extends RefCounted
## The things that belong to the map itself, for map packs: which there are, taking them away, and bringing them back. MapLayer owns one of these.
## A pack names a thing of the map by what it is and where it stands, [kind, type, x, z], never by a number in a list, so it still fits after the map was built again.
## Kinds: rock, stone (the loose ones all over the map), log (never moves), tire (soft), loose (loose tires), spot (a place where a loose log may lie), tree, board (playground signs, ford markers).

const NEAR := 0.5               # metres a thing may have moved when the map was built again and still be the same one
const KINDS := ["rock", "stone", "log", "tire", "loose", "spot", "tree", "board"]
const GROUPS := {"rocks": ["rock"], "stones": ["stone"], "logs": ["log", "spot"], "tires": ["tire", "loose"], "trees": ["tree"], "signs": ["board"]}      # for the delete brush
const TREES := ["pine", "birch"]
var L: MapLayer
var hid := {}                   # kind -> {number: true} of what is taken away. For rocks and stones: "rocks" -> {square -> {number: true}}
var lost: Array = []            # what packs name that is not on this map
var _made := {}                 # 64 m square -> the entries there
var _boards: Array = []         # [number in the layer's list of standing things, name, is it a sign]
var _was := {}                  # what was changed in the lists of obstacles.gd: ["loose" or "spot", number] -> how it was

func start() -> void:
	hid = {"rocks": {}, "log": {}, "tire": {}, "loose": {}, "spot": {}, "tree": {}, "board": {}}; _made.clear(); _boards.clear(); _was.clear(); lost = []; var num := {}
	for i in L._stand0.size(): num[L._stand0[i][0]] = i
	var plain := func(n: Node) -> Array: return n.get_children().filter(func(c): return num.has(c))
	var signs: Array = L.obs.places.filter(func(p): return p.has("sign")); var a: Array = plain.call(L.obs)
	for i in mini(signs.size(), a.size()): _boards.append([num[a[i]], str(signs[i].name), true])
	a = plain.call(L.side)      # two for each side trail
	for i in mini(L._side_n * 2, a.size()): _boards.append([num[a[i]], str(L.side.list[i / 2].name), true, true])
	var fords: Array = L.world.data.get("fords", []); a = plain.call(L.river)
	for i in mini(fords.size(), a.size()): _boards.append([num[a[i]], str(fords[i].name), false])
static func key(e: Array) -> String: return "%s %s %.2f %.2f" % [e[0], e[1], e[2], e[3]]
## Everything of the map in one 64 m square: {id: [kind, type, x, z], key, n: its number, c: square, r: about how far it reaches}.
func here(c: Vector2i) -> Array:
	if _made.has(c): return _made[c]
	var out := []; var add := func(kind: String, type: String, x: float, z: float, n: int, r: float) -> void: var id := [kind, type, snappedf(x, 0.01), snappedf(z, 0.01)]; out.append({"id": id, "key": key(id), "n": n, "c": c, "r": r})
	var shapes := RockModel.all(); var o: Obstacles = L.obs; var near: Dictionary = L._in.get(c, {})
	if L._rocks0.has(c):
		for i in o.rock_cells[c].size(): var r: Array = o.rock_cells[c][i]; add.call("stone" if r.size() > 11 else "rock", shapes[int(r[0])].id, L._rocks0[c][i * 2], r[3], i, maxf(r[8], maxf(r[9], r[10])))
	for i in near.get("fixed", []): var d: Dictionary = o.data.fixed[i]; add.call("log", d.look, d.pos[0], d.pos[2], i, d.length * 0.5)
	for i in near.get("tires", []): var t: SoftTires.Tire = L._tires0[i][0]; add.call("tire", t.kind.id, t.at.origin.x, t.at.origin.z, i, t.kind.radius)
	for i in near.get("loose", []): var d: Array = o.data.loose[i]; add.call("loose", str(_was.get(["loose", i], d[0])), d[1], d[3], i, 0.8)
	for i in near.get("trees", []): add.call("tree", TREES[int(L._trees0[i + 4])], L._trees0[i], L._trees0[i + 2], i, 5.5 * L._trees0[i + 3])
	for i in o.data.spots.size(): var p: Array = o.data.spots[i].pos; if MapLayer._c64(p[0], p[1]) == c: add.call("spot", "", p[0], p[1], i, 5.0)
	for i in _boards.size(): var p: Vector3 = L._stand0[_boards[i][0]][0].position; if MapLayer._c64(p.x, p.z) == c: add.call("board", MapPacks.text(_boards[i][1], 24), p.x, p.z, i, 1.6 if _boards[i][2] else 9.0)
	_made[c] = out; return out
func is_hid(e: Dictionary) -> bool: return hid.rocks.get(e.c, {}).has(e.n) if e.id[0] in ["rock", "stone"] else hid[e.id[0]].has(e.n)
## Is it standing there now? A place for a loose log can be empty this time.
func there(e: Dictionary) -> bool:
	if is_hid(e): return false
	match e.id[0]:
		"spot": return L.obs.logs.has(e.n + 1)
		"tree": return L.world.trees[e.n] < 5000.0
		"rock", "stone": return L.obs.rock_cells[e.c][e.n][1] < 5000.0
	return true
## The entry a pack means, or null: the same place and type, or else the nearest of that type close by.
func find(id: Array, taken := {}):
	var best = null; var far := NEAR; var k := key(id)
	for dx in [-1, 0, 1]: for dz in [-1, 0, 1]:
		var c := MapLayer._c64(id[2] + dx * NEAR, id[3] + dz * NEAR)
		for e in here(c):
			if e.id[0] != id[0] or e.id[1] != id[1] or taken.has(e.key): continue
			if e.key == k: return e
			var d := Vector2(e.id[2] - id[2], e.id[3] - id[3]).length(); if d < far: far = d; best = e
	return best

## Take away exactly these: {key: id}. Everything else of the map comes back. Marks the squares that changed; the layer shows them.
func apply(all: Dictionary) -> void:
	var now := {"rocks": {}, "log": {}, "tire": {}, "loose": {}, "spot": {}, "tree": {}, "board": {}}; var due := {}; var taken := {}; lost = []; var o: Obstacles = L.obs
	for k in all:
		var e = find(all[k], taken)
		if e == null: lost.append(all[k]); continue
		taken[e.key] = true
		if not is_hid(e): due[e.c] = true
		if e.id[0] in ["rock", "stone"]: now.rocks.get_or_add(e.c, {})[e.n] = true
		else: now[e.id[0]][e.n] = true
	for c in hid.rocks: if hid.rocks[c] != now.rocks.get(c, {}): due[c] = true
	for i in hid.tree: if not now.tree.has(i): due[MapLayer._c64(L._trees0[i], L._trees0[i + 2])] = true
	for i in _changed(hid.log, now.log): var b: StaticBody3D = L._fixed0[i][0]; var gone: bool = now.log.has(i); b.visible = not gone; b.collision_layer = 0 if gone else 1; due[MapLayer._c64(b.position.x, b.position.z)] = true
	for i in _changed(hid.tire, now.tire):
		var t: SoftTires.Tire = L._tires0[i][0]; var gone: bool = now.tire.has(i); t.node.visible = not gone; due[MapLayer._c64(t.at.origin.x, t.at.origin.z)] = true
		for q in t.solid.size(): t.solid[q].collision_layer = 0 if gone else SoftTires.OUTER if q == 0 else 1
	for i in _changed(hid.board, now.board): L._stand0[_boards[i][0]][0].visible = not now.board.has(i)
	for i in _changed(hid.loose, now.loose):
		var d: Array = o.data.loose[i]; var id: int = Obstacles.LOOSE + i
		if now.loose.has(i): _was[["loose", i]] = d[0]; d[0] = ""; o.drop(id)      # obstacles.gd leaves out what has no known type
		else: d[0] = _was[["loose", i]]; _was.erase(["loose", i]); if o.logs.has(id): o.drop(id)
	var again := false
	for i in _changed(hid.spot, now.spot):
		var s: Dictionary = o.data.spots[i]
		if now.spot.has(i): _was[["spot", i]] = s.get("chance", 0.6); s.chance = -1.0; o.drop(i + 1)      # the dice are still thrown, so all other logs stay where they are
		else: s.chance = _was[["spot", i]]; _was.erase(["spot", i]); again = true
	for i in hid.loose: again = again or not now.loose.has(i)
	hid = now
	for c in due: L._due[c] = true
	if again: o.scatter_logs(o.round_, true); L._loose_due = true
static func _changed(a: Dictionary, b: Dictionary) -> Array: return a.keys().filter(func(i): return not b.has(i)) + b.keys().filter(func(i): return not a.has(i))

# ---------- as a thing of a pack: for looking at it, and for a changed copy
## How it is now, the way packs write it. A ford marker cannot be copied: {k: "board"}.
func thing(e: Dictionary) -> Dictionary:
	var o: Obstacles = L.obs; var x: float = e.id[2]; var z: float = e.id[3]; var out := {}
	match e.id[0]:
		"rock", "stone": var r: Array = o.rock_cells[e.c][e.n]; out = _put(x, z, L._rocks0[e.c][e.n * 2 + 1] + L.lift(x, z), r.slice(4, 8)); out.k = "rock"; out.t = e.id[1]; out.s = [snappedf(r[8], 0.001), snappedf(r[9], 0.001), snappedf(r[10], 0.001)]
		"log":
			var d: Dictionary = o.data.fixed[e.n]; out = _put(x, z, L._fixed0[e.n][1] + L.lift(x, z), d.rot); out.k = "log"; out.t = d.look; out.s = [d.radius, d.length]; out.seed = float(d.seed); out.root = d.ends[0] == "root"; out.x = {"bend": d.bend, "taper": d.taper, "moss": d.moss, "stubs": float(d.stubs), "ends": d.ends.duplicate()}
			if d.has("notch"): out.x.notch = d.notch.duplicate()
		"tire": var t: SoftTires.Tire = L._tires0[e.n][0]; var q := t.at.basis.get_rotation_quaternion(); out = _put(x, z, L._tires0[e.n][1] + L.lift(x, z), [q.x, q.y, q.z, q.w]); out.k = "tire"; out.t = e.id[1]
		"loose": var d: Array = o.data.loose[e.n]; out = _put(x, z, L._loose0[e.n] + L.lift(x, z), d.slice(4, 8)); out.k = "loose"; out.t = e.id[1]
		"spot":
			var l: DownedLog = o.logs.get(e.n + 1)
			if l == null: out = _put(x, z, L.top(x, z) + 0.2, [0.0, 0.0, 0.0, 1.0]); out.t = o.data.spots[e.n].types[0]
			else: x = l.home.origin.x; z = l.home.origin.z; var q := l.home.basis.get_rotation_quaternion(); out = _put(x, z, l.home.origin.y, [q.x, q.y, q.z, q.w]); out.t = l.type
			out.k = "loose"
		"tree": var i: int = e.n; var q := Basis(Vector3.UP, L._trees0[i] * 7.0).get_rotation_quaternion(); out = _put(x, z, L._trees0[i + 1] + L.lift(x, z), [q.x, q.y, q.z, q.w]); out.k = "tree"; out.t = e.id[1]; out.s = [snappedf(L._trees0[i + 3], 0.001)]
		"board": var b: Array = _boards[e.n]; var n: Node3D = L._stand0[b[0]][0]; var q := n.basis.get_rotation_quaternion(); out = _put(x, z, n.position.y, [q.x, q.y, q.z, q.w]); out.k = "sign" if b[2] else "board"; if b[2]: out.text = MapPacks.text(b[1].to_upper(), 60) if b.size() < 4 else ""; if b.size() > 3: out.planks = [{"text": MapPacks.text(b[1], PlankSign.LETTERS), "arrow": "", "tag": MapPacks.text(b[1], 24)}]
	return out
func _put(x: float, z: float, y: float, q: Array) -> Dictionary:
	return {"at": [snappedf(x, 0.001), snappedf(y - L.top(x, z), 0.001), snappedf(z, 0.001)], "q": q.map(func(v): return snappedf(v, 0.0001))}
static func words(id: Array) -> String:
	match id[0]:
		"rock": return "Rock"
		"stone": return "Loose stone"
		"log": return "Log (%s)" % id[1]
		"tire": return "Soft tire (%s)" % id[1]
		"loose": return "Loose tire (%s)" % id[1]
		"spot": return "Loose log"
		"tree": return "Tree (%s)" % id[1]
	return "Sign: %s" % id[1]
## What has to stay, and why: [[place, how close, reason], ...].
func fixed_places() -> Array:
	var out := []; var m = L.main; var d: Dictionary = L.world.data
	for l in d.landmarks: if l.kind != "rocks": out.append([Vector3(l.pos[0], l.pos[1] + 1.5, l.pos[2]), 3.5, "%s is a place players look for, and jobs go there. It has to stay" % l.name])
	for n in L.world.crate_nodes: out.append([n.position + Vector3.UP * 0.5, 1.2, "Supply crates are counted in the logbook. They have to stay"])
	for s in m.starts: out.append([s + Vector3.UP * 1.5, 6.0, "A big trail starts at this board. It has to stay"])
	for id in m.jobs.stops:
		var s: Dictionary = m.jobs.stops[id]; out.append([s.at + Vector3.UP, 5.5, "Jobs bring cargo here. It has to stay"])
		if is_instance_valid(s.get("post")): out.append([s.post.global_position + Vector3.UP * 1.3, 1.6, "This board belongs to a job stop. It has to stay"])
	out.append([Vector3(d.camp[0], d.camp[1] + 1.5, d.camp[2] - 8.0), 12.0, "This is camp. Trucks and the garage need it"]); return out
