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

## Every trailer of a kind shares one mesh in the material of craft.gd. Only the tail lamps are their own, because they brighten when it brakes.
static var _made := {}
static func build(tr) -> Node3D:
	var n := Node3D.new(); n.name = "Body"
	if not _made.has(tr.id):
		var A := Craft.new(4); A.ground = -0.45; A.splash = 0.5; var T := VehicleSculpt.new(); _running_gear(A, T, tr)
		if tr.spec.style in PAINT: _light(A, tr)
		else: _flat(A, tr)
		_made[tr.id] = [A.solid(), T.mesh({}, null)]
	var red := TruckModel.mat(Color(0.6, 0.03, 0.03), 0.3); red.emission_enabled = true; red.emission = Color(0.9, 0.04, 0.02); red.emission_energy_multiplier = 0.4; tr.tail = red
	var i := MeshInstance3D.new(); i.mesh = _made[tr.id][0]; n.add_child(i); var j := MeshInstance3D.new(); j.mesh = _made[tr.id][1]; j.material_override = red; n.add_child(j); return n

const PAINT := {"runner": Color(0.2, 0.36, 0.26), "tiller": Color(0.86, 0.47, 0.12), "logs": Color(0.52, 0.16, 0.12), "service": Color(0.86, 0.7, 0.2)}
## What all six have: rails, cross bars, tongue with coupler, chains and plug, axles on springs, lamps.
static func _running_gear(A: Craft, T: VehicleSculpt, tr) -> void:
	var W: float = tr.wide; var L: float = tr.long; var t: float = tr.top; var C: Vector3 = tr.coupler; var flat: bool = not tr.spec.style in PAINT; var frame := "coat"
	for k in PAINT: Craft.LOOK["trailer_" + k] = [Craft.K_PAINT, PAINT[k], 0.42]
	for s in [-1.0, 1.0]:
		# a rail of folded steel: web, top and bottom lip
		A.box(frame, Vector3(0.05, 0.17 if flat else 0.14, L * 2.0), Vector3(s * (W - 0.01), t - (0.09 if flat else 0.115), 0), Vector3.ZERO, 0.008); A.box(frame, Vector3(0.09, 0.022, L * 2.0), Vector3(s * (W - 0.02), t - (0.165 if flat else 0.18), 0), Vector3.ZERO, 0.005)
		var from := Vector3(s * minf(0.78 if flat else 0.7, W - 0.15), t - 0.14, -L + 0.1); var to := Vector3(s * 0.05, C.y - 0.01, C.z + 0.23); A.beam(frame, from, to, 0.075, 0.1); A.box(frame, Vector3(0.26, 0.012, 0.3), Vector3(s * 0.05, C.y + 0.045, C.z + 0.42), Vector3.ZERO, 0.004)
		# safety chain: real links, with a hook at the end
		for k in 8: var q := k / 7.0; A.within(Transform3D(Basis.from_euler(Vector3(0.0, 0.0, PI * 0.5 * (k % 2))), Vector3(s * (0.1 + 0.02 * sin(q * PI)), C.y - 0.06 - 0.09 * sin(q * PI), C.z + 0.36 - q * 0.34)), func(): A.ring("steel", Vector3.ZERO, Vector3.RIGHT, 0.022, 0.0065, 7, 4))
		var y := t - 0.09; T.box("red", Vector3(0.2, 0.09, 0.03), Vector3(s * (W - 0.15), y, L + 0.02), Vector3.ZERO, 0.01); A.box("coat", Vector3(0.25, 0.125, 0.03), Vector3(s * (W - 0.15), y, L + 0.006), Vector3.ZERO, 0.01); A.box("amber", Vector3(0.025, 0.045, 0.1), Vector3(s * (W + 0.02), y, -L + 0.13), Vector3.ZERO, 0.008); T.box("red", Vector3(0.02, 0.045, 0.1), Vector3(s * (W + 0.02), y, L - 0.14), Vector3.ZERO, 0.007)
		if not tr.stands: A.box("rubber", Vector3(0.24, 0.26, 0.012), Vector3(s * tr.side, tr.hard - 0.06, tr.mid + tr.fender() + 0.03), Vector3(-0.1, 0, 0), 0.004)
	var bars := maxi(5, roundi(L * 2.0 / 0.65)); for k in bars: A.box(frame, Vector3(W * 2.0 - 0.06, 0.08, 0.055), Vector3(0, t - 0.1, -L + 0.06 + k * (L * 2.0 - 0.12) / (bars - 1.0)), Vector3.ZERO, 0.0)
	A.box(frame, Vector3(0.09, 0.075, absf(C.z) - L + 0.05), Vector3(0, C.y * 0.55 + (t - 0.14) * 0.45, (C.z - L) * 0.5 + 0.1), Vector3.ZERO, 0.01)
	# coupler: a cup for the ball, a lever, a pin on a cord; the plug lead
	A.box("steel", Vector3(0.1, 0.075, 0.3), C + Vector3(0, 0.005, 0.2), Vector3.ZERO, 0.014); A.lathe("steel", [Vector2(0.045, -0.035), Vector2(0.06, -0.03), Vector2(0.058, 0.03), Vector2(0.04, 0.055), Vector2(0, 0.06)], C + Vector3(0, 0.012, 0.0), Vector3.UP, 12); A.box("steel", Vector3(0.03, 0.02, 0.17), C + Vector3(0, 0.085, 0.12), Vector3(0.3, 0, 0), 0.006); A.rod("red", C + Vector3(0, 0.1, 0.18), C + Vector3(0, 0.135, 0.29), 0.014, 6); A.rod("steel", C + Vector3(-0.08, 0.03, 0.14), C + Vector3(0.08, 0.03, 0.14), 0.008, 5)
	A.tube("rubber", [C + Vector3(0.09, 0.02, 0.6), C + Vector3(0.12, 0.05, 0.3), C + Vector3(0.14, -0.03, 0.05), C + Vector3(0.12, -0.02, -0.12)], 0.011, 5); A.lathe("coat", [Vector2(0, -0.04), Vector2(0.022, -0.035), Vector2(0.024, 0.02), Vector2(0, 0.03)], C + Vector3(0.12, -0.02, -0.13), Vector3.FORWARD, 8)
	for z: float in tr.axles:
		var h: float = (tr.hard - 0.2) if not flat else -0.05; A.rod("iron", Vector3(-tr.side + 0.1, h, z), Vector3(tr.side - 0.1, h, z), 0.042, 8)
		for s in [-1.0, 1.0]:
			var x: float = s * (minf(W, tr.side) - 0.17); if tr.stands: A.within(Transform3D(Basis(), Vector3(x, h, z)), func(): A.tube("steel", range(25).map(func(i): return Vector3(cos(i * TAU / 6.0) * 0.055, 0.05 + i * 0.0095, sin(i * TAU / 6.0) * 0.055)), 0.009, 4))
			for i in 3: A.sheet("iron", 6, 1, func(u: float, v: float) -> Vector3: var q := (u * 2.0 - 1.0) * (1.0 - i * 0.24); return Vector3(x - 0.025 + v * 0.05, h + 0.055 - i * 0.014 + 0.05 * q * q, z + q * 0.36), 0.012)      # leaf spring
			A.box("iron", Vector3(0.07, 0.03, 0.1), Vector3(x, h - 0.045, z), Vector3.ZERO, 0.006)
	A.box("white", Vector3(0.3, 0.15, 0.01), Vector3(0.42, t - 0.09 if flat else t - 0.12, L + 0.02), Vector3.ZERO, 0.003)
