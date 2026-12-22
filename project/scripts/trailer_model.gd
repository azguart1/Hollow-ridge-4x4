class_name TrailerModel
## Builds the car trailer out of code, like truck_model.gd. The front is at -z and y = 0 is the middle of the frame.

## Pieces that share a material become one mesh, so a trailer full of bolts and boards is still cheap to draw.
static func merge(n: Node3D) -> void:
	var by := {}
	for c in n.get_children():
		if not (c is MeshInstance3D) or c.has_meta("keep"): continue
		var m: Material = c.mesh.surface_get_material(0)
		if not by.has(m): by[m] = SurfaceTool.new()
		by[m].append_from(c.mesh, 0, c.transform); c.free()
	for m in by:
		by[m].set_material(m); var i := MeshInstance3D.new(); i.mesh = by[m].commit(); n.add_child(i)

static func build(tr) -> Node3D:
	match tr.spec.style:
		"runner", "tiller", "logs", "service": return _light(tr)
	return _flat(tr)

const PAINT := {"runner": Color(0.13, 0.3, 0.2), "tiller": Color(0.78, 0.4, 0.07), "logs": Color(0.32, 0.07, 0.05), "service": Color(0.82, 0.66, 0.1)}
## The trailers that are not a flat deck: they share a frame, a tongue, axles, fenders and lamps, and each gets its own top.
static func _light(tr) -> Node3D:
	var n := Node3D.new(); n.name = "Body"; var W: float = tr.wide; var L: float = tr.long; var T: float = tr.top; var C: Vector3 = tr.coupler; var style: String = tr.spec.style
	var frame := TruckModel.mat(Color(0.075, 0.08, 0.085), 0.45, 0.35); var steel := TruckModel.mat(Color(0.55, 0.56, 0.58), 0.4, 0.75); var dark := TruckModel.mat(Color(0.05, 0.05, 0.055), 0.8); var paint := TruckModel.mat(PAINT[style], 0.5, 0.15)
	var amber := TruckModel.mat(Color(0.95, 0.5, 0.08), 0.3); amber.emission_enabled = true; amber.emission = Color(0.35, 0.13, 0)
	var red := TruckModel.mat(Color(0.6, 0.03, 0.03), 0.3); red.emission_enabled = true; red.emission = Color(0.9, 0.04, 0.02); red.emission_energy_multiplier = 0.4; tr.tail = red
	var wood := TruckModel.mat(Color(0.42, 0.3, 0.19), 0.95); var box := func(size: Vector3, at: Vector3, m: Material, turn := Vector3.ZERO) -> void: TruckModel.box(n, size, at, m, turn)
	var rod := func(from: Vector3, to: Vector3, r: float, m: Material) -> void: TruckModel.rod(n, from, to, r, m)
	# frame, tongue, coupler, chains
	for s in [-1.0, 1.0]:
		box.call(Vector3(0.08, 0.14, L * 2.0), Vector3(s * (W - 0.05), T - 0.12, 0), frame); rod.call(Vector3(s * minf(0.7, W - 0.12), T - 0.14, -L + 0.1), Vector3(s * 0.05, C.y - 0.01, C.z + 0.23), 0.05, frame)
		for k in 4: box.call(Vector3(0.018, 0.04, 0.026), Vector3(s * (0.09 + 0.012 * k), C.y - 0.08 - 0.03 * sin(k * 0.9), C.z + 0.3 - k * 0.055), steel, Vector3(0, 0, PI * 0.5 * (k % 2)))
		box.call(Vector3(0.18, 0.09, 0.03), Vector3(s * (W - 0.14), T - 0.1, L + 0.014), red); box.call(Vector3(0.03, 0.05, 0.09), Vector3(s * (W + 0.005), T - 0.1, -L + 0.14), amber)
	for k in 5: box.call(Vector3(W * 2.0 - 0.1, 0.08, 0.06), Vector3(0, T - 0.12, -L + 0.05 + k * (L * 2.0 - 0.1) / 4.0), frame)
	box.call(Vector3(0.11, 0.1, 0.36), C + Vector3(0, 0, 0.17), steel); box.call(Vector3(0.14, 0.09, 0.16), C + Vector3(0, 0.03, 0.01), steel); box.call(Vector3(0.1, 0.06, absf(C.z) - L), Vector3(0, C.y * 0.6 + (T - 0.14) * 0.4, (C.z - L) * 0.5 + 0.1), frame)
	for z in tr.axles:
		rod.call(Vector3(-tr.side + 0.1, tr.hard - 0.2, z), Vector3(tr.side - 0.1, tr.hard - 0.2, z), 0.045, dark)
		for s in [-1.0, 1.0]:
			for q in [-1.0, 1.0]: rod.call(Vector3(s * (W - 0.1), T - 0.14, z + q * 0.42), Vector3(s * (tr.side - 0.16), tr.hard - 0.2, z), 0.028, steel)      # links and a spring
			rod.call(Vector3(s * (W - 0.02), tr.hard - 0.18, z + 0.1), Vector3(s * (W - 0.04), T + 0.1, z + 0.02), 0.05, paint)
	if not tr.stands:      # a flat topped fender over the wheels
		var F: float = tr.fender(); var y: float = tr.hard + 0.3 + tr.radius - 0.36
		for s in [-1.0, 1.0]:
			var x: float = s * (W + tr.side + 0.14) * 0.5; var fw: float = tr.side + 0.14 - W
			for q in [[Vector3(fw, 0.025, F * 1.25), Vector3(0, y, 0), 0.0], [Vector3(fw, 0.025, F * 0.5), Vector3(0, y - 0.11, F * 0.8), 0.6], [Vector3(fw, 0.025, F * 0.5), Vector3(0, y - 0.11, -F * 0.8), -0.6]]: box.call(q[0], Vector3(x, 0, tr.mid) + q[1], paint, Vector3(q[2], 0, 0))
	match style:
		"runner":      # a small tub with a rail, a spare and a can
			box.call(Vector3(W * 2.0 - 0.06, 0.04, L * 2.0 - 0.06), Vector3(0, T - 0.02, 0), dark)
			for s in [-1.0, 1.0]:
				box.call(Vector3(0.04, 0.46, L * 2.0), Vector3(s * W, T + 0.2, 0), paint); rod.call(Vector3(s * W, T + 0.56, -L), Vector3(s * W, T + 0.56, L), 0.022, frame)
				for z in [-L + 0.03, 0.0, L - 0.03]: rod.call(Vector3(s * W, T + 0.4, z), Vector3(s * W, T + 0.56, z), 0.02, frame)
				box.call(Vector3(0.05, 0.05, L * 2.0), Vector3(s * W, T + 0.43, 0), frame)
			for z in [-L, L]: box.call(Vector3(W * 2.0, 0.46 if z < 0 else 0.4, 0.04), Vector3(0, T + 0.2, z), paint)
			rod.call(Vector3(-W, T + 0.56, -L), Vector3(W, T + 0.56, -L), 0.022, frame); box.call(Vector3(0.3, 0.1, 0.02), Vector3(0, T + 0.22, L + 0.02), steel)
			box.call(Vector3(0.34, 0.44, 0.17), Vector3(-0.28, T + 0.16, -L - 0.16), TruckModel.mat(Color(0.5, 0.1, 0.06), 0.6)); _spare(n, Vector3(0.3, T + 0.24, -L - 0.18), tr.radius * 0.8, dark, steel)
		"tiller":      # a wooden deck in front, an engine, and the seat at the back under a roll bar
			for k in 8: box.call(Vector3(W * 2.0 / 8.0 - 0.014, 0.045, 2.9), Vector3(-W + W * 2.0 / 8.0 * (k + 0.5), T - 0.0225, -L + 1.5), wood)
			for s in [-1.0, 1.0]:
				box.call(Vector3(0.05, 0.12, 2.9), Vector3(s * W, T + 0.04, -L + 1.5), paint)
				for z in [-L + 0.3, -L + 1.5, -L + 2.7]: box.call(Vector3(0.06, 0.2, 0.08), Vector3(s * (W + 0.01), T, z), frame)
				rod.call(Vector3(s * (W - 0.06), T, 0.98), Vector3(s * (W - 0.2), T + 1.5, 1.2), 0.035, paint); rod.call(Vector3(s * (W - 0.2), T + 1.5, 1.2), Vector3(s * (W - 0.06), T, L - 0.05), 0.035, paint); rod.call(Vector3(s * (W - 0.13), T + 0.75, 1.1), Vector3(s * (W - 0.15), T + 0.75, 1.9), 0.025, paint)
			rod.call(Vector3(-W + 0.2, T + 1.5, 1.2), Vector3(W - 0.2, T + 1.5, 1.2), 0.035, paint); box.call(Vector3(W * 2.0 - 0.1, 0.05, L - 0.75), Vector3(0, T - 0.03, (L + 0.75) * 0.5), dark)
			var S: Vector3 = tr.spec.seat; box.call(Vector3(0.5, 0.12, 0.46), S + Vector3(0, 0.02, 0.05), dark); box.call(Vector3(0.5, 0.56, 0.1), S + Vector3(0, 0.34, 0.31), dark, Vector3(-0.14, 0, 0)); box.call(Vector3(0.44, S.y - T, 0.4), Vector3(0, (S.y + T) * 0.5 - 0.02, S.z + 0.05), frame)
			box.call(Vector3(0.62, 0.42, 0.34), Vector3(0, T + 0.2, 0.82), paint); box.call(Vector3(0.4, 0.2, 0.26), Vector3(-0.52, T + 0.12, 1.3), steel); rod.call(Vector3(0.5, T + 0.1, 1.9), Vector3(0.5, T + 0.75, 1.95), 0.035, steel)      # dash, battery box, exhaust
			box.call(Vector3(0.5, 0.36, 0.42), Vector3(0.52, T + 0.17, 1.9), dark); for k in 4: box.call(Vector3(0.52, 0.02, 0.44), Vector3(0.52, T + 0.08 + k * 0.08, 1.9), steel)
			rod.call(Vector3(0, T + 0.4, 0.95), Vector3(0, T + 0.52, 1.08), 0.02, dark)
			for s in [-1.0, 1.0]: box.call(Vector3(0.14, 0.1, 0.05), Vector3(s * 0.4, T + 1.5, 1.15), TruckModel.mat(Color(0.9, 0.9, 0.85), 0.2))
		"logs":      # open spine, bunks and tall stakes
			box.call(Vector3(0.24, 0.16, L * 2.0), Vector3(0, T - 0.12, 0), paint)
			for z in [-L + 0.5, -L * 0.33, L * 0.33, L - 0.5]:
				box.call(Vector3(W * 2.0, 0.12, 0.16), Vector3(0, T - 0.05, z), paint); box.call(Vector3(W * 2.0 - 0.1, 0.012, 0.05), Vector3(0, T + 0.012, z), steel)
				for s in [-1.0, 1.0]: rod.call(Vector3(s * (W - 0.02), T - 0.05, z), Vector3(s * (W + 0.02), T + 1.05, z), 0.045, frame); box.call(Vector3(0.13, 0.05, 0.13), Vector3(s * (W + 0.02), T + 1.06, z), paint)
			for k in 7: rod.call(Vector3(-W + 0.05 + k * (W * 2.0 - 0.1) / 6.0, T, -L + 0.05), Vector3(-W + 0.05 + k * (W * 2.0 - 0.1) / 6.0, T + 0.85, -L + 0.05), 0.02, frame)      # headboard
			for y in [0.1, 0.85]: rod.call(Vector3(-W, T + y, -L + 0.05), Vector3(W, T + y, -L + 0.05), 0.035, paint)
			_spare(n, Vector3(0, T + 0.1, -L - 0.4), tr.radius, dark, steel)
		"service":      # tank in front, tool boxes, a hose and a light
			box.call(Vector3(W * 2.0 - 0.04, 0.04, L * 2.0 - 0.04), Vector3(0, T - 0.02, 0), dark)
			var tank := CylinderMesh.new(); tank.top_radius = 0.52; tank.bottom_radius = 0.52; tank.height = W * 2.0 - 0.16; tank.radial_segments = 24; tank.material = TruckModel.mat(Color(0.75, 0.13, 0.08), 0.35, 0.3); var ti := MeshInstance3D.new(); ti.mesh = tank; ti.rotation.z = PI / 2; ti.position = Vector3(0, T + 0.58, -L + 0.72); n.add_child(ti)
			for x in [-0.55, 0.55]: box.call(Vector3(0.07, 0.5, 0.9), Vector3(x, T + 0.2, -L + 0.72), frame)
			rod.call(Vector3(0, T + 1.08, -L + 0.72), Vector3(0, T + 1.18, -L + 0.72), 0.1, steel)
			for s in [-1.0, 1.0]:
				box.call(Vector3(0.52, 0.85, 1.75), Vector3(s * (W - 0.27), T + 0.44, L - 0.95), paint); box.call(Vector3(0.54, 0.04, 1.79), Vector3(s * (W - 0.27), T + 0.88, L - 0.95), steel)
				for k in 3: box.call(Vector3(0.012, 0.6, 0.5), Vector3(s * (W - 0.005), T + 0.42, L - 1.53 + k * 0.57), steel); box.call(Vector3(0.03, 0.05, 0.12), Vector3(s * (W + 0.005), T + 0.55, L - 1.53 + k * 0.57), dark)
			for k in 5: var t := TorusMesh.new(); t.inner_radius = 0.17; t.outer_radius = 0.23; t.rings = 18; t.ring_segments = 6; t.material = dark; var i := MeshInstance3D.new(); i.mesh = t; i.rotation.z = PI / 2; i.position = Vector3(-0.12 + k * 0.05, T + 0.42, L - 0.35); n.add_child(i)      # hose reel
			rod.call(Vector3(0, T, -0.05), Vector3(0, T + 1.7, -0.05), 0.03, frame); box.call(Vector3(0.5, 0.16, 0.1), Vector3(0, T + 1.75, -0.05), steel); box.call(Vector3(0.44, 0.11, 0.02), Vector3(0, T + 1.75, 0.01), TruckModel.mat(Color(0.95, 0.93, 0.8), 0.2))
	merge(n); return n
