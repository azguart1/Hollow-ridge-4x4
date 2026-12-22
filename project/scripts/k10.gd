class_name K10
## The 1985 K10 from the Dirt Town mod, fitted to this game.
## The model stands on y = 0 with its hubs at 0.47; DROP lines the hubs up with our springs.

const DROP := -0.36
static var _parts := {}

static func _load() -> void:
	if not _parts.is_empty(): return
	var s: Node = (load("res://models/k10.glb") as PackedScene).instantiate()
	for n in s.find_children("*", "MeshInstance3D", true, false):
		_parts[String(n.name)] = n.mesh
	s.free()

static func mats(paint: Color, dmg: float) -> Dictionary:
	var m := {}
	m.paint = TruckModel.mat(paint.lerp(Color(0.3, 0.26, 0.22), dmg * 0.35), 0.24 + dmg * 0.5, 0.15)
	m.paint.clearcoat_enabled = dmg < 0.5; m.paint.clearcoat = 0.6; m.paint.clearcoat_roughness = 0.12
	m.chrome = TruckModel.mat(Color(0.86, 0.87, 0.9), 0.14 + dmg * 0.4, 0.92)
	m.polish = TruckModel.mat(Color(0.84, 0.85, 0.87), 0.3, 0.85)
	m.steel = TruckModel.mat(Color(0.5, 0.51, 0.53), 0.45, 0.7)
	m.glass = TruckModel.mat(Color(0.03, 0.045, 0.06), 0.05, 0.35)
	m.dark = TruckModel.mat(Color(0.035, 0.035, 0.04), 0.7)
	m.rubber = TruckModel.mat(Color(0.03, 0.03, 0.032), 0.95)
	m.amber = TruckModel.mat(Color(1.0, 0.42, 0.04), 0.3); m.amber.emission_enabled = true; m.amber.emission = Color(0.4, 0.13, 0)
	m.tail = TruckModel.mat(Color(0.42, 0.01, 0.015), 0.25); m.tail.emission_enabled = true; m.tail.emission = Color(0.35, 0, 0)
	m.lamp = TruckModel.mat(Color(0.93, 0.95, 0.97), 0.15); m.lamp.emission_enabled = true; m.lamp.emission = Color(1, 0.96, 0.86); m.lamp.emission_energy_multiplier = 0.25
	return m

static func _put(p: Node3D, part: String, m: Dictionary) -> MeshInstance3D:
	_load()
	var i := MeshInstance3D.new(); i.name = part; i.mesh = _parts[part]
	for k in i.mesh.get_surface_count():
		var nm: String = i.mesh.surface_get_material(k).resource_name
		i.set_surface_override_material(k, m.get(nm, m.dark))
	p.add_child(i)
	return i

static func build(t: Truck) -> Node3D:
	var n := Node3D.new(); n.name = "Body"
	var g := Node3D.new(); g.position.y = DROP; n.add_child(g)
	var m := mats(t.paint, t.damage)
	_put(g, "body", m)
	for b in ["FrontBumper", "RearBumper"]:
		var h := Node3D.new(); h.name = b; n.add_child(h)
		_put(h, "bumper_f" if b == "FrontBumper" else "bumper_r", m).position.y = DROP
	if t.level("lights") > 0: _put(g, "lightbar", m)
	for a in ["axle_f", "axle_r"]:
		var h := _put(t, a, m); t.axles.append(h)
	if t.level("armor") > 0:             # rock sliders under the doors
		for s in [-1.0, 1.0]:
			TruckModel.rod(g, Vector3(s * 1.0, 0.6, -0.72), Vector3(s * 1.0, 0.6, 0.72), 0.045, m.dark)
			for z in [-0.55, 0.0, 0.55]: TruckModel.rod(g, Vector3(s * 0.46, 0.68, z), Vector3(s * 1.0, 0.6, z), 0.03, m.dark)
	if t.level("armor") > 1:             # skid plate under the nose
		TruckModel.box(g, Vector3(0.95, 0.025, 0.75), Vector3(0, 0.56, -1.93), m.polish, Vector3(-0.32, 0, 0))
	if t.level("winch") > 0:             # hidden winch: only the roller fairlead and hook show
		TruckModel.box(g, Vector3(0.34, 0.12, 0.03), Vector3(0, 0.71, -2.345), m.dark)
		for x in [-0.12, 0.12]: TruckModel.rod(g, Vector3(x, 0.66, -2.37), Vector3(x, 0.76, -2.37), 0.018, m.polish)
		for y in [0.675, 0.745]: TruckModel.rod(g, Vector3(-0.1, y, -2.37), Vector3(0.1, y, -2.37), 0.016, m.polish)
		if not t.winch_on: TruckModel.box(g, Vector3(0.05, 0.09, 0.04), Vector3(0, 0.66, -2.41), TruckModel.mat(Color(0.75, 0.08, 0.05), 0.4))
	if t.level("snorkel") > 0:           # up the passenger windshield post
		TruckModel.rod(g, Vector3(1.0, 1.16, -0.98), Vector3(1.0, 1.3, -0.84), 0.045, m.dark); TruckModel.rod(g, Vector3(1.0, 1.3, -0.84), Vector3(0.9, 1.9, -0.44), 0.042, m.dark); TruckModel.box(g, Vector3(0.12, 0.15, 0.13), Vector3(0.89, 1.96, -0.44), m.dark)
	for s in [-0.78, 0.78]:
		var l := SpotLight3D.new(); l.position = Vector3(s, 0.72, -2.4); l.rotation.x = -0.07; l.spot_range = 52; l.spot_angle = 32; l.light_energy = 5.0; l.light_color = Color(1, 0.92, 0.78); l.visible = false; n.add_child(l); t.lamps.append(l)
	var r := SpotLight3D.new(); r.position = Vector3(0, 1.62, 0.2); r.rotation.x = -0.09; r.spot_range = 115; r.spot_angle = 46; r.light_energy = 12.0; r.light_color = Color(0.95, 0.97, 1); r.visible = false; r.set_meta("roof", true); n.add_child(r); t.lamps.append(r)
	TruckModel.dent(n, t.damage)
	return n

static func wheel(i: int, radius: float) -> Node3D:
	var root := Node3D.new(); var spin := Node3D.new(); root.add_child(spin)
	var w := _put(spin, ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"][i], mats(Color.WHITE, 0.0))
	w.scale = Vector3.ONE * radius / 0.47
	return root

## The same three collision boxes the mod uses, plus one for the frame.
static func hull() -> Array:
	var out := []
	for d in [[Vector3(1.96, 0.72, 4.83), Vector3(0, 0.74, 0.145)], [Vector3(1.7, 0.49, 1.2), Vector3(0, 1.23, -0.27)], [Vector3(0.95, 0.2, 3.6), Vector3(0, 0.29, 0)]]:
		var b := BoxShape3D.new(); b.size = d[0]; var c := CollisionShape3D.new(); c.shape = b; c.position = d[1]; out.append(c)
	return out
