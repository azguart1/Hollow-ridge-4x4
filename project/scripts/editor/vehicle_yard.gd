class_name VehicleYard
extends Node3D
## The builder's field, a little north of camp: a stand to look at a truck, and next to it a hill, a side slope, rocks, logs and bumps to try it on.
## The field itself is always there, only cleared of trees. The rest is built when the vehicle editor opens and gone when it closes.

const MID := Vector3(36, 0, -70)
const CLEAR := [36.0, -70.0, 27.0]        # obstacles.gd leaves trees, grass and stones out of this circle
const STAND := Vector3(1.0, 0, 17.5)      # from the middle of the field
const TURN := PI                          # it looks away from the field, so the sun is on its nose and the field behind it
const HALF := 25.0
const S := 0.5
## Where each try begins, and which way: [name, x, z, yaw]
const STARTS := [["Start", 0.0, 13.0, 0.0], ["Hill, 20°", -9.2, 11.5, 0.0], ["Steep hill, 33°", -14.6, 11.5, 0.0], ["Side slope, 25°", 0.4, 6.5, 0.0], ["Rocks", 9.6, 9.0, 0.0], ["Logs and bumps", 16.0, 9.0, 0.0]]
var main
var solid := false
var table: Node3D
var _marked := []

## How high the earth is heaped up here, in the field's own measure: x to the right, -z ahead.
static func heap(x: float, z: float) -> float:
	var h := 0.0
	# the hill: an easy way up on its right, a steep one on its left, flat on top, and down the far side
	if x > -21.0 and x < -3.0:
		var up := lerpf(tan(deg_to_rad(33.5)), tan(deg_to_rad(20.0)), smoothstep(-12.6, -11.4, x)); var foot := lerpf(4.0, 7.5, smoothstep(-12.6, -11.4, x)); var a := minf((foot - z) * up, 3.3); a = minf(a, (z + 21.0) * tan(deg_to_rad(24.0)))
		a = minf(a, minf(x + 20.0, -4.2 - x) * 1.1 + 0.0 + 1e-4); h = maxf(h, a)
	# the side slope: it turns up slowly, stays at 25 degrees, and turns flat again
	if x > -3.0 and x < 6.5:
		var k := smoothstep(4.0, -3.5, z) * smoothstep(-21.0, -14.0, z); var a := clampf((x + 2.4) * tan(deg_to_rad(25.0)), 0.0, 9.0) * k; a = minf(a, maxf((6.0 - x) * 1.4, 0.0)); h = maxf(h, a)
	# bumps, one side at a time
	if x > 13.0 and x < 19.0:
		for i in 5: var bz := -9.0 - i * 2.6; var bx := 15.05 if i % 2 == 0 else 16.95; h = maxf(h, 0.42 * exp(-pow((z - bz) / 0.75, 2.0)) * smoothstep(1.15, 0.75, absf(x - bx)))
	return h if h > 0.012 else 0.0
static func ground(world, p: Vector3) -> float: return world.height(p.x, p.z) + heap(p.x - MID.x, p.z - MID.z)
func at(x: float, z: float) -> Vector3: var p := MID + Vector3(x, 0, z); p.y = main.world.height(p.x, p.z) + (heap(x, z) if solid else 0.0); return p
## Where a truck starts: [place, yaw, which way is up]
func start(i: int) -> Array: var s: Array = STARTS[i]; var p := at(s[1], s[2]); return [p, s[3], main.world.normal(p.x, p.z)]

func build(with_heaps: bool) -> void:
	solid = with_heaps; name = "VehicleYard"; _table()
	if not solid: return
	_earth(); _rocks(); _logs(); _signs()
func _exit_tree() -> void:
	if main: for c in _marked: main.obstacles._cells.erase(c)
func _mark(p: Vector3, r: float) -> void:      # wheels feel rocks and logs more finely; see Obstacles.mark
	for x in range(floori((p.x - r) / Obstacles.CELL), floori((p.x + r) / Obstacles.CELL) + 1):
		for z in range(floori((p.z - r) / Obstacles.CELL), floori((p.z + r) / Obstacles.CELL) + 1):
			var c := Vector2i(x, z)
			if not main.obstacles._cells.has(c): main.obstacles._cells[c] = true; _marked.append(c)
static func dirt() -> StandardMaterial3D: return VehicleGlb._kind(Color(0.66, 0.6, 0.53), 0.97, 0.0, load("res://tex/dirt.png"), null, null, false)
func _earth() -> void:
	var n := int(HALF * 2.0 / S); var v := PackedVector3Array(); var nr := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var hs := PackedFloat32Array(); var w: World = main.world
	for z in n + 1:
		for x in n + 1:
			var lx := x * S - HALF; var lz := z * S - HALF; var h := heap(lx, lz); hs.append(h); var g := func(a: float, b: float) -> float: return w.height(MID.x + a, MID.z + b) + heap(a, b)
			v.append(Vector3(MID.x + lx, w.height(MID.x + lx, MID.z + lz) + (h if h > 0.0 else -0.07), MID.z + lz)); nr.append(Vector3(g.call(lx - 0.3, lz) - g.call(lx + 0.3, lz), 0.6, g.call(lx, lz - 0.3) - g.call(lx, lz + 0.3)).normalized()); uv.append(Vector2(MID.x + lx, MID.z + lz) * 0.23)
	for z in n:
		for x in n:
			var a := z * (n + 1) + x
			if hs[a] + hs[a + 1] + hs[a + n + 1] + hs[a + n + 2] > 0.0: ix.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nr; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); m.surface_set_material(0, dirt())
	var i := MeshInstance3D.new(); i.mesh = m; add_child(i); var faces := PackedVector3Array()
	for k in ix: faces.append(v[k])
	var c := ConcavePolygonShape3D.new(); c.backface_collision = true; c.set_faces(faces); var b := StaticBody3D.new(); b.collision_layer = 1; var cs := CollisionShape3D.new(); cs.shape = c; b.add_child(cs); add_child(b)