static func _spare(n: Node3D, at: Vector3, r: float, dark: Material, steel: Material) -> void:
	for q in [[r, 0.2, dark], [r * 0.55, 0.21, steel]]: var c := CylinderMesh.new(); c.top_radius = q[0]; c.bottom_radius = q[0]; c.height = q[1]; c.radial_segments = 20; c.material = q[2]; var i := MeshInstance3D.new(); i.mesh = c; i.rotation.x = PI / 2; i.position = at; n.add_child(i)
## Somebody in the seat: boots, jeans, jacket, gloves and a helmet, hands on the wheel. 0, 0, 0 is the seat.
static func person() -> Node3D:
	var n := Node3D.new(); var jeans := TruckModel.mat(Color(0.16, 0.22, 0.34), 0.9); var coat := TruckModel.mat(Color(0.5, 0.33, 0.14), 0.9); var boot := TruckModel.mat(Color(0.12, 0.09, 0.07), 0.8); var hat := TruckModel.mat(Color(0.8, 0.8, 0.78), 0.3); var glass := TruckModel.mat(Color(0.05, 0.06, 0.08), 0.1, 0.4)
	TruckModel.box(n, Vector3(0.4, 0.54, 0.25), Vector3(0, 0.4, 0.14), coat, Vector3(-0.1, 0, 0))
	for s in [-1.0, 1.0]:
		TruckModel.rod(n, Vector3(s * 0.11, 0.14, 0.1), Vector3(s * 0.15, 0.2, -0.36), 0.085, jeans); TruckModel.rod(n, Vector3(s * 0.15, 0.2, -0.36), Vector3(s * 0.15, -0.2, -0.46), 0.065, jeans); TruckModel.box(n, Vector3(0.11, 0.09, 0.27), Vector3(s * 0.15, -0.24, -0.52), boot)
		TruckModel.rod(n, Vector3(s * 0.23, 0.6, 0.14), Vector3(s * 0.27, 0.38, -0.1), 0.055, coat); TruckModel.rod(n, Vector3(s * 0.27, 0.38, -0.1), Vector3(s * 0.15, 0.42, -0.36), 0.045, coat)
	var head := SphereMesh.new(); head.radius = 0.155; head.height = 0.31; head.radial_segments = 16; head.rings = 8; head.material = hat; var i := MeshInstance3D.new(); i.mesh = head; i.position = Vector3(0, 0.84, 0.1); n.add_child(i); TruckModel.box(n, Vector3(0.23, 0.11, 0.08), Vector3(0, 0.84, -0.03), glass)
	merge(n); var w := Node3D.new(); w.name = "Wheel"; w.position = Vector3(0, 0.42, -0.38); w.rotation.x = -0.9; n.add_child(w)
	var t := TorusMesh.new(); t.inner_radius = 0.15; t.outer_radius = 0.18; t.rings = 20; t.ring_segments = 6; t.material = glass; var ti := MeshInstance3D.new(); ti.mesh = t; w.add_child(ti); TruckModel.box(w, Vector3(0.32, 0.02, 0.035), Vector3.ZERO, glass)
	return n