## The trailers that are not a flat deck: each gets its own top.
static func _light(A: Craft, tr) -> void:
	var W: float = tr.wide; var L: float = tr.long; var T: float = tr.top; var style: String = tr.spec.style; var paint := "trailer_" + style; var frame := "coat"
	if not tr.stands:      # a flat topped fender over the wheels
		var F: float = tr.fender(); var y: float = tr.hard + 0.3 + tr.radius - 0.36
		for s in [-1.0, 1.0]:
			var x: float = s * (W + tr.side + 0.14) * 0.5; var fw: float = tr.side + 0.14 - W
			for q in [[F * 1.25, Vector3(0, y, 0), 0.0], [F * 0.5, Vector3(0, y - 0.11, F * 0.8), 0.6], [F * 0.5, Vector3(0, y - 0.11, -F * 0.8), -0.6]]: A.box(paint, Vector3(fw, 0.028, q[0] + 0.02), Vector3(x, 0, tr.mid) + q[1], Vector3(q[2], 0, 0), 0.01); A.box(paint, Vector3(0.022, 0.06, q[0] + 0.02), Vector3(s * (tr.side + 0.135), -0.025, tr.mid) + q[1], Vector3(q[2], 0, 0), 0.008); for k in 3: A.box("steel", Vector3(fw * 0.7, 0.004, 0.012), Vector3(x, 0.0165, tr.mid) + q[1] + Vector3(0, -sin(q[2]), cos(q[2])) * (k - 1) * q[0] * 0.28, Vector3(q[2], 0, 0), 0.0)
	match style:
		"runner":      # a small tub with ribs and a rail, a spare and cans on the tongue
			for k in 7: A.plank("deck", Vector3((W * 2.0 - 0.08) / 7.0 - 0.01, 0.03, L * 2.0 - 0.06), Vector3((k - 3) * (W * 2.0 - 0.08) / 7.0, T - 0.015, 0), Vector3.ZERO, 0.3)
			for s in [-1.0, 1.0]:
				A.box(paint, Vector3(0.035, 0.44, L * 2.0), Vector3(s * W, T + 0.2, 0), Vector3.ZERO, 0.01); for k in 6: A.box(paint, Vector3(0.05, 0.38, 0.06), Vector3(s * (W + 0.012), T + 0.19, -L + 0.12 + k * (L * 2.0 - 0.24) / 5.0), Vector3.ZERO, 0.012)
				A.tube(frame, [Vector3(s * W, T + 0.4, -L + 0.02), Vector3(s * W, T + 0.52, -L + 0.02), Vector3(s * W, T + 0.565, -L + 0.08), Vector3(s * W, T + 0.565, L - 0.08), Vector3(s * W, T + 0.52, L - 0.02), Vector3(s * W, T + 0.4, L - 0.02)], 0.022, 8); A.rod(frame, Vector3(s * W, T + 0.4, 0), Vector3(s * W, T + 0.565, 0), 0.018, 6); A.box(frame, Vector3(0.06, 0.045, L * 2.0), Vector3(s * W, T + 0.43, 0), Vector3.ZERO, 0.012)
				for z in [-0.9, 0.0, 0.9]: A.ring("steel", Vector3(s * (W + 0.045), T + 0.42, z), Vector3(1, 0, 0), 0.028, 0.007, 10, 4)
				A.box("rubber", Vector3(0.02, 0.07, 0.35), Vector3(s * (W + 0.03), T + 0.03, 1.1), Vector3.ZERO, 0.0)
			A.box(paint, Vector3(W * 2.0, 0.44, 0.035), Vector3(0, T + 0.2, -L), Vector3.ZERO, 0.01); A.box(paint, Vector3(W * 2.0 - 0.06, 0.38, 0.04), Vector3(0, T + 0.19, L), Vector3.ZERO, 0.012); A.box(paint, Vector3(W * 1.5, 0.22, 0.02), Vector3(0, T + 0.19, L + 0.022), Vector3.ZERO, 0.01)
			A.rod(frame, Vector3(-W, T + 0.565, -L + 0.05), Vector3(W, T + 0.565, -L + 0.05), 0.022, 8); for s in [-1.0, 1.0]: A.box("steel", Vector3(0.05, 0.1, 0.03), Vector3(s * (W - 0.1), T + 0.33, L + 0.03), Vector3.ZERO, 0.008); A.tube("steel", [Vector3(s * (W - 0.02), T + 0.36, L + 0.03), Vector3(s * (W - 0.02), T + 0.18, L + 0.05), Vector3(s * (W - 0.02), T + 0.02, L + 0.02)], 0.008, 4)
			for q in [[-0.44, "red"], [-0.2, "yellow"]]: A.box(q[1], Vector3(0.2, 0.36, 0.17), Vector3(q[0], T + 0.12, -L - 0.17), Vector3.ZERO, 0.025); A.box(q[1], Vector3(0.12, 0.05, 0.05), Vector3(q[0], T + 0.325, -L - 0.17), Vector3.ZERO, 0.012); A.box("coat", Vector3(0.21, 0.03, 0.18), Vector3(q[0], T + 0.16, -L - 0.17), Vector3.ZERO, 0.004)
			A.box(frame, Vector3(0.9, 0.03, 0.26), Vector3(0, T - 0.07, -L - 0.17), Vector3.ZERO, 0.006); _spare(A, Vector3(0.3, T + 0.26, -L - 0.17), tr.radius * 0.8)
		"tiller":      # a wooden deck in front, an engine, and the seat at the back under a roll bar
			for k in 8: A.plank("deck", Vector3(W * 2.0 / 8.0 - 0.014, 0.045, 2.9), Vector3(-W + W * 2.0 / 8.0 * (k + 0.5), T - 0.0225, -L + 1.5), Vector3.ZERO, 0.3)
			for s in [-1.0, 1.0]:
				A.box(paint, Vector3(0.045, 0.12, 2.9), Vector3(s * W, T + 0.04, -L + 1.5), Vector3.ZERO, 0.014); for z in [-L + 0.3, -L + 1.1, -L + 1.9, -L + 2.7]: A.box(frame, Vector3(0.05, 0.2, 0.09), Vector3(s * (W + 0.015), T, z), Vector3.ZERO, 0.012); A.box("steel", Vector3(0.012, 0.025, 0.025), Vector3(s * (W + 0.042), T + 0.05, z), Vector3.ZERO, 0.0)
				A.tube(paint, [Vector3(s * (W - 0.06), T, 0.98), Vector3(s * (W - 0.18), T + 1.36, 1.17), Vector3(s * (W - 0.24), T + 1.47, 1.22), Vector3(s * (W - 0.24), T + 1.47, 1.45), Vector3(s * (W - 0.18), T + 1.36, 1.55), Vector3(s * (W - 0.06), T, L - 0.05)], 0.036, 8); A.rod(paint, Vector3(s * (W - 0.13), T + 0.75, 1.1), Vector3(s * (W - 0.125), T + 0.75, 1.84), 0.025, 6)
				A.lathe(frame, [Vector2(0, 0.05), Vector2(0.06, 0.045), Vector2(0.085, -0.03), Vector2(0.09, -0.05), Vector2(0.075, -0.05)], Vector3(s * 0.4, T + 1.44, 1.13), Vector3.BACK, 12); A.lathe("lamp", [Vector2(0.076, -0.045), Vector2(0, -0.055)], Vector3(s * 0.4, T + 1.44, 1.13), Vector3.BACK, 12)
			A.rod(paint, Vector3(-W + 0.24, T + 1.47, 1.22), Vector3(W - 0.24, T + 1.47, 1.22), 0.036, 8); A.rod(paint, Vector3(-W + 0.24, T + 1.47, 1.45), Vector3(W - 0.24, T + 1.47, 1.45), 0.03, 8); A.box("coat", Vector3(W * 2.0 - 0.1, 0.05, L - 0.75), Vector3(0, T - 0.03, (L + 0.75) * 0.5), Vector3.ZERO, 0.0); for k in 9: A.box("steel", Vector3(W * 1.8, 0.006, 0.015), Vector3(0, T - 0.003, 0.86 + k * 0.15), Vector3.ZERO, 0.0)
			var S: Vector3 = tr.spec.seat; A.box("black", Vector3(0.5, 0.13, 0.46), S + Vector3(0, 0.02, 0.05), Vector3(0.05, 0, 0), 0.045); A.box("black", Vector3(0.5, 0.56, 0.11), S + Vector3(0, 0.34, 0.31), Vector3(-0.14, 0, 0), 0.045); A.box(paint, Vector3(0.36, 0.4, 0.012), S + Vector3(0, 0.35, 0.252), Vector3(-0.14, 0, 0), 0.004); A.box(frame, Vector3(0.44, S.y - T, 0.4), Vector3(0, (S.y + T) * 0.5 - 0.02, S.z + 0.05)); for s in [-1.0, 1.0]: A.box("orange", Vector3(0.05, 0.4, 0.012), S + Vector3(s * 0.13, 0.36, 0.24), Vector3(-0.14, 0, 0), 0.0)
			# dash with dials, battery, engine with fins, tank, exhaust
			A.box(paint, Vector3(0.62, 0.42, 0.34), Vector3(0, T + 0.2, 0.82), Vector3.ZERO, 0.04); A.box("coat", Vector3(0.5, 0.16, 0.02), Vector3(0, T + 0.3, 0.995), Vector3(-0.2, 0, 0), 0.006); for x in [-0.14, 0.0, 0.14]: A.lathe("cream_plain", [Vector2(0.05, 0), Vector2(0.048, 0.012), Vector2(0, 0.012)], Vector3(x, T + 0.305, 1.0), Vector3(0, 0.2, 1), 12)
			A.box("coat", Vector3(0.4, 0.22, 0.26), Vector3(-0.52, T + 0.12, 1.3), Vector3.ZERO, 0.02); for x in [-0.62, -0.42]: A.lathe("red" if x < -0.5 else "steel", [Vector2(0.025, 0), Vector2(0.02, 0.03), Vector2(0, 0.03)], Vector3(x, T + 0.23, 1.3), Vector3.UP, 8)
			A.box("iron", Vector3(0.46, 0.2, 0.4), Vector3(0.52, T + 0.1, 1.9), Vector3.ZERO, 0.02); for k in 6: A.box("steel", Vector3(0.44, 0.012, 0.36), Vector3(0.52, T + 0.22 + k * 0.026, 1.9), Vector3.ZERO, 0.0)
			A.box("red", Vector3(0.4, 0.13, 0.34), Vector3(0.5, T + 0.45, 1.88), Vector3.ZERO, 0.045); A.lathe("coat", [Vector2(0.04, 0), Vector2(0.04, 0.025), Vector2(0, 0.03)], Vector3(0.42, T + 0.515, 1.88), Vector3.UP, 10); A.lathe("steel", [Vector2(0.14, -0.03), Vector2(0.15, 0.0), Vector2(0.1, 0.05), Vector2(0, 0.05)], Vector3(0.52, T + 0.2, 1.68), Vector3.FORWARD, 14)
			A.tube("rust", [Vector3(0.74, T + 0.2, 1.95), Vector3(0.79, T + 0.24, 1.97), Vector3(0.79, T + 0.75, 1.99), Vector3(0.8, T + 0.84, 2.05)], 0.034, 8); A.rod("coat", Vector3(0, T + 0.4, 0.95), Vector3(0, T + 0.52, 1.08), 0.02, 6)
		"logs":      # open spine, bunks and tall stakes
			A.box(paint, Vector3(0.05, 0.2, L * 2.0), Vector3(0, T - 0.13, 0), Vector3.ZERO, 0.01); for y in [-0.035, -0.225]: A.box(paint, Vector3(0.24, 0.028, L * 2.0), Vector3(0, T + y, 0), Vector3.ZERO, 0.008)
			for z in [-L + 0.5, -L * 0.33, L * 0.33, L - 0.5]:
				A.box(paint, Vector3(W * 2.0, 0.11, 0.17), Vector3(0, T - 0.055, z), Vector3.ZERO, 0.014); for k in 9: A.box("steel", Vector3(0.05, 0.035, 0.05), Vector3((k - 4) * W * 0.21, T + 0.002, z), Vector3(0, 0, PI * 0.25), 0.0)
				for s in [-1.0, 1.0]:
					A.box(frame, Vector3(0.075, 1.1, 0.09), Vector3(s * W, T + 0.5, z), Vector3(0, 0, s * -0.036), 0.012); A.beam(paint, Vector3(s * (W - 0.02), T + 0.34, z), Vector3(s * (W - 0.28), T, z), 0.03, 0.05); A.box("yellow", Vector3(0.095, 0.12, 0.11), Vector3(s * (W + 0.018), T + 1.0, z), Vector3(0, 0, s * -0.036), 0.012); for k in 5: A.ring("steel", Vector3(s * (W + 0.05), T + 0.92 - k * 0.045, z), Vector3(1.0 if k % 2 == 0 else 0.0, 0, 1.0 if k % 2 else 0.0), 0.02, 0.006, 7, 4)
			for k in 7: A.box(frame, Vector3(0.05, 0.85, 0.035), Vector3(-W + 0.06 + k * (W * 2.0 - 0.12) / 6.0, T + 0.45, -L + 0.05), Vector3.ZERO, 0.0)      # headboard
			for y in [0.06, 0.88]: A.box(paint, Vector3(W * 2.0, 0.08, 0.07), Vector3(0, T + y, -L + 0.05), Vector3.ZERO, 0.014)
			A.box(paint, Vector3(0.7, 0.2, 0.012), Vector3(0, T + 0.55, -L + 0.02), Vector3.ZERO, 0.0); _spare(A, Vector3(0, T + 0.1, -L - 0.4), tr.radius); for s in [-1.0, 1.0]: for k in 4: A.ring("rust", Vector3(s * (0.36 + 0.0 * k), T + 0.32 - k * 0.06, -L - 0.06), Vector3(1.0 if k % 2 == 0 else 0.0, 0, 1.0 if k % 2 else 0.0), 0.03, 0.009, 7, 4)
		"service":      # tank in front, tool boxes, a hose and a light
			A.box("coat", Vector3(W * 2.0 - 0.04, 0.04, L * 2.0 - 0.04), Vector3(0, T - 0.02, 0), Vector3.ZERO, 0.0); for k in 10: A.box("steel", Vector3(W * 1.8, 0.006, 0.015), Vector3(0, T + 0.002, -0.1 + k * 0.18), Vector3.ZERO, 0.0)
			var h := W - 0.08; var c := Vector3(0, T + 0.58, -L + 0.72); A.lathe("red", [Vector2(0, -h), Vector2(0.4, -h + 0.02), Vector2(0.49, -h + 0.07), Vector2(0.52, -h + 0.16), Vector2(0.52, h - 0.16), Vector2(0.49, h - 0.07), Vector2(0.4, h - 0.02), Vector2(0, h)], c, Vector3.RIGHT, 24)
			for x in [-0.55, 0.55]: A.lathe("cream", [Vector2(0.527, -0.05), Vector2(0.532, 0.05)], c + Vector3(x * 0.55, 0, 0), Vector3.RIGHT, 24); A.box(frame, Vector3(0.09, 0.3, 0.86), Vector3(x, T + 0.13, -L + 0.72), Vector3.ZERO, 0.012); A.ring("steel", c + Vector3(x, 0, 0), Vector3.RIGHT, 0.53, 0.014, 24, 4)
			A.lathe("steel", [Vector2(0.11, -0.03), Vector2(0.11, 0.05), Vector2(0.14, 0.06), Vector2(0.14, 0.09), Vector2(0, 0.1)], c + Vector3(0, 0.52, 0), Vector3.UP, 14); A.tube("steel", [c + Vector3(-0.5, 0.52, -0.1), c + Vector3(-0.5, 0.62, -0.1), c + Vector3(0.5, 0.62, -0.1), c + Vector3(0.5, 0.52, -0.1)], 0.014, 6); A.box("yellow", Vector3(0.24, 0.24, 0.01), c + Vector3(0.0, 0.0, -0.523), Vector3(0, 0, PI * 0.25), 0.0); A.box("black", Vector3(0.05, 0.13, 0.012), c + Vector3(0, 0.015, -0.526), Vector3.ZERO, 0.0)
			for s in [-1.0, 1.0]:
				A.box(paint, Vector3(0.5, 0.83, 1.75), Vector3(s * (W - 0.27), T + 0.44, L - 0.95), Vector3.ZERO, 0.02); A.box(paint, Vector3(0.56, 0.05, 1.8), Vector3(s * (W - 0.27), T + 0.88, L - 0.95), Vector3.ZERO, 0.015)
				for k in 3: var z := L - 1.53 + k * 0.57; A.box(paint, Vector3(0.025, 0.66, 0.52), Vector3(s * (W - 0.015), T + 0.44, z), Vector3.ZERO, 0.01); A.box("steel", Vector3(0.02, 0.09, 0.15), Vector3(s * (W + 0.003), T + 0.6, z), Vector3.ZERO, 0.005); A.box("coat", Vector3(0.02, 0.025, 0.1), Vector3(s * (W + 0.015), T + 0.6, z), Vector3.ZERO, 0.005); for q in [0.24, 0.66]: A.rod("steel", Vector3(s * (W + 0.0), T + q - 0.04, z - 0.26), Vector3(s * (W + 0.0), T + q + 0.04, z - 0.26), 0.012, 5)
				A.box("coat", Vector3(0.44, 0.1, 0.3), Vector3(s * (W - 0.27), T + 0.96, L - 1.5), Vector3.ZERO, 0.02)
			A.lathe("coat", [Vector2(0, -0.13), Vector2(0.27, -0.13), Vector2(0.27, -0.11), Vector2(0.11, -0.1), Vector2(0.11, 0.1), Vector2(0.27, 0.11), Vector2(0.27, 0.13), Vector2(0, 0.13)], Vector3(0, T + 0.42, L - 0.35), Vector3.RIGHT, 18); for k in 5: A.ring("rubber", Vector3(-0.08 + k * 0.04, T + 0.42, L - 0.35), Vector3.RIGHT, 0.2, 0.026, 18, 6)
			A.box(frame, Vector3(0.34, 0.16, 0.2), Vector3(0, T + 0.08, L - 0.35)); A.tube("rubber", [Vector3(0.1, T + 0.24, L - 0.22), Vector3(0.16, T + 0.12, L - 0.1), Vector3(0.24, T + 0.3, L - 0.06)], 0.022, 6); A.box("red", Vector3(0.05, 0.16, 0.06), Vector3(0.25, T + 0.36, L - 0.06), Vector3(0.3, 0, 0), 0.012)
			A.rod(frame, Vector3(0, T, -0.05), Vector3(0, T + 1.72, -0.05), 0.03, 8); A.box("yellow", Vector3(0.58, 0.05, 0.05), Vector3(0, T + 1.72, -0.05)); for x in [-0.18, 0.18]: A.box("coat", Vector3(0.3, 0.2, 0.09), Vector3(x, T + 1.85, -0.05), Vector3(0.2, 0, 0), 0.02); A.box("lamp", Vector3(0.25, 0.15, 0.015), Vector3(x, T + 1.84, 0.0), Vector3(0.2, 0, 0), 0.0)
