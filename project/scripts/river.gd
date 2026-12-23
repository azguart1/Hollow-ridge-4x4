class_name River
extends Node3D
## All the water: the creek, the fords and the lake. Knows how high the water stands and how fast it runs anywhere,
## pushes trucks and trailers about, and draws it. The shape comes from data/world.json, the numbers from data/wet.json.
## Useful from outside: level_at(pos), depth_at(pos), flow_at(pos), raise(metres), raised.

const CELL := 16.0
var world: World
var rules: Dictionary
var pts: PackedVector3Array = []        # middle of the creek; y is the water's height
var wide: PackedFloat32Array = []       # half its width
var fast: PackedFloat32Array = []       # metres a second
var cells := {}                         # square of the map -> creek pieces near it
var pools := {}                         # square of the map -> muddy pools that touch it: [middle, way, half long, half wide]
var raised := 0.0                       # metres above normal right now
var _want := 0.0
var mats: Array[ShaderMaterial] = []
# the answer of the last _find
var _lv := -999.0; var _dir := Vector3.ZERO

func setup(w: World, r: Dictionary) -> void:
	world = w; rules = r
	for c in w.data.creek:
		pts.append(Vector3(c[0], c[1], c[2])); wide.append(c[3] if c.size() > 3 else 5.0); fast.append(c[4] if c.size() > 4 else 1.0)
	for i in pts.size() - 1:
		var a := pts[i]; var b := pts[i + 1]; var m := maxf(wide[i], wide[i + 1]) + 3.0
		for cx in range(floori((minf(a.x, b.x) - m) / CELL), floori((maxf(a.x, b.x) + m) / CELL) + 1):
			for cz in range(floori((minf(a.z, b.z) - m) / CELL), floori((maxf(a.z, b.z) + m) / CELL) + 1):
				var k := Vector2i(cx, cz)
				if not cells.has(k): cells[k] = PackedInt32Array()
				cells[k].append(i)
	_draw_water(); _posts(); _pools()

# ---------- asking about it
## Works out the water at a spot: height in _lv (-999 for none) and its speed in _dir.
func _find(x: float, z: float) -> void:
	_lv = -999.0; _dir = Vector3.ZERO
	var near = cells.get(Vector2i(floori(x / CELL), floori(z / CELL)))
	if near != null:
		var best := 1e9; var bi := -1; var bt := 0.0
		for i in near:
			var a := pts[i]; var bx := pts[i + 1].x - a.x; var bz := pts[i + 1].z - a.z
			var t := clampf(((x - a.x) * bx + (z - a.z) * bz) / (bx * bx + bz * bz), 0.0, 1.0); var dx := x - a.x - bx * t; var dz := z - a.z - bz * t; var d := dx * dx + dz * dz
			if d < best: best = d; bi = i; bt = t
		if bi >= 0:
			var w := lerpf(wide[bi], wide[bi + 1], bt)
			if best < (w + 2.4) * (w + 2.4):
				_lv = lerpf(pts[bi].y, pts[bi + 1].y, bt); _lv += _lift(_lv)
				var d := pts[bi + 1] - pts[bi]; d.y = 0.0
				_dir = d.normalized() * lerpf(fast[bi], fast[bi + 1], bt) * (1.0 + raised) * clampf(1.15 - sqrt(best) / (w + 2.4), 0.15, 1.0)      # slower at the sides
	for p in pools.get(Vector2i(floori(x / CELL), floori(z / CELL)), []):      # they stand still
		var dx: float = x - p[0].x; var dz: float = z - p[0].z
		if absf(dx * p[1].x + dz * p[1].y) < p[2] and absf(dx * p[1].y - dz * p[1].x) < p[3] and p[0].y > _lv: _lv = p[0].y; _dir = Vector3.ZERO
	if _lv < world.water and world.height(x, z) < world.water: _lv = world.water
## High water fades out where the creek runs into the lake.
func _lift(lv: float) -> float: return raised * clampf((lv - world.water) / 0.6, 0.0, 1.0)
func level_at(p: Vector3) -> float: _find(p.x, p.z); return _lv
## How far under water this spot is. 0 when it is dry.
func depth_at(p: Vector3) -> float: _find(p.x, p.z); return maxf(0.0, _lv - p.y)
func flow_at(p: Vector3) -> Vector3: _find(p.x, p.z); return _dir
## Raise the creek for a "high water" day, 0 to 0.4 m. It comes up slowly. The lake stays.
func raise(metres: float, now := false) -> void:
	_want = clampf(metres, 0.0, rules.most_raise)
	if now: raised = _want; _show_raise()