static func _flat(tr) -> Node3D:
	var n := Node3D.new(); n.name = "Body"
	var W: float = tr.wide; var L: float = tr.long; var T: float = tr.top; var C: Vector3 = tr.coupler
	var frame := TruckModel.mat(Color(0.075, 0.08, 0.085), 0.45, 0.35); var steel := TruckModel.mat(Color(0.55, 0.56, 0.58), 0.4, 0.75); var dark := TruckModel.mat(Color(0.05, 0.05, 0.055), 0.8)
	var amber := TruckModel.mat(Color(0.95, 0.5, 0.08), 0.3); amber.emission_enabled = true; amber.emission = Color(0.35, 0.13, 0)
	var red := TruckModel.mat(Color(0.6, 0.03, 0.03), 0.3); red.emission_enabled = true; red.emission = Color(0.9, 0.04, 0.02); red.emission_energy_multiplier = 0.4; tr.tail = red
	var white := TruckModel.mat(Color(0.85, 0.85, 0.82), 0.5)
	# deck boards, each a slightly different brown, with bolts over the cross bars
	var woods := []
	for k in 4: woods.append(TruckModel.mat(Color(0.45, 0.32, 0.2).lerp(Color(0.33, 0.25, 0.18), k / 3.0), 0.95))
	var bw := W * 2.0 / 11.0
	for k in 11: TruckModel.box(n, Vector3(bw - 0.014, 0.045, L * 2.0 - 0.14), Vector3(-W + bw * (k + 0.5), T - 0.0225, 0), woods[(k * 7 + 2) % 4])
	for k in 9:
		var z := -L + 0.12 + k * (L * 2.0 - 0.24) / 8.0; TruckModel.box(n, Vector3(W * 2.0, 0.08, 0.07), Vector3(0, T - 0.09, z), frame)
		for j in 5: TruckModel.box(n, Vector3(0.03, 0.008, 0.03), Vector3(-W + bw * (j * 2 + 1.5), T + 0.002, z), steel)
	# frame: side rails, stake pockets, rub rail, front stop
	for s in [-1.0, 1.0]:
		TruckModel.box(n, Vector3(0.07, 0.17, L * 2.0), Vector3(s * (W + 0.005), T - 0.085, 0), frame); TruckModel.box(n, Vector3(0.1, 0.16, L * 2.0 - 0.3), Vector3(s * 0.55, T - 0.16, 0), frame)
		for z in [-0.86 * L, -0.62 * L, -0.39 * L, 0.62 * L, 0.84 * L]: TruckModel.box(n, Vector3(0.05, 0.13, 0.1), Vector3(s * (W + 0.06), T - 0.08, z), frame)
		for z in [-0.73 * L, 0.73 * L]: TruckModel.box(n, Vector3(0.02, 0.045, 1.0), Vector3(s * (W + 0.085), T - 0.06, z), frame)
		for z in [-0.82 * L, -0.32 * L, 0.68 * L]:      # D-rings in the deck
			var t := TorusMesh.new(); t.inner_radius = 0.028; t.outer_radius = 0.044; t.rings = 12; t.ring_segments = 6; t.material = steel; var i := MeshInstance3D.new(); i.mesh = t; i.position = Vector3(s * 0.98, T + 0.012, z); n.add_child(i)
		TruckModel.rod(n, Vector3(s * (W - 0.05), T, -L + 0.04), Vector3(s * (W - 0.05), T + 0.24, -L + 0.04), 0.022, frame)
		# A-frame tongue and safety chains
		TruckModel.rod(n, Vector3(s * minf(0.78, W - 0.2), 0.05, -L + 0.1), Vector3(s * 0.05, C.y - 0.01, C.z + 0.23), 0.055, frame)
		for k in 5: TruckModel.box(n, Vector3(0.018, 0.045, 0.028), Vector3(s * (0.09 + 0.012 * k), -0.03 - 0.035 * sin(k * 0.8), C.z + 0.3 - k * 0.055), steel, Vector3(0, 0, PI * 0.5 * (k % 2)))
		# lamps
		TruckModel.box(n, Vector3(0.2, 0.09, 0.03), Vector3(s * 0.98, T - 0.09, L + 0.012), red); TruckModel.box(n, Vector3(0.03, 0.05, 0.09), Vector3(s * (W + 0.05), T - 0.08, -L + 0.12), amber); TruckModel.box(n, Vector3(0.03, 0.05, 0.09), Vector3(s * (W + 0.05), T - 0.08, L - 0.14), red)
		# drive over fenders with rounded ends
		var c: float = tr.mid; var F: float = tr.fender(); var out: float = tr.side + 0.14; var mid := (W + 0.02 + out) * 0.5; var fw := out - W - 0.02
		for p in [[Vector3(fw, 0.022, F * 2.0 - 0.5), Vector3(0, 0.45, 0), 0.0], [Vector3(fw, 0.022, 0.36), Vector3(0, 0.345, F - 0.13), 0.72], [Vector3(fw, 0.022, 0.36), Vector3(0, 0.345, 0.13 - F), -0.72], [Vector3(fw, 0.18, 0.022), Vector3(0, 0.15, F), 0.0], [Vector3(fw, 0.18, 0.022), Vector3(0, 0.15, -F), 0.0]]:
			TruckModel.box(n, p[0], Vector3(s * mid, 0, c) + p[1], frame, Vector3(p[2], 0, 0))
		TruckModel.box(n, Vector3(0.02, 0.06, F * 2.0 - 0.46), Vector3(s * out, 0.43, c), frame); TruckModel.box(n, Vector3(0.022, 0.25, F * 2.0 - 0.05), Vector3(s * (W + 0.02), 0.32, c), frame); TruckModel.box(n, Vector3(0.012, 0.035, 0.2), Vector3(s * (out + 0.012), 0.43, c), amber)
	TruckModel.rod(n, Vector3(-W + 0.05, T + 0.24, -L + 0.04), Vector3(W - 0.05, T + 0.24, -L + 0.04), 0.022, frame); TruckModel.rod(n, Vector3(-W + 0.05, T + 0.12, -L + 0.04), Vector3(W - 0.05, T + 0.12, -L + 0.04), 0.016, frame)
	TruckModel.box(n, Vector3(W * 2.0, 0.17, 0.07), Vector3(0, T - 0.09, -L), frame); TruckModel.box(n, Vector3(W * 2.0, 0.14, 0.06), Vector3(0, T - 0.1, L - 0.02), frame)
	TruckModel.box(n, Vector3(0.32, 0.16, 0.012), Vector3(0.45, T - 0.09, L + 0.018), white); TruckModel.box(n, Vector3(0.36, 0.045, 0.02), Vector3(0, T - 0.07, L + 0.014), red)
	# tongue: coupler, plug lead, toolbox, spare
	TruckModel.box(n, Vector3(0.11, 0.1, 0.36), C + Vector3(0, 0, 0.17), steel); TruckModel.box(n, Vector3(0.14, 0.09, 0.16), C + Vector3(0, 0.03, 0.01), steel); TruckModel.box(n, Vector3(0.03, 0.05, 0.16), C + Vector3(0, 0.1, 0.11), dark, Vector3(0.35, 0, 0))
	TruckModel.rod(n, C + Vector3(0.07, 0.04, 0.25), C + Vector3(0.13, -0.04, -0.1), 0.011, dark)
	TruckModel.box(n, Vector3(0.78, 0.03, 0.46), Vector3(0, 0.12, -L - 0.26), frame); TruckModel.box(n, Vector3(0.72, 0.28, 0.4), Vector3(0, 0.27, -L - 0.26), steel); TruckModel.box(n, Vector3(0.75, 0.035, 0.43), Vector3(0, 0.42, -L - 0.26), steel); TruckModel.box(n, Vector3(0.08, 0.05, 0.02), Vector3(0, 0.36, -L - 0.47), dark)
	TruckModel.box(n, Vector3(0.09, 0.05, 0.5), Vector3(0, 0.05, C.z + 0.75), frame)
	# axles
	for z in tr.axles: TruckModel.rod(n, Vector3(-tr.side + 0.1, -0.05, z), Vector3(tr.side - 0.1, -0.05, z), 0.04, dark)
	merge(n)
	return n

