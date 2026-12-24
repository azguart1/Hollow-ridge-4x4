class_name MapProps
## Buildings and small things for map packs: cabins, fences, barrels. Where the game already has a model (places.gd, job_art.gd) that one is used, the rest is drawn here the same way.
## Each kind is made once and baked into one shape with its colours in it, so all of them share two materials and map_layer.gd can draw many at once. What is solid comes from the same drawing.
## A pack only names a kind, so a kind may get a better look later, but never another name. Front is +z, the ground is y = 0.

## stand: "up" stays upright on a slope and goes into the ground a bit, "lie" follows the slope, "rail" lies along x and the next one can join on. long: how long such a piece is. far: metres it can be seen from.
const KINDS := {
	"cabin": {"name": "Cabin", "group": "build", "stand": "up", "far": 1400.0}, "shed": {"name": "Shed", "group": "build", "stand": "up", "far": 900.0}, "garage": {"name": "Garage", "group": "build", "stand": "up", "far": 1400.0},
	"outhouse": {"name": "Outhouse", "group": "build", "stand": "up", "far": 600.0}, "tower": {"name": "Lookout tower", "group": "build", "stand": "up", "far": 1800.0},
	"fence": {"name": "Rail fence", "group": "fence", "stand": "rail", "long": 4.0, "far": 350.0}, "board_fence": {"name": "Board fence", "group": "fence", "stand": "rail", "long": 3.0, "far": 450.0}, "gate": {"name": "Gate", "group": "fence", "stand": "rail", "long": 4.0, "far": 350.0},
	"block": {"name": "Concrete block", "group": "fence", "stand": "rail", "long": 2.4, "far": 350.0}, "notice": {"name": "Notice board", "group": "fence", "stand": "up", "far": 300.0},
	"tent": {"name": "Tent", "group": "camp", "stand": "lie", "far": 450.0}, "campfire": {"name": "Fire ring", "group": "camp", "stand": "lie", "far": 200.0}, "bench": {"name": "Bench", "group": "camp", "stand": "lie", "far": 220.0},
	"table": {"name": "Picnic table", "group": "camp", "stand": "lie", "far": 260.0}, "woodpile": {"name": "Firewood", "group": "camp", "stand": "lie", "far": 260.0},
	"pump": {"name": "Fuel pump", "group": "yard", "stand": "up", "far": 350.0}, "barrel": {"name": "Barrel", "group": "yard", "stand": "lie", "far": 220.0}, "barrels": {"name": "Barrels", "group": "yard", "stand": "lie", "far": 260.0},
	"tire_stack": {"name": "Tire stack", "group": "yard", "stand": "lie", "far": 260.0}, "crate": {"name": "Crate", "group": "yard", "stand": "lie", "far": 220.0}, "pallets": {"name": "Pallets", "group": "yard", "stand": "lie", "far": 240.0}, "wagon": {"name": "Old wagon", "group": "yard", "stand": "lie", "far": 450.0}}
const GROUPS := [["build", "Buildings"], ["fence", "Fences and boards"], ["camp", "Camp"], ["yard", "Yard"]]
const SMALL := 0.5              # sizes a pack may ask for
const BIG := 2.0
static var _made := {}
static var _mats: Array = []

static func named(t) -> String: return KINDS[t].name if KINDS.has(t) else "Thing"
static func of_group(g: String) -> Array: return KINDS.keys().filter(func(k): return KINDS[k].group == g)
## The two materials all of them share: plain, and metal.
static func mats() -> Array:
	if _mats.is_empty(): for metal in [false, true]: var m := TruckModel.mat(Color.WHITE, 0.5 if metal else 0.92, 0.6 if metal else 0.0); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; _mats.append(m)
	return _mats
