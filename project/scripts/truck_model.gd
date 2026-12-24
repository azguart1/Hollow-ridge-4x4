class_name TruckModel
## Builds the trucks out of code: no outside models.

static func mat(c: Color, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c; m.roughness = rough; m.metallic = metal
	return m

static func box(p: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new(); b.size = size; b.material = m
	var i := MeshInstance3D.new(); i.mesh = b; i.position = pos; i.rotation = rot
	p.add_child(i)
	return i

static func rod(p: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = a.distance_to(b); c.radial_segments = 8; c.rings = 0; c.material = m
	var i := MeshInstance3D.new(); i.mesh = c
	var y := (b - a).normalized(); var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	i.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	p.add_child(i)
	return i

## A side view (z, y) pushed out to a width. `inset` narrows it above `belt`, like a real cab.
static func slab(p: Node3D, side: PackedVector2Array, half: float, m: Material, belt := 99.0, inset := 0.0) -> MeshInstance3D:
	if not Geometry2D.is_polygon_clockwise(side):
		side.reverse()
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(v: Vector2, s: float) -> Vector3:
		return Vector3(s * (half - (maxf(0.0, v.y - belt) * inset)), v.y, v.x)
	var tri := Geometry2D.triangulate_polygon(side)
	var add := func(a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
		var n := (c - a).cross(b - a).normalized()
		if n.dot(out) < 0.0:
			var t := b; b = c; c = t; n = -n
		for v in [a, b, c]:
			st.set_normal(n); st.add_vertex(v)
	for i in range(0, tri.size(), 3):
		for s in [-1.0, 1.0]:
			add.call(at.call(side[tri[i]], s), at.call(side[tri[i + 1]], s), at.call(side[tri[i + 2]], s), Vector3(s, 0, 0))
	for i in side.size():
		var a := side[i]; var b := side[(i + 1) % side.size()]
		var e := b - a
		var out2 := Vector2(-e.y, e.x)
		var out := Vector3(0, out2.y, out2.x)
		add.call(at.call(a, -1.0), at.call(b, -1.0), at.call(b, 1.0), out)
		add.call(at.call(a, -1.0), at.call(b, 1.0), at.call(a, 1.0), out)
	st.set_material(m)
	var i := MeshInstance3D.new(); i.mesh = st.commit(); p.add_child(i)
	return i

static func arch(z: float, y: float, r: float) -> PackedVector2Array:
	var a := PackedVector2Array()
	for k in 9:
		var t := PI - PI * k / 8.0
		a.append(Vector2(z + cos(t) * r, y + sin(t) * r * 0.88))
	return a

## Everything is drawn with the front at -z. y = 0 is the middle of the frame.
## The numbers of both bodies, in the words of vehicle_kit.gd, which also draws doors, glass, bumpers and upgrades. What makes each its own truck is added below. How wide, long and high they are must fit hull().
const WAGON := {"width": 1.86, "nose": 0.82, "tail": 0.72, "belt": 0.68, "hood_drop": 0.07, "hood": 0.72, "wind": 38.0, "cab": 3.0, "roof": 0.6, "back_glass": 7.0, "lean": 0.16, "round": 0.035, "arch": 0.14, "fender_out": 0.085, "tire_wide": 0.3, "rim_size": 0.56, "gloss": 0.7,
	"body": 2, "back": 0, "face": 2, "top": 1, "fender": 2, "bumper_f": 1, "bumper_r": 1, "cage": 0, "rack": 1, "bar": 0, "snork": 0, "spare": 1, "steps": 0, "stripe": 0, "two_tone": 1, "tire": 1, "rim": 0, "extras": 1, "trim": Color(0.055, 0.055, 0.06), "second": Color(0.87, 0.83, 0.72), "rims": Color(0.87, 0.83, 0.72)}
const MULE := {"width": 2.14, "nose": 0.84, "tail": 1.3, "belt": 0.8, "hood_drop": 0.04, "hood": 0.74, "wind": 9.0, "cab": 1.28, "roof": 0.62, "back_glass": 0.0, "lean": 0.07, "round": 0.018, "arch": 0.13, "fender_out": 0.06, "tire_wide": 0.36, "rim_size": 0.54, "gloss": 0.08,
	"body": 0, "back": 1, "face": 5, "top": 0, "fender": 1, "bumper_f": 2, "bumper_r": 0, "cage": 0, "rack": 0, "bar": 2, "snork": 0, "spare": 0, "steps": 0, "stripe": 0, "two_tone": 0, "tire": 2, "rim": 0, "extras": 1, "trim": Color(0.075, 0.08, 0.07), "second": Color(0.74, 0.72, 0.62), "rims": Color(0.2, 0.23, 0.15)}
static func kit(s: Dictionary) -> Dictionary:
	var o := s.duplicate(); var army: bool = s.kind == "army"; o.kit = MULE if army else WAGON; o.headlamp = Vector3(0.7, 0.4, -s.base * 0.5 - 0.97); o.roof_light = Vector3(0, 1.55 if not army else 1.65, -s.base * 0.5 + 1.12); return o
static var _bodies := {}
static func build(t: Truck) -> Node3D:
	var n := Node3D.new(); n.name = "Body"; var s := kit(t.spec); var k: Dictionary = s.kit; var p := VehicleKit.plan(s); var army: bool = s.kind == "army"
	var m := VehicleKit.mats(t.paint.lerp(Color(0.3, 0.33, 0.2), 0.55) if army else t.paint, t.damage, k); m.pale = mat(Color(0.74, 0.58, 0.37), 0.6); m.wood = mat(Color(0.47, 0.29, 0.155) if not army else Color(0.42, 0.33, 0.21), 0.62); var B := VehicleSculpt.new(); var F := VehicleSculpt.new(); var R := VehicleSculpt.new()
	var key := "%s %s %s %s %s %s" % [s.kind, s.base, s.radius, s.track, t.winch_on, ["armor", "winch", "snorkel", "lights"].map(t.level)]
	if not _bodies.has(key):      # the same truck with the same parts is only drawn once, so nothing stops when one appears
		if _bodies.size() > 24: _bodies.clear()
		VehicleKit._under(B, p, k); VehicleKit._shell(B, p, k)
		if army: _mule(B, F, R, p, k, t)
		else: _homesteader(B, p, k)
		VehicleKit._glass_house(B, p, k); VehicleKit._fenders(B, p, k); VehicleKit._tail(B, p, k); VehicleKit._rack(B, p, k, t); VehicleKit._bumpers(F, R, p, k, t); VehicleKit._upgrades(B, F, p, k, t)
		_bodies[key] = [B.mesh({}, null), F.mesh({}, null), R.mesh({}, null)]
	var sh: MeshInstance3D
	for i in 3:
		var part := MeshInstance3D.new(); part.name = ["Shell", "FrontBumper", "RearBumper"][i]; part.mesh = _bodies[key][i]; n.add_child(part); if i == 0: sh = part
		for q in part.mesh.get_surface_count(): part.set_surface_override_material(q, m.get(part.mesh.surface_get_name(q), m.dark))
	VehicleKit._spare(sh, p, k, s, m)
	if army: var w := VehicleKit.wheel(s, 1.0, s.radius * 0.92, 0, m); w.position = Vector3(0, p.deck + 0.52, p.b0 + 0.02); w.rotation.y = PI * 0.5; sh.add_child(w)      # the spare stands behind the cab
	for i in 2: var a := VehicleKit._axle(p, k, s, i == 0, m); t.add_child(a); t.axles.append(a)
	# lights that light the ground
	for sd in [-1.0, 1.0]:
		var l := SpotLight3D.new(); l.position = Vector3(sd * s.headlamp.x, s.headlamp.y, s.headlamp.z); l.rotation.x = -0.06; l.spot_range = 48; l.spot_angle = 32; l.light_energy = 5.0; l.light_color = Color(1, 0.93, 0.8); l.visible = false; n.add_child(l); t.lamps.append(l)
	var rl := SpotLight3D.new(); rl.position = s.roof_light; rl.rotation.x = -0.09; rl.spot_range = 110; rl.spot_angle = 46; rl.light_energy = 12.0; rl.light_color = Color(0.95, 0.97, 1); rl.visible = false; rl.set_meta("roof", true); n.add_child(rl); t.lamps.append(rl)
	dent(n, t.damage); return n

## The Homesteader: a short family wagon with a light roof, panels of real wood along its sides and a bed roll on top.
static func _homesteader(B: VehicleSculpt, p: Dictionary, k: Dictionary) -> void:
	VehicleKit._face(B, p, k); var y0 := 0.2; var y1: float = p.belt - 0.13; var holes := [VehicleKit._hole(p, {"fender": 2}, -p.hz), VehicleKit._hole(p, {"fender": 2}, p.hz)]; var grown := []
	for h: PackedVector2Array in holes: grown.append(Geometry2D.offset_polygon(h, 0.06)[0])      # the wood stops short of the flares
	for q in [[p.c0 + 0.02, p.r - 0.06, y0, y1, "wood", 0.006], [p.c0 + 0.02, p.r - 0.06, y1 - 0.035, y1 + 0.005, "pale", 0.02], [p.c0 + 0.02, p.r - 0.06, y0 - 0.01, y0 + 0.03, "pale", 0.02]]:
		for a in VehicleKit._cut(VehicleKit._poly([q[0], q[2], q[0], q[3], q[1], q[3], q[1], q[2]]), grown): B.slab(q[4], a, [Vector2(0, p.w + q[5]), Vector2(p.belt, p.w + q[5])], 0.004, 0.03)
	for z: float in [p.c0 + 0.04, p.c0 + 0.62, p.c0 + 1.18, p.r - 0.09]: for a in VehicleKit._cut(VehicleKit._poly([z - 0.022, y0, z - 0.022, y1, z + 0.022, y1, z + 0.022, y0]), grown): B.slab("pale", a, [Vector2(0, p.w + 0.02), Vector2(p.belt, p.w + 0.02)], 0.004, 0.03)
	for i in 3: for a in VehicleKit._cut(VehicleKit._poly([p.c0 + 0.02, y0 + 0.09 + i * 0.075, p.c0 + 0.02, y0 + 0.095 + i * 0.075, p.r - 0.06, y0 + 0.095 + i * 0.075, p.r - 0.06, y0 + 0.09 + i * 0.075]), grown): B.slab("stitch", a, [Vector2(0, p.w + 0.0075), Vector2(p.belt, p.w + 0.0075)], 0.001, 0.02)
	# a light band across the nose with the lamps in it
	B.box("second", Vector3(p.w * 2.0 - 0.36, 0.035, 0.02), Vector3(0, p.nose_y - 0.045, p.f - 0.006), Vector3.ZERO, 0.008)
	# on the roof behind the place for loads: a bed roll and a box; a ladder and a fuel can at the back
	var y: float = p.ctop + 0.1; B.lathe("canvas", [Vector2(0, -0.4), Vector2(0.1, -0.39), Vector2(0.115, 0), Vector2(0.1, 0.39), Vector2(0, 0.4)], Vector3(-0.12, y + 0.11, p.rend - 0.5), Vector3.RIGHT, 14); for x in [-0.36, 0.12]: B.lathe("fabric", [Vector2(0.121, -0.02), Vector2(0.123, 0.02)], Vector3(x, y + 0.11, p.rend - 0.5), Vector3.RIGHT, 14)
	B.box("gear", Vector3(0.86, 0.2, 0.3), Vector3(0.05, y + 0.11, p.rend - 0.22), Vector3.ZERO, 0.03); for x in [-0.22, 0.32]: B.box("fabric", Vector3(0.05, 0.21, 0.31), Vector3(x, y + 0.112, p.rend - 0.22), Vector3.ZERO, 0.006)
	for x in [-0.78, -0.56]: B.tube("trim", [Vector3(x, 0.2, p.r + 0.03), Vector3(x, p.belt, p.r + 0.06), Vector3(x * 0.97, p.ctop + 0.02, p.rend + 0.09), Vector3(x * 0.95, p.ctop + 0.09, p.rend - 0.05)], 0.014, 6)
	for i in 4: B.tube("trim", [Vector3(-0.78, 0.32 + i * 0.24, p.r + 0.042 + (0.01 if i < 2 else -0.0 - i * 0.004)), Vector3(-0.56, 0.32 + i * 0.24, p.r + 0.042 + (0.01 if i < 2 else -0.0 - i * 0.004))], 0.011, 6)
	for sd in [-1.0, 1.0]: B.box("rubber", Vector3(0.28, 0.27, 0.014), Vector3(sd * (p.w - 0.13), 0.02, p.hz + p.ar + 0.015), Vector3(-0.08, 0, 0), 0.004)

## The Old Mule: folded steel, a flat nose with guarded lamps, a wooden bed under a cloth cover, and everything strapped on that an army could need.
static func _mule(B: VehicleSculpt, F: VehicleSculpt, R: VehicleSculpt, p: Dictionary, k: Dictionary, _t: Truck) -> void:
	var z: float = p.f; var w: float = p.w; var top: float = p.nose_y; var y0 := 0.12
	# nose: a deep opening behind three posts and slats, lamps in round cups behind guards
	B.box("well", Vector3(0.94, top - 0.2, 0.05), Vector3(0, (top + y0) * 0.5 + 0.01, z + 0.008), Vector3.ZERO, 0.01); for i in 5: B.box("paint", Vector3(0.9, 0.034, 0.09), Vector3(0, lerpf(y0 + 0.095, top - 0.13, i / 4.0), z - 0.012), Vector3(0.45, 0, 0), 0.01)
	for x in [-0.475, 0.0, 0.475]: B.box("paint", Vector3(0.075, top - 0.17, 0.08), Vector3(x, (top + y0) * 0.5 + 0.005, z - 0.022), Vector3.ZERO, 0.014)
	for y in [y0 - 0.0, top - 0.055]: B.box("paint", Vector3(1.06, 0.07, 0.075), Vector3(0, y, z - 0.02), Vector3.ZERO, 0.014)
	for sd in [-1.0, 1.0]:
		var c := Vector3(sd * 0.76, 0.45, z - 0.01); B.lathe("paint", [Vector2(0.155, -0.02), Vector2(0.155, 0.05), Vector2(0.135, 0.06), Vector2(0.13, 0.02)], c, Vector3.FORWARD, 20); VehicleKit._round_lamp(B, c + Vector3(0, 0, -0.01), 0.105, Vector3.FORWARD, "lamp", "trim")
		for x in [-0.09, 0.0, 0.09]: B.tube("trim", [c + Vector3(x, -0.17, 0.0), c + Vector3(x, -0.14, -0.1), c + Vector3(x, 0.14, -0.1), c + Vector3(x, 0.17, 0.0)], 0.009, 5)
		for y in [-0.07, 0.07]: B.tube("trim", [c + Vector3(-0.17, y, 0.0), c + Vector3(-0.13, y, -0.095), c + Vector3(0.13, y, -0.095), c + Vector3(0.17, y, 0.0)], 0.009, 5)
		B.box("amber", Vector3(0.1, 0.05, 0.05), Vector3(sd * 0.76, 0.215, z - 0.025), Vector3.ZERO, 0.012); B.box("trim", Vector3(0.13, 0.08, 0.03), Vector3(sd * 0.76, 0.215, z - 0.004), Vector3.ZERO, 0.01)
		# slots in the sides of the hood, latches, tow hooks
		B.box("steel", Vector3(0.05, 0.1, 0.04), Vector3(sd * (w - 0.1), top + 0.02, z + 0.42), Vector3(0, 0, sd * -0.5), 0.008); F.tube("iron", range(9).map(func(i): return Vector3(sd * 0.62, 0.03 + sin(i * 0.698) * 0.055, z - 0.29 + cos(i * 0.698) * 0.055)), 0.017, 6, true)
	for i in 5: B.box("well", Vector3(0.62, 0.014, 0.05), Vector3(0, lerpf(p.nose_y, p.belt, 0.45 + i * 0.085) + 0.027, z + 0.7 + i * 0.1), Vector3(-0.3, 0, 0), 0.003)
	# the bed: steel sills, boards, slatted sides and a cloth cover on hoops
	var y: float = p.deck; var b0: float = p.b0 + 0.1; var r: float = p.r; var bl := r - b0; var mid := (r + b0) * 0.5; var t := 1.66
	B.box("trim", Vector3(w * 2.0 - 0.02, 0.1, bl + 0.02), Vector3(0, y - 0.02, mid), Vector3.ZERO, 0.018); B.box("dark", Vector3(0.9, 0.14, bl - 0.1), Vector3(0, y - 0.12, mid), Vector3.ZERO, 0.01)
	for i in 9: B.box("wood", Vector3((w * 2.0 - 0.08) / 9.0 - 0.012, 0.03, bl - 0.03), Vector3((i - 4) * (w * 2.0 - 0.08) / 9.0, y + 0.042, mid), Vector3.ZERO, 0.005)
	for sd in [-1.0, 1.0]:
		for i in 3: B.box("paint", Vector3(0.045, 0.13, bl - 0.03), Vector3(sd * (w - 0.03), y + 0.13 + i * 0.15, mid), Vector3.ZERO, 0.01)
		for i in 5: B.box("paint", Vector3(0.06, 0.56, 0.08), Vector3(sd * (w - 0.0), y + 0.2, b0 + 0.12 + (bl - 0.24) * i / 4.0), Vector3.ZERO, 0.012); B.box("steel", Vector3(0.012, 0.025, 0.025), Vector3(sd * (w + 0.032), y + 0.35, b0 + 0.12 + (bl - 0.24) * i / 4.0), Vector3.ZERO, 0.004)
		B.flare("trim", p.hz, p.ay, minf(p.ar - 0.03, (y - 0.08 - p.ay) / 0.9), w - 0.36, sd, 0.36, 0.02); B.box("rubber", Vector3(0.36, 0.4, 0.016), Vector3(sd * (w - 0.17), 0.02, p.hz + p.ar + 0.02), Vector3(-0.08, 0, 0), 0.004)
		# fuel tank on one side, tool box on the other, a step under each door
		B.box("paint", Vector3(0.36, 0.3, 0.7), Vector3(sd * (w - 0.24), 0.05, 0.42), Vector3.ZERO, 0.05 if sd > 0.0 else 0.015); for q in [0.2, 0.64]: B.box("trim", Vector3(0.375, 0.315, 0.035), Vector3(sd * (w - 0.24), 0.05, q), Vector3.ZERO, 0.03 if sd > 0.0 else 0.012)
	B.lathe("steel", [Vector2(0.055, 0), Vector2(0.055, 0.03), Vector2(0, 0.035)], Vector3(w - 0.12, 0.2, 0.42), Vector3(0.5, 1, 0), 12); B.box("steel", Vector3(0.02, 0.05, 0.1), Vector3(-w + 0.055, 0.1, 0.42), Vector3.ZERO, 0.006)
	B.box("paint", Vector3(w * 2.0 - 0.1, 0.42, 0.05), Vector3(0, y + 0.27, r - 0.03), Vector3.ZERO, 0.012); for x in [-0.6, 0.0, 0.6]: B.box("paint", Vector3(0.09, 0.42, 0.03), Vector3(x, y + 0.27, r + 0.008), Vector3.ZERO, 0.01)
	for sd in [-1.0, 1.0]: B.tube("steel", [Vector3(sd * (w - 0.1), y + 0.46, r + 0.0), Vector3(sd * (w - 0.1), y + 0.3, r + 0.04), Vector3(sd * (w - 0.1), y + 0.06, r + 0.02)], 0.009, 5)
	B.box("paint", Vector3(w * 2.0 - 0.1, 0.42, 0.05), Vector3(0, y + 0.27, b0 + 0.02), Vector3.ZERO, 0.012)
	var cy := y + 0.4; B.slab("canvas", VehicleKit._poly([b0 + 0.02, cy, b0 + 0.05, t - 0.1, b0 + 0.18, t, r - 0.14, t, r - 0.03, t - 0.1, r - 0.01, cy]), [Vector2(cy, w - 0.07), Vector2(cy + (t - cy) * 0.6, w - 0.09), Vector2(t - 0.05, w - 0.2), Vector2(t, w - 0.42)], 0.05)
	for i in 5:      # the hoops show through the cloth, and straps hold it down
		var hz: float = b0 + 0.17 + (bl - 0.36) * i / 4.0; B.tube("canvas", [Vector3(-w + 0.065, cy + 0.02, hz), Vector3(-w + 0.075, cy + (t - cy) * 0.6, hz), Vector3(-w + 0.19, t - 0.045, hz), Vector3(-w + 0.42, t + 0.004, hz), Vector3(w - 0.42, t + 0.004, hz), Vector3(w - 0.19, t - 0.045, hz), Vector3(w - 0.075, cy + (t - cy) * 0.6, hz), Vector3(w - 0.065, cy + 0.02, hz)], 0.022, 6)
		for sd in [-1.0, 1.0]: B.box("fabric", Vector3(0.012, 0.15, 0.03), Vector3(sd * (w - 0.055), cy + 0.03, hz), Vector3.ZERO, 0.004)
	B.box("well", Vector3(w * 1.25, (t - cy) * 0.72, 0.03), Vector3(0, cy + (t - cy) * 0.4, r - 0.012), Vector3(-0.03, 0, 0), 0.008); B.lathe("canvas", [Vector2(0, -w * 0.66), Vector2(0.055, -w * 0.65), Vector2(0.06, 0), Vector2(0.055, w * 0.65), Vector2(0, w * 0.66)], Vector3(0, t - 0.1, r + 0.03), Vector3.RIGHT, 10)
	# shovel and axe on the driver's side, cans behind the cab, an exhaust that goes up, a back bumper with a step
	B.tube("wood", [Vector3(-w - 0.028, p.belt - 0.2, p.c0 + 0.2), Vector3(-w - 0.028, p.belt - 0.2, p.c0 + 1.0)], 0.017, 6); B.box("iron", Vector3(0.018, 0.2, 0.26), Vector3(-w - 0.022, p.belt - 0.2, p.c0 + 0.12), Vector3.ZERO, 0.007)
	B.box("paint", Vector3(0.18, 0.44, 0.33), Vector3(-w + 0.26, y + 0.3, p.b0 + 0.02), Vector3.ZERO, 0.03); B.box("trim", Vector3(0.19, 0.04, 0.34), Vector3(-w + 0.26, y + 0.36, p.b0 + 0.02), Vector3.ZERO, 0.01)
	B.tube("steel", [Vector3(w - 0.16, 0.12, p.b0 + 0.02), Vector3(w - 0.12, y + 0.2, p.b0 + 0.02), Vector3(w - 0.12, 1.5, p.b0 + 0.02), Vector3(w - 0.1, 1.6, p.b0 + 0.1)], 0.045, 10); B.lathe("iron", [Vector2(0.066, -0.3), Vector2(0.07, -0.28), Vector2(0.07, 0.28), Vector2(0.066, 0.3)], Vector3(w - 0.12, 1.1, p.b0 + 0.02), Vector3.UP, 12)
	for sd in [-1.0, 1.0]: R.box("trim", Vector3(0.5, 0.17, 0.12), Vector3(sd * (w - 0.27), 0.04, r + 0.06), Vector3.ZERO, 0.02); R.tube("iron", range(9).map(func(i): return Vector3(sd * 0.45, 0.03 + sin(i * 0.698) * 0.055, r + 0.13 + cos(i * 0.698) * 0.055)), 0.017, 6, true)
	R.box("trim", Vector3(1.2, 0.12, 0.1), Vector3(0, 0.02, r + 0.03), Vector3.ZERO, 0.018)

static func hull(s: Dictionary) -> Array:
	var hz: float = s.base * 0.5
	var w: float = 0.9 if s.kind != "army" else 1.04
	var f := -hz - 0.9; var r: float = hz + (1.05 if s.kind == "pickup" else 0.8 if s.kind == "wagon" else 1.38)
	var out := []
	for d in [[Vector3(w * 2.0, 0.5, r - f), Vector3(0, 0.37, (r + f) * 0.5)], [Vector3(1.0, 0.18, r - f - 0.5), Vector3(0, 0.05, (r + f) * 0.5)], [Vector3(1.5, 0.6, 1.5 if s.kind != "wagon" else 2.2), Vector3(0, 0.9, -hz + 1.75)]]:
		var b := BoxShape3D.new(); b.size = d[0]
		var c := CollisionShape3D.new(); c.shape = b; c.position = d[1]; out.append(c)
	return out

static var _wheels := {}
## A wheel for trailers and for models without their own: rubber with a real tread and a steel rim with holes.
static func wheel(rad: float, side: float, tread: int, _army: bool) -> Node3D:
	var root := Node3D.new(); var i := MeshInstance3D.new(); root.add_child(i); var wd := 0.3 + 0.025 * tread; var key := "%.3f %d %d" % [rad, int(side), tread]
	if not _wheels.has(key):
		var m := VehicleKit.mats(Color.WHITE, 0.0, {"gloss": 0.5, "trim": Color(0.1, 0.1, 0.105), "second": Color.WHITE, "rims": Color(0.74, 0.74, 0.72)}); var w := VehicleKit._wheel_mesh(1 if tread > 0 else 0, 0, rad * 0.58, wd, rad, side, 0)
		for q in w.get_surface_count(): w.surface_set_material(q, m.get(w.surface_get_name(q), m.dark))
		_wheels[key] = w
	i.mesh = _wheels[key]; return root

## Bumpers sag and the shell twists as the damage climbs.
static func dent(n: Node3D, d: float) -> void:
	if n == null: return
	var fb := n.get_node_or_null("FrontBumper"); var rb := n.get_node_or_null("RearBumper"); var sh := n.get_node_or_null("Shell")
	if fb: fb.rotation = Vector3(0, d * 0.05, clampf(d - 0.15, 0, 1) * 0.16); fb.position.y = -clampf(d - 0.3, 0, 1) * 0.1
	if rb: rb.rotation.z = -clampf(d - 0.35, 0, 1) * 0.2
	if sh: sh.rotation = Vector3(0, d * 0.012, -d * 0.02); sh.scale = Vector3(1.0 - d * 0.03, 1, 1.0 - d * 0.015)