## The jack at the front and the two legs at the back: a fixed sleeve and an inner tube with a foot that slides.
static func leg(p: Node3D, at: Vector3, crank: bool) -> Node3D:
	var steel := TruckModel.mat(Color(0.6, 0.61, 0.63), 0.4, 0.75); var dark := TruckModel.mat(Color(0.08, 0.08, 0.085), 0.6)
	var up := 0.42 if crank else 0.08
	TruckModel.rod(p, at + Vector3(0, -0.14, 0), at + Vector3(0, up, 0), 0.036, dark)
	if crank: TruckModel.rod(p, at + Vector3(0, up, 0), at + Vector3(0.16, up, 0), 0.012, steel); TruckModel.rod(p, at + Vector3(0.16, up, 0), at + Vector3(0.16, up + 0.12, 0), 0.016, dark)
	var n := Node3D.new(); n.position = at; p.add_child(n)
	TruckModel.rod(n, Vector3.ZERO, Vector3(0, 0.44, 0), 0.026, steel); TruckModel.box(n, Vector3(0.2, 0.02, 0.2), Vector3(0, 0.01, 0), steel)
	merge(n); return n

## One ramp, lying along +z from its hinge, with rungs you can see through.
static func ramp(wide: float, long: float) -> Node3D:
	var n := Node3D.new(); var frame := TruckModel.mat(Color(0.075, 0.08, 0.085), 0.45, 0.35); var grip := TruckModel.mat(Color(0.3, 0.31, 0.32), 0.7, 0.5)
	for x in [-1.0, 0.0, 1.0]: TruckModel.box(n, Vector3(0.045, 0.07, long - 0.02), Vector3(x * (wide * 0.5 - 0.0225), -0.04, long * 0.5), frame)
	for k in 14: TruckModel.box(n, Vector3(wide - 0.02, 0.03, 0.045), Vector3(0, -0.016, 0.07 + k * (long - 0.14) / 13.0), grip, Vector3(PI * 0.25, 0, 0))
	TruckModel.rod(n, Vector3(-wide * 0.5, -0.02, 0), Vector3(wide * 0.5, -0.02, 0), 0.025, frame)
	merge(n); return n

