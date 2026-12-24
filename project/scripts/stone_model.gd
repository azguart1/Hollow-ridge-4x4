class_name StoneModel
## The new rocks and logs, made by tools/stones.py into data/stones.json. Each is a pile of convex pieces: what is drawn is what is hit.
## Which ones players can use is in data/stone_picks.json: {"rocks": [names], "logs": [names]}. Nothing is on until it is named there.
## Rocks are numbers 11 and up in the same list as the old ones (RockModel.shape), all of them, picked or not, so a number never changes its meaning. Logs are looks: {"look": "driftwood", "radius": ..., "length": ...}.

const FILE := "res://data/stones.json"
const PICKS := "res://data/stone_picks.json"
const STONE := {      # colours of the stone, and its switches in shaders/crag.gdshader
	"granite": {"deep": "5a5854", "body": "8f8c86", "pale": "c3beb4", "speck": 1.0, "cracks": 0.7, "moss": 0.12},
	"granite_dark": {"deep": "403f40", "body": "747270", "pale": "acaaa4", "speck": 1.0, "cracks": 0.9, "moss": 0.0},
	"quarry": {"deep": "716c66", "body": "a8a29a", "pale": "d6d0c6", "speck": 1.0, "cracks": 0.1, "moss": 0.0},
	"creek_tan": {"deep": "6a6155", "body": "988c7b", "pale": "beb4a2", "speck": 0.5, "cracks": 0.35, "moss": 0.1},
	"wet": {"deep": "2a2b29", "body": "4d4d47", "pale": "7a7a70", "speck": 0.35, "cracks": 0.3, "moss": 0.22, "wet": 1.0},
	"sandstone": {"deep": "8c6a45", "body": "c09a6a", "pale": "e2c99c", "bands": 0.8, "band_high": 0.15, "cracks": 0.35, "moss": 0.0, "streaks": 0.2},
	"red": {"deep": "7a4838", "body": "b27452", "pale": "dcaa86", "bands": 0.75, "band_high": 0.13, "slant": 0.18, "cracks": 0.3, "moss": 0.0, "streaks": 0.4},
	"limestone": {"deep": "77736a", "body": "aaa496", "pale": "d2ccbb", "bands": 0.3, "band_high": 0.21, "cracks": 0.8, "moss": 0.12, "pits": 0.8},
	"basalt": {"deep": "23262a", "body": "42464a", "pale": "7a7d7c", "cracks": 0.4, "moss": 0.16, "pits": 1.0},
	"slate": {"deep": "373a3f", "body": "5f6368", "pale": "969b9e", "bands": 0.5, "band_high": 0.035, "cracks": 0.2, "moss": 0.05},
	"forest": {"deep": "4b4d44", "body": "77776a", "pale": "a3a08e", "speck": 0.4, "cracks": 0.7, "moss": 0.3},
	"mossy": {"deep": "3f423a", "body": "686a5e", "pale": "949282", "speck": 0.3, "cracks": 0.6, "moss": 0.8, "cover": "5d6e2a"},
	"snowy": {"deep": "4a4f57", "body": "777c84", "pale": "a9acb0", "speck": 0.8, "cracks": 0.7, "moss": 0.0, "snow": 0.55, "cover": "c3ccd9"},
	"concrete": {"deep": "77756f", "body": "9b9890", "pale": "c0bcb0", "speck": 0.25, "cracks": 0.55, "moss": 0.06, "pits": 0.7, "cover": "7a3f1f"}}
const WOOD := {      # and of the wood, in shaders/timber.gdshader
	"fresh_cut": {"bark": "ffd8b4", "wood": "e6bd84", "heart": "b87a45", "rough": 1.0},
	"mossy_rotten": {"bark": "c0ab94", "wood": "9a7650", "heart": "5e4028", "rough": 1.3, "rot": 1.0},
	"burnt": {"bark": "333333", "wood": "4a3a2e", "heart": "1c1613", "char": 1.0},
	"silver_birch": {"bark": "fffaf0", "wood": "dcab78", "heart": "b8804e", "rough": 0.4, "tex": "birch"},
	"driftwood": {"bark": "ffffff", "wood": "cbc5b8", "heart": "8d867a", "peeled": 1.0},
	"branch_stubs": {"bark": "e0cdba", "wood": "d3a672", "heart": "a06a3e", "rough": 1.2},
	"hollow": {"bark": "d2bca6", "wood": "8d6a49", "heart": "4a3120", "rough": 1.4, "wide": 1.4, "rot": 0.4},
	"split_half": {"bark": "eac4a0", "wood": "e2b273", "heart": "c07f48", "rough": 1.0},
	"old_giant": {"bark": "f0b08a", "wood": "d09a68", "heart": "a25c36", "rough": 2.0, "wide": 2.6},
	"root_ball": {"bark": "d6bca2", "wood": "c99a68", "heart": "8a5a36", "rough": 1.2}}