static func _spare(A: Craft, at: Vector3, r: float) -> void:
	A.lathe("rubber", [Vector2(r * 0.56, -0.08), Vector2(r * 0.8, -0.105), Vector2(r * 0.97, -0.085), Vector2(r, -0.05), Vector2(r, 0.05), Vector2(r * 0.97, 0.085), Vector2(r * 0.8, 0.105), Vector2(r * 0.56, 0.08)], at, Vector3.BACK, 22); A.lathe("steel", [Vector2(r * 0.58, -0.085), Vector2(r * 0.54, -0.06), Vector2(r * 0.3, -0.03), Vector2(r * 0.16, -0.05), Vector2(0, -0.05)], at, Vector3.BACK, 18); A.lathe("steel", [Vector2(r * 0.58, 0.085), Vector2(r * 0.54, 0.06), Vector2(0, 0.03)], at, Vector3.BACK, 18); for k in 6: var a := TAU * k / 6.0; A.lathe("dark", [Vector2(r * 0.07, 0), Vector2(0, 0.002)], at + Vector3(cos(a) * r * 0.4, sin(a) * r * 0.4, -0.05), Vector3.FORWARD, 8)
	A.rod("coat", at - Vector3(0, 0, 0.09), at + Vector3(0, 0, 0.1), 0.02, 6); A.box("coat", Vector3(0.07, at.y + 0.12, 0.05), Vector3(at.x, (at.y - 0.12) * 0.5, at.z + 0.1), Vector3.ZERO, 0.0)
