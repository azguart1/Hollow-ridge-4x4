class_name VehicleShare
## Playing together with a truck the others may not have. Its numbers go along as a small card. A truck from the kit, or with a body of the game, is then built for real on the other PC;
## one with its own 3D model is shown as a stand-in: a plain kit truck with the right size, wheels, weight and colour. Everything in a card is checked like a file from a stranger.
## net.gd has to send and use the card: see "Hook for net.gd" in trucks/README.md.

const MAX := 6000              # letters in a card
const MOST := 24
## What to send along for this truck. Empty for our own trucks, everybody has those.
static func card(id: String) -> String:
	if not Truck.TRUCKS.has(id) or not Truck.TRUCKS[id].has("own"): return ""
	var s: Dictionary = Truck.TRUCKS[id]; var d = VehicleFiles.json(FileAccess.get_file_as_string(str(s.dir) + "/truck.json"))
	if not d is Dictionary: return ""
	if s.has("own_model"): d = stand_in(s)
	var t := JSON.stringify(d); return t if t.length() <= MAX else JSON.stringify(stand_in(s))
## The truck to build for a friend who drives `id` and sent this card. Always the id of a truck that exists here.
static func take(id: String, card_) -> String:
	if Truck.TRUCKS.has(id) and not Truck.TRUCKS[id].has("own") and not Truck.TRUCKS[id].has("guest"): return id
	if not card_ is String or card_ == "" or card_.length() > MAX: return Truck.known(id) if not id.begins_with("guest_") else Truck.known("")
	var key := "guest_%x" % hash(card_)
	if Truck.TRUCKS.has(key): return key
	var d = VehicleFiles.json(card_)
	if not d is Dictionary or not (d.has("kit") or str(d.get("model", "")).begins_with("game:")): return Truck.known("")
	d.id = key.left(24); var r := TruckLibrary.Reader.new(); var s := r.take(d, "res://trucks/none")
	if r.wrong != "": print("A friend's truck cannot be built (%s), so they get another one" % r.wrong); return Truck.known("")
	var guests := Truck.TRUCKS.keys().filter(func(k): return str(k).begins_with("guest_"))
	if guests.size() >= MOST: Truck.TRUCKS.erase(guests[0])      # a truck that is already built keeps its numbers
	s.guest = true; Truck.TRUCKS[key] = s; return key
## A plain truck as long, wide and high as this one, that drives and weighs the same.
static func stand_in(s: Dictionary) -> Dictionary:
	var o := VehicleNumbers.of(s); var g: float = o.ground; var hz: float = s.base * 0.5; var belt := clampf((o.top + g) * 0.52, 0.45, 1.1); var roof := clampf(o.top + g - belt, 0.38, 1.0); var d := {"id": "standin", "name": s.name, "about": s.about, "price": s.price, "paint": s.paint, "sound": s.sound}
	for k in ["mass", "torque", "base", "track", "radius", "weight_height", "lift", "travel", "ride", "gearing", "weight_back", "planted", "sits"]: d[k] = snappedf(s[k], 0.001)
	d.ride = clampf(s.ride, -0.15, 0.45); d.comes_with = s.comes; d.hitch = {"front": _v(s.hitch.front), "rear": _v(s.hitch.rear)}; d.cable = _v(s.cable); d.spin = _v(s.spin)
	d.kit = {"body": 2 if s.cargo.has("roof") and not s.cargo.has("bed") else 0, "width": clampf(o.wide, 1.5, 2.3), "nose": clampf(-hz - o.f, 0.35, 1.5), "tail": clampf(o.r - hz, 0.35, 2.4), "belt": belt, "roof": roof, "fender": 2, "bumper_f": 2, "bumper_r": 2}
	return d
static func _v(v: Vector3) -> Array: return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
## A kit truck with everything on it, for the loading screen: after that no kit part is new to the graphics card.
static func sample(stage: Node3D, main) -> Node:
	var root := Node3D.new(); stage.add_child(root)
	for i in [1, 3, 5, 6]:
		var d := VehiclePresets.make(i); d.comes_with = {"winch": 1, "snorkel": 1, "lights": 1, "armor": 2}; var r := TruckLibrary.Reader.new(); var s := r.take(d, "res://trucks/none"); s.guest = true; Truck.TRUCKS.sample = s
		var t := Truck.new(); t.freeze = true; t.collision_layer = 0; t.collision_mask = 0; root.add_child(t); t.setup(main, "sample", {}, Color.WHITE, 0.6 if i == 1 else 0.0)
	Truck.TRUCKS.erase("sample"); TruckModel.box(root, Vector3.ONE, Vector3.ZERO, VehicleEditor.mark_mat(Color.WHITE)); TruckModel.box(root, Vector3.ONE, Vector3.ZERO, VehicleYard.dirt()); stage.remove_child(root); return root