func _process(dt: float) -> void:
	if raised != _want: raised = move_toward(raised, _want, dt * 0.03); _show_raise()
func _show_raise() -> void:
	for m in mats: m.set_shader_parameter("raised", raised)

# ---------- pushing things
## Lift, drag and current on a truck or trailer, felt at each wheel. Returns how deep the wheels stand, or an empty list when all are dry.
func push(b: RigidBody3D, spots: PackedVector3Array) -> PackedFloat32Array:
	var out := PackedFloat32Array(); var any := false; var share := b.mass / spots.size(); var com := b.global_transform * b.center_of_mass; var f := -b.global_basis.z; var most: float = rules.most
	for s in spots:
		var p := b.global_transform * s; _find(p.x, p.z); var d := minf(_lv - p.y, most)
		if d <= 0.0: out.append(0.0); continue
		any = true; out.append(d)
		var v := b.linear_velocity + b.angular_velocity.cross(p - com) - _dir; var along := f * v.dot(f)
		b.apply_force((Vector3.UP * float(rules.lift) - along * float(rules.drag_along) - (v - along) * float(rules.drag_across)) * d * share, p - b.global_position)
		b.apply_torque(-b.angular_velocity * share * float(rules.spin) * d)
	return out if any else PackedFloat32Array()

# ---------- looks
## Muddy water in the bottom of the tire pits: "pools" in data/world.json, made by tools/sidegen.py.
var murk: ShaderMaterial        # map packs draw their water with it too
func _pools() -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/murk.gdshader"); m.set_shader_parameter("heights", world.height_tex)
	murk = m
	for d in world.data.get("pools", []):
		var c := Vector3(d.pos[0], d.pos[1], d.pos[2]); var w := Vector2(d.way[0], d.way[1]); var p := [c, w, float(d.long) * 0.5, float(d.wide) * 0.5]; var r: float = maxf(p[2], p[3]) + 1.0
		for cx in range(floori((c.x - r) / CELL), floori((c.x + r) / CELL) + 1):
			for cz in range(floori((c.z - r) / CELL), floori((c.z + r) / CELL) + 1):
				var k := Vector2i(cx, cz)
				if not pools.has(k): pools[k] = []
				pools[k].append(p)
		var q := PlaneMesh.new(); q.size = Vector2(d.wide, d.long); q.material = m; var i := MeshInstance3D.new(); i.mesh = q; i.position = c; i.rotation.y = atan2(w.x, w.y); i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.visibility_range_end = 260.0; add_child(i)