func _rocks() -> void:
	var shapes := RockModel.all(); var r := RandomNumberGenerator.new(); r.seed = 12; var b: StaticBody3D = main.obstacles._solid_body("rock")
	if shapes.is_empty(): return
	for i in 30:
		var x := 7.6 + (i % 4) * 1.35 + r.randf_range(-0.4, 0.4); var z := 3.5 - (i / 4) * 1.9 + r.randf_range(-0.5, 0.5); var s := r.randf_range(0.4, 0.78) * (0.75 if i < 8 else 1.0); var k := r.randi() % shapes.size(); var p := at(x, z)
		var t := Transform3D(Basis.from_euler(Vector3(r.randf_range(-0.3, 0.3), r.randf() * TAU, r.randf_range(-0.3, 0.3))).scaled_local(Vector3(s, s * 0.72, s)), p - Vector3.UP * s * 0.22)
		var cs := CollisionShape3D.new(); cs.shape = shapes[k].solid; cs.transform = t; b.add_child(cs); var m := MeshInstance3D.new(); m.mesh = shapes[k].mesh; m.material_override = RockModel.mat(); m.transform = t; b.add_child(m); _mark(p, s * 1.2 + 2.6)
	add_child(b)
func _logs() -> void:
	for q in [[4.0, 0.12], [0.6, 0.18], [-3.2, 0.25]]:
		var d := {"radius": q[1], "length": 5.2, "look": "pine", "moss": 0.3, "stubs": 2, "seed": int(q[1] * 100), "taper": 0.9, "ends": ["cut", "cut"]}; var made := LogModel.build(d); var b: StaticBody3D = main.obstacles._solid_body("log"); var p := at(16.0, q[0]); b.transform = Transform3D(Basis(Vector3.UP, PI * 0.5 + q[1] * 0.4 - 0.06), p + Vector3.UP * q[1] * 0.86)
		for c in made.pieces: var s := ConvexPolygonShape3D.new(); s.points = c; var cs := CollisionShape3D.new(); cs.shape = s; b.add_child(cs)
		var i := MeshInstance3D.new(); i.mesh = made.mesh; i.material_override = LogModel.mat("pine"); b.add_child(i); add_child(b); _mark(p, 5.2)
func _signs() -> void:
	var wood := TruckModel.mat(Color(0.36, 0.25, 0.15), 0.95)
	for i in range(1, STARTS.size()):
		var s: Array = STARTS[i]; var p := at(s[1] + 2.1, s[2] - 2.2); var n := Node3D.new(); n.position = p; n.rotation.y = -0.12; add_child(n); TruckModel.rod(n, Vector3(0, -0.4, 0), Vector3(0, 1.25, 0), 0.045, wood); TruckModel.box(n, Vector3(1.35, 0.42, 0.05), Vector3(0, 1.1, 0), wood)
		var l := Label3D.new(); l.text = str(s[0]); l.font_size = 60; l.pixel_size = 0.0029; l.outline_size = 10; l.modulate = Color(1, 0.9, 0.68); l.position = Vector3(0, 1.1, 0.035); n.add_child(l)
## A round steel table the truck turns on.
func _table() -> void:
	table = Node3D.new(); var p := at(STAND.x, STAND.z); table.position = p; add_child(table); var B := VehicleSculpt.new()
	B.lathe("well", [Vector2(3.5, -0.8), Vector2(3.5, 0.08), Vector2(3.42, 0.12)], Vector3.ZERO, Vector3.UP, 56); B.lathe("steel", [Vector2(3.42, 0.12), Vector2(3.32, 0.12)], Vector3.ZERO, Vector3.UP, 56); B.lathe("coat", [Vector2(3.32, 0.12), Vector2(3.32, 0.115), Vector2(0.0, 0.115)], Vector3.ZERO, Vector3.UP, 56)
	for i in 28: var a := TAU * i / 28.0; B.box("amber" if i % 7 == 0 else "steel", Vector3(0.05, 0.006, 0.2), Vector3(cos(a) * 3.12, 0.118, sin(a) * 3.12), Vector3(0, -a + PI * 0.5, 0), 0.001)
	table.add_child(B.node(VehicleKit.mats(Color.WHITE, 0.0, VehicleKit.fresh())))
## Four jack stands, one metre tall: the editor stretches them to fit.
static func jacks() -> Node3D:
	var n := Node3D.new(); var m := VehicleKit.mats(Color.WHITE, 0.0, VehicleKit.fresh())
	for i in 4:
		var B := VehicleSculpt.new(); B.tube("red", [Vector3(0, 0.45, 0), Vector3(0, 0.96, 0)], 0.035, 10); B.box("steel", Vector3(0.14, 0.05, 0.1), Vector3(0, 0.975, 0), Vector3.ZERO, 0.01)
		for k in 4: var a := TAU * (k + 0.5) / 4.0; B.tube("red", [Vector3(0, 0.62, 0), Vector3(cos(a) * 0.17, 0.0, sin(a) * 0.17)], 0.016, 6)
		n.add_child(B.node(m))
	return n
func top() -> Vector3: return table.global_position + Vector3.UP * 0.12
