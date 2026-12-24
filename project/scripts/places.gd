class_name Places
## Cabins, towers and other things to find.

static func _solid(n: Node3D, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var b := n.get_node_or_null("Solid")
	if b == null:
		b = StaticBody3D.new(); b.name = "Solid"; b.collision_layer = 1; n.add_child(b)
	var s := BoxShape3D.new(); s.size = size; var c := CollisionShape3D.new(); c.shape = s; c.position = pos; c.rotation = rot; b.add_child(c)

static func _wall(n: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> void:
	TruckModel.box(n, size, pos, m, rot); _solid(n, size, pos, rot)

static func make(kind: String) -> Node3D:
	var n := Node3D.new()
	var wood := TruckModel.mat(Color(0.38, 0.27, 0.17), 0.95); var old := TruckModel.mat(Color(0.42, 0.38, 0.32), 0.95); var roof := TruckModel.mat(Color(0.2, 0.24, 0.2), 0.9)
	var metal := TruckModel.mat(Color(0.6, 0.6, 0.58), 0.5, 0.6); var dark := TruckModel.mat(Color(0.04, 0.04, 0.04), 1.0); var red := TruckModel.mat(Color(0.7, 0.18, 0.12), 0.7); var cloth := TruckModel.mat(Color(0.62, 0.5, 0.3), 1.0); var stone := TruckModel.mat(Color(0.48, 0.47, 0.44), 0.95)
	match kind:
		"crate":
			TruckModel.box(n, Vector3(0.9, 0.7, 0.9), Vector3(0, 0.35, 0), TruckModel.mat(Color(0.75, 0.5, 0.2), 0.8))
			for y in [0.08, 0.62]: TruckModel.box(n, Vector3(0.95, 0.09, 0.95), Vector3(0, y, 0), wood)
			TruckModel.rod(n, Vector3(0.4, 0.6, 0.4), Vector3(0.4, 2.6, 0.4), 0.02, metal); TruckModel.box(n, Vector3(0.6, 0.35, 0.02), Vector3(0.7, 2.4, 0.4), red)
		"cabin":
			for k in 7:
				TruckModel.rod(n, Vector3(-3.2, 0.2 + k * 0.36, -2.4), Vector3(3.2, 0.2 + k * 0.36, -2.4), 0.19, wood); TruckModel.rod(n, Vector3(-3.2, 0.2 + k * 0.36, 2.4), Vector3(3.2, 0.2 + k * 0.36, 2.4), 0.19, wood)
				for x in [-3.0, 3.0]: TruckModel.rod(n, Vector3(x, 0.38 + k * 0.36, -2.6), Vector3(x, 0.38 + k * 0.36, 2.6), 0.19, wood)
			_solid(n, Vector3(6.4, 3, 5), Vector3(0, 1.5, 0))
			for s in [-1, 1]: TruckModel.box(n, Vector3(7.2, 0.14, 3.5), Vector3(0, 3.45, s * 1.45), roof, Vector3(s * 0.55, 0, 0))
			for x in [-3.0, 3.0]: TruckModel.box(n, Vector3(0.2, 1.1, 2.6), Vector3(x, 3.0, 0), wood)
			TruckModel.box(n, Vector3(1.0, 1.9, 0.1), Vector3(0.6, 1.0, 2.62), dark); TruckModel.box(n, Vector3(0.9, 0.7, 0.1), Vector3(-1.6, 1.5, 2.62), TruckModel.mat(Color(0.8, 0.65, 0.3), 0.3)); _wall(n, Vector3(0.9, 4.6, 0.9), Vector3(-3.6, 2.2, 0), stone)
		"tower":
			for x in [-2.0, 2.0]:
				for z in [-2.0, 2.0]: TruckModel.rod(n, Vector3(x * 1.4, -1, z * 1.4), Vector3(x, 11, z), 0.16, wood); _solid(n, Vector3(0.5, 6, 0.5), Vector3(x * 1.3, 2, z * 1.3))
			for k in 3:
				for s in [-1.0, 1.0]:
					var a := 2.7 - k * 0.22; var y := 1.0 + k * 3.3
					TruckModel.rod(n, Vector3(-a, y, s * a), Vector3(a * 0.93, y + 3.2, s * a * 0.93), 0.08, wood); TruckModel.rod(n, Vector3(s * a, y, -a), Vector3(s * a * 0.93, y + 3.2, a * 0.93), 0.08, wood)
			TruckModel.box(n, Vector3(5.6, 0.2, 5.6), Vector3(0, 11, 0), wood); TruckModel.box(n, Vector3(4, 1.0, 4), Vector3(0, 11.6, 0), old); TruckModel.box(n, Vector3(3.9, 1.1, 3.9), Vector3(0, 12.6, 0), TruckModel.mat(Color(0.35, 0.45, 0.5), 0.1, 0.4)); TruckModel.box(n, Vector3(5, 0.2, 5), Vector3(0, 13.3, 0), roof)
		"flag":
			TruckModel.rod(n, Vector3(3, 0, 0), Vector3(3, 6, 0), 0.05, metal); TruckModel.box(n, Vector3(1.6, 0.9, 0.03), Vector3(3.8, 5.4, 0), red)
			for k in 9: TruckModel.box(n, Vector3.ONE * (0.75 - k * 0.05), Vector3(3 + sin(k * 2.0) * 0.4 * (1 - k * 0.1), 0.2 + k * 0.16, cos(k * 2.3) * 0.4 * (1 - k * 0.1)), stone, Vector3(k, k * 2, k))
		"mine":
			for x in [-1.8, 1.8]: _wall(n, Vector3(0.4, 3.2, 0.4), Vector3(x, 1.5, 0), wood)
			_wall(n, Vector3(4.6, 0.45, 0.5), Vector3(0, 3.2, 0), wood); TruckModel.box(n, Vector3(3.3, 3.0, 0.1), Vector3(0, 1.5, -0.4), dark); _wall(n, Vector3(8, 4.6, 5), Vector3(0, 1.8, -3.2), stone, Vector3(0.1, 0.1, 0.05))
			for x in [-0.5, 0.5]: TruckModel.box(n, Vector3(0.09, 0.09, 9), Vector3(x, 0.12, 4), metal)
			for k in 8: TruckModel.box(n, Vector3(1.7, 0.1, 0.24), Vector3(0, 0.05, 0.5 + k * 1.1), wood)
			_wall(n, Vector3(1.1, 0.8, 1.7), Vector3(0, 0.8, 5.5), TruckModel.mat(Color(0.35, 0.2, 0.13), 0.9))
		"plane":
			_wall(n, Vector3(1.3, 1.4, 6.5), Vector3(0, 0.8, 0), metal, Vector3(0.12, 0, 0.2)); TruckModel.box(n, Vector3(10, 0.16, 1.5), Vector3(1.0, 1.5, -0.8), red, Vector3(0, 0.1, -0.2)); TruckModel.box(n, Vector3(3.4, 0.1, 0.8), Vector3(0, 1.4, 3.1), red, Vector3(0, 0, 0.25)); TruckModel.box(n, Vector3(0.1, 1.6, 1.0), Vector3(-0.3, 2.0, 3.2), red, Vector3(0, 0, 0.25)); TruckModel.box(n, Vector3(1.0, 0.5, 1.2), Vector3(-0.1, 1.55, -1.7), dark, Vector3(0.2, 0, 0.2))
		"mast":
			for k in 12:
				for a in 3: TruckModel.rod(n, Vector3(cos(a * 2.094), k * 1.8, sin(a * 2.094)) * Vector3(0.7, 1, 0.7), Vector3(cos(a * 2.094 + 2.094), k * 1.8 + 1.8, sin(a * 2.094 + 2.094)) * Vector3(0.7, 1, 0.7), 0.05, red if k % 2 == 0 else metal)
			_wall(n, Vector3(2.4, 2.2, 2), Vector3(3.5, 1.0, 0), old); _solid(n, Vector3(1.4, 8, 1.4), Vector3(0, 4, 0))
		"wagon":
			_wall(n, Vector3(1.6, 0.6, 3.4), Vector3(0, 1.0, 0), old, Vector3(0, 0, 0.12))
			for k in 4: TruckModel.rod(n, Vector3(-0.8, 1.3, -1.4 + k * 0.95), Vector3(0, 2.5, -1.4 + k * 0.95), 0.04, wood); TruckModel.rod(n, Vector3(0.8, 1.3, -1.4 + k * 0.95), Vector3(0, 2.5, -1.4 + k * 0.95), 0.04, wood)
			TruckModel.box(n, Vector3(0.05, 1.2, 1.9), Vector3(-0.45, 1.95, 0.4), cloth, Vector3(0, 0, -0.58))
			for x in [-0.95, 0.95]:
				for z in [-1.2, 1.2]:
					var t := TorusMesh.new(); t.inner_radius = 0.5; t.outer_radius = 0.62; t.material = wood; var i := MeshInstance3D.new(); i.mesh = t; i.rotation.z = PI * 0.5; i.position = Vector3(x, 0.6, z); n.add_child(i)
		"stones":
			for k in 9: _wall(n, Vector3(1.2, 3.4 + sin(k * 3.0), 0.7), Vector3(cos(TAU * k / 9) * 8, 1.3, sin(TAU * k / 9) * 8), stone, Vector3(0.06 * sin(k), -TAU * k / 9 + PI * 0.5, 0.05))
		"bigtree":
			TruckModel.rod(n, Vector3(0, -1, 0), Vector3(0, 16, 0), 1.3, wood); _solid(n, Vector3(2.4, 8, 2.4), Vector3(0, 3, 0))
			for k in 7:
				var c := CylinderMesh.new(); c.top_radius = 0.1; c.bottom_radius = 7.5 - k; c.height = 5.0; c.radial_segments = 11; c.material = TruckModel.mat(Color(0.1, 0.22, 0.11), 1.0); var i := MeshInstance3D.new(); i.mesh = c; i.position.y = 8 + k * 3.0; n.add_child(i)
		"dock":
			for k in 14: TruckModel.box(n, Vector3(2.4, 0.09, 0.85), Vector3(0, 0.1, -k * 0.95), old)
			_solid(n, Vector3(2.4, 0.2, 13), Vector3(0, 0.05, -6.2))
			for k in 4:
				for x in [-1.1, 1.1]: TruckModel.rod(n, Vector3(x, -3, -1 - k * 3.4), Vector3(x, 0.8, -1 - k * 3.4), 0.1, wood)
			TruckModel.box(n, Vector3(1.1, 0.4, 3), Vector3(2.4, -0.5, -9), red)
		"tents":
			for p in [Vector3(-3, 0, 0), Vector3(3, 0, 1.5)]:
				for s in [-1, 1]: TruckModel.box(n, Vector3(0.05, 2.5, 3.2), p + Vector3(s * 0.75, 0.95, 0), cloth, Vector3(0, 0, s * 0.62))
			for k in 6: TruckModel.box(n, Vector3.ONE * 0.35, Vector3(cos(k) * 0.8, 0.1, 4 + sin(k) * 0.8), stone, Vector3(k, k, 0))
			var f := OmniLight3D.new(); f.position = Vector3(0, 0.7, 4); f.light_color = Color(1, 0.55, 0.2); f.light_energy = 3.0; f.omni_range = 9; n.add_child(f)
		"mill":
			for k in 4: _wall(n, Vector3(0.35, 4 - k * 0.7, 0.35), Vector3(-4 + k * 2.7, 1.8 - k * 0.3, -2.5), old, Vector3(0, 0, 0.05 * k))
			TruckModel.box(n, Vector3(9, 0.15, 5), Vector3(0.5, 2.0, 0), roof, Vector3(0.12, 0, -0.33)); var c := CylinderMesh.new(); c.top_radius = 0.9; c.bottom_radius = 0.9; c.height = 0.05; c.material = metal; var i := MeshInstance3D.new(); i.mesh = c; i.rotation.x = PI * 0.5; i.position = Vector3(-3, 1.0, 3.5); n.add_child(i)
			for k in 7: TruckModel.rod(n, Vector3(3, 0.3 + (k / 4) * 0.5, 2.6 + (k % 4) * 0.62 + (k / 4) * 0.3), Vector3(8, 0.3 + (k / 4) * 0.5, 2.6 + (k % 4) * 0.62 + (k / 4) * 0.3), 0.28, wood)
		"garage":
			var wall := TruckModel.mat(Color(0.33, 0.4, 0.36), 0.8)
			_wall(n, Vector3(12, 4.4, 0.3), Vector3(0, 2.1, -16), wall); _wall(n, Vector3(0.3, 4.4, 8), Vector3(-6, 2.1, -12), wall); _wall(n, Vector3(0.3, 4.4, 8), Vector3(6, 2.1, -12), wall); TruckModel.box(n, Vector3(13, 0.25, 9.4), Vector3(0, 4.5, -11.8), roof, Vector3(0.06, 0, 0)); TruckModel.box(n, Vector3(12, 0.7, 0.25), Vector3(0, 4.2, -7.9), wall)
			TruckModel.box(n, Vector3(11.6, 0.06, 7.6), Vector3(0, 0.02, -12), TruckModel.mat(Color(0.45, 0.45, 0.44), 0.9)); TruckModel.box(n, Vector3(4, 0.9, 0.8), Vector3(-3.4, 0.5, -15.2), red); TruckModel.box(n, Vector3(1.6, 1.8, 0.6), Vector3(4.4, 0.9, -15.3), metal)
			var s := Label3D.new(); s.text = "HOLLOW RIDGE GARAGE"; s.font_size = 150; s.pixel_size = 0.005; s.position = Vector3(0, 4.2, -7.74); s.outline_size = 20; s.modulate = Color(1, 0.85, 0.55); n.add_child(s)
			# the fuel pump beside the garage
			var pump := Node3D.new(); pump.name = "Pump"; pump.position = Vector3(8.6, 0, -6.5); n.add_child(pump)
			_wall(pump, Vector3(1.6, 0.5, 1.0), Vector3(0, -0.1, 0), stone); _wall(pump, Vector3(0.8, 1.5, 0.5), Vector3(0, 0.9, 0), red); TruckModel.box(pump, Vector3(0.62, 0.36, 0.04), Vector3(0, 1.3, 0.26), TruckModel.mat(Color(0.93, 0.92, 0.85), 0.4)); TruckModel.box(pump, Vector3(0.84, 0.16, 0.54), Vector3(0, 1.72, 0), metal)
			TruckModel.rod(pump, Vector3(0.42, 1.2, 0), Vector3(0.62, 0.7, 0.1), 0.03, TruckModel.mat(Color(0.05, 0.05, 0.05), 0.8)); TruckModel.rod(pump, Vector3(0.62, 0.7, 0.1), Vector3(0.46, 1.0, 0.12), 0.03, TruckModel.mat(Color(0.05, 0.05, 0.05), 0.8))
			var ps := Label3D.new(); ps.text = "FUEL"; ps.font_size = 72; ps.pixel_size = 0.004; ps.position = Vector3(0, 2.05, 0); ps.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; ps.outline_size = 12; ps.modulate = Color(1, 0.85, 0.55); pump.add_child(ps)
			for x in [-3.0, 3.0]:
				var l := OmniLight3D.new(); l.position = Vector3(x, 3.8, -11); l.omni_range = 11; l.light_energy = 1.6; l.light_color = Color(1, 0.85, 0.6); n.add_child(l)
	return n