## Somebody in the seat: boots, jeans, jacket, gloves and a helmet, hands on the wheel. 0, 0, 0 is the seat.
static func person() -> Node3D:
	var n := Node3D.new(); Craft.LOOK.merge({"jeans": [Craft.K_CLOTH, Color(0.27, 0.35, 0.49), 0.5], "jacket": [Craft.K_CLOTH, Color(0.62, 0.43, 0.21), 0.4], "boot": [Craft.K_PLAIN, Color(0.2, 0.15, 0.11), 0.0], "helmet": [Craft.K_PAINT, Color(0.78, 0.77, 0.73), 0.1]})
	_one("person", n, func(A: Craft):
		A.within(Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.1), Vector3(0, 0.38, 0.14)), func(): A.loft("jacket", [[-0.3, 0, 0, 0.13, 0.08], [-0.25, 0, 0, 0.21, 0.12], [-0.05, 0, 0, 0.21, 0.135], [0.15, 0, 0, 0.175, 0.125], [0.27, 0, 0, 0.18, 0.125]], 14, 0.4))
		for s in [-1.0, 1.0]:
			A.tube("jeans", [Vector3(s * 0.1, 0.13, 0.12), Vector3(s * 0.15, 0.19, -0.3), Vector3(s * 0.155, 0.15, -0.38), Vector3(s * 0.15, -0.18, -0.46)], 0.075, 9); A.box("boot", Vector3(0.11, 0.09, 0.28), Vector3(s * 0.15, -0.24, -0.52), Vector3.ZERO, 0.03); A.rod("boot", Vector3(s * 0.15, -0.22, -0.45), Vector3(s * 0.15, -0.12, -0.445), 0.064, 9)
			A.tube("jacket", [Vector3(s * 0.19, 0.6, 0.13), Vector3(s * 0.26, 0.55, 0.08), Vector3(s * 0.275, 0.38, -0.1), Vector3(s * 0.17, 0.42, -0.31)], 0.052, 8); A.box("black", Vector3(0.075, 0.075, 0.1), Vector3(s * 0.15, 0.43, -0.36), Vector3(0.3, 0, 0), 0.026)
		A.rod("jacket", Vector3(0, 0.64, 0.12), Vector3(0, 0.74, 0.11), 0.065, 9); A.lathe("helmet", [Vector2(0.0, -0.13), Vector2(0.1, -0.13), Vector2(0.145, -0.06), Vector2(0.158, 0.02), Vector2(0.135, 0.1), Vector2(0.08, 0.145), Vector2(0, 0.16)], Vector3(0, 0.85, 0.09), Vector3.UP, 16)
		A.box("glass", Vector3(0.21, 0.1, 0.1), Vector3(0, 0.86, -0.025), Vector3.ZERO, 0.03); A.box("helmet", Vector3(0.24, 0.022, 0.12), Vector3(0, 0.925, -0.05), Vector3(0.15, 0, 0), 0.008); A.box("red", Vector3(0.03, 0.012, 0.24), Vector3(0, 1.004, 0.09), Vector3.ZERO, 0.0))
	var w := Node3D.new(); w.name = "Wheel"; w.position = Vector3(0, 0.42, -0.38); w.rotation.x = -0.9; n.add_child(w); _one("steering", w, func(A: Craft): A.ring("black", Vector3.ZERO, Vector3.UP, 0.165, 0.016, 20, 6); for k in 3: A.box("steel", Vector3(0.16, 0.014, 0.03), Vector3(cos(k * TAU / 3.0) * 0.08, 0, -sin(k * TAU / 3.0) * 0.08), Vector3(0, k * TAU / 3.0, 0), 0.0))
	return n

