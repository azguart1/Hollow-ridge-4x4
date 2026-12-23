class_name SoftTires
extends Node3D
## Old tires lying in pits. They are soft: a wheel sinks in, the rubber bulges, and it pushes back when the weight comes off.
## Like rocks they never move from their place, so nothing is sent online; every PC squashes what it sees.
## Kinds and stiffness: "tires" in data/obstacle_types.json. Where they lie: "tires" in data/obstacles.json.
## Each one has two bodies: the outside, which only wheels feel (layer 16), and a hard core that also stops a truck's belly (layer 1).

const OUTER := 16
class Tire extends RefCounted:
	var kind: Dictionary
	var at: Transform3D          # its axle is x
	var node: MeshInstance3D
	var key := 0
	var show := 0.0; var speed := 0.0      # how squashed it looks, and how fast that changes: it wobbles after
	var where := Vector3.UP; var way := Vector3.UP
	var want := 0.0
	var solid: Array[StaticBody3D] = []
	## How far a wheel sinks in under this load after dt, metres. Solved ahead of time, so it stays calm at any stiffness.
	func sink(was: float, load: float, normal: Vector3, dt: float) -> float:
		var flat := absf(at.basis.x.normalized().dot(normal)); var most := lerpf(kind.radius * 0.95, kind.width * 0.62, flat * flat)
		var k: float = kind.stiff * lerpf(1.0, 1.25, flat) * (1.0 + 3.0 * (was / most) * (was / most)); var d: float = kind.stiff * kind.get("lazy", 0.05)
		return clampf((was * d / dt + load) / (d / dt + k), 0.0, most)

var o: Obstacles
var kinds: Dictionary
var tires: Array = []
var _active := {}
var _shapes := {}
var _pool: Array[ShaderMaterial] = []
var _cells := {}

func build() -> void:
	kinds = o.types.get("tires", {})
	for id in kinds: kinds[id].id = id; _shapes[id] = [_pieces(kinds[id], 1.0, 1.0), _pieces(kinds[id], 0.8, 0.62), _mesh(kinds[id]), _mat(kinds[id])]
	for d in o.data.get("tires", []):
		if not kinds.has(d[0]): continue
		add(d[0], Transform3D(Basis(Quaternion(d[4], d[5], d[6], d[7]).normalized()), Vector3(d[1], d[2], d[3])))
var _count := 0
## For map packs: take one away, or put it somewhere else.
func remove(t: Tire) -> void:
	_active.erase(t.key); tires.erase(t); _cells[_cell(t.at.origin)].erase(t); t.node.free()
	for b in t.solid: b.free()
func shift(t: Tire, at: Transform3D) -> void:
	_cells[_cell(t.at.origin)].erase(t); t.at = at; t.node.transform = at; var c := _cell(at.origin); o.mark(at.origin, t.kind.radius + 2.2)
	for b in t.solid: b.transform = at
	if not _cells.has(c): _cells[c] = []
	_cells[c].append(t)
func add(id: String, at: Transform3D) -> Tire:
	var t := Tire.new(); t.kind = kinds[id]; t.at = at; t.key = _count; _count += 1; tires.append(t); var s: Array = _shapes[id]
	for k in 2:
		var b := StaticBody3D.new(); b.collision_layer = OUTER if k == 0 else 1; b.collision_mask = 0; b.set_meta("kind", "tire"); b.set_meta("soft", t); b.transform = at
		var pm := PhysicsMaterial.new(); pm.friction = 0.4; b.physics_material_override = pm
		for p in s[k]: var c := CollisionShape3D.new(); c.shape = p; b.add_child(c)
		add_child(b); t.solid.append(b)
	t.node = MeshInstance3D.new(); t.node.mesh = s[2]; t.node.material_override = s[3]; t.node.transform = at; t.node.visibility_range_end = 260.0; add_child(t.node)
	o.mark(at.origin, t.kind.radius + 2.2); var c := _cell(at.origin)
	if not _cells.has(c): _cells[c] = []
	_cells[c].append(t); return t
static func _cell(p: Vector3) -> Vector2i: return Vector2i(floori(p.x / 6.0), floori(p.z / 6.0))
## The ring as eight solid pieces, so a wheel can drop into the hole.
static func _pieces(k: Dictionary, r: float, w: float) -> Array:
	var out := []; var R: float = k.radius * r; var inner: float = k.radius * k.hole * (2.0 - r); var h: float = k.width * 0.5 * w; var n := 10
	for i in n:
		var p := PackedVector3Array()
		for a in [TAU * i / n, TAU * (i + 1) / n]:
			for q in [[inner, h * 0.8], [lerpf(inner, R, 0.45), h], [R * 0.9, h * 0.94], [R, h * 0.66]]:
				for s in [-1.0, 1.0]: p.append(Vector3(q[1] * s, cos(a) * q[0], sin(a) * q[0]))
		var c := ConvexPolygonShape3D.new(); c.points = p; out.append(c)
	return out
