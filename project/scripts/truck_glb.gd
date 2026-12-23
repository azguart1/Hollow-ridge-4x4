class_name TruckGlb
## Builds a truck from its folder in res://trucks: the .glb model plus the places listed in truck.json.
## Every model stands on y = 0 with its hubs at 0.47; `drop` lines the hubs up with our springs.
## The list of trucks, and the checks on it, are in truck_library.gd.

static var _parts := {}         # model file -> part name -> mesh

static func _load(file: String) -> Dictionary:
	if not _parts.has(file) and VehicleGlb.how.has(file):      # a player's own model: checked, cut up and scaled by the vehicle editor's code
		if _parts.size() > 24: for k in _parts.keys(): if VehicleGlb.how.has(k): _parts.erase(k)
		_parts[file] = VehicleGlb.parts(file)
	if not _parts.has(file):
		var d := {}; var s := TruckLibrary.open_model(file)
		if s:
			for n in s.find_children("*", "MeshInstance3D", true, false):
				d[String(n.name)] = n.mesh
			s.free()
		for p in TruckLibrary.PARTS:
			if not d.has(p): print("Truck model %s has no part called %s" % [file, p])
		_parts[file] = d
	return _parts[file]

static func mats(paint: Color, dmg: float, extra := {}) -> Dictionary:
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
	# the Jeeps use a few more
	m.seam = TruckModel.mat(paint * 0.22, 0.6)
	m.red = TruckModel.mat(Color(0.6, 0.04, 0.03), 0.4)
	m.lens = TruckModel.mat(Color(0.5, 0.53, 0.57), 0.2, 0.3)
	m.coat = TruckModel.mat(Color(0.045, 0.045, 0.05), 0.5, 0.1)
	m.iron = TruckModel.mat(Color(0.075, 0.075, 0.08), 0.65, 0.3)
	m.fabric = TruckModel.mat(Color(0.05, 0.05, 0.054), 0.95)
	m.stitch = TruckModel.mat(Color(0.022, 0.022, 0.025), 0.9)
	for k in extra: m[k] = TruckModel.mat(extra[k].color, extra[k].rough, extra[k].metal)      # the truck's own, from its truck.json
	return m

static func _put(p: Node3D, file: String, part: String, m: Dictionary) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.name = part; p.add_child(i); i.mesh = _load(file).get(part)
	if i.mesh == null: return i          # already reported: the truck just misses that piece
	for k in i.mesh.get_surface_count():
		var own := i.mesh.surface_get_material(k); var nm: String = own.resource_name
		i.set_surface_override_material(k, m.get(nm, own if own.has_meta("own") else m.dark))
	return i

## What one upgrade level adds: parts of the model, and simple rods and boxes.
static func _add(p: Node3D, file: String, d: Dictionary, m: Dictionary) -> void:
	for x in d.parts: _put(p, file, x, m)
	for x in d.boxes: TruckModel.box(p, x.size, x.at, m.get(x.material, m.dark), x.turn)
	for x in d.rods: TruckModel.rod(p, x.from, x.to, x.thick, m.get(x.material, m.dark))

static func build(t: Truck) -> Node3D:
	var n := Node3D.new(); n.name = "Body"
	var car: Dictionary = t.spec; var file: String = car.model
	var g := Node3D.new(); g.position.y = car.drop; n.add_child(g)
	var m := mats(t.paint, t.damage, car.materials)
	_put(g, file, "body", m)
	var front: Node3D
	for b in ["FrontBumper", "RearBumper"]:
		var h := Node3D.new(); h.name = b; n.add_child(h)
		var at := Node3D.new(); at.position.y = car.drop; h.add_child(at); _put(at, file, "bumper_f" if b == "FrontBumper" else "bumper_r", m)
		if front == null: front = at
	for a in ["axle_f", "axle_r"]:
		var h := _put(t, file, a, m); t.axles.append(h)
	for k in car.upgrades:
		var have := t.level(k) if k != "hook" else int(t.level("winch") > 0 and not t.winch_on)      # the hook leaves with the cable
		for i in mini(have, car.upgrades[k].size()):
			var d: Dictionary = car.upgrades[k][i]; _add(front if d.on_bumper else g, file, d, m)
	for s in [-1.0, 1.0]:
		var l := SpotLight3D.new(); l.position = Vector3(s * car.headlamp.x, car.headlamp.y, car.headlamp.z); l.rotation.x = -0.07; l.spot_range = 52; l.spot_angle = 32; l.light_energy = 5.0; l.light_color = Color(1, 0.92, 0.78); l.visible = false; n.add_child(l); t.lamps.append(l)
	var r := SpotLight3D.new(); r.position = car.roof_light; r.rotation.x = -0.09; r.spot_range = 115; r.spot_angle = 46; r.light_energy = 12.0; r.light_color = Color(0.95, 0.97, 1); r.visible = false; r.set_meta("roof", true); n.add_child(r); t.lamps.append(r)
	TruckModel.dent(n, t.damage)
	return n

static func wheel(car: Dictionary, i: int, radius: float) -> Node3D:
	if VehicleGlb.how.has(car.model) and not _load(car.model).has("wheel_fl"): return TruckModel.wheel(radius, -1.0 if i % 2 == 0 else 1.0, 1, false)      # a player's model without wheels gets ours
	var root := Node3D.new(); var spin := Node3D.new(); root.add_child(spin)
	var w := _put(spin, car.model, ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"][i], mats(Color.WHITE, 0.0, car.materials))
	w.scale = Vector3.ONE * radius / 0.47
	return root

static func hull(car: Dictionary) -> Array:
	var out := []
	for d in car.hull:
		var b := BoxShape3D.new(); b.size = d.size; var c := CollisionShape3D.new(); c.shape = b; c.position = d.at; out.append(c)
	return out