## Ratchet straps, one over each tire. `tires` holds [middle, radius] in the trailer's own space.
static func straps(tires: Array, top: float) -> Node3D:
	var n := Node3D.new(); var web := TruckModel.mat(Color(0.92, 0.5, 0.04), 0.85); web.cull_mode = BaseMaterial3D.CULL_DISABLED; var steel := TruckModel.mat(Color(0.68, 0.69, 0.71), 0.35, 0.8); var dark := TruckModel.mat(Color(0.1, 0.1, 0.1), 0.6)
	for t in tires:
		var c: Vector3 = t[0]; var r: float = t[1] + 0.018; var reach := r + 0.3; var pts := []
		for s in [-1.0, 1.0]:      # from the deck, up to where the strap first touches the tread, then over the top
			var a := Vector2(s * reach, top + 0.02 - c.y); var touch: float = a.angle() + s * acos(clampf(r / a.length(), -1.0, 1.0))
			if s < 0.0: pts.append(a); pts.append(touch)
			else: pts.append(touch); pts.append(a)
		var from: float = fposmod(pts[1], TAU); var to: float = pts[2]; var line: Array = [pts[0]]
		if from < to: from += TAU
		for k in 13: line.append(Vector2.from_angle(lerpf(from, to, k / 12.0)) * r)
		line.append(pts[3])
		for x in [-0.09, 0.09]:
			var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for k in line.size() - 1:
				var p: Vector2 = line[k]; var q: Vector2 = line[k + 1]; var e := (q - p).normalized(); var nr := Vector3(0, -e.x, e.y)
				if nr.dot(Vector3(0, p.y + q.y, p.x + q.x)) < 0.0: nr = -nr
				for v in [[p, -1], [q, -1], [q, 1], [p, -1], [q, 1], [p, 1]]: st.set_normal(nr); st.add_vertex(c + Vector3(x + v[1] * 0.027, v[0].y, v[0].x))
			st.set_material(web); var i := MeshInstance3D.new(); i.mesh = st.commit(); n.add_child(i)
		for s in [-1.0, 1.0]: TruckModel.box(n, Vector3(0.28, 0.02, 0.05), Vector3(c.x, top + 0.016, c.z + s * reach), steel)
		var h: Vector2 = (line[-1] * 0.62 + line[-2] * 0.38); var lean := atan2(line[-1].y - line[-2].y, line[-1].x - line[-2].x)      # the ratchet, on the back run
		TruckModel.box(n, Vector3(0.27, 0.05, 0.15), c + Vector3(0, h.y, h.x), steel, Vector3(-lean, 0, 0)); TruckModel.box(n, Vector3(0.2, 0.025, 0.12), c + Vector3(0, h.y + 0.035, h.x + 0.05), dark, Vector3(-lean, 0, 0))
	merge(n); return n

## The bar and ball under the truck's bumper.
static func ball() -> Node3D:
	var n := Node3D.new(); var steel := TruckModel.mat(Color(0.72, 0.73, 0.75), 0.25, 0.85); var dark := TruckModel.mat(Color(0.07, 0.07, 0.075), 0.6)
	TruckModel.box(n, Vector3(0.07, 0.05, 0.5), Vector3(0, -0.09, -0.2), dark); TruckModel.rod(n, Vector3(0, -0.09, 0), Vector3(0, -0.02, 0), 0.018, steel)
	var s := SphereMesh.new(); s.radius = 0.032; s.height = 0.064; s.radial_segments = 10; s.rings = 5; s.material = steel; var i := MeshInstance3D.new(); i.mesh = s; n.add_child(i)
	merge(n); return n
