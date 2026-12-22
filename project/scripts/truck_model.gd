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
static func build(t: Truck) -> Node3D:
	var n := Node3D.new(); n.name = "Body"
	var s: Dictionary = t.spec
	var hz: float = s.base * 0.5
	var ar: float = s.radius + 0.14
	var paint := mat(t.paint, 0.32, 0.25)
	if s.kind == "army":
		paint = mat(t.paint.lerp(Color(0.3, 0.33, 0.2), 0.55), 0.85)
	var dark := mat(Color(0.07, 0.07, 0.075), 0.75)
	var steel := mat(Color(0.55, 0.56, 0.58), 0.35, 0.8)
	var glass := mat(Color(0.06, 0.09, 0.11), 0.08, 0.5)
	var lamp := mat(Color(1, 0.97, 0.88), 0.2); lamp.emission_enabled = true; lamp.emission = Color(1, 0.95, 0.8); lamp.emission_energy_multiplier = 0.5
	var red := mat(Color(0.7, 0.05, 0.04), 0.3); red.emission_enabled = true; red.emission = Color(0.5, 0.02, 0.02)
	var amber := mat(Color(0.95, 0.5, 0.08), 0.3)
	var w: float = 0.93 if s.kind != "army" else 1.08
	var f := -hz - 0.82                      # nose
	var r: float = hz + (1.02 if s.kind == "pickup" else 0.72 if s.kind == "wagon" else 1.35)
	var hood: float = 0.02 + ar * 0.88 + 0.09
	var belt := hood + 0.05
	# lower body with real wheel openings
	var low := PackedVector2Array([Vector2(f, 0.08), Vector2(f, hood - 0.08), Vector2(f + 0.12, hood)])
	low.append_array([Vector2(-hz + 0.78, belt), Vector2(r - 0.04, belt), Vector2(r, belt - 0.05), Vector2(r, 0.08)])
	var ra := arch(hz, 0.02, ar); ra.reverse()
	var fa := arch(-hz, 0.02, ar); fa.reverse()
	low.append_array(ra); low.append_array([Vector2(hz - ar, -0.1), Vector2(-hz + ar, -0.1)]); low.append_array(fa)
	var shell := slab(n, low, w, paint); shell.name = "Shell"
	# frame, axles' cover, belly
	box(n, Vector3(0.9, 0.16, r - f - 0.3), Vector3(0, -0.06, (r + f) * 0.5), dark)
	# flares
	for z in [-hz, hz]:
		for sd in [-1.0, 1.0]:
			for k in 8:
				var a0 := PI * k / 8.0; var a1 := PI * (k + 1) / 8.0
				var p0 := Vector3(sd * (w + 0.03), 0.02 + sin(a0) * ar * 0.88, z + cos(a0) * ar); var p1 := Vector3(sd * (w + 0.03), 0.02 + sin(a1) * ar * 0.88, z + cos(a1) * ar)
				var m := p0.lerp(p1, 0.5)
				box(n, Vector3(0.12, 0.05, p0.distance_to(p1) * 1.08), m, dark, Vector3(-atan2(p1.y - p0.y, p1.z - p0.z), 0, 0))
	# cab
	var c0 := -hz + 0.72                     # bottom of windshield
	var ctop := belt + 0.62
	var cend: float = hz - ar - 0.12 if s.kind == "pickup" else (r - 0.1 if s.kind == "wagon" else -hz + 2.0)
	var slope := 0.52 if s.kind != "army" else 0.12
	var cab := PackedVector2Array([Vector2(c0, belt - 0.01), Vector2(c0 + slope, ctop - 0.05), Vector2(c0 + slope + 0.12, ctop), Vector2(cend - 0.16, ctop), Vector2(cend - 0.05, ctop - 0.06), Vector2(cend, belt - 0.01)])
	slab(n, cab, w - 0.03, paint, belt, 0.2)
	# glass: windshield, back and sides, laid just outside the cab
	var tilt := atan2(ctop - belt, slope)
	var wl := Vector2(slope, ctop - belt).length()
	box(n, Vector3(1.42 if s.kind != "army" else 1.7, wl * 0.74, 0.03), Vector3(0, belt + (ctop - belt) * 0.49, c0 + slope * 0.49 - 0.012), glass, Vector3(PI * 0.5 - tilt, 0, 0))
	box(n, Vector3(1.3, (ctop - belt) * 0.6, 0.03), Vector3(0, belt + (ctop - belt) * 0.52, cend - 0.012), glass, Vector3(-0.04, 0, 0))
	var splits: Array = [[c0 + slope * 0.72 + 0.12, cend - 0.16]] if s.kind != "wagon" else [[c0 + slope * 0.72 + 0.12, c0 + 1.5], [c0 + 1.62, cend - 0.2]]
	for sp in splits:
		for sd in [-1.0, 1.0]:
			var hh := (ctop - belt) * 0.62
			var lean := atan(0.2)
			box(n, Vector3(0.03, hh, sp[1] - sp[0]), Vector3(sd * (w - 0.03 - (ctop - belt) * 0.5 * 0.2), belt + (ctop - belt) * 0.48, (sp[0] + sp[1]) * 0.5), glass, Vector3(0, 0, sd * lean))
	# bed or cargo cover
	if s.kind == "pickup":
		var b0 := cend + 0.06; var bl := r - b0 - 0.06
		box(n, Vector3(w * 2.0 - 0.26, 0.05, bl), Vector3(0, belt - 0.02, b0 + bl * 0.5), dark)
		for sd in [-1.0, 1.0]:
			box(n, Vector3(0.1, 0.14, bl + 0.06), Vector3(sd * (w - 0.05), belt + 0.06, b0 + bl * 0.5), paint)
		box(n, Vector3(w * 2.0, 0.14, 0.08), Vector3(0, belt + 0.06, r - 0.04), paint)
		for sd in [-1.0, 1.0]:                # roll bar
			rod(n, Vector3(sd * 0.72, belt, b0 + 0.18), Vector3(sd * 0.62, ctop + 0.05, b0 + 0.18), 0.04, dark)
			rod(n, Vector3(sd * 0.62, ctop + 0.02, b0 + 0.18), Vector3(sd * 0.74, belt + 0.1, b0 + 0.95), 0.035, dark)
		rod(n, Vector3(-0.64, ctop + 0.05, b0 + 0.18), Vector3(0.64, ctop + 0.05, b0 + 0.18), 0.04, dark)
		var tire := wheel(0.4, 1.0, 1, false); tire.position = Vector3(0, belt + 0.12, b0 + bl * 0.62); tire.rotation = Vector3(0, 0, PI * 0.5); n.add_child(tire)
	elif s.kind == "army":
		var cv := PackedVector2Array([Vector2(cend + 0.1, belt), Vector2(cend + 0.1, ctop + 0.18), Vector2(cend + 0.3, ctop + 0.3), Vector2(r - 0.25, ctop + 0.3), Vector2(r - 0.05, ctop + 0.18), Vector2(r - 0.05, belt)])
		slab(n, cv, w - 0.02, mat(Color(0.36, 0.35, 0.24), 0.95), 1.2, 0.35)
	else:
		for z in [c0 + 0.9, cend - 0.4]:      # roof rack
			rod(n, Vector3(-0.7, ctop + 0.07, z), Vector3(0.7, ctop + 0.07, z), 0.02, dark)
		for sd in [-0.7, 0.7]:
			rod(n, Vector3(sd, ctop + 0.09, c0 + 0.8), Vector3(sd, ctop + 0.09, cend - 0.3), 0.02, dark)
		box(n, Vector3(0.8, 0.2, 0.55), Vector3(0.1, ctop + 0.19, cend - 0.75), mat(Color(0.5, 0.42, 0.28), 0.9))
		var tire := wheel(0.38, 1.0, 1, false); tire.position = Vector3(0, 0.5, r + 0.13); tire.rotation = Vector3(0, PI * 0.5, 0); n.add_child(tire)
	# hood bulge, grille, lamps
	box(n, Vector3(0.9, 0.05, 1.05), Vector3(0, hood + 0.025, -hz + 0.1), paint, Vector3(0.03, 0, 0))
	box(n, Vector3(1.05, 0.26, 0.05), Vector3(0, 0.37, f - 0.01), dark)
	for k in 5:
		box(n, Vector3(0.05, 0.24, 0.03), Vector3(-0.4 + k * 0.2, 0.37, f - 0.035), steel)
	for sd in [-1.0, 1.0]:
		var hl := CylinderMesh.new(); hl.top_radius = 0.125; hl.bottom_radius = 0.125; hl.height = 0.07; hl.material = lamp
		var hi := MeshInstance3D.new(); hi.mesh = hl; hi.rotation.x = PI * 0.5; hi.position = Vector3(sd * 0.71, 0.38, f - 0.01); n.add_child(hi)
		box(n, Vector3(0.18, 0.07, 0.04), Vector3(sd * 0.72, 0.2, f - 0.01), amber)
		box(n, Vector3(0.14, 0.26, 0.05), Vector3(sd * (w - 0.1), 0.42, r + 0.005), red)
		box(n, Vector3(0.16, 0.15, 0.06), Vector3(sd * (w + 0.13), belt + 0.16, c0 + 0.32), dark)   # mirrors
		box(n, Vector3(0.1, 0.05, 1.3), Vector3(sd * (w + 0.02), -0.12, 0.0), steel if t.level("armor") > 0 else dark)
		box(n, Vector3(0.012, 0.012, 1.0), Vector3(sd * (w + 0.004), 0.42, c0 + 0.9), dark)
	# bumpers
	var fb := Node3D.new(); fb.name = "FrontBumper"; n.add_child(fb)
	box(fb, Vector3(1.8, 0.16 if t.level("armor") == 0 else 0.24, 0.16), Vector3(0, 0.08, f - 0.12), steel if t.level("armor") == 0 else dark)
	if t.level("armor") > 0:
		for sd in [-0.42, 0.42]:
			rod(fb, Vector3(sd, 0.1, f - 0.2), Vector3(sd, 0.6, f - 0.16), 0.03, dark)
		rod(fb, Vector3(-0.42, 0.6, f - 0.16), Vector3(0.42, 0.6, f - 0.16), 0.03, dark)
		rod(fb, Vector3(-0.42, 0.38, f - 0.18), Vector3(0.42, 0.38, f - 0.18), 0.03, dark)
	if t.level("armor") > 1:
		box(fb, Vector3(1.0, 0.03, 0.7), Vector3(0, -0.12, f + 0.25), steel, Vector3(-0.35, 0, 0))
	if t.level("winch") > 0:
		rod(fb, Vector3(-0.2, 0.22, f - 0.24), Vector3(0.2, 0.22, f - 0.24), 0.07, steel)
	var rb := Node3D.new(); rb.name = "RearBumper"; n.add_child(rb)
	box(rb, Vector3(1.75, 0.16, 0.14), Vector3(0, 0.08, r + 0.08), steel if t.level("armor") == 0 else dark)
	if t.level("snorkel") > 0:
		rod(n, Vector3(w + 0.02, hood - 0.05, c0 - 0.1), Vector3(w - 0.08, ctop + 0.1, c0 + slope), 0.045, dark)
		box(n, Vector3(0.12, 0.16, 0.12), Vector3(w - 0.08, ctop + 0.16, c0 + slope), dark)
	if t.level("lights") > 0:
		box(n, Vector3(1.2, 0.05, 0.08), Vector3(0, ctop + 0.06, c0 + slope + 0.22), dark)
		for k in 4:
			var hl := CylinderMesh.new(); hl.top_radius = 0.1; hl.bottom_radius = 0.08; hl.height = 0.09; hl.material = lamp
			var hi := MeshInstance3D.new(); hi.mesh = hl; hi.rotation.x = -PI * 0.5; hi.position = Vector3(-0.45 + k * 0.3, ctop + 0.18, c0 + slope + 0.2); n.add_child(hi)
	# lights that light the ground
	for sd in [-0.7, 0.7]:
		var l := SpotLight3D.new(); l.position = Vector3(sd, 0.4, f - 0.15); l.rotation.x = -0.06; l.spot_range = 48; l.spot_angle = 32; l.light_energy = 5.0; l.light_color = Color(1, 0.93, 0.8); l.visible = false
		n.add_child(l); t.lamps.append(l)
	var rl := SpotLight3D.new(); rl.position = Vector3(0, ctop + 0.25, c0 + 0.4); rl.rotation.x = -0.09; rl.spot_range = 110; rl.spot_angle = 46; rl.light_energy = 12.0; rl.light_color = Color(0.95, 0.97, 1); rl.visible = false; rl.set_meta("roof", true)
	n.add_child(rl); t.lamps.append(rl)
	n.position = Vector3.ZERO
	dent(n, t.damage)
	return n