static func _mesh(k: Dictionary) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var R: float = k.radius; var inner: float = R * k.hole; var h: float = k.width * 0.5; var n := 40
	var prof := [[inner * 1.12, h * 0.55], [inner, h * 0.72], [inner * 1.04, h * 0.86], [lerpf(inner, R, 0.4), h], [lerpf(inner, R, 0.72), h * 0.98], [R * 0.93, h * 0.93], [R * 0.985, h * 0.8], [R, h * 0.5], [R * 1.004, 0.0], [R, -h * 0.5], [R * 0.985, -h * 0.8], [R * 0.93, -h * 0.93], [lerpf(inner, R, 0.72), -h * 0.98], [lerpf(inner, R, 0.4), -h], [inner * 1.04, -h * 0.86], [inner, -h * 0.72], [inner * 1.12, -h * 0.55]]
	for i in n + 1:
		var a := TAU * i / n
		for j in prof.size(): st.set_uv(Vector2(float(i) / n, float(j) / (prof.size() - 1))); st.set_smooth_group(0); st.add_vertex(Vector3(prof[j][1], cos(a) * prof[j][0], sin(a) * prof[j][0]))
	var m := prof.size()
	for i in n:
		for j in m - 1:
			var a := i * m + j; var b := a + m
			for v in [a, a + 1, b, a + 1, b + 1, b]: st.add_index(v)
	for i in n:      # the dark inside, so nobody looks through the back of the rubber
		var a := i * m; var b := a + m; var e := m - 1
		for v in [a, b, a + e, b, b + e, a + e]: st.add_index(v)
	st.generate_normals(); return st.commit()
static func _mat(k: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/tire.gdshader"); m.set_shader_parameter("dirt_t", load("res://tex/dirt.png")); m.set_shader_parameter("lugs", float(k.lugs)); m.set_shader_parameter("size", Vector2(k.radius, k.width)); m.set_shader_parameter("hole", float(k.hole)); return m

# ---------- how it looks when something stands on it
func press(t: Tire, hit: Vector3, normal: Vector3, deep: float) -> void:
	if not _active.has(t.key):
		_active[t.key] = t; var m: ShaderMaterial = _pool.pop_back() if _pool.size() > 0 else null
		if m == null: m = ShaderMaterial.new(); m.shader = load("res://shaders/tire.gdshader")
		for q in ["dirt_t", "lugs", "size", "hole"]: m.set_shader_parameter(q, _shapes[t.kind.id][3].get_shader_parameter(q))
		t.node.material_override = m
	if deep >= t.want: var inv := t.at.affine_inverse(); t.where = inv * hit; t.way = (inv.basis * normal).normalized(); t.want = deep
func _process(dt: float) -> void:
	if get_tree().paused and not o.main.net.on: return
	for t in [o.main.truck, o.main.net.haul.parked] + o.main.net.ghosts.values():
		if t == null or not is_instance_valid(t) or t.wheels.is_empty(): continue
		for w in t.wheels:
			if t == o.main.truck:
				if w.soft and w.grounded: press(w.soft, w.hit, w.normal, w.give)
			else:      # a friend: only their wheels are known here, so see how far one is inside
				var p: Vector3 = w.node.global_position; var c := _cell(p)
				for q in _cells.get(c, []) + _cells.get(c + Vector2i(1, 0), []) + _cells.get(c + Vector2i(-1, 0), []) + _cells.get(c + Vector2i(0, 1), []) + _cells.get(c + Vector2i(0, -1), []):
					var l: Vector3 = q.at.affine_inverse() * p; var flat: float = absf(q.at.basis.x.y); var d: float = t.radius + (q.kind.width * 0.5 if flat > 0.7 else q.kind.radius) - (absf(l.x) if flat > 0.7 else Vector2(l.y, l.z).length())
					if d > 0.0 and l.length() < q.kind.radius + t.radius: press(q, p + (q.at.origin - p).normalized() * t.radius, (p - q.at.origin).normalized(), minf(d, q.kind.radius * 0.6))
	for k in _active.keys():
		var t: Tire = _active[k]
		for i in 2: t.speed += ((t.want - t.show) * 900.0 - t.speed * 13.0) * minf(dt, 0.04) * 0.5; t.show += t.speed * minf(dt, 0.04) * 0.5
		var m: ShaderMaterial = t.node.material_override; m.set_shader_parameter("press_at", t.where); m.set_shader_parameter("press_way", t.way); m.set_shader_parameter("press", t.show)
		if t.want == 0.0 and absf(t.show) < 0.002 and absf(t.speed) < 0.03: _active.erase(k); t.show = 0.0; t.speed = 0.0; t.node.material_override = _shapes[t.kind.id][3]; _pool.append(m)
		t.want = 0.0