## A wooden deck you can drive on: the car trailer and the lowboy.
static func _flat(A: Craft, tr) -> void:
	var W: float = tr.wide; var L: float = tr.long; var T: float = tr.top; var C: Vector3 = tr.coupler; var frame := "coat"; var low: bool = tr.spec.style == "lowboy"; var trim := "red" if low else "blue"
	# deck boards, each a slightly different brown, with bolts over the cross bars
	var bw := W * 2.0 / 11.0; for k in 11: A.plank("deck", Vector3(bw - 0.014, 0.045, L * 2.0 - 0.14), Vector3(-W + bw * (k + 0.5), T - 0.0225, 0), Vector3.ZERO, 0.15)
	for k in 9:
		var z := -L + 0.12 + k * (L * 2.0 - 0.24) / 8.0; for j in 11: A.box("steel", Vector3(0.024, 0.006, 0.024), Vector3(-W + bw * (j + 0.5), T + 0.002, z), Vector3.ZERO, 0.0)
	# side rails with a painted edge, stake pockets, rub rail, front stop
	for s in [-1.0, 1.0]:
		A.box(trim, Vector3(0.03, 0.07, L * 2.0), Vector3(s * (W + 0.022), T - 0.045, 0), Vector3.ZERO, 0.008); A.box(frame, Vector3(0.1, 0.16, L * 2.0 - 0.3), Vector3(s * 0.55, T - 0.17, 0), Vector3.ZERO, 0.01)
		for z in [-0.86 * L, -0.62 * L, -0.39 * L, 0.62 * L, 0.84 * L]: A.box(frame, Vector3(0.06, 0.13, 0.11), Vector3(s * (W + 0.06), T - 0.085, z), Vector3.ZERO, 0.014); A.box("black", Vector3(0.035, 0.004, 0.07), Vector3(s * (W + 0.06), T - 0.018, z), Vector3.ZERO, 0.0)
		for z in [-0.73 * L, 0.73 * L]: A.box("steel", Vector3(0.02, 0.045, 1.0), Vector3(s * (W + 0.085), T - 0.06, z), Vector3.ZERO, 0.007)
		for k in 3: A.box("red" if k % 2 == 0 else "white", Vector3(0.006, 0.035, 0.16), Vector3(s * (W + 0.04), T - 0.045, -0.22 * L + k * 0.17 - 0.4), Vector3.ZERO, 0.0)
		for z in [-0.82 * L, -0.32 * L, 0.68 * L]: A.box("steel", Vector3(0.13, 0.006, 0.09), Vector3(s * 0.98, T + 0.001, z), Vector3.ZERO, 0.0); A.ring("steel", Vector3(s * 0.98, T + 0.012, z), Vector3(0.1, 1, 0), 0.036, 0.008, 12, 5)      # D-rings in the deck
		A.rod(frame, Vector3(s * (W - 0.05), T, -L + 0.04), Vector3(s * (W - 0.05), T + 0.24, -L + 0.04), 0.024, 7)
		# drive over fenders of ribbed plate with rounded ends
		var c: float = tr.mid; var F: float = tr.fender(); var out: float = tr.side + 0.14; var mid := (W + 0.02 + out) * 0.5; var fw := out - W - 0.02
		for p in [[Vector3(fw, 0.024, F * 2.0 - 0.5), Vector3(0, 0.45, 0), 0.0], [Vector3(fw, 0.024, 0.37), Vector3(0, 0.345, F - 0.13), 0.72], [Vector3(fw, 0.024, 0.37), Vector3(0, 0.345, 0.13 - F), -0.72], [Vector3(fw, 0.18, 0.024), Vector3(0, 0.15, F), 0.0], [Vector3(fw, 0.18, 0.024), Vector3(0, 0.15, -F), 0.0]]: A.box(frame, p[0], Vector3(s * mid, 0, c) + p[1], Vector3(p[2], 0, 0), 0.008)
		var ribs := roundi((F * 2.0 - 0.6) / 0.16); for k in ribs: A.box("steel", Vector3(fw * 0.78, 0.005, 0.02), Vector3(s * mid, 0.463, c + (k - (ribs - 1) * 0.5) * 0.16), Vector3(0, 0.35 * (1.0 if k % 2 == 0 else -1.0), 0), 0.0)
		A.box(trim, Vector3(0.024, 0.07, F * 2.0 - 0.46), Vector3(s * out, 0.43, c), Vector3.ZERO, 0.01); A.box(frame, Vector3(0.022, 0.25, F * 2.0 - 0.05), Vector3(s * (W + 0.02), 0.32, c), Vector3.ZERO, 0.0); A.box("amber", Vector3(0.014, 0.035, 0.2), Vector3(s * (out + 0.014), 0.43, c), Vector3.ZERO, 0.005)
	for y in [0.24, 0.12]: A.rod(frame, Vector3(-W + 0.05, T + y, -L + 0.04), Vector3(W - 0.05, T + y, -L + 0.04), 0.024 if y > 0.2 else 0.017, 7)
	A.box(frame, Vector3(W * 2.0, 0.17, 0.07), Vector3(0, T - 0.09, -L), Vector3.ZERO, 0.01); A.box(frame, Vector3(W * 2.0, 0.14, 0.06), Vector3(0, T - 0.1, L - 0.02), Vector3.ZERO, 0.01); for k in 8: A.box("red" if k % 2 == 0 else "white", Vector3(0.14, 0.03, 0.006), Vector3((k - 3.5) * 0.145 * W, T - 0.035, L + 0.012), Vector3.ZERO, 0.0)
	# on the tongue: a tool box with a ribbed lid and latches, and on the lowboy its rack for chains
	A.box(frame, Vector3(0.8, 0.03, 0.46), Vector3(0, 0.12, -L - 0.26), Vector3.ZERO, 0.006); A.box("steel", Vector3(0.72, 0.27, 0.4), Vector3(0, 0.265, -L - 0.26), Vector3.ZERO, 0.014); A.box("steel", Vector3(0.76, 0.05, 0.44), Vector3(0, 0.415, -L - 0.26), Vector3.ZERO, 0.014); for k in 5: A.box("steel", Vector3(0.03, 0.01, 0.38), Vector3(-0.26 + k * 0.13, 0.444, -L - 0.26), Vector3.ZERO, 0.004)
	for x in [-0.22, 0.22]: A.box("coat", Vector3(0.06, 0.08, 0.02), Vector3(x, 0.37, -L - 0.475), Vector3.ZERO, 0.006)
	if low:      # beacons on short posts, planks for soft ground, chains and binders
		for s in [-1.0, 1.0]: A.rod(frame, Vector3(s * (W - 0.05), T, -L + 0.04), Vector3(s * (W - 0.05), T + 0.42, -L + 0.04), 0.02, 6); A.lathe("amber", [Vector2(0, 0), Vector2(0.045, 0.0), Vector2(0.045, 0.07), Vector2(0.03, 0.09), Vector2(0, 0.095)], Vector3(s * (W - 0.05), T + 0.42, -L + 0.04), Vector3.UP, 10); for k in 6: A.ring("steel", Vector3(s * 0.42, T + 0.2 - k * 0.045, -L - 0.03), Vector3(1.0 if k % 2 == 0 else 0.0, 0, 1.0 if k % 2 else 0.0), 0.024, 0.007, 7, 4)
	if absf(C.z) - L > 1.75: _spare(A, Vector3(0.0, 0.32, -L - 0.72), tr.radius * 0.72)