static var _data := {}
static var _rocks := []          # {id, mesh, far, hull, solids, mat, size, deep}
static var _logs := {}           # look -> what is in the file
static var _mats := {}
static var _on := {}

static func data() -> Dictionary:
	if _data.is_empty(): var d = JSON.parse_string(FileAccess.get_file_as_string(FILE)); _data = d if d is Dictionary else {"rocks": [], "logs": []}; for l in _data.logs: _logs[l.id] = l
	return _data
## Every design that is switched on: on("rocks"), on("logs").
static func on(what: String) -> Array:
	if _on.is_empty(): var d = JSON.parse_string(FileAccess.get_file_as_string(PICKS)); _on = d if d is Dictionary else {}
	var want: Array = _on.get(what, []); return [] if want.is_empty() else data()[what].map(func(x): return x.id).filter(func(x): return x in want)
static func use(rocks_: Array, logs_: Array) -> void: _on = {"rocks": rocks_, "logs": logs_}; MapPacks.forget_shapes()      # for tests and pictures
static func rocks() -> Array:
	if _rocks.is_empty():
		for s in data().rocks:
			var hull := PackedVector3Array(); var solids := []
			for h in s.hulls: var p := RockModel.points(h); hull.append_array(p); solids.append(RockModel._solid(p))
			_rocks.append({"id": s.id, "mesh": _mesh(s.near), "far": _mesh(s.far), "hull": hull, "solid": solids[0], "solids": solids, "look": s.look, "size": s.size, "deep": s.deep})
	return _rocks
static func _mesh(s: Dictionary) -> ArrayMesh:
	var n := PackedVector3Array(); var c := PackedColorArray(); var a := []; a.resize(Mesh.ARRAY_MAX)
	for i in range(0, s.n.size(), 3): n.append(Vector3(s.n[i], s.n[i + 1], s.n[i + 2]).normalized())
	for i in range(0, s.c.size(), 4): c.append(Color(s.c[i], s.c[i + 1], s.c[i + 2], s.c[i + 3]) / 255.0)
	a[Mesh.ARRAY_VERTEX] = RockModel.points(s.v); a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = PackedInt32Array(s.i)
	for k in [["u", Mesh.ARRAY_TEX_UV], ["w", Mesh.ARRAY_TEX_UV2]]:
		if s.has(k[0]): a[k[1]] = _pairs(s[k[0]])
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
static func _pairs(a: Array) -> PackedVector2Array:
	var u := PackedVector2Array()
	for i in range(0, a.size(), 2): u.append(Vector2(a[i], a[i + 1]) * 0.001)
	return u
static func mat(look: String) -> ShaderMaterial:
	if not _mats.has(look):
		var stone: bool = STONE.has(look); var d: Dictionary = STONE[look] if stone else WOOD[look]; var m := ShaderMaterial.new(); m.shader = load("res://shaders/crag.gdshader" if stone else "res://shaders/timber.gdshader")
		if stone: m.set_shader_parameter("stone_t", load("res://tex/stone.png"))
		else: m.set_shader_parameter("bark_t", load("res://tex/%s.png" % d.get("tex", "bark"))); m.set_shader_parameter("moss_t", load("res://tex/stone.png"))
		for k in d: if k != "tex": m.set_shader_parameter(k, _light(Color(d[k])) if d[k] is String else d[k])
		_mats[look] = m
	return _mats[look]

## How much light a colour gives back, matched to what the game's own pictures of stone and bark give under its sun.
static func _light(c: Color) -> Vector3: return Vector3(pow(c.r, 1.3), pow(c.g, 1.3), pow(c.b, 1.3)) * 0.8
static func is_log(look: String) -> bool: return WOOD.has(look)
## A log of any thickness and length. Its ends, stubs and roots keep their shape, only the trunk between them gets longer.
static func log(d: Dictionary, only := "") -> Dictionary:
	data(); var s: Dictionary = _logs[d.look]; var k: float = d.radius / s.r; var half: float = s.l * 0.5 * k; var add: float = d.length * 0.5 - half; var out := {"mesh": null, "pieces": []}; var stretch := func(v: Vector3) -> Vector3: v *= k; v.z += add * clampf(v.z / (half * 0.62), -1.0, 1.0); return v
	if only != "pieces":
		var m := _mesh(s.near); var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for i in v.size(): var z := v[i].z; v[i] = stretch.call(v[i]); u[i].y += (v[i].z - z) / 1.1
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_TEX_UV] = u; out.mesh = ArrayMesh.new(); out.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	if only != "mesh":
		for h in s.hulls:
			var p := RockModel.points(h)
			for i in p.size(): p[i] = stretch.call(p[i])
			out.pieces.append(p)
	return out