## {mesh, solids: [[shape, place], ...], half, mid: the box around what is above the ground}
static func baked(t: String) -> Dictionary:
	if _made.has(t): return _made[t]
	Craft.sharp = true; var n := make(t); Craft.sharp = false; var parts := [[PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()], [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]]; var solids := []; var made := SurfaceTool.new(); made.begin(Mesh.PRIMITIVE_TRIANGLES); _crafted = 0; _walk(n, Transform3D(), parts, solids, made); n.free(); var mesh := ArrayMesh.new()
	if _crafted > 0: made.index(); made.set_material(Craft.mat()); made.commit(mesh)      # what craft.gd built keeps its own material
	for i in 2:
		if parts[i][0].is_empty(): continue
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = parts[i][0]; a[Mesh.ARRAY_NORMAL] = parts[i][1]; a[Mesh.ARRAY_COLOR] = parts[i][2]; a[Mesh.ARRAY_INDEX] = parts[i][3]; mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); mesh.surface_set_material(mesh.get_surface_count() - 1, mats()[i])
	var b := mesh.get_aabb(); var lo := Vector3(b.position.x, 0.0, b.position.z); var size := b.end - lo; _made[t] = {"mesh": mesh, "solids": solids, "half": size * 0.5, "mid": lo + size * 0.5}; return _made[t]
static var _crafted := 0
static func _walk(n: Node3D, at: Transform3D, parts: Array, solids: Array, made: SurfaceTool) -> void:
	if n is CollisionShape3D: solids.append([n.shape, at])
	if n is MeshInstance3D and n.get_active_material(0) == Craft.mat(): made.append_from(n.mesh, 0, at); _crafted += 1
	elif n is MeshInstance3D:
		var m: StandardMaterial3D = n.material_override if n.material_override else n.mesh.surface_get_material(0); var p: Array = parts[int(m.metallic > 0.25)]; var a: Array = n.mesh.surface_get_arrays(0); var from: int = p[0].size(); var turn := at.basis.orthonormalized()
		for v in a[Mesh.ARRAY_VERTEX]: p[0].append(at * v); p[2].append(m.albedo_color)
		for v in a[Mesh.ARRAY_NORMAL]: p[1].append(turn * v)
		for i in a[Mesh.ARRAY_INDEX]: p[3].append(from + i)
	for c in n.get_children(): if c is Node3D: _walk(c, at * c.transform, parts, solids, made)
## One to look at, not solid.
static func look(t: String, s := 1.0) -> Node3D: var n := Node3D.new(); var i := MeshInstance3D.new(); i.mesh = baked(t).mesh; i.scale = Vector3.ONE * s; n.add_child(i); return n
## For warmup.gd: every way these are drawn.
static func sample() -> Node3D:
	var n := look("pump"); var i := MultiMeshInstance3D.new(); i.multimesh = MultiMesh.new(); i.multimesh.transform_format = MultiMesh.TRANSFORM_3D; i.multimesh.mesh = baked("pump").mesh; n.add_child(i); return n

# ---------- how they look
static func _tube(n: Node3D, r: float, tall: float, at: Vector3, m: Material, sides := 12) -> void:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = tall; c.radial_segments = sides; c.rings = 0; c.material = m; var i := MeshInstance3D.new(); i.mesh = c; i.position = at; n.add_child(i)
static func _drum(n: Node3D, at: Vector3, c: Color) -> void:
	var m := TruckModel.mat(c, 0.5, 0.3); _tube(n, 0.29, 0.88, at + Vector3.UP * 0.44, m)
	for y in [0.03, 0.3, 0.58, 0.86]: _tube(n, 0.305, 0.03, at + Vector3.UP * y, TruckModel.mat(c.lightened(0.12), 0.5, 0.3))
	_round(n, 0.3, 0.88, at + Vector3.UP * 0.44)