## The jack at the front and the two legs at the back: a fixed sleeve and an inner tube with a foot that slides.
static var _small := {}
static func _one(key: String, n: Node3D, draw: Callable) -> void:      # small parts that come again and again: one mesh each
	if not _small.has(key): var A := Craft.new(2); A.ground = -9.0; draw.call(A); _small[key] = A.solid()
	var i := MeshInstance3D.new(); i.mesh = _small[key]; n.add_child(i)
static func leg(p: Node3D, at: Vector3, crank: bool) -> Node3D:
	var up := 0.42 if crank else 0.08; var h := Node3D.new(); h.position = at; p.add_child(h)
	_one("sleeve%s" % crank, h, func(A: Craft):
		A.box("coat", Vector3(0.075, up + 0.14, 0.075), Vector3(0, up * 0.5 - 0.07, 0), Vector3.ZERO, 0.012); A.box("steel", Vector3(0.12, 0.05, 0.12), Vector3(0, 0.0, 0), Vector3.ZERO, 0.01)
		if crank: A.box("coat", Vector3(0.09, 0.05, 0.09), Vector3(0, up, 0), Vector3.ZERO, 0.014); A.rod("steel", Vector3(0, up, 0), Vector3(0.17, up, 0), 0.011, 6); A.rod("red", Vector3(0.17, up, 0), Vector3(0.17, up + 0.12, 0), 0.017, 7))
	var n := Node3D.new(); n.position = at; p.add_child(n)
	_one("foot", n, func(A: Craft): A.box("steel", Vector3(0.05, 0.44, 0.05), Vector3(0, 0.22, 0), Vector3.ZERO, 0.008); A.box("steel", Vector3(0.2, 0.02, 0.2), Vector3(0, 0.01, 0), Vector3.ZERO, 0.005); for y in [0.1, 0.18, 0.26]: A.lathe("black", [Vector2(0.009, 0), Vector2(0, 0.001)], Vector3(0, y, 0.0255), Vector3.BACK, 6))
	return n