static func hull(s: Dictionary) -> Array:
	var hz: float = s.base * 0.5
	var w: float = 0.9 if s.kind != "army" else 1.04
	var f := -hz - 0.9; var r: float = hz + (1.05 if s.kind == "pickup" else 0.8 if s.kind == "wagon" else 1.38)
	var out := []
	for d in [[Vector3(w * 2.0, 0.5, r - f), Vector3(0, 0.37, (r + f) * 0.5)], [Vector3(1.0, 0.18, r - f - 0.5), Vector3(0, 0.05, (r + f) * 0.5)], [Vector3(1.5, 0.6, 1.5 if s.kind != "wagon" else 2.2), Vector3(0, 0.9, -hz + 1.75)]]:
		var b := BoxShape3D.new(); b.size = d[0]
		var c := CollisionShape3D.new(); c.shape = b; c.position = d[1]; out.append(c)
	return out

static func wheel(rad: float, side: float, tread: int, _army: bool) -> Node3D:
	var root := Node3D.new()
	var n := Node3D.new(); root.add_child(n)
	var rubber := mat(Color(0.055, 0.055, 0.058), 0.95)
	var rim := mat(Color(0.72, 0.73, 0.75), 0.3, 0.8)
	var dark := mat(Color(0.12, 0.12, 0.13), 0.7)
	var wd := 0.3 + 0.025 * tread
	var c := CylinderMesh.new(); c.top_radius = rad * 0.95; c.bottom_radius = rad * 0.95; c.height = wd; c.radial_segments = 24; c.rings = 0; c.material = rubber
	var i := MeshInstance3D.new(); i.mesh = c; i.rotation.z = PI * 0.5; n.add_child(i)
	# tread blocks as one mesh, so a wheel stays cheap to draw
	var bm := BoxMesh.new(); bm.size = Vector3(wd * 0.46, rad * 0.1, rad * 0.17); bm.material = rubber
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = bm; mm.instance_count = 36
	for k in 36:
		var a := TAU * k / 36.0
		var sd := -1.0 if k % 2 == 0 else 1.0
		mm.set_instance_transform(k, Transform3D(Basis(Vector3.RIGHT, a) * Basis(Vector3.UP, sd * 0.3), Vector3(sd * wd * 0.26, cos(a) * rad * 0.96, sin(a) * rad * 0.96)))
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; n.add_child(mi)
	for sd in [-1.0, 1.0]:
		var d := CylinderMesh.new(); d.top_radius = rad * 0.6; d.bottom_radius = rad * 0.6; d.height = 0.02; d.radial_segments = 18; d.rings = 0; d.material = dark
		var di := MeshInstance3D.new(); di.mesh = d; di.rotation.z = PI * 0.5; di.position.x = sd * wd * 0.5; n.add_child(di)
	for k in 5:
		var a := TAU * k / 5.0
		box(n, Vector3(0.03, rad * 0.5, rad * 0.17), Vector3(side * (wd * 0.5 + 0.015), cos(a) * rad * 0.3, sin(a) * rad * 0.3), rim, Vector3(a, 0, 0))
	var h := CylinderMesh.new(); h.top_radius = rad * 0.14; h.bottom_radius = rad * 0.17; h.height = 0.07; h.material = rim
	var hi := MeshInstance3D.new(); hi.mesh = h; hi.rotation.z = -side * PI * 0.5; hi.position.x = side * (wd * 0.5 + 0.03); n.add_child(hi)
	return root

## Bumpers sag and the shell twists as the damage climbs.
static func dent(n: Node3D, d: float) -> void:
	if n == null: return
	var fb := n.get_node_or_null("FrontBumper"); var rb := n.get_node_or_null("RearBumper"); var sh := n.get_node_or_null("Shell")
	if fb: fb.rotation = Vector3(0, d * 0.05, clampf(d - 0.15, 0, 1) * 0.16); fb.position.y = -clampf(d - 0.3, 0, 1) * 0.1
	if rb: rb.rotation.z = -clampf(d - 0.35, 0, 1) * 0.2
	if sh: sh.rotation = Vector3(0, d * 0.012, -d * 0.02); sh.scale = Vector3(1.0 - d * 0.03, 1, 1.0 - d * 0.015)
