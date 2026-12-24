class_name PlankSign
## A signpost of the map editor that looks like a trail sign: a post with 1 to 4 brown planks. Each plank has its own words, arrows and, if you like, the tag of a trail.
## In a pack: {"k": "sign", "text": "", "planks": [{"text": "Mud Hole", "arrow": "both", "tag": "Tailbone"}], ...}
const MOST := 4
const LETTERS := 40
const ARROWS := [["", "None"], ["left", "Left"], ["right", "Right"], ["both", "Both ways"], ["ahead", "Straight on"]]
const SIZE := Vector2(2.7, 0.53)
const LOW := 1.25
const CREAM := Color(0.93, 0.87, 0.7)
static var _wood := {}
static var _arrow: ArrayMesh

static func fresh(text := "Trail name", arrow := "right") -> Dictionary: return {"text": text, "arrow": arrow, "tag": ""}
static func high(o: Dictionary) -> float: return LOW + SIZE.y * o.planks.size() + 0.12 if o.has("planks") else 2.3
static func mats() -> Dictionary:
	if _wood.is_empty():
		_wood = {"post": TruckModel.mat(Color(0.36, 0.25, 0.15), 0.95), "edge": TruckModel.mat(CREAM, 0.8), "plank": TruckModel.mat(Color(0.17, 0.115, 0.07), 0.9), "arrow": TruckModel.mat(Color(1, 0.96, 0.84), 0.7)}
		_wood.arrow.cull_mode = BaseMaterial3D.CULL_DISABLED; var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in Geometry2D.triangulate_polygon(TrailSigns.ARROW): s.set_normal(Vector3.BACK); s.add_vertex(Vector3(TrailSigns.ARROW[k].x, -TrailSigns.ARROW[k].y, 0))
		_arrow = s.commit()
	return _wood
static func build(o: Dictionary, signs: TrailSigns) -> Node3D:
	mats(); var n := Node3D.new(); var P: Array = o.planks; var W := Craft.new(6); W.splash = 0.4; W.rod("beam", Vector3(0, -0.6, 0), Vector3(0, high(o), 0), 0.08, 9, 0.07, "end"); for i in 3: W.rock("stone", Vector3(cos(i * 2.1) * 0.14, 0.01, sin(i * 2.1) * 0.14), Vector3(0.2, 0.14, 0.17))
	for k in P.size():
		var y := LOW + SIZE.y * (P.size() - k - 0.5); W.box("cream", Vector3(SIZE.x, SIZE.y - 0.024, 0.17), Vector3(0, y, 0), Vector3.ZERO, 0.014); W.box("signdark", Vector3(SIZE.x - 0.06, SIZE.y - 0.084, 0.18), Vector3(0, y, 0), Vector3.ZERO, 0.008)
		for s in [-1.0, 1.0]: for x in [-0.035, 0.035]: W.lathe("steel", [Vector2(0.012, 0), Vector2(0, 0.004)], Vector3(x, y + (SIZE.y * 0.5 - 0.07) * (1.0 if x > 0.0 else -1.0), s * 0.09), Vector3(0, 0, s), 6)
		for s in [1.0, -1.0]:      # both sides say the same, and an arrow points the same way whichever side you see
			var side := Node3D.new(); side.position = Vector3(0, y, 0.096 * s); side.rotation.y = 0.0 if s > 0.0 else PI; n.add_child(side); _face(side, P[k], s, signs)
	W.put(n)
	for x in n.find_children("*", "GeometryInstance3D", true, false): x.visibility_range_end = 220.0
	return n
## Where the parts sit on one side, seen from there: [arrow on the left, tag, middle of the words, room for them, arrow on the right].
static func plan(p: Dictionary, s: float, tagged: bool) -> Dictionary:
	var l: bool = p.arrow == "both" or p.arrow == "ahead" or p.arrow == ("left" if s > 0.0 else "right"); var r: bool = p.arrow == "both" or p.arrow == ("right" if s > 0.0 else "left")
	var a := -SIZE.x * 0.5 + 0.1; var b := SIZE.x * 0.5 - 0.1; var out := {}
	if l: out.left = a + 0.19; a += 0.46
	if r: out.right = b - 0.19; b -= 0.46
	if tagged: out.tag = a + 0.17; a += 0.42
	out.mid = (a + b) * 0.5; out.room = b - a; return out
static func _face(n: Node3D, p: Dictionary, s: float, signs: TrailSigns) -> void:
	var u: int = signs.find(p.tag) if p.tag != "" and signs else -1; var at := plan(p, s, u >= 0)
	for q in ["left", "right"]:
		if at.has(q): var i := MeshInstance3D.new(); i.mesh = _arrow; i.material_override = mats().arrow; i.position = Vector3(at[q], 0, 0); i.scale = Vector3(0.19, 0.19, 1); i.rotation.z = (0.0 if s > 0.0 else PI) if p.arrow == "ahead" else PI * 0.5 if q == "left" else -PI * 0.5; n.add_child(i)
	if u >= 0: var t := signs.plate(u); t.position = Vector3(at.tag, 0, 0.004); n.add_child(t)
	if p.text == "": return
	var w := words(p.text, at.room); var l := Label3D.new(); l.text = w[0]; l.font_size = 64; l.pixel_size = w[1]; l.modulate = Color(1, 0.96, 0.84); l.outline_modulate = l.modulate; l.outline_size = 3; l.line_spacing = -14.0; l.position = Vector3(at.mid, 0, 0.004); n.add_child(l)
## The words on one line, or on two when that makes them bigger, and how big: [text, metres for each dot].
static func words(text: String, room: float) -> Array:
	var f := ThemeDB.fallback_font; var wide := func(t: String) -> float: return maxf(f.get_string_size(t, 0, -1, 64).x, 1.0)
	var best := [text, minf(0.0052, room / wide.call(text))]; var at := text.find(" "); var least := 1e9
	while at > 0:
		var a := text.left(at); var b := text.substr(at + 1); var w := maxf(wide.call(a), wide.call(b)); var z := minf(0.0031, room / w)
		if z > best[1] or w < least and best[0] != text: best = [a + "\n" + b, z]; least = w      # the evenest of them
		at = text.find(" ", at + 1)
	return best
## Of a file from a stranger: [] when something is wrong with it.
static func clean(v, line: Callable) -> Array:
	var out := []
	if not v is Array or v.is_empty() or v.size() > MOST: return []
	for p in v:
		if not p is Dictionary or not ARROWS.any(func(a): return p.get("arrow", "") is String and a[0] == p.get("arrow", "")): return []
		out.append({"text": line.call(p, "text", LETTERS), "arrow": p.get("arrow", ""), "tag": line.call(p, "tag", 24)})
	return out