static func _round(n: Node3D, r: float, tall: float, at: Vector3) -> void: var s := CylinderShape3D.new(); s.radius = r; s.height = tall; var c := CollisionShape3D.new(); c.shape = s; c.position = at; n.add_child(c)
static func make(t: String) -> Node3D:
	var n := Node3D.new(); var wood := TruckModel.mat(Color(0.38, 0.27, 0.17), 0.95); var old := TruckModel.mat(Color(0.42, 0.38, 0.32), 0.95); var pale := TruckModel.mat(Color(0.55, 0.43, 0.28), 0.95); var roof := TruckModel.mat(Color(0.2, 0.24, 0.2), 0.9)
	var dark := TruckModel.mat(Color(0.04, 0.04, 0.04), 1.0); var stone := TruckModel.mat(Color(0.48, 0.47, 0.44), 0.95); var metal := TruckModel.mat(Color(0.6, 0.6, 0.58), 0.5, 0.6); var cloth := TruckModel.mat(Color(0.62, 0.5, 0.3), 1.0); var paper := TruckModel.mat(Color(0.86, 0.84, 0.76), 0.9)
	match t:
		"cabin", "tower": n.free(); return Places.make(t, Callable(), true)
		"wagon":
			n.free(); n = Places.make("wagon", Callable(), true)
		"garage", "pump":      # out of the one at camp
			var camp := Places.make("garage", Callable(), true); var pump: Node3D = camp.get_node("Pump"); camp.remove_child(pump)
			if t == "pump": camp.free(); pump.position = Vector3.ZERO; n.add_child(pump)
			else: pump.free(); camp.position.z = 12.0; n.add_child(camp)
		"shed":
			Places._wall(n, Vector3(3.2, 2.3, 2.5), Vector3(0, 1.1, 0), old)
			for x in [-1.62, 1.62]: for z in [-1.27, 1.27]: TruckModel.box(n, Vector3(0.14, 2.4, 0.14), Vector3(x, 1.15, z), wood)
			for k in 5: for z in [-1.262, 1.262]: TruckModel.box(n, Vector3(0.03, 2.2, 0.02), Vector3(-1.2 + k * 0.6, 1.15, z), wood)
			TruckModel.box(n, Vector3(3.8, 0.12, 3.1), Vector3(0, 2.42, 0), roof, Vector3(0.13, 0, 0)); TruckModel.box(n, Vector3(3.2, 0.4, 0.1), Vector3(0, 2.35, -1.15), old); TruckModel.box(n, Vector3(1.0, 1.85, 0.06), Vector3(-0.5, 0.95, 1.28), wood); TruckModel.box(n, Vector3(0.05, 0.2, 0.05), Vector3(-0.12, 0.95, 1.33), metal); TruckModel.box(n, Vector3(0.6, 0.45, 0.04), Vector3(0.85, 1.45, 1.28), dark)
		"outhouse":
			Places._wall(n, Vector3(1.2, 2.2, 1.2), Vector3(0, 1.05, 0), old); TruckModel.box(n, Vector3(1.5, 0.1, 1.6), Vector3(0, 2.24, 0.03), roof, Vector3(0.16, 0, 0)); TruckModel.box(n, Vector3(0.8, 1.8, 0.05), Vector3(0, 0.95, 0.62), wood); TruckModel.box(n, Vector3(0.18, 0.18, 0.02), Vector3(0, 1.55, 0.65), dark, Vector3(0, 0, PI * 0.25)); TruckModel.box(n, Vector3(0.05, 0.14, 0.05), Vector3(0.3, 0.95, 0.66), metal)
		"fence":
			for x in [-2.0, 2.0]: TruckModel.rod(n, Vector3(x, -0.7, 0), Vector3(x, 1.25, 0), 0.09, wood)
			TruckModel.rod(n, Vector3(0, -0.7, 0.09), Vector3(0, 1.2, 0.09), 0.07, wood)
			for y in [0.42, 0.98]: TruckModel.rod(n, Vector3(-2.0, y, 0), Vector3(2.0, y + 0.03, 0), 0.06, pale)
			Places._solid(n, Vector3(4.0, 1.8, 0.16), Vector3(0, 0.25, 0))
		"board_fence":
			for x in [-1.5, 1.5]: TruckModel.box(n, Vector3(0.12, 2.5, 0.12), Vector3(x, 0.6, -0.06), wood)
			for y in [0.45, 1.4]: TruckModel.box(n, Vector3(3.0, 0.1, 0.06), Vector3(0, y, -0.04), wood)
			for k in 12: TruckModel.box(n, Vector3(0.235, 1.75 + 0.04 * ((k * 5) % 3), 0.035), Vector3(-1.375 + k * 0.25, 0.93, 0.02), old if k % 3 else pale)
			Places._solid(n, Vector3(3.0, 2.4, 0.14), Vector3(0, 0.6, 0))
		"gate":
			for x in [-2.0, 2.0]: TruckModel.box(n, Vector3(0.18, 2.1, 0.18), Vector3(x, 0.4, 0), wood)
			for y in [0.3, 0.58, 0.86, 1.14]: TruckModel.rod(n, Vector3(-1.85, y, 0), Vector3(1.85, y, 0), 0.03, metal)
			for x in [-1.85, 0.0, 1.85]: TruckModel.rod(n, Vector3(x, 0.3, 0), Vector3(x, 1.14, 0), 0.03, metal)
			TruckModel.rod(n, Vector3(-1.85, 0.3, 0.02), Vector3(0, 1.14, 0.02), 0.022, metal); TruckModel.rod(n, Vector3(0, 0.3, 0.02), Vector3(1.85, 1.14, 0.02), 0.022, metal); Places._solid(n, Vector3(4.1, 1.8, 0.16), Vector3(0, 0.3, 0))
		"block": Places._wall(n, Vector3(2.4, 0.4, 0.62), Vector3(0, 0.12, 0), stone); Places._wall(n, Vector3(2.4, 0.6, 0.34), Vector3(0, 0.6, 0), stone); for x in [-0.75, 0.75]: TruckModel.box(n, Vector3(0.3, 0.05, 0.05), Vector3(x, 0.92, 0), metal)
		"notice":
			for x in [-0.9, 0.9]: TruckModel.box(n, Vector3(0.12, 2.9, 0.12), Vector3(x, 0.8, 0), wood)
			TruckModel.box(n, Vector3(1.9, 1.05, 0.07), Vector3(0, 1.45, 0), pale); TruckModel.box(n, Vector3(2.3, 0.07, 0.4), Vector3(0, 2.27, 0.14), roof, Vector3(0.45, 0, 0)); TruckModel.box(n, Vector3(2.3, 0.07, 0.4), Vector3(0, 2.27, -0.14), roof, Vector3(-0.45, 0, 0))
			for q in [[-0.6, 1.55, 0.42, 0.55, 0.03], [-0.08, 1.5, 0.4, 0.5, -0.04], [0.5, 1.6, 0.55, 0.38, 0.02], [0.52, 1.18, 0.4, 0.28, -0.03]]: TruckModel.box(n, Vector3(q[2], q[3], 0.012), Vector3(q[0], q[1], 0.045), paper, Vector3(0, 0, q[4])); TruckModel.box(n, Vector3(q[2] * 0.7, 0.03, 0.006), Vector3(q[0], q[1] + q[3] * 0.25, 0.054), wood, Vector3(0, 0, q[4])); TruckModel.box(n, Vector3(q[2] * 0.7, 0.03, 0.006), Vector3(q[0], q[1], 0.054), old, Vector3(0, 0, q[4]))
			Places._solid(n, Vector3(1.95, 2.9, 0.16), Vector3(0, 0.8, 0))
		"tent":
			for s in [-1, 1]: TruckModel.box(n, Vector3(0.05, 2.4, 3.2), Vector3(s * 0.72, 0.93, 0), cloth, Vector3(0, 0, s * 0.62)); Places._solid(n, Vector3(0.12, 2.4, 3.2), Vector3(s * 0.72, 0.93, 0), Vector3(0, 0, s * 0.62))
			TruckModel.rod(n, Vector3(0, -0.2, 1.62), Vector3(0, 1.98, 1.62), 0.035, wood); TruckModel.rod(n, Vector3(0, -0.2, -1.62), Vector3(0, 1.98, -1.62), 0.035, wood); TruckModel.box(n, Vector3(1.9, 0.04, 3.0), Vector3(0, 0.03, 0), old); TruckModel.box(n, Vector3(0.75, 0.16, 1.9), Vector3(0.05, 0.12, -0.2), TruckModel.mat(Color(0.25, 0.32, 0.4), 1.0))
		"campfire":
			for k in 9: var a := TAU * k / 9.0; TruckModel.box(n, Vector3.ONE * (0.27 + 0.05 * (k % 3)), Vector3(cos(a) * 0.62, 0.07, sin(a) * 0.62), stone, Vector3(k, k * 2.0, 0))
			for k in 4: var a := TAU * k / 4.0 + 0.4; TruckModel.rod(n, Vector3(cos(a) * 0.4, 0.05, sin(a) * 0.4), Vector3(-cos(a) * 0.06, 0.42, -sin(a) * 0.06), 0.05, wood)
			_tube(n, 0.5, 0.04, Vector3(0, 0.02, 0), dark); Places._solid(n, Vector3(1.3, 0.5, 1.3), Vector3(0, 0.0, 0))
		"bench":
			for x in [-0.65, 0.65]: TruckModel.box(n, Vector3(0.1, 0.6, 0.42), Vector3(x, 0.14, 0), wood); TruckModel.box(n, Vector3(0.08, 0.6, 0.07), Vector3(x, 0.68, -0.22), wood, Vector3(-0.15, 0, 0))
			for z in [-0.13, 0.04, 0.21]: TruckModel.box(n, Vector3(1.7, 0.05, 0.15), Vector3(0, 0.46, z - 0.03), pale)
			for y in [0.7, 0.9]: TruckModel.box(n, Vector3(1.7, 0.14, 0.04), Vector3(0, y, -0.2 - (y - 0.7) * 0.15), pale, Vector3(-0.15, 0, 0))
			Places._solid(n, Vector3(1.7, 0.7, 0.5), Vector3(0, 0.14, -0.02)); Places._solid(n, Vector3(1.7, 0.6, 0.1), Vector3(0, 0.7, -0.22))
		"table":
			for z in [-0.28, -0.09, 0.1, 0.29]: TruckModel.box(n, Vector3(2.0, 0.05, 0.17), Vector3(0, 0.76, z), pale)
			for s in [-1.0, 1.0]: TruckModel.box(n, Vector3(2.0, 0.05, 0.28), Vector3(0, 0.45, s * 0.75), pale)
			for x in [-0.7, 0.7]: TruckModel.box(n, Vector3(0.08, 0.09, 1.7), Vector3(x, 0.4, 0), wood); TruckModel.box(n, Vector3(0.08, 1.0, 0.1), Vector3(x, 0.32, 0.38), wood, Vector3(-0.42, 0, 0)); TruckModel.box(n, Vector3(0.08, 1.0, 0.1), Vector3(x, 0.32, -0.38), wood, Vector3(0.42, 0, 0))
			Places._solid(n, Vector3(2.0, 1.0, 0.8), Vector3(0, 0.28, 0)); Places._solid(n, Vector3(2.0, 0.6, 1.75), Vector3(0, 0.17, 0))
		"woodpile":
			for row in 5: for k in 7 - row % 2: var x := -0.9 + k * 0.3 + (row % 2) * 0.15; TruckModel.rod(n, Vector3(x, 0.14 + row * 0.25, -0.4 - 0.03 * ((k * 3 + row) % 3)), Vector3(x, 0.14 + row * 0.25, 0.4 + 0.03 * ((k + row * 2) % 3)), 0.145, pale if (k + row) % 3 == 0 else wood)
			for x in [-1.13, 1.13]: TruckModel.rod(n, Vector3(x, -0.4, 0), Vector3(x, 1.4, 0), 0.05, old)
			Places._solid(n, Vector3(2.3, 1.6, 0.86), Vector3(0, 0.5, 0))
		"barrel": _drum(n, Vector3.ZERO, Color(0.16, 0.3, 0.48))
		"barrels": _drum(n, Vector3(-0.32, 0, 0.1), Color(0.55, 0.2, 0.12)); _drum(n, Vector3(0.33, 0, 0.18), Color(0.16, 0.3, 0.48)); _drum(n, Vector3(0.03, 0, -0.42), Color(0.3, 0.32, 0.3)); _drum(n, Vector3(0.02, 0.89, -0.05), Color(0.62, 0.5, 0.16))
		"tire_stack":
			for k in 4: var c := TorusMesh.new(); c.inner_radius = 0.2; c.outer_radius = 0.42; c.rings = 16; c.ring_segments = 7; c.material = TruckModel.mat(Color(0.075, 0.075, 0.08) if k % 2 else Color(0.1, 0.1, 0.1), 0.95); var i := MeshInstance3D.new(); i.mesh = c; i.scale.y = 1.15; i.position = Vector3(0.035 * sin(k * 2.4), 0.125 + k * 0.235, 0.035 * cos(k * 1.7)); n.add_child(i)
			_round(n, 0.42, 1.0, Vector3(0, 0.48, 0))
		"crate": n.add_child(JobArt.cargo({"look": "crate", "size": Vector3(0.95, 0.85, 0.95), "color": Color(0.6, 0.44, 0.25)})); Places._solid(n, Vector3(0.95, 0.85, 0.95), Vector3(0, 0.425, 0))
		"pallets":
			for k in 5: var p := JobArt.pallet(); p.position = Vector3(0.03 * sin(k * 2.0), k * 0.135, 0.03 * cos(k * 3.0)); p.rotation.y = 0.05 * sin(k * 4.0); n.add_child(p)
			Places._solid(n, Vector3(1.7, 0.67, 1.65), Vector3(0, 0.33, 0))
	return n