func _draw_water() -> void:
	var ht: Texture2D = world.height_tex; var sh: Shader = load("res://shaders/water.gdshader")
	var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("heights", ht)
	var p := PlaneMesh.new(); p.size = Vector2(900, 700); p.subdivide_width = 8; p.subdivide_depth = 6; p.material = m
	var i := MeshInstance3D.new(); i.mesh = p; i.position = Vector3(40, world.water, 95); i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i)
	# the creek is a ribbon a bit wider than the water, so it always ends under the bank and never in the air
	var m2 := m.duplicate(); m2.set_shader_parameter("creek", 1.0); m2.set_shader_parameter("lake", world.water); mats = [m, m2]
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var col := PackedColorArray(); var nr := PackedVector3Array(); var ix := PackedInt32Array(); var s := 0.0; const ACROSS := 8
	for k in pts.size():
		var a := pts[maxi(k - 1, 0)]; var b := pts[mini(k + 1, pts.size() - 1)]; var sd := (b - a).cross(Vector3.UP).normalized(); var fall := clampf((a.y - b.y) / maxf(a.distance_to(b), 0.1) * 1.6, 0.0, 1.0)
		if k > 0: s += pts[k].distance_to(pts[k - 1])
		var tail := minf(1.0, (pts.size() - 1 - k) / 6.0)
		for j in ACROSS + 1:
			var u := (j / float(ACROSS) * 2.0 - 1.0) * (wide[k] + 2.4)
			v.append(pts[k] + sd * u); uv.append(Vector2(u, s)); col.append(Color(clampf(fast[k] / 3.0, 0, 1), fall, tail, absf(u) / (wide[k] + 2.4))); nr.append((b - a).normalized())      # the shader wants the way it flows
			if k > 0 and j > 0: var q := k * (ACROSS + 1) + j; ix.append_array([q, q - 1, q - ACROSS - 1, q - 1, q - ACROSS - 2, q - ACROSS - 1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nr; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); am.surface_set_material(0, m2)
	var c := MeshInstance3D.new(); c.mesh = am; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(c)

## Posts at every ford. Green, yellow and red bands stand for the depth in the middle: what is still above the water tells how deep it is.
func _posts() -> void:
	var green := TruckModel.mat(Color(0.2, 0.5, 0.25), 0.8); var yellow := TruckModel.mat(Color(0.88, 0.68, 0.12), 0.8); var red := TruckModel.mat(Color(0.75, 0.12, 0.08), 0.8); var white := TruckModel.mat(Color(0.9, 0.89, 0.84), 0.8); var wood := TruckModel.mat(Color(0.36, 0.25, 0.15), 0.95)
	for f in world.data.get("fords", []):
		var all := Node3D.new(); var l0: Array = f.lines[0].mid; all.position = Vector3(l0[0], world.height(l0[0], l0[1]), l0[1]); add_child(all)
		for l in f.lines:
			var bed := 1e9; var deep: bool = l.name == "deep"
			for q in l.path:
				if depth_at(Vector3(q[0], world.height(q[0], q[1]), q[1])) > 0.05: bed = minf(bed, world.height(q[0], q[1]))
			for q in l.posts:
				var n := Vector3(q[0], 0, q[1]) - all.position; var g := world.height(q[0], q[1]); var y := bed - all.position.y
				TruckModel.rod(all, n * Vector3(1, 0, 1) + Vector3.UP * (minf(g, bed) - all.position.y - 0.4), n * Vector3(1, 0, 1) + Vector3.UP * y, 0.06, white)
				for b in [[0.0, 0.5, green], [0.5, 0.56, white], [0.56, 1.0, yellow], [1.0, 1.06, white], [1.06, 1.7, red], [1.7, 2.0, white]]: TruckModel.rod(all, n * Vector3(1, 0, 1) + Vector3.UP * (y + b[0]), n * Vector3(1, 0, 1) + Vector3.UP * (y + b[1]), 0.065, b[2])
				TruckModel.box(all, Vector3(0.24, 0.24, 0.24), n * Vector3(1, 0, 1) + Vector3.UP * (y + 2.08), red if deep else green, Vector3(0, 0.6, 0))
			for e in ["start", "end"]:      # a small board on the way in, from both sides
				var a := Vector2(l[e][0], l[e][1]); var d := (Vector2(l.mid[0], l.mid[1]) - a).normalized(); var p := a + Vector2(-d.y, d.x) * 4.2; var at := Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y)), Vector3(p.x, world.height(p.x, p.y), p.y) - all.position)
				var r := TruckModel.rod(all, Vector3(0, -0.5, 0), Vector3(0, 1.5, 0), 0.05, wood); r.transform = at * r.transform; var x := TruckModel.box(all, Vector3(1.25, 0.42, 0.05), Vector3(0, 1.45, 0.03), wood); x.transform = at * x.transform
				var t := Label3D.new(); t.text = "DEEP" if deep else "SHALLOW"; t.font_size = 64; t.pixel_size = 0.0038; t.outline_size = 8; t.modulate = Color(1, 0.55, 0.4) if deep else Color(0.75, 1, 0.7); t.transform = at * Transform3D(Basis.IDENTITY, Vector3(0, 1.45, 0.065)); t.visibility_range_end = 120.0; all.add_child(t)
		_merge(all, 320.0)
## Many small parts become one mesh, so a ford costs a handful of draw calls instead of a hundred.
static func _merge(n: Node3D, seen: float) -> void:
	var by := {}
	for c in n.get_children():
		if not c is MeshInstance3D: continue
		var m: Material = c.mesh.material
		if not by.has(m): by[m] = SurfaceTool.new()
		by[m].append_from(c.mesh, 0, c.transform); c.free()
	var am := ArrayMesh.new()
	for m in by: by[m].set_material(m); by[m].commit(am)
	var i := MeshInstance3D.new(); i.mesh = am; i.visibility_range_end = seen; n.add_child(i)