## One ramp, lying along +z from its hinge, with rungs you can see through.
static func ramp(wide: float, long: float) -> Node3D:
	var n := Node3D.new(); _one("ramp %.2f %.2f" % [wide, long], n, func(A: Craft):
		for x in [-1.0, 0.0, 1.0]: A.box("coat", Vector3(0.04, 0.075, long - 0.02), Vector3(x * (wide * 0.5 - 0.02), -0.04, long * 0.5), Vector3.ZERO, 0.008); A.box("yellow" if x != 0.0 else "coat", Vector3(0.042, 0.078, 0.22), Vector3(x * (wide * 0.5 - 0.02), -0.04, long - 0.13), Vector3.ZERO, 0.0)
		for k in 14: A.box("steel", Vector3(wide - 0.02, 0.032, 0.032), Vector3(0, -0.02, 0.07 + k * (long - 0.14) / 13.0), Vector3(PI * 0.25, 0, 0), 0.0)
		A.rod("steel", Vector3(-wide * 0.5, -0.02, 0), Vector3(wide * 0.5, -0.02, 0), 0.025, 8); A.box("coat", Vector3(wide * 0.9, 0.012, 0.09), Vector3(0, -0.02, long - 0.03), Vector3(0.1, 0, 0), 0.0))
	return n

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
