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
