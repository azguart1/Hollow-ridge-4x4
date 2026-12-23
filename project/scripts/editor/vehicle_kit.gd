class_name VehicleKit
## Builds a truck from plain numbers: cab, back, hood, fenders, bumpers, cage, tires, colours. For players who have no 3D model. All shapes are made up, none is a real brand.
## The numbers stand under "kit" in a truck.json. Everything is drawn with the front at -z, and y = 0 is the middle of the frame, like truck_model.gd.

## name: [lowest, highest, standard, step, unit, what it is called, what it does]
const NUMBERS := {
	"width": [1.5, 2.3, 1.86, 0.02, "m", "Body width", "How wide the body is. Wide looks tough, narrow fits between trees."],
	"nose": [0.35, 1.5, 0.8, 0.02, "m", "Nose length", "From the front wheels to the front of the body. Short climbs onto rocks more easily."],
	"tail": [0.35, 2.4, 0.95, 0.02, "m", "Tail length", "From the back wheels to the end. Short does not scrape when you drop off a ledge."],
	"belt": [0.45, 1.1, 0.66, 0.01, "m", "Body height", "How tall the sides are, up to the windows."],
	"hood_drop": [0.0, 0.3, 0.05, 0.01, "m", "Hood slope", "How much the hood drops to the front. More lets you see the ground."],
	"hood": [0.1, 1.5, 0.7, 0.02, "m", "Hood length", "How far behind the front wheels the windshield stands."],
	"wind": [0.0, 62.0, 36.0, 1.0, "°", "Windshield angle", "0 stands straight up, 60 lies almost flat."],
	"cab": [0.9, 3.4, 1.5, 0.02, "m", "Cab length", "Room for people. Longer leaves less for the bed."],
	"roof": [0.38, 1.0, 0.6, 0.01, "m", "Roof height", "From the windows' bottom to the roof."],
	"back_glass": [-15.0, 60.0, 6.0, 1.0, "°", "Back window angle", "How much the back of the cab leans."],
	"lean": [0.0, 0.4, 0.2, 0.01, "", "Windows lean in", "How much narrower the roof is than the body."],
	"round": [0.008, 0.08, 0.03, 0.002, "m", "Rounded edges", "Small looks like folded steel, big looks soft."],
	"arch": [0.05, 0.3, 0.11, 0.01, "m", "Wheel opening", "Room around the tires. More room lets them move without rubbing."],
	"fender_out": [0.02, 0.32, 0.09, 0.01, "m", "Fender width", "How far the fenders stick out over the tires."],
	"tire_wide": [0.2, 0.52, 0.32, 0.01, "m", "Tire width", "How wide the tires look."],
	"rim_size": [0.36, 0.76, 0.56, 0.02, "", "Rim size", "Share of the wheel that is metal. Smaller rims leave more soft rubber."],
	"gloss": [0.0, 1.0, 0.8, 0.05, "", "Shine", "0 is flat army paint, 1 is fresh from the shop."],
}
## name: [what it is called, the choices, which one is standard]
const CHOICES := {
	"body": ["Cab", ["Two-door pickup", "Four-door pickup", "Closed wagon", "Open top", "Flat nose", "Tube buggy"], 0],
	"back": ["Back", ["Pickup bed", "Flat deck", "Box", "Canvas cover", "Tool boxes"], 0],
	"face": ["Front", ["Round lamps, bars", "Square lamps, bars", "Wide slots", "Light strip", "Four round lamps"], 0],
	"top": ["Hood", ["Flat", "Raised middle", "Scoop", "Vents"], 1],
	"fender": ["Fenders", ["None", "Flat steel", "Round flares", "Square flares"], 2],
	"bumper_f": ["Front bumper", ["None", "Chrome", "Steel plate", "Tubes", "Short"], 2],
	"bumper_r": ["Back bumper", ["None", "Chrome", "Steel plate", "Tubes"], 2],
	"cage": ["Roll cage", ["None", "Hoop behind the cab", "Full cage"], 0],
	"rack": ["Roof rack", ["None", "Rack", "Rack with gear"], 0],
	"bar": ["Light bar style", ["Four round lamps", "One long bar", "Two square lamps"], 0],
	"snork": ["Snorkel side", ["Right", "Left"], 0],
	"spare": ["Spare tire", ["None", "On the back", "Inside or on the roof"], 0],
	"steps": ["Side steps", ["None", "Tubes", "Rock sliders"], 0],
	"stripe": ["Stripes", ["None", "Side stripe", "Hood stripes", "Both"], 0],
	"two_tone": ["Where it goes", ["Not used", "Roof", "Lower sides", "Roof and lower sides"], 0],
	"tire": ["Tires", ["Road", "All terrain", "Mud"], 1],
	"rim": ["Rims", ["Steel with holes", "Five spokes", "Beadlock ring", "Eight spokes"], 0],
	"extras": ["Little things", ["None", "Mirrors", "Mirrors and antenna", "Mirrors, antenna, mud flaps"], 2],
}
const COLOURS := {"trim": ["Trim color", Color(0.05, 0.05, 0.055)], "second": ["Second color", Color(0.85, 0.83, 0.78)], "rims": ["Rim color", Color(0.7, 0.71, 0.73)]}

static func fresh() -> Dictionary:
	var k := {}
	for n in NUMBERS: k[n] = NUMBERS[n][2]
	for n in CHOICES: k[n] = CHOICES[n][2]
	for n in COLOURS: k[n] = COLOURS[n][1]
	return k
## Clean numbers out of a truck.json. Anything left out is standard, anything odd is refused by the reader.
static func read(r: TruckLibrary.Reader, d: Dictionary) -> Dictionary:
	var k := {}
	for n in NUMBERS: k[n] = r.num(d, n, NUMBERS[n][0], NUMBERS[n][1], NUMBERS[n][2])
	for n in CHOICES: k[n] = clampi(int(r.num(d, n, 0, CHOICES[n][1].size() - 1, CHOICES[n][2])), 0, CHOICES[n][1].size() - 1)
	for n in COLOURS: var c: Color = COLOURS[n][1]; var v := r.vec(d, n, 0.0, 1.0, Vector3(c.r, c.g, c.b)); k[n] = Color(v.x, v.y, v.z)
	return k

# ---------- where everything is
## The lines the whole body follows, worked out once from the numbers. They bend where numbers do not fit together, so no mix of sliders can break the shape.
static func plan(s: Dictionary) -> Dictionary:
	var k: Dictionary = s.kit; var p := {}; p.hz = float(s.base) * 0.5; p.ar = float(s.radius) + float(k.arch); p.ay = 0.03; p.top = p.ay + p.ar * 0.9; p.w = float(k.width) * 0.5
	p.body = int(k.body); p.back = int(k.back) if p.body in [0, 1, 4] else 0; p.f = -p.hz - k.nose; p.r = p.hz + k.tail; p.belt = maxf(k.belt, p.top + 0.05); p.nose_y = maxf(p.belt - k.hood_drop, minf(p.top + 0.03, p.belt))
	p.c0 = clampf(-p.hz + k.hood, p.f + 0.16, p.r - 1.3) if p.body != 4 else p.f + 0.1; var roof: float = k.roof; p.ctop = p.belt + roof; p.run = minf(tan(deg_to_rad(k.wind)) * roof, 0.95) if p.body != 4 else minf(tan(deg_to_rad(k.wind)) * roof, 0.3)
	var room: float = p.hz - p.ar - 0.02 if p.back != 1 else p.hz + 0.2      # how far back a cab may go
	p.cend = p.r - 0.05 if p.body in [2, 3] else clampf(p.c0 + k.cab, p.c0 + p.run + 0.5, maxf(room, p.c0 + p.run + 0.5))
	p.back_run = clampf(tan(deg_to_rad(k.back_glass)) * roof, -0.2, maxf(0.0, p.cend - p.c0 - p.run - 0.5)); p.rend = p.cend - p.back_run
	p.wc = p.w - 0.045; p.wr = p.wc - roof * k.lean; p.narrow = p.w - 0.24 if k.fender == 1 and p.body in [2, 3] else p.w; p.floor = maxf(0.18, p.belt - 0.42); p.b0 = p.cend + 0.05
	p.deck = p.top + 0.05 if p.body != 4 else maxf(p.top + 0.05, 0.62); if p.body == 5: p.ctop = p.belt + roof * 0.95; p.c0 = -p.hz + minf(k.hood, 0.9)
	return p
## Solid boxes, places for ropes, lamps and loads, and how hard it is to turn over. A truck.json may move any of them.
static func places(s: Dictionary) -> Dictionary:
	var p := plan(s); var k: Dictionary = s.kit; var long: float = p.r - p.f; var mid: float = (p.r + p.f) * 0.5; var o := {}; var cz: float = (p.c0 + p.cend) * 0.5; var high: float = p.belt - 0.1
	o.hull = [{"size": Vector3(p.w * 2.0 - 0.06, maxf(high - 0.06, 0.2), long), "at": Vector3(0, 0.1 + high * 0.5, mid)}, {"size": Vector3(1.0, 0.18, maxf(long - 0.5, 0.5)), "at": Vector3(0, 0.05, mid)}]
	var c0z: float = p.c0 + p.run * 0.6; var c1z: float = p.rend; o.hull.append({"size": Vector3(p.wr * 2.0, maxf(p.ctop - p.belt, 0.2), maxf(c1z - c0z, 0.4)), "at": Vector3(0, (p.belt + p.ctop) * 0.5, (c0z + c1z) * 0.5)})
	if p.body in [0, 1, 4] and p.back in [2, 3]: var bt := box_top(p, k); o.hull.append({"size": Vector3(p.w * 2.0 - 0.1, bt - p.belt + 0.1, maxf(p.r - p.b0, 0.3)), "at": Vector3(0, (bt + p.belt - 0.1) * 0.5, (p.r + p.b0) * 0.5)})
	o.eye = Vector3(0, p.belt + k.roof * 0.62, p.c0 + p.run * 0.5 - 0.12 if p.body != 4 else p.f - 0.05); o.cable = Vector3(0, 0.17, p.f - 0.27); o.hitch = {"front": Vector3(0, 0.08, p.f - 0.02), "rear": Vector3(0, 0.08, p.r + 0.02)}
	o.headlamp = Vector3(lamp_x(p), lamp_y(p), p.f - 0.12); o.roof_light = Vector3(0, p.ctop + 0.2, p.c0 + p.run + 0.1); o.cargo = {}
	var roof_long := clampf(p.rend - p.c0 - p.run - 0.1, 0.35, 3.0)
	if p.body in [0, 1, 4]:
		var bl: float = p.r - p.b0 - 0.12
		if bl > 0.6 and p.back in [0, 1]: o.cargo.bed = {"at": Vector3(0, p.floor + 0.03 if p.back == 0 else p.deck + 0.05, (p.r + p.b0) * 0.5), "size": Vector2(p.w * 2.0 - 0.34, bl)}
		elif bl > 0.6 and p.back in [2, 3]: o.cargo.roof = {"at": Vector3(0, box_top(p, k) + 0.02, (p.r + p.b0) * 0.5), "size": Vector2(p.w * 2.0 - 0.4, bl)}
	if not o.cargo.has("roof"): o.cargo.roof = {"at": Vector3(0, p.ctop + (0.1 if k.rack > 0 else 0.03), (p.c0 + p.run + p.rend) * 0.5), "size": Vector2(clampf(p.wr * 2.0 - 0.1, 0.8, 1.6), roof_long)}
	o.spin = Vector3(long * long / 12.0 + 0.02, long * long / 12.0 + 0.2, 0.4 + p.w * p.w / 3.0); return o
static func lamp_x(p: Dictionary) -> float: return p.narrow - (0.2 if p.body != 5 else 0.5)
static func lamp_y(p: Dictionary) -> float: return lerpf(0.12, p.nose_y - 0.03, 0.58) if p.body != 5 else p.belt - 0.12
static func box_top(p: Dictionary, k: Dictionary) -> float: return p.ctop + (0.12 if k.back == 2 else 0.05)

# ---------- drawing
static func mats(t_paint: Color, dmg: float, k: Dictionary) -> Dictionary:
	var m := TruckGlb.mats(t_paint, dmg); var g: float = k.gloss; m.paint.roughness = lerpf(0.88, 0.22, g) + dmg * 0.4; m.paint.metallic = 0.15 * g; m.paint.clearcoat_enabled = dmg < 0.5; m.paint.clearcoat = 0.6 * g
	m.trim = TruckModel.mat(k.trim, 0.55, 0.1); m.second = TruckModel.mat((k.second as Color).lerp(Color(0.3, 0.26, 0.22), dmg * 0.35), m.paint.roughness, 0.1); m.rims = TruckModel.mat(k.rims, 0.32, 0.65)
	m.wood = TruckModel.mat(Color(0.42, 0.29, 0.17), 0.9); m.canvas = TruckModel.mat(Color(0.36, 0.34, 0.24), 0.97); m.gear = TruckModel.mat(Color(0.5, 0.42, 0.28), 0.9); m.well = TruckModel.mat(Color(0.018, 0.018, 0.02), 1.0); m.disc = TruckModel.mat(Color(0.35, 0.35, 0.36), 0.4, 0.7); return m

static func build(t: Truck) -> Node3D:
	var n := Node3D.new(); n.name = "Body"; var s: Dictionary = t.spec; var k: Dictionary = s.kit; var p := plan(s); var m := mats(t.paint, t.damage, k)
	var B := VehicleSculpt.new(); var F := VehicleSculpt.new(); var R := VehicleSculpt.new()
	_under(B, p, k)
	if p.body == 5: _buggy(B, p, k)
	else:
		_shell(B, p, k); _face(B, p, k)
		if p.body == 3: _open_top(B, p, k)
		else: _glass_house(B, p, k)
		if p.body in [0, 1, 4]: _load_bed(B, p, k)
		_fenders(B, p, k); _tail(B, p, k)
	_cage(B, p, k); _rack(B, p, k, t); _bumpers(F, R, p, k, t); _upgrades(B, F, p, k, t)
	var sh := B.node(m, "Shell"); n.add_child(sh)
	n.add_child(F.node(m, "FrontBumper")); n.add_child(R.node(m, "RearBumper"))
	_spare(sh, p, k, s, m)
	for i in 2: var a := _axle(p, k, s, i == 0, m); t.add_child(a); t.axles.append(a)
	for sd in [-1.0, 1.0]:
		var l := SpotLight3D.new(); l.position = Vector3(sd * s.headlamp.x, s.headlamp.y, s.headlamp.z); l.rotation.x = -0.065; l.spot_range = 50; l.spot_angle = 32; l.light_energy = 5.0; l.light_color = Color(1, 0.93, 0.8); l.visible = false; n.add_child(l); t.lamps.append(l)
	var r := SpotLight3D.new(); r.position = s.roof_light; r.rotation.x = -0.09; r.spot_range = 112; r.spot_angle = 46; r.light_energy = 12.0; r.light_color = Color(0.95, 0.97, 1); r.visible = false; r.set_meta("roof", true); n.add_child(r); t.lamps.append(r)
	TruckModel.dent(n, t.damage); return n

## Side view of a wheel opening, to cut out of the body.
static func _hole(p: Dictionary, k: Dictionary, z: float) -> PackedVector2Array:
	var a := PackedVector2Array(); var r: float = p.ar
	if k.fender in [1, 3]:      # squared off
		for q in [[-1.12, -1.0], [-1.12, 0.12], [-0.62, 0.9], [0.62, 0.9], [1.12, 0.12], [1.12, -1.0]]: a.append(Vector2(z + q[0] * r, p.ay + (q[1] * r if q[1] > -0.5 else -0.9)))
	else:
		a.append(Vector2(z - r, -0.9))
		for i in 15: var t := PI - PI * i / 14.0; a.append(Vector2(z + cos(t) * r, p.ay + sin(t) * r * 0.9))
		a.append(Vector2(z + r, -0.9))
	return a
static func _cut(side: PackedVector2Array, holes: Array) -> Array:
	var out := [side]
	for h in holes:
		var next := []
		for a in out: for b in Geometry2D.clip_polygons(a, h): if not Geometry2D.is_polygon_clockwise(b) and absf(VehicleSculpt._area(b)) > 0.01: next.append(b)
		out = next
	return out
static func _wide(p: Dictionary, w: float) -> Array: return [Vector2(-0.13, w - 0.085), Vector2(0.02, w - 0.03), Vector2(p.belt * 0.55, w), Vector2(p.belt - 0.1, w - 0.008), Vector2(p.belt + 0.02, w - 0.045)]
static func _poly(a: Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in range(0, a.size(), 2): o.append(Vector2(a[i], a[i + 1]))
	return o

static func _shell(B: VehicleSculpt, p: Dictionary, k: Dictionary) -> void:
	var holes := [_hole(p, k, -p.hz), _hole(p, k, p.hz)]; var bev: float = k.round; var end: float = p.cend if p.body in [0, 1, 4] else p.r; var low := -0.12; var split: float = p.c0 - 0.04 if p.narrow < p.w else p.f
	var cab_low: float = p.c0 + 0.35 if p.body == 3 else end      # an open top has low doors
	if split > p.f: for a in _cut(_poly([p.f, 0.02, p.f, p.nose_y - 0.05, p.f + 0.05, p.nose_y, split + 0.05, p.belt - 0.005, split + 0.05, low]), holes): B.slab("paint", a, _wide(p, p.narrow), bev)
	var main_ := [split, low, split, p.belt] if split > p.f else [p.f, 0.02, p.f, p.nose_y - 0.05, p.f + 0.05, p.nose_y, p.c0, p.belt]
	if p.body == 4: main_ = [p.f, -0.02, p.f, p.belt - 0.02, p.f + 0.03, p.belt]
	if p.body == 3:
		var door: float = p.belt - 0.26; var d1 := minf(cab_low + 0.85, p.hz - p.ar * 0.7); main_.append_array([cab_low, p.belt, cab_low + 0.12, door, d1 - 0.1, door, d1, p.belt - 0.03, end - 0.03, p.belt - 0.03, end, p.belt - 0.06, end, low])
		# open above: only the sides are there, with a floor in between
		var side := _poly(main_); var front := Geometry2D.intersect_polygons(side, _poly([p.f - 1, -1, p.c0 + 0.02, -1, p.c0 + 0.02, 3, p.f - 1, 3])); var rest := Geometry2D.intersect_polygons(side, _poly([p.c0 + 0.0, -1, end + 1, -1, end + 1, 3, p.c0 + 0.0, 3]))
		for a in front: for b in _cut(a, holes): B.slab("paint", b, _wide(p, p.w), bev)
		for a in rest: for b in _cut(a, holes): B.slab("paint", b, _wide(p, p.w), bev * 0.7, 0.07)
		B.box("paint", Vector3(p.w * 2.0 - 0.16, p.belt - 0.1, 0.06), Vector3(0, p.belt * 0.5 - 0.02, end - 0.035), Vector3.ZERO, 0.02)
	else:
		main_.append_array([end - 0.03, p.belt, end, p.belt - 0.03, end, low])
		for a in _cut(_poly(main_), holes): B.slab("paint", a, _wide(p, p.w), bev)
	# lining behind the wheels, so nobody looks through the truck
	for z in [-p.hz, p.hz]:
		var bed: bool = z > 0.0 and p.body in [0, 1, 4]; var hi: float = p.top + 0.02 if not bed else p.floor if p.back in [0, 3, 4] else p.deck - 0.08; var z0: float = maxf(z - p.ar * 1.1, p.f + 0.06); var z1: float = minf(z + p.ar * 1.1, p.r - 0.06)
		B.box("well", Vector3((p.w if bed else p.narrow) * 2.0 - 0.66, hi, z1 - z0), Vector3(0, hi * 0.5, (z0 + z1) * 0.5), Vector3.ZERO, 0.0)
	# hood
	if p.body != 4:
		var h0: float = p.f + 0.05; var h1: float = p.c0 - 0.02; var hw: float = p.narrow - 0.13; var tilt := atan2(p.belt - p.nose_y, h1 - h0); var mid := Vector3(0, (p.nose_y + p.belt) * 0.5, (h0 + h1) * 0.5)
		B.slab("paint", _poly([h0, p.nose_y - 0.03, h0 + 0.02, p.nose_y + 0.022, h1, p.belt + 0.026, h1, p.belt - 0.03]), [Vector2(0, hw)], 0.018)
		var long: float = h1 - h0
		match int(k.top):
			1: B.box("paint", Vector3(hw * 1.0, 0.055, long * 0.86), mid + Vector3(0, 0.03, 0.02), Vector3(-tilt, 0, 0), 0.026)
			2: B.box("paint", Vector3(0.52, 0.1, long * 0.5), mid + Vector3(0, 0.06, long * 0.1), Vector3(-tilt, 0, 0), 0.035); B.box("well", Vector3(0.44, 0.06, 0.03), mid + Vector3(0, 0.065, -long * 0.15), Vector3(-tilt, 0, 0), 0.004)
			3: for sd in [-1.0, 1.0]: for i in 5: B.box("well", Vector3(0.2, 0.012, 0.028), mid + Vector3(sd * hw * 0.5, 0.03, (i - 2) * 0.065 * maxf(long, 0.6)), Vector3(-tilt - 0.25, 0, 0), 0.003)
		if int(k.stripe) in [2, 3]: for sd in [-1.0, 1.0]: B.box("second", Vector3(0.16, 0.012, long * 0.84), mid + Vector3(sd * 0.14, [0.028, 0.0585, 0.03, 0.03][int(k.top)], 0.02), Vector3(-tilt, 0, 0), 0.003)
	_lines(B, p, k, end)
## A dark line lying on the side of the body.
static func _seam(B: VehicleSculpt, p: Dictionary, pts: Array) -> void:
	for sd in [-1.0, 1.0]:
		var a := []
		for q: Vector2 in pts: a.append(Vector3(sd * (VehicleSculpt.width(_wide(p, p.w), q.y) - 0.001), q.y, q.x))
		B.tube("seam", a, 0.0045, 4)
static func doors(p: Dictionary) -> Array:      # [[from, to], ...]
	var a: float = p.c0 + 0.12 if p.body != 4 else p.c0 + 0.1; var b: float = p.cend - 0.1; var n := 2 if p.body in [1, 2] and b - a > 1.5 else 1; var l := minf((b - a) / n, 1.08); var out := []
	for i in n: out.append([a + l * i, a + l * (i + 1) - 0.012])
	return out
static func _lines(B: VehicleSculpt, p: Dictionary, k: Dictionary, end: float) -> void:
	var low := -0.05; var ys := [low, 0.02, p.belt * 0.55, p.belt - 0.1, p.belt + 0.004]
	if p.body != 3:
		for d in doors(p):
			for z: float in d:
				var pts := []
				for y in ys:
					var zz := z
					if z == d[1] and z > p.hz - p.ar * 1.15 and y < p.top + 0.03: continue      # stops at the wheel opening
					if z == d[0] and absf(z + p.hz) < p.ar and y < p.top + 0.03: continue
					pts.append(Vector2(zz, y))
				if pts.size() > 1: _seam(B, p, pts)
			if d[1] < p.hz - p.ar: _seam(B, p, [Vector2(d[0], low), Vector2(d[1], low)])
			for sd in [-1.0, 1.0]: B.box("trim", Vector3(0.022, 0.028, 0.15), Vector3(sd * (p.w + 0.008), p.belt - 0.11, d[1] - 0.14), Vector3.ZERO, 0.008)
	if p.narrow == p.w and p.body != 4: _seam(B, p, [Vector2(p.c0 - 0.06, p.top + 0.02), Vector2(p.c0 - 0.06, p.belt - 0.02)])
	var from: float = p.f + 0.05 if p.narrow == p.w else p.c0
	if int(k.stripe) in [1, 3]:
		var w := [Vector2(0, p.w + 0.004)]; var y: float = p.belt * 0.6 if p.belt * 0.6 > p.top + 0.05 else p.top + (p.belt - p.top) * 0.42; var th := minf(0.045, (p.belt - p.top) * 0.3)
		B.slab("second", _poly([from, y - th, from, y + th, end - 0.05, y + th, end - 0.05, y - th]), w, 0.003, 0.02)
	if int(k.two_tone) in [2, 3]:
		var y := minf(p.belt * 0.42, 0.3)
		for a in _cut(_poly([from + 0.02, -0.105, from + 0.02, y, end - 0.02, y, end - 0.02, -0.105]), [_hole(p, k, -p.hz), _hole(p, k, p.hz)]): B.slab("second", a, _wide(p, p.w + 0.006), 0.004, 0.02)
	if p.body != 4: for sd in [-1.0, 1.0]: B.box("trim", Vector3(0.05, 0.05, maxf(p.hz * 2.0 - p.ar * 2.0 - 0.06, 0.1)), Vector3(sd * (p.w - 0.09), -0.13, 0), Vector3.ZERO, 0.012)
	var x := (VehicleSculpt.width(_wide(p, p.w), p.belt - 0.14)); B.lathe("seam", [Vector2(0.062, 0), Vector2(0.062, 0.004), Vector2(0, 0.004)], Vector3(-x, p.belt - 0.14, end - 0.2) if p.body in [2, 3] else Vector3(-x, p.belt - 0.14, p.c0 + 0.02), Vector3.LEFT, 14)

## Windows, posts and roof. The glass is one dark solid; the posts and the roof lie over it.
static func _glass_house(B: VehicleSculpt, p: Dictionary, k: Dictionary) -> void:
	var b: float = p.belt; var top: float = p.ctop; var wx := [Vector2(b, p.wc - 0.022), Vector2(top, p.wr - 0.022)]; var paint := "second" if int(k.two_tone) in [1, 3] else "paint"
	B.slab("glass", _poly([p.c0 + 0.02, b - 0.02, p.c0 + p.run + 0.012, top - 0.03, p.rend - 0.012, top - 0.03, p.cend - 0.02, b - 0.02]), wx, 0.03)
	var px := [Vector2(b, p.wc), Vector2(top, p.wr)]; var up := top - b
	var lean := func(z0: float, z1: float, t: float) -> float: return lerpf(z0, z1, t)
	var post := func(m: String, a0: float, a1: float, w0: float, w1: float) -> void: B.slab(m, _poly([a0, b - 0.015, a1, top - 0.02, a1 + w1, top - 0.02, a0 + w0, b - 0.015]), px, 0.01, 0.045)      # from the belt to the roof
	post.call("paint", p.c0 - 0.005, p.c0 + p.run - 0.005, 0.085, 0.075)
	var ds := doors(p); var last: float = ds[-1][1]
	for i in ds.size():
		var z: float = ds[i][1]
		if z < p.cend - 0.16: post.call("paint", z - 0.045, z - 0.045 - 0.02, 0.085, 0.085)
	var thick := clampf((p.cend - last) * 0.5, 0.07, 0.24) if p.body != 2 else 0.1
	B.slab("paint", _poly([p.cend - thick, b - 0.015, p.rend - thick, top - 0.02, p.rend + 0.004, top - 0.02, p.cend + 0.004, b - 0.015]), px, 0.01, 0.045)
	# rails under and over the windows
	B.slab("trim", _poly([p.c0 + 0.03, b - 0.012, p.c0 + 0.045, b + 0.018, p.cend - 0.02, b + 0.018, p.cend - 0.02, b - 0.012]), [Vector2(0, p.wc + 0.004)], 0.005, 0.03)
	B.slab(paint, _poly([p.c0 + p.run - 0.03, top - 0.075, p.c0 + p.run, top - 0.02, p.rend, top - 0.02, p.rend + 0.01, top - 0.075]), [Vector2(b, p.wc + 0.003), Vector2(top, p.wr + 0.003)], 0.008, 0.04)
	# the frame around the windshield and the back window, seen from the front and behind
	var d := Vector2(p.run, up).normalized(); var back := Vector2(p.rend - p.cend, up).normalized()
	for q in [[p.c0, d, -1.0, p.run], [p.cend, back, 1.0, p.rend - p.cend]]:
		var len_ := Vector2(q[3], up).length(); var rot := Vector3(atan2(q[1].x, q[1].y), 0, 0); var at := func(h: float) -> Vector3: return Vector3(0, b + q[1].y * h, q[0] + q[1].x * h + q[2] * -0.006)
		B.box("paint", Vector3(p.wc * 2.0 - 0.04, 0.06, 0.04), at.call(0.02), rot, 0.01); B.box(paint, Vector3(p.wr * 2.0 - 0.02, 0.07, 0.04), at.call(len_ - 0.045), rot, 0.01)
		for sd in [-1.0, 1.0]:
			var lean_ := atan2(p.wc - p.wr, len_); var x: float = (p.wc + p.wr) * 0.5 - 0.035; B.box("paint", Vector3(0.065, len_ - 0.02, 0.04), at.call(len_ * 0.5) + Vector3(sd * x, 0, 0), Vector3(rot.x, 0, sd * lean_), 0.01)
	if p.body == 4 or absf(p.cend - p.c0) < 9.0: B.box("trim", Vector3(p.wc * 1.7, 0.022, 0.05), Vector3(0, b + 0.018, p.c0 - 0.03), Vector3.ZERO, 0.006)
	for sd in [-0.32, 0.22]: B.box("trim", Vector3(0.46, 0.012, 0.012), Vector3(sd, b + 0.045, p.c0 + 0.0), Vector3(0, 0, 0.05), 0.003)      # wipers
	B.slab(paint, _poly([p.c0 + p.run - 0.05, top - 0.035, p.c0 + p.run - 0.02, top + 0.004, p.c0 + p.run + 0.16, top + 0.022, p.rend - 0.1, top + 0.022, p.rend + 0.015, top + 0.0, p.rend + 0.02, top - 0.035]), [Vector2(top - 0.04, p.wr + 0.012), Vector2(top, p.wr + 0.004), Vector2(top + 0.03, p.wr - 0.05)], 0.02)
	for i in 4: if p.body == 2: B.box(paint, Vector3(0.05, 0.014, maxf(p.rend - p.c0 - p.run - 0.5, 0.2)), Vector3((i - 1.5) * p.wr * 0.42, top + 0.024, (p.rend + p.c0 + p.run) * 0.5), Vector3.ZERO, 0.006)

## Seats, dash, wheel and windshield of a truck you can look into.
static func _inside(B: VehicleSculpt, p: Dictionary, z0: float, z1: float, y: float) -> void:
	var seat: float = clampf(z0 + 0.95, z0 + 0.5, z1 - 0.2)
	for sd in [-1.0, 1.0]:
		var x: float = sd * minf(p.w * 0.45, 0.42); B.box("fabric", Vector3(0.48, 0.14, 0.5), Vector3(x, y + 0.2, seat), Vector3(0.08, 0, 0), 0.045); B.box("fabric", Vector3(0.46, 0.6, 0.13), Vector3(x, y + 0.5, seat + 0.29), Vector3(-0.2, 0, 0), 0.05); B.box("fabric", Vector3(0.26, 0.17, 0.09), Vector3(x, y + 0.87, seat + 0.38), Vector3(-0.2, 0, 0), 0.035)
		B.box("trim", Vector3(0.4, 0.12, 0.36), Vector3(x, y + 0.08, seat), Vector3.ZERO, 0.01)
	B.tube("trim", [Vector3(-minf(p.w * 0.45, 0.42), p.belt - 0.08, z0 + 0.1), Vector3(-minf(p.w * 0.45, 0.42), p.belt + 0.05, z0 + 0.4)], 0.02, 6)
	var hub := Vector3(-minf(p.w * 0.45, 0.42), p.belt + 0.06, z0 + 0.42); var ax := Vector3(0, 0.45, 1).normalized(); var u := Vector3.RIGHT; var v := ax.cross(u); var ring := []
	for i in 16: var a := TAU * i / 16.0; ring.append(hub + (u * cos(a) + v * sin(a)) * 0.18)
	B.tube("trim", ring, 0.014, 6, true)
	for i in 3: var a := TAU * i / 3.0 + 0.5; B.tube("trim", [hub, hub + (u * cos(a) + v * sin(a)) * 0.17], 0.01, 5)
static func _open_top(B: VehicleSculpt, p: Dictionary, k: Dictionary) -> void:
	var y: float = maxf(0.08, p.belt - 0.62); var z0: float = p.c0; var z1: float = p.r - 0.06; var iw: float = p.w * 2.0 - 0.2
	B.box("dark", Vector3(iw, 0.05, z1 - z0), Vector3(0, y, (z0 + z1) * 0.5), Vector3.ZERO, 0.0)
	var bz0: float = p.hz - p.ar - 0.05; B.box("dark", Vector3(iw, maxf(p.top - y + 0.05, 0.05), maxf(z1 - bz0, 0.1)), Vector3(0, (y + p.top + 0.05) * 0.5, (z1 + bz0) * 0.5), Vector3.ZERO, 0.02)
	B.box("dark", Vector3(iw, 0.24, 0.24), Vector3(0, p.belt - 0.1, z0 + 0.14), Vector3.ZERO, 0.05); _inside(B, p, z0, minf(z1, p.hz), y)
	# windshield
	var d := Vector2(p.run, p.ctop - p.belt); var l := d.length(); var rot := Vector3(atan2(d.x, d.y), 0, 0); var x: float = p.wc - 0.06; var x1: float = p.wr
	B.box("glass", Vector3(minf(x, x1) * 2.0 - 0.03, l - 0.05, 0.012), Vector3(0, p.belt + d.y * 0.5, p.c0 + d.x * 0.5), rot, 0.002)
	B.tube("paint", [Vector3(-x, p.belt - 0.01, p.c0), Vector3(-x1, p.ctop - 0.03, p.c0 + p.run - 0.015), Vector3(-x1 + 0.05, p.ctop, p.c0 + p.run), Vector3(x1 - 0.05, p.ctop, p.c0 + p.run), Vector3(x1, p.ctop - 0.03, p.c0 + p.run - 0.015), Vector3(x, p.belt - 0.01, p.c0)], 0.03, 8)
	B.box("paint", Vector3(x * 2.0, 0.05, 0.05), Vector3(0, p.belt + 0.015, p.c0), rot, 0.012)
	if k.cage != 2:      # every open truck has at least one hoop
		var hz: float = minf(p.c0 + 1.35, p.r - 0.3); B.tube("trim", [Vector3(-p.w + 0.14, y, hz), Vector3(-p.wr + 0.04, p.ctop - 0.06, hz), Vector3(-p.wr + 0.14, p.ctop + 0.02, hz), Vector3(p.wr - 0.14, p.ctop + 0.02, hz), Vector3(p.wr - 0.04, p.ctop - 0.06, hz), Vector3(p.w - 0.14, y, hz)], 0.032, 8)
		for sd in [-1.0, 1.0]: B.tube("trim", [Vector3(sd * (p.wr - 0.1), p.ctop - 0.02, hz), Vector3(sd * (p.w - 0.16), p.belt - 0.15, minf(hz + 0.75, p.r - 0.12))], 0.028, 8)
		if k.two_tone in [1, 3]: B.slab("second", _poly([p.c0 + p.run - 0.02, p.ctop + 0.02, p.c0 + p.run, p.ctop + 0.05, hz + 0.1, p.ctop + 0.05, hz + 0.12, p.ctop + 0.02]), [Vector2(0, p.wr - 0.02)], 0.012)      # a little roof

static func _load_bed(B: VehicleSculpt, p: Dictionary, k: Dictionary) -> void:
	var b0: float = p.b0; var r: float = p.r; var bl := r - b0; var mid := (r + b0) * 0.5; var w: float = p.w; var bev: float = k.round
	if p.back in [0, 3]:
		var fl: float = p.floor; var wide := _wide(p, w); wide[-1] = Vector2(p.belt + 0.02, w - 0.03)
		for a in _cut(_poly([b0, -0.1, b0, p.belt, r - 0.02, p.belt, r, p.belt - 0.02, r, 0.02, r - 0.03, -0.02]), [_hole(p, k, p.hz)]): B.slab("paint", a, wide, bev * 0.7, 0.07)
		B.box("dark", Vector3(w * 2.0 - 0.16, 0.05, bl - 0.03), Vector3(0, fl, mid), Vector3.ZERO, 0.0)
		for i in 7: B.box("iron", Vector3(0.07, 0.014, bl - 0.12), Vector3((i - 3) * (w * 2.0 - 0.36) / 7.0, fl + 0.03, mid), Vector3.ZERO, 0.004)
		B.box("paint", Vector3(w * 2.0 - 0.12, p.belt - fl + 0.02, 0.05), Vector3(0, (p.belt + fl) * 0.5 - 0.005, b0 + 0.028), Vector3.ZERO, 0.012); B.box("paint", Vector3(w * 2.0 - 0.13, p.belt - 0.12, 0.055), Vector3(0, (p.belt + 0.1) * 0.5, r - 0.028), Vector3.ZERO, 0.014)
		B.box("paint", Vector3(w * 2.0 - 0.42, (p.belt - 0.1) * 0.55, 0.02), Vector3(0, (p.belt + 0.1) * 0.5, r + 0.002), Vector3.ZERO, 0.009); B.box("trim", Vector3(0.2, 0.05, 0.02), Vector3(0, p.belt - 0.09, r + 0.008), Vector3.ZERO, 0.008)
		for sd in [-1.0, 1.0]: B.box("trim", Vector3(0.09, 0.02, bl - 0.03), Vector3(sd * (w - 0.062), p.belt + 0.008, mid), Vector3.ZERO, 0.007); B.box("dark", Vector3(0.16, maxf(p.top - fl + 0.12, 0.03), p.ar * 1.7), Vector3(sd * (w - 0.17), fl + maxf(p.top - fl + 0.12, 0.03) * 0.5, p.hz), Vector3.ZERO, 0.02)
		if p.back == 3:
			var t := box_top(p, k); B.slab("canvas", _poly([b0 + 0.02, p.belt, b0 + 0.04, t - 0.12, b0 + 0.16, t, r - 0.12, t, r - 0.02, t - 0.12, r, p.belt]), [Vector2(p.belt, w - 0.03), Vector2(p.belt + (t - p.belt) * 0.62, w - 0.06), Vector2(t - 0.05, w - 0.24), Vector2(t, w - 0.42)], 0.05)
			for i in 4: B.box("fabric", Vector3(w * 2.0 - 0.03, 0.03, 0.03), Vector3(0, p.belt + 0.03, 0) + Vector3(0, 0, b0 + 0.1 + (bl - 0.2) * i / 3.0), Vector3.ZERO, 0.01)
			B.box("fabric", Vector3(w * 1.3, (t - p.belt) * 0.62, 0.02), Vector3(0, p.belt + (t - p.belt) * 0.42, r + 0.0), Vector3(-0.03, 0, 0), 0.01)
	elif p.back == 1:
		var y: float = p.deck; B.box("trim", Vector3(w * 2.0 + 0.04, 0.1, bl), Vector3(0, y, mid), Vector3.ZERO, 0.02)
		for i in 9: B.box("wood", Vector3((w * 2.0 - 0.06) / 9.0 - 0.012, 0.03, bl - 0.04), Vector3((i - 4) * (w * 2.0 - 0.06) / 9.0, y + 0.055, mid), Vector3.ZERO, 0.005)
		for i in 5: for sd in [-1.0, 1.0]: B.box("iron", Vector3(0.05, 0.12, 0.09), Vector3(sd * (w + 0.03), y, b0 + 0.18 + (bl - 0.36) * i / 4.0), Vector3.ZERO, 0.012)
		var t: float = p.ctop - 0.02; B.tube("trim", [Vector3(-w + 0.1, y, b0 + 0.05), Vector3(-w + 0.12, t - 0.06, b0 + 0.05), Vector3(-w + 0.2, t, b0 + 0.05), Vector3(w - 0.2, t, b0 + 0.05), Vector3(w - 0.12, t - 0.06, b0 + 0.05), Vector3(w - 0.1, y, b0 + 0.05)], 0.035, 8)
		for i in 5: B.tube("trim", [Vector3((i - 2) * (w - 0.2) * 0.5, y, b0 + 0.05), Vector3((i - 2) * (w - 0.2) * 0.5, t, b0 + 0.05)], 0.014, 6)
		B.box("dark", Vector3(0.9, 0.12, bl - 0.1), Vector3(0, y - 0.1, mid), Vector3.ZERO, 0.01)
	elif p.back == 2:
		var y: float = p.deck - 0.02; var t := box_top(p, k); B.slab("second", _poly([b0, y, b0, t - 0.03, b0 + 0.03, t, r - 0.03, t, r, t - 0.03, r, y]), [Vector2(0, w + 0.01)], 0.02); B.box("trim", Vector3(w * 2.0 + 0.05, 0.1, bl + 0.02), Vector3(0, y - 0.02, mid), Vector3.ZERO, 0.02)
		for i in 4: for sd in [-1.0, 1.0]: B.box("second", Vector3(0.02, t - y - 0.16, 0.05), Vector3(sd * (w + 0.015), (y + t) * 0.5 + 0.02, b0 + bl * (i + 0.5) / 4.0), Vector3.ZERO, 0.008)
		B.tube("seam", [Vector3(0, y + 0.08, r + 0.001), Vector3(0, t - 0.06, r + 0.001)], 0.008, 4)
		for sd in [-1.0, 1.0]: B.tube("steel", [Vector3(sd * 0.08, y + 0.1, r + 0.02), Vector3(sd * 0.08, t - 0.1, r + 0.02)], 0.012, 6); B.box("steel", Vector3(0.05, 0.05, 0.04), Vector3(sd * (w - 0.04), y + 0.3, r), Vector3.ZERO, 0.01); B.box("steel", Vector3(0.05, 0.05, 0.04), Vector3(sd * (w - 0.04), t - 0.3, r), Vector3.ZERO, 0.01)
		B.box("dark", Vector3(0.9, 0.12, bl - 0.1), Vector3(0, y - 0.12, mid), Vector3.ZERO, 0.01)
	else:
		var y: float = p.floor
		for sd in [-1.0, 1.0]:
			for a in _cut(_poly([b0, -0.08, b0, p.belt + 0.12, r, p.belt + 0.12, r, 0.0]), [_hole(p, k, p.hz)]): var keep := B.move; B.slab("second", a, [Vector2(0, w)], 0.015, 0.4); B.move = keep; break
			for i in 3: var z: float = b0 + bl * (i + 0.5) / 3.0; B.tube("seam", [Vector3(sd * (w + 0.0), maxf(p.top + 0.06, 0.1), z - bl / 6.4), Vector3(sd * (w + 0.0), p.belt + 0.09, z - bl / 6.4), Vector3(sd * (w + 0.0), p.belt + 0.09, z + bl / 6.4), Vector3(sd * (w + 0.0), maxf(p.top + 0.06, 0.1), z + bl / 6.4)], 0.005, 4, true); B.box("steel", Vector3(0.02, 0.04, 0.09), Vector3(sd * (w + 0.005), p.belt + 0.03, z), Vector3.ZERO, 0.006)
		B.box("dark", Vector3(w * 2.0 - 0.7, 0.05, bl), Vector3(0, y, mid), Vector3.ZERO, 0.0); B.box("second", Vector3(w * 2.0 - 0.7, p.belt - 0.1, 0.05), Vector3(0, (p.belt + 0.1) * 0.5, r - 0.03), Vector3.ZERO, 0.01); B.box("second", Vector3(w * 2.0 - 0.7, p.belt - y, 0.05), Vector3(0, (p.belt + y) * 0.5, b0 + 0.03), Vector3.ZERO, 0.01)
	if p.back in [1, 2]:      # these need their own mudguards
		for sd in [-1.0, 1.0]: B.flare("trim", p.hz, p.ay, minf(p.ar - 0.03, (p.deck - 0.06 - p.ay) / 0.9), p.w - 0.36, sd, 0.36, 0.02)

static func _round_lamp(B: VehicleSculpt, at: Vector3, r: float, way := Vector3.FORWARD, lens := "lamp", ring := "chrome") -> void:
	B.lathe(ring, [Vector2(r * 1.05, -0.02), Vector2(r * 1.22, 0.012), Vector2(r * 1.12, 0.03), Vector2(r, 0.018)], at, way, 22); B.lathe(lens, [Vector2(r * 1.02, 0.012), Vector2(r * 0.75, 0.026), Vector2(r * 0.4, 0.033), Vector2(0, 0.035)], at, way, 22)
static func _face(B: VehicleSculpt, p: Dictionary, k: Dictionary) -> void:
	var z: float = p.f; var w: float = p.narrow; var y0 := 0.15; var y1: float = (p.nose_y - 0.05 if p.body != 4 else minf(p.belt - 0.06, 0.72)); var h := y1 - y0; var my := (y0 + y1) * 0.5; var lx := lamp_x(p); var ly := minf(lamp_y(p), y1 - 0.12); var face := int(k.face); var r := clampf(h * 0.28, 0.06, 0.115)
	if face == 2:
		for i in 3: B.box("well", Vector3((w - r * 2.0 - 0.1) * 2.0 * [0.86, 1.0, 0.72][i], h * 0.17, 0.03), Vector3(0, y0 + h * (0.8 - i * 0.28), z - 0.002), Vector3.ZERO, 0.012)
		for sd in [-1.0, 1.0]: _round_lamp(B, Vector3(sd * minf(lx, w - r - 0.05), ly, z - 0.005), r * 0.95)
	elif face == 3:
		B.box("well", Vector3(w * 2.0 - 0.14, h * 0.8, 0.03), Vector3(0, my - 0.02, z - 0.003), Vector3.ZERO, 0.012); B.box("lamp", Vector3(w * 2.0 - 0.2, 0.034, 0.03), Vector3(0, y1 - 0.045, z - 0.016), Vector3.ZERO, 0.01)
		for sd in [-1.0, 1.0]: for i in 2: B.box("lamp", Vector3(0.13, 0.055, 0.03), Vector3(sd * (w - 0.17), y1 - 0.12 - i * 0.075, z - 0.014), Vector3.ZERO, 0.01)
		for i in 4: B.box("trim", Vector3(w * 1.15, 0.014, 0.03), Vector3(0, y0 + h * (0.12 + i * 0.16), z - 0.012), Vector3.ZERO, 0.004)
	else:
		var gw := w * 2.0 - 0.1; B.box("dark", Vector3(gw, h, 0.035), Vector3(0, my, z - 0.003), Vector3.ZERO, 0.014); var iw: float = (lx - r * 1.35) * 2.0 if face != 4 else (lx - r * 1.9) * 2.0; iw = maxf(iw, 0.3)
		B.box("chrome", Vector3(gw + 0.02, 0.022, 0.04), Vector3(0, y1, z - 0.008), Vector3.ZERO, 0.008); B.box("chrome", Vector3(gw + 0.02, 0.022, 0.04), Vector3(0, y0, z - 0.008), Vector3.ZERO, 0.008)
		if face == 0: for i in 11: B.box("chrome", Vector3(0.016, h * 0.84, 0.03), Vector3((i - 5) * iw / 11.0, my, z - 0.016), Vector3.ZERO, 0.005)
		else: for i in 5: B.box("chrome", Vector3(iw * 0.97, 0.016, 0.03), Vector3(0, y0 + h * (i + 1) / 6.0, z - 0.016), Vector3.ZERO, 0.005)
		for sd in [-1.0, 1.0]:
			if face == 0: _round_lamp(B, Vector3(sd * lx, ly, z - 0.018), r)
			elif face == 1: B.box("chrome", Vector3(0.23, 0.17, 0.035), Vector3(sd * lx, ly, z - 0.018), Vector3.ZERO, 0.012); B.box("lamp", Vector3(0.2, 0.14, 0.03), Vector3(sd * lx, ly, z - 0.028), Vector3.ZERO, 0.012)
			else: for q in [-0.8, 0.8]: _round_lamp(B, Vector3(sd * (lx - 0.02 + q * r * 0.95), ly, z - 0.018), r * 0.68)
	for sd in [-1.0, 1.0]: B.box("amber", Vector3(0.15, 0.045, 0.03), Vector3(sd * (lx + 0.0), maxf(y0 + 0.045, ly - r - 0.075), z - 0.024), Vector3.ZERO, 0.01)
	B.box("second", Vector3(0.3, 0.09, 0.008), Vector3(0, 0.0, z - 0.012) if p.body == 4 else Vector3(0, y0 - 0.075, z - 0.01), Vector3.ZERO, 0.003)
	if p.body == 4: B.box("paint", Vector3(w * 2.0 - 0.3, 0.05, 0.02), Vector3(0, p.belt - 0.005, z - 0.004), Vector3.ZERO, 0.008)

static func _fenders(B: VehicleSculpt, p: Dictionary, k: Dictionary) -> void:
	var out: float = k.fender_out; var style := int(k.fender); var rear: bool = p.back in [0, 3, 4] or not p.body in [0, 1, 4]
	for z: float in [-p.hz, p.hz] if rear else [-p.hz]:
		for sd in [-1.0, 1.0]:
			var x: float = p.w - 0.012
			if style == 2: B.flare("trim", z, p.ay, p.ar - 0.012, x - 0.01, sd, out, 0.035, 0.06, PI - 0.06)
			elif style in [1, 3]:
				var r: float = p.ar; var from: float = (p.narrow - 0.03 if z < 0.0 else p.w - 0.03) if style == 1 else p.w - 0.03; var wide: float = p.w + out - from; var th := 0.03 if style == 1 else 0.055; var m := "trim" if style == 1 else "paint"; var pts := [Vector2(-1.16, 0.05), Vector2(-0.64, 0.92), Vector2(0.64, 0.92), Vector2(1.16, 0.05)]
				if style == 1 and z < 0.0 and p.narrow < p.w: pts = [Vector2(-1.2, 0.55), Vector2(-0.9, 0.93), Vector2(0.66, 0.93), Vector2(1.12, 0.05)]
				for i in 3:
					var a: Vector2 = pts[i] * r + Vector2(0, p.ay); var b: Vector2 = pts[i + 1] * r + Vector2(0, p.ay); var c := (a + b) * 0.5; var d := b - a
					B.box(m, Vector3(wide, th, d.length() + th * 0.7), Vector3(sd * (from + wide * 0.5), c.y, z + c.x), Vector3(-atan2(d.y, d.x), 0, 0), 0.01)
	if int(k.extras) >= 1 and p.body != 3 or int(k.extras) >= 1 and p.body == 3:
		for sd in [-1.0, 1.0]:
			var z: float = p.c0 + 0.16 if p.body != 4 else p.c0 + 0.02; var y: float = p.belt + 0.15; var x: float = p.wc + 0.15; B.tube("trim", [Vector3(sd * (p.wc - 0.02), p.belt + 0.03, z), Vector3(sd * (x - 0.03), y - 0.05, z - 0.01)], 0.012, 6); B.box("trim", Vector3(0.17, 0.19, 0.055), Vector3(sd * x, y, z), Vector3(0, sd * -0.12, 0), 0.022); B.box("polish", Vector3(0.14, 0.155, 0.01), Vector3(sd * x, y, z + 0.027), Vector3(0, sd * -0.12, 0), 0.004)
	if int(k.extras) >= 2: B.tube("dark", [Vector3(p.w - 0.16, p.belt, p.c0 - 0.12), Vector3(p.w - 0.15, p.belt + 0.75, p.c0 - 0.02)], 0.004, 4); B.lathe("dark", [Vector2(0.022, 0), Vector2(0.016, 0.03), Vector2(0, 0.034)], Vector3(p.w - 0.16, p.belt - 0.005, p.c0 - 0.12), Vector3.UP, 10)
	if int(k.extras) >= 3: for sd in [-1.0, 1.0]: B.box("rubber", Vector3(0.32, 0.36, 0.015), Vector3(sd * (p.w - 0.14), 0.02, p.hz + p.ar + 0.02), Vector3(-0.08, 0, 0), 0.004)
	if int(k.steps) > 0:
		var a: float = -p.hz + p.ar + 0.06; var b: float = p.hz - p.ar - 0.06
		if b - a > 0.3:
			for sd in [-1.0, 1.0]:
				var x: float = p.w + (0.07 if k.steps == 1 else 0.05)
				if k.steps == 1: B.tube("trim", [Vector3(sd * (p.w - 0.12), -0.12, a), Vector3(sd * x, -0.17, a + 0.12), Vector3(sd * x, -0.17, b - 0.12), Vector3(sd * (p.w - 0.12), -0.12, b)], 0.036, 8)
				else: B.box("trim", Vector3(0.09, 0.07, b - a), Vector3(sd * x, -0.13, (a + b) * 0.5), Vector3.ZERO, 0.014); B.tube("trim", [Vector3(sd * (x - 0.02), -0.12, a + 0.04), Vector3(sd * (x + 0.12), -0.1, a + 0.22), Vector3(sd * (x + 0.12), -0.1, b - 0.22), Vector3(sd * (x - 0.02), -0.12, b - 0.04)], 0.026, 8)
				for i in 3: B.box("dark", Vector3(0.3, 0.04, 0.05), Vector3(sd * (p.w - 0.16), -0.13, lerpf(a + 0.2, b - 0.2, i / 2.0)), Vector3.ZERO, 0.008)

static func _tail(B: VehicleSculpt, p: Dictionary, k: Dictionary) -> void:
	var r: float = p.r; var flat: bool = p.body in [0, 1, 4] and p.back in [1, 2]; var y: float = p.belt - 0.17 if not flat else p.deck - 0.1; var h := clampf(p.belt - 0.35, 0.14, 0.24)
	for sd in [-1.0, 1.0]:
		var x: float = p.w - 0.1 if not flat else p.w - 0.22
		B.box("trim", Vector3(0.3, 0.1, 0.05) if flat else Vector3(0.13, h + 0.03, 0.03), Vector3(sd * x, y, r + (0.0 if flat else 0.004)), Vector3.ZERO, 0.01)
		if flat: B.box("tail", Vector3(0.17, 0.07, 0.03), Vector3(sd * (x + 0.04), y, r + 0.022), Vector3.ZERO, 0.01); B.box("amber", Vector3(0.07, 0.07, 0.03), Vector3(sd * (x - 0.095), y, r + 0.022), Vector3.ZERO, 0.01)
		else: B.box("tail", Vector3(0.1, h * 0.55, 0.03), Vector3(sd * x, y + h * 0.2, r + 0.016), Vector3.ZERO, 0.01); B.box("amber", Vector3(0.1, h * 0.17, 0.03), Vector3(sd * x, y - h * 0.18, r + 0.016), Vector3.ZERO, 0.008); B.box("lens", Vector3(0.1, h * 0.17, 0.03), Vector3(sd * x, y - h * 0.38, r + 0.016), Vector3.ZERO, 0.008)
	if p.body == 2:      # a back door
		var w: float = p.w - 0.2
		for sd in [-1.0, 1.0]: B.tube("seam", [Vector3(sd * w, 0.08, r + 0.001), Vector3(sd * w, p.belt - 0.01, r + 0.001)], 0.005, 4)
		B.tube("seam", [Vector3(-w, 0.08, r + 0.001), Vector3(w, 0.08, r + 0.001)], 0.005, 4); B.box("trim", Vector3(0.16, 0.035, 0.02), Vector3(0.0 if k.spare != 1 else w - 0.14, p.belt - 0.1, r + 0.008), Vector3.ZERO, 0.008)
	B.box("second", Vector3(0.3, 0.09, 0.008), Vector3(-0.45, maxf(p.belt * 0.45, 0.25) if not flat else p.deck - 0.1, r + 0.017), Vector3.ZERO, 0.003)
	var ex: float = p.w - 0.3; B.tube("steel", [Vector3(ex, -0.12, p.hz + 0.1), Vector3(ex, -0.09, r - 0.05), Vector3(ex + 0.02, -0.11, r + 0.07)], 0.032, 8)

static func _under(B: VehicleSculpt, p: Dictionary, k: Dictionary) -> void:
	var f: float = p.f + 0.1; var r: float = p.r - 0.08; var l := r - f; var mid := (f + r) * 0.5
	for sd in [-1.0, 1.0]: B.box("dark", Vector3(0.08, 0.14, l), Vector3(sd * 0.42, -0.05, mid), Vector3.ZERO, 0.01)
	for i in 5: B.box("dark", Vector3(0.84, 0.09, 0.09), Vector3(0, -0.05, lerpf(f + 0.06, r - 0.06, i / 4.0)), Vector3.ZERO, 0.01)
	B.box("iron", Vector3(0.42, 0.26, 0.62), Vector3(0, -0.02, -p.hz + 0.75), Vector3.ZERO, 0.05); B.box("iron", Vector3(0.5, 0.2, 0.34), Vector3(0.06, -0.07, -p.hz + 1.18), Vector3.ZERO, 0.05); B.box("iron", Vector3(0.5, 0.34, 0.6), Vector3(0, 0.12, -p.hz + 0.05), Vector3.ZERO, 0.05)
	B.box("dark", Vector3(0.34, 0.2, 0.7), Vector3(-0.62, -0.05, clampf(p.hz - p.ar - 0.4, -p.hz + 1.0, 9.0)), Vector3.ZERO, 0.04); B.tube("steel", [Vector3(0.24, -0.08, -p.hz + 0.5), Vector3(0.3, -0.12, 0.0), Vector3(0.34, -0.12, p.hz - p.ar - 0.1)], 0.028, 8); B.lathe("steel", [Vector2(0, -0.28), Vector2(0.085, -0.27), Vector2(0.095, 0.0), Vector2(0.085, 0.27), Vector2(0, 0.28)], Vector3(0.34, -0.12, clampf(p.hz - p.ar - 0.32, -p.hz + 1.0, 9.0)), Vector3.BACK, 12)
	if p.body in [0, 1, 4]: B.box("well", Vector3(0.84, 0.16, p.r - p.cend), Vector3(0, 0.12, (p.r + p.cend) * 0.5), Vector3.ZERO, 0.0)

static func _cage(B: VehicleSculpt, p: Dictionary, k: Dictionary) -> void:
	if p.body == 5 or int(k.cage) == 0: return
	var t: float = p.ctop + 0.07; var wr: float = p.wr + 0.05; var m := "trim"; var r := 0.03
	if int(k.cage) == 1 and p.body in [0, 1, 4] and p.back in [0, 1]:
		var z: float = p.b0 + 0.16; var y: float = p.belt if p.back == 0 else p.deck; B.tube(m, [Vector3(-p.w + 0.1, y, z), Vector3(-wr + 0.02, t - 0.1, z), Vector3(-wr + 0.12, t, z), Vector3(wr - 0.12, t, z), Vector3(wr - 0.02, t - 0.1, z), Vector3(p.w - 0.1, y, z)], 0.036, 8)
		for sd in [-1.0, 1.0]: B.tube(m, [Vector3(sd * (wr - 0.07), t - 0.05, z), Vector3(sd * (p.w - 0.12), y + 0.02, minf(z + 0.85, p.r - 0.15))], 0.032, 8)
		B.tube(m, [Vector3(-wr + 0.05, (t + y) * 0.55, z), Vector3(wr - 0.05, (t + y) * 0.55, z)], 0.026, 8); return
	if int(k.cage) == 1: return      # the open top already has one, a closed cab hides it
	var z0: float = p.f + 0.12; var zb: float = p.rend + 0.05 if p.body != 3 else minf(p.c0 + p.run + 1.35, p.r - 0.25); var ends := []
	for sd in [-1.0, 1.0]:
		var x: float = p.w + 0.03; var top_f := Vector3(sd * wr, t, p.c0 + p.run + 0.02); var base := Vector3(sd * (p.narrow + 0.03), p.nose_y + 0.05, z0); var cowl := Vector3(sd * x, p.belt + 0.05, p.c0 - 0.06); var back := Vector3(sd * wr, t, zb); var y1: float = p.belt + 0.03 if not (p.body in [0, 1, 4] and p.back == 1) else p.deck + 0.06; var foot := Vector3(sd * (p.w - 0.02), y1, minf(zb + 0.95, p.r - 0.08))
		B.tube(m, [Vector3(sd * (p.narrow - 0.05), 0.2, p.f - 0.05), base, cowl, top_f, back, foot] if p.body != 4 else [Vector3(sd * (p.narrow + 0.02), 0.05, p.f - 0.05), Vector3(sd * (p.w + 0.02), p.belt, p.f - 0.04), top_f, back, foot], r, 8)
		B.tube(m, [Vector3(sd * x, -0.06, zb), Vector3(sd * x, p.belt, zb), back], r, 8); B.tube(m, [Vector3(sd * x, -0.05, p.c0 + 0.02), cowl], r, 8); ends.append([base, cowl, top_f, back, foot])
	for i in [2, 3]: B.tube(m, [ends[0][i], ends[1][i]], r, 8)
	B.tube(m, [ends[0][2].lerp(ends[0][3], 0.5), ends[1][2].lerp(ends[1][3], 0.5)], r * 0.85, 8); B.tube(m, [ends[0][3], ends[1][4]], r * 0.8, 8); B.tube(m, [ends[1][3], ends[0][4]], r * 0.8, 8)

static func _rack(B: VehicleSculpt, p: Dictionary, k: Dictionary, t: Truck) -> void:
	if int(k.rack) == 0 or p.body in [3, 5]: return
	var a: float = p.c0 + p.run + 0.12; var b: float = p.rend - 0.06; var y: float = p.ctop + 0.09; var w: float = p.wr - 0.06
	if b - a < 0.4: return
	B.tube("trim", [Vector3(-w, y, a), Vector3(w, y, a), Vector3(w, y, b), Vector3(-w, y, b)], 0.018, 6, true); B.tube("trim", [Vector3(-w, y + 0.1, a + 0.05), Vector3(w, y + 0.1, a + 0.05), Vector3(w, y + 0.1, b), Vector3(-w, y + 0.1, b)], 0.016, 6, true)
	var n := maxi(3, int((b - a) / 0.22))
	for i in n: var z := lerpf(a + 0.06, b - 0.06, i / float(n - 1)); B.box("trim", Vector3(w * 2.0, 0.014, 0.05), Vector3(0, y + 0.0, z), Vector3.ZERO, 0.004)
	for sd in [-1.0, 1.0]: for i in 4: var z := lerpf(a + 0.05, b, i / 3.0); B.tube("trim", [Vector3(sd * w, y + 0.1, z), Vector3(sd * w, y, z), Vector3(sd * (w + 0.02), y - 0.09, z)], 0.014, 6)
	if int(k.rack) == 2:
		var l := b - a; B.box("gear", Vector3(0.62, 0.2, minf(0.42, l * 0.4)), Vector3(-w + 0.4, y + 0.12, b - minf(0.42, l * 0.4) * 0.5 - 0.05), Vector3(0, 0.04, 0), 0.025); B.box("iron", Vector3(0.5, 0.17, minf(0.36, l * 0.35)), Vector3(w - 0.33, y + 0.1, b - 0.26), Vector3(0, -0.06, 0), 0.03); B.lathe("canvas", [Vector2(0, -0.42), Vector2(0.09, -0.41), Vector2(0.1, 0), Vector2(0.09, 0.41), Vector2(0, 0.42)], Vector3(0, y + 0.11, a + l * 0.35), Vector3.RIGHT, 12); B.box("red", Vector3(0.14, 0.32, 0.2), Vector3(w - 0.12, y + 0.17, a + l * 0.45), Vector3.ZERO, 0.025)

static func _bumpers(F: VehicleSculpt, R: VehicleSculpt, p: Dictionary, k: Dictionary, t: Truck) -> void:
	var f: float = p.f; var r: float = p.r; var w: float = p.w; var a := t.level("armor"); var y := 0.03; var buggy: bool = p.body == 5
	match int(k.bumper_f) if not buggy else 0:
		1: F.box("chrome", Vector3(w * 2.0 - 0.02, 0.17, 0.09), Vector3(0, y, f - 0.1), Vector3.ZERO, 0.035); for sd in [-1.0, 1.0]: F.box("chrome", Vector3(0.07, 0.17, 0.3), Vector3(sd * (w - 0.03), y, f + 0.0), Vector3(0, sd * 0.16, 0), 0.03); F.box("rubber", Vector3(0.06, 0.2, 0.05), Vector3(sd * 0.36, y, f - 0.15), Vector3.ZERO, 0.018)
		2:
			F.slab("trim", _poly([f - 0.24, y - 0.05, f - 0.24, y + 0.08, f - 0.19, y + 0.13, f - 0.03, y + 0.13, f - 0.03, y - 0.09, f - 0.14, y - 0.12]), [Vector2(0, 0.56)], 0.012)
			for sd in [-1.0, 1.0]: F.box("trim", Vector3(w - 0.46, 0.19, 0.12), Vector3(sd * (0.5 + (w - 0.46) * 0.5), y + 0.03, f - 0.1), Vector3(0, sd * -0.2, sd * 0.1), 0.02); _round_lamp(F, Vector3(sd * 0.68, y + 0.02, f - 0.18), 0.045, Vector3.FORWARD, "lens", "trim")
		3:
			for q in [[0.1, 0.0], [-0.07, 0.05]]: F.tube("trim", [Vector3(-w + 0.05, y + q[0], f + 0.12), Vector3(-w + 0.14, y + q[0], f - 0.12), Vector3(-0.4, y + q[0], f - 0.2 + q[1]), Vector3(0.4, y + q[0], f - 0.2 + q[1]), Vector3(w - 0.14, y + q[0], f - 0.12), Vector3(w - 0.05, y + q[0], f + 0.12)], 0.034, 8)
			for x in [-0.4, 0.4, -w + 0.16, w - 0.16]: F.tube("trim", [Vector3(x, y + 0.1, f - (0.2 if absf(x) < 0.5 else 0.12)), Vector3(x, y - 0.07, f - (0.15 if absf(x) < 0.5 else 0.1))], 0.026, 6)
		4: F.box("trim", Vector3(1.08, 0.17, 0.17), Vector3(0, y + 0.02, f - 0.11), Vector3.ZERO, 0.028); F.box("trim", Vector3(0.9, 0.04, 0.24), Vector3(0, y + 0.11, f - 0.13), Vector3.ZERO, 0.012)
	if int(k.bumper_f) > 1 and not buggy: for sd in [-1.0, 1.0]: F.tube("red", [Vector3(sd * 0.42, y - 0.03, f - 0.2), Vector3(sd * 0.42, y - 0.045, f - 0.27), Vector3(sd * 0.42, y + 0.01, f - 0.295), Vector3(sd * 0.42, y + 0.045, f - 0.26), Vector3(sd * 0.42, y + 0.035, f - 0.2)], 0.014, 6)
	match int(k.bumper_r) if not buggy else 0:
		1: R.box("chrome", Vector3(w * 2.0 - 0.04, 0.16, 0.1), Vector3(0, y, r + 0.09), Vector3.ZERO, 0.03); R.box("rubber", Vector3(w * 1.2, 0.02, 0.09), Vector3(0, y + 0.08, r + 0.09), Vector3.ZERO, 0.005)
		2: R.box("trim", Vector3(w * 2.0 - 0.06, 0.18, 0.16), Vector3(0, y, r + 0.09), Vector3.ZERO, 0.028); for sd in [-1.0, 1.0]: _round_lamp(R, Vector3(sd * 0.62, y + 0.01, r + 0.165), 0.042, Vector3.BACK, "tail", "trim")
		3: for q in [0.09, -0.07]: R.tube("trim", [Vector3(-w + 0.06, y + q, r - 0.1), Vector3(-w + 0.12, y + q, r + 0.1), Vector3(w - 0.12, y + q, r + 0.1), Vector3(w - 0.06, y + q, r - 0.1)], 0.034, 8)
	R.box("iron", Vector3(0.1, 0.1, 0.2), Vector3(0, y - 0.05, r + 0.1), Vector3.ZERO, 0.012)
	if a > 0 and not buggy:      # the bull bar
		var top: float = minf(p.nose_y * 0.86, 0.72); F.tube("trim", [Vector3(-0.44, y, f - 0.2), Vector3(-0.44, top - 0.08, f - 0.19), Vector3(-0.36, top, f - 0.18), Vector3(0.36, top, f - 0.18), Vector3(0.44, top - 0.08, f - 0.19), Vector3(0.44, y, f - 0.2)], 0.032, 8); F.tube("trim", [Vector3(-0.44, top * 0.62, f - 0.19), Vector3(0.44, top * 0.62, f - 0.19)], 0.024, 8)
		for sd in [-1.0, 1.0]: F.tube("trim", [Vector3(sd * 0.43, top * 0.62, f - 0.19), Vector3(sd * (p.narrow - 0.06), top * 0.55, f - 0.13), Vector3(sd * (p.narrow - 0.05), y + 0.06, f - 0.1)], 0.024, 8)

static func _upgrades(B: VehicleSculpt, F: VehicleSculpt, p: Dictionary, k: Dictionary, t: Truck) -> void:
	var f: float = p.f; var a := t.level("armor")
	if a > 1:
		F.box("polish", Vector3(0.92, 0.02, 0.62), Vector3(0, -0.12, f + 0.16), Vector3(-0.32, 0, 0), 0.004); B.box("polish", Vector3(0.62, 0.02, 0.95), Vector3(0, -0.19, -p.hz + 1.0), Vector3.ZERO, 0.004)
		if int(k.steps) == 0: for sd in [-1.0, 1.0]: B.box("trim", Vector3(0.09, 0.08, maxf(p.hz * 2.0 - p.ar * 2.0 - 0.1, 0.2)), Vector3(sd * (p.w - 0.01), -0.14, 0), Vector3.ZERO, 0.014)
	if t.level("winch") > 0:
		var z := f - 0.17; var y := 0.19; F.lathe("steel", [Vector2(0, -0.17), Vector2(0.075, -0.17), Vector2(0.075, -0.15), Vector2(0.045, -0.145), Vector2(0.052, 0.0), Vector2(0.045, 0.145), Vector2(0.075, 0.15), Vector2(0.075, 0.17), Vector2(0, 0.17)], Vector3(0, y + 0.02, z), Vector3.RIGHT, 14)
		for sd in [-1.0, 1.0]: F.box("coat", Vector3(0.13, 0.15, 0.17), Vector3(sd * 0.24, y + 0.02, z), Vector3.ZERO, 0.03)
		F.box("steel", Vector3(0.26, 0.08, 0.03), Vector3(0, y - 0.03, f - 0.262), Vector3.ZERO, 0.01)
		if not t.winch_on: F.tube("red", [Vector3(0, y - 0.03, f - 0.28), Vector3(0.0, y - 0.075, f - 0.31), Vector3(0.035, y - 0.11, f - 0.31), Vector3(0.0, y - 0.13, f - 0.31), Vector3(-0.03, y - 0.1, f - 0.31)], 0.01, 6)
	if t.level("snorkel") > 0:
		var s := 1.0 if int(k.snork) == 0 else -1.0; var x: float = p.w - 0.02 if p.narrow == p.w else p.narrow + 0.02; var hi: float = p.ctop
		if p.body == 5: B.tube("coat", [Vector3(s * 0.3, p.belt, p.hz - 0.3), Vector3(s * 0.3, hi + 0.1, p.hz - 0.35)], 0.045, 10); B.box("coat", Vector3(0.12, 0.13, 0.14), Vector3(s * 0.3, hi + 0.15, p.hz - 0.37), Vector3.ZERO, 0.03)
		else:
			var z0: float = p.c0 - 0.2 if p.body != 4 else p.cend - 0.02; var post: Array = [Vector3(s * (x - 0.05), p.belt - 0.12, z0 - 0.12), Vector3(s * (x + 0.035), p.belt - 0.06, z0), Vector3(s * (p.wc + 0.045), p.belt + 0.04, p.c0 + 0.0), Vector3(s * (p.wr + 0.05), hi - 0.02, p.c0 + p.run + 0.0), Vector3(s * (p.wr + 0.03), hi + 0.1, p.c0 + p.run + 0.03)] if p.body != 4 else [Vector3(s * (p.w - 0.1), 0.3, z0 + 0.04), Vector3(s * (p.w - 0.1), hi - 0.05, z0 + 0.04), Vector3(s * (p.wr - 0.05), hi + 0.1, z0 + 0.02)]
			B.tube("coat", post, 0.042, 10); B.box("coat", Vector3(0.12, 0.14, 0.13), post[-1] + Vector3(0, 0.05, -0.01), Vector3(0.1, 0, 0), 0.03); B.box("well", Vector3(0.09, 0.09, 0.01), post[-1] + Vector3(0, 0.055, -0.078), Vector3(0.1, 0, 0), 0.002)
	if t.level("lights") > 0:
		var z: float = p.c0 + p.run + 0.1; var y: float = p.ctop + 0.05; var w: float = minf(p.wr - 0.12, 0.62)
		if p.body == 3: z = p.c0 + p.run
		if p.body == 5: z = p.c0 + p.run + 0.12; y = p.ctop + 0.05; w = minf(w, 0.5)
		if int(k.cage) == 2 and p.body != 5: y += 0.06
		B.tube("trim", [Vector3(-w - 0.05, y - 0.05, z), Vector3(-w - 0.03, y, z), Vector3(w + 0.03, y, z), Vector3(w + 0.05, y - 0.05, z)], 0.016, 6)
		match int(k.bar):
			0: for i in 4: var at := Vector3((i - 1.5) * w * 0.62, y + 0.1, z - 0.02); _round_lamp(B, at, 0.078, Vector3.FORWARD, "lamp", "trim"); B.lathe("trim", [Vector2(0, -0.09), Vector2(0.05, -0.085), Vector2(0.09, -0.01)], at, Vector3.FORWARD, 14)
			1: B.box("trim", Vector3(w * 2.0, 0.085, 0.08), Vector3(0, y + 0.06, z), Vector3.ZERO, 0.018); B.box("lamp", Vector3(w * 2.0 - 0.05, 0.055, 0.02), Vector3(0, y + 0.06, z - 0.038), Vector3.ZERO, 0.006); for i in 15: B.box("trim", Vector3(0.008, 0.06, 0.01), Vector3((i - 7) * w * 0.13, y + 0.06, z - 0.045), Vector3.ZERO, 0.002)
			2: for sd in [-1.0, 1.0]: B.box("trim", Vector3(0.21, 0.16, 0.09), Vector3(sd * w * 0.62, y + 0.1, z), Vector3.ZERO, 0.025); B.box("lamp", Vector3(0.17, 0.12, 0.02), Vector3(sd * w * 0.62, y + 0.1, z - 0.042), Vector3.ZERO, 0.008)

static func _spare(n: Node3D, p: Dictionary, k: Dictionary, s: Dictionary, m: Dictionary) -> void:
	if int(k.spare) == 0: return
	var r := minf(float(s.radius), 0.52) * 0.96; var w := wheel(s, 1.0, r, 0, m); n.add_child(w); var B := VehicleSculpt.new()
	var in_bed: bool = p.body in [0, 1, 4] and p.back == 0 or p.body == 5
	if int(k.spare) == 1 and not (p.body in [0, 1, 4] and p.back in [0, 1]): var y: float = maxf(p.belt * 0.55, r - 0.12); w.position = Vector3(0.0 if p.body != 2 else -0.12, y, p.r + k.tire_wide * 0.5 + 0.03); w.rotation.y = -PI * 0.5; B.box("iron", Vector3(0.2, 0.2, 0.1), Vector3(w.position.x, y, p.r + 0.04), Vector3.ZERO, 0.02)
	elif in_bed and p.r - p.b0 > r * 2.0 or p.body in [0, 1, 4] and p.back == 1: w.position = Vector3(0, (p.floor if p.back == 0 else p.deck + 0.05) + k.tire_wide * 0.5 + 0.03, p.b0 + r + 0.1) if p.body != 5 else Vector3(0, p.belt + 0.2, p.r - 0.1); w.rotation.z = PI * 0.5
	elif p.body == 3: w.position = Vector3(0, p.top + 0.05 + k.tire_wide * 0.5 + 0.05, p.r - r - 0.1); w.rotation.z = PI * 0.5
	else: w.position = Vector3(0, (box_top(p, k) if p.body in [0, 1, 4] and p.back in [2, 3] else p.ctop) + k.tire_wide * 0.5 + (0.12 if k.rack > 0 else 0.03), p.rend - r - 0.05 if p.body == 2 else p.r - r - 0.2); w.rotation.z = PI * 0.5
	if B.parts.size() > 0: n.add_child(B.node(m))

## A buggy made of pipes, with a seat for two and the engine behind.
static func _buggy(B: VehicleSculpt, p: Dictionary, k: Dictionary) -> void:
	var w: float = p.w * 0.78; var y0 := -0.02; var hz: float = p.hz; var f: float = p.f; var r: float = p.r; var b: float = p.belt; var t: float = p.ctop; var c0: float = p.c0; var c1: float = c0 + p.run; var bk: float = clampf(c1 + k.cab * 0.62, c1 + 0.5, hz + 0.3); var wr: float = w - k.roof * k.lean * 0.8; var nw := w * 0.55; var tr := 0.027
	for sd in [-1.0, 1.0]:
		var nose := Vector3(sd * nw, b * 0.72, f + 0.1); var cowl := Vector3(sd * w, b, c0); var low := Vector3(sd * w, y0, c0 + 0.12); var top := Vector3(sd * wr, t, c1); var tb := Vector3(sd * wr, t, bk); var hip := Vector3(sd * w, b, bk + 0.12); var tail := Vector3(sd * nw, b * 0.95, r - 0.06); var lowb := Vector3(sd * w, y0, bk + 0.05); var tl := Vector3(sd * nw, 0.02, r - 0.12); var nl := Vector3(sd * nw, 0.02, f + 0.14)
		B.tube("trim", [nl, nose, cowl, top, tb, hip, tail, tl], tr, 8); B.tube("trim", [nl, low, lowb, tl], tr, 8); B.tube("trim", [low, cowl], tr, 8); B.tube("trim", [cowl, hip], tr, 8); B.tube("trim", [lowb, hip], tr, 8); B.tube("trim", [cowl, lowb], tr * 0.8, 8); B.tube("trim", [tb, tail], tr * 0.9, 8); B.tube("trim", [nose, low], tr * 0.8, 8); B.tube("trim", [hip, tl], tr * 0.8, 8)
	# coloured panels in the frame
	B.slab("paint", _poly([c0 + 0.1, y0 + 0.05, c0 + 0.06, b - 0.05, bk + 0.05, b - 0.05, bk + 0.0, y0 + 0.05]), [Vector2(0, w - 0.005)], 0.006, 0.014)
	for q in [[nw, b * 0.72, f + 0.1], [nw, 0.02, f + 0.14], [w, b, c0], [wr, t, c1], [wr, t, bk], [w, b, bk + 0.12], [nw, b * 0.95, r - 0.06], [nw, 0.02, r - 0.12], [w, y0, c0 + 0.12], [w, y0, bk + 0.05]]: B.tube("trim", [Vector3(-q[0], q[1], q[2]), Vector3(q[0], q[1], q[2])], tr, 8)
	B.tube("trim", [Vector3(-wr, t, bk), Vector3(w, b, bk + 0.12)], tr * 0.8, 8); B.tube("trim", [Vector3(-wr, t, c1), Vector3(0, t + 0.0, bk), Vector3(wr, t, c1)], tr * 0.8, 8)
	# hood, roof and floor plates
	var ny: float = b * 0.72; var d := Vector2(c0 - f - 0.1, b - ny); B.slab("paint", _poly([f + 0.1, ny + 0.01, f + 0.12, ny + 0.045, c0 - 0.02, b + 0.045, c0 + 0.02, b + 0.015]), [Vector2(0, (nw + w) * 0.5 - 0.02)], 0.012); B.box("paint", Vector3(wr * 2.0 - 0.04, 0.012, bk - c1), Vector3(0, t + 0.028, (c1 + bk) * 0.5), Vector3.ZERO, 0.004)
	if int(k.stripe) >= 2: for sd in [-1.0, 1.0]: B.box("second", Vector3(0.14, 0.01, d.length() * 0.9), Vector3(sd * 0.12, (ny + b) * 0.5 + 0.05, (f + 0.1 + c0) * 0.5), Vector3(-atan2(d.y, d.x), 0, 0), 0.003)
	B.box("dark", Vector3(w * 2.0 - 0.05, 0.02, bk - c0), Vector3(0, y0 + 0.02, (c0 + bk) * 0.5), Vector3.ZERO, 0.004); B.box("dark", Vector3(w * 2.0 - 0.1, b - y0 - 0.1, 0.02), Vector3(0, (b + y0) * 0.5, bk + 0.02), Vector3.ZERO, 0.004); B.box("dark", Vector3(w * 1.8, 0.2, 0.2), Vector3(0, b - 0.07, c0 + 0.16), Vector3.ZERO, 0.05)
	_inside(B, p, c0 - 0.05, bk, y0 + 0.02)
	# engine, radiator, lamps
	var ez := minf(bk + 0.45, r - 0.35); B.box("iron", Vector3(0.44, 0.34, 0.52), Vector3(0, b * 0.5, ez), Vector3.ZERO, 0.04); for sd in [-1.0, 1.0]: B.box("polish", Vector3(0.17, 0.12, 0.5), Vector3(sd * 0.18, b * 0.5 + 0.2, ez), Vector3(0, 0, sd * -0.5), 0.03); B.tube("steel", [Vector3(sd * 0.27, b * 0.45, ez - 0.15), Vector3(sd * 0.4, b * 0.4, ez), Vector3(sd * 0.36, b * 0.62, r - 0.12), Vector3(sd * 0.36, b * 0.74, r + 0.05)], 0.035, 8)
	B.lathe("coat", [Vector2(0, 0.0), Vector2(0.13, 0.0), Vector2(0.14, 0.03), Vector2(0.13, 0.1), Vector2(0, 0.11)], Vector3(0, b * 0.5 + 0.24, ez), Vector3.UP, 18)
	B.box("well", Vector3(nw * 1.7, b * 0.5, 0.05), Vector3(0, b * 0.38, f + 0.18), Vector3.ZERO, 0.01)
	for sd in [-1.0, 1.0]: _round_lamp(B, Vector3(sd * (nw - 0.02), b * 0.72 + 0.1, f + 0.12), 0.08, Vector3.FORWARD, "lamp", "trim"); B.box("tail", Vector3(0.12, 0.05, 0.03), Vector3(sd * (nw - 0.08), b * 0.95, r - 0.03), Vector3.ZERO, 0.01)
	B.tube("trim", [Vector3(-w * 0.7, 0.08, f + 0.02), Vector3(-nw * 0.7, 0.1, f - 0.12), Vector3(nw * 0.7, 0.1, f - 0.12), Vector3(w * 0.7, 0.08, f + 0.02)], 0.032, 8)
	for z in [-hz, hz]: for sd in [-1.0, 1.0]: if int(k.fender) > 0: B.flare("paint" if k.fender == 3 else "trim", z, p.ay, p.ar - 0.02, maxf(w * 0.9, p.w - 0.2), sd, 0.2 + k.fender_out, 0.016, 0.5, PI - 0.5)

# ---------- wheels and axles
static func _axle(p: Dictionary, k: Dictionary, s: Dictionary, front: bool, m: Dictionary) -> Node3D:
	var B := VehicleSculpt.new(); var h: float = float(s.track) * 0.5 - k.tire_wide * 0.4; var x := 0.12 if front else 0.0; var z := 1.0 if front else -1.0
	B.tube("dark", [Vector3(-h, 0, 0), Vector3(h, 0, 0)], 0.045, 10); B.lathe("iron", [Vector2(0, -0.17), Vector2(0.08, -0.16), Vector2(0.15, -0.08), Vector2(0.165, 0.0), Vector2(0.15, 0.08), Vector2(0.08, 0.15), Vector2(0, 0.16)], Vector3(x, 0, 0), Vector3.BACK, 16)
	B.tube("steel", [Vector3(x, 0.02, z * 0.12), Vector3(0.06, 0.02, z * minf(p.hz - 0.35, 1.0))], 0.03, 8)
	for sd in [-1.0, 1.0]:
		var c := Vector3(sd * minf(0.46, h - 0.12), 0.03, 0.0); var coil := []
		for i in 41: var a := TAU * i / 8.0; coil.append(c + Vector3(cos(a) * 0.06, i * 0.0075, sin(a) * 0.06))
		B.tube("red" if k.body == 5 else "iron", coil, 0.009, 5); B.tube("coat", [c + Vector3(sd * 0.12, -0.03, -z * 0.08), c + Vector3(sd * 0.06, 0.34, -z * 0.14)], 0.03, 8); B.tube("steel", [c + Vector3(sd * 0.12, -0.03, -z * 0.08), c + Vector3(sd * 0.04, 0.46, -z * 0.17)], 0.014, 6)
		B.lathe("disc", [Vector2(0, -0.02), Vector2(0.15, -0.02), Vector2(0.15, 0.0), Vector2(0, 0.0)], Vector3(sd * (h + 0.02), 0, 0), Vector3(sd, 0, 0), 16)
	if front: B.tube("steel", [Vector3(-h + 0.05, -0.03, -0.14), Vector3(h - 0.05, -0.03, -0.14)], 0.016, 6)
	return B.node(m, "Axle")
static var _blank := StandardMaterial3D.new()      # under the real ones, which each truck puts on top
static var _wheels := {}
static func wheel(s: Dictionary, side: float, r: float, tread: int, m := {}) -> Node3D:
	var k: Dictionary = s.kit; var root := Node3D.new(); var spin := MeshInstance3D.new(); root.add_child(spin); var kind := int(k.tire); var wd: float = k.tire_wide + 0.012 * tread; var key := "%d %d %.3f %.3f %.3f %d %d" % [kind, int(k.rim), k.rim_size, wd, r, tread, int(side)]
	if m.is_empty(): m = mats(Color.WHITE, 0.0, k)
	if _wheels.size() > 40: _wheels.clear()
	if not _wheels.has(key): _wheels[key] = _wheel_mesh(kind, int(k.rim), k.rim_size * r, wd, r, side, tread)
	spin.mesh = _wheels[key]
	for i in spin.mesh.get_surface_count(): spin.set_surface_override_material(i, m.get(spin.mesh.surface_get_name(i), m.dark))
	return root
static func _wheel_mesh(kind: int, style: int, rim: float, wd: float, r: float, side: float, tread: int) -> ArrayMesh:
	var B := VehicleSculpt.new(); var h := wd * 0.5; var X := Vector3(side, 0, 0); var depth: float = [0.012, 0.022, 0.036][kind] + 0.003 * tread; var base := r - depth; var o := Vector3.ZERO; var lip := h * 0.72
	B.lathe("rubber", [Vector2(rim * 0.98, -h * 0.8), Vector2(rim * 1.05, -h * 0.97), Vector2(lerpf(rim, base, 0.45), -h * 1.03), Vector2(lerpf(rim, base, 0.8), -h * 0.99), Vector2(base * 0.985, -h * 0.84), Vector2(base, -h * 0.6), Vector2(base, h * 0.6), Vector2(base * 0.985, h * 0.84), Vector2(lerpf(rim, base, 0.8), h * 0.99), Vector2(lerpf(rim, base, 0.45), h * 1.03), Vector2(rim * 1.05, h * 0.97), Vector2(rim * 0.98, h * 0.8)], o, X, 36)
	for s in [-1.0, 1.0]: B.lathe("rubber", [Vector2(lerpf(rim, base, 0.52), h * 1.026), Vector2(lerpf(rim, base, 0.55), h * 1.055), Vector2(lerpf(rim, base, 0.62), h * 1.05), Vector2(lerpf(rim, base, 0.65), h * 1.015)] if s > 0 else [Vector2(lerpf(rim, base, 0.65), -h * 1.015), Vector2(lerpf(rim, base, 0.62), -h * 1.05), Vector2(lerpf(rim, base, 0.55), -h * 1.055), Vector2(lerpf(rim, base, 0.52), -h * 1.026)], o, X, 36)
	# tread
	var n: int = [44, 30, 22][kind]; var step := TAU * base / n
	var lug := func(a: float, x: float, size: Vector3, turn: float, drop := 0.0, tip := 0.0) -> void: B.move = Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO) * Transform3D(Basis(Vector3.BACK, tip) * Basis(Vector3.UP, turn), Vector3(x, base + depth * 0.5 - 0.004 - drop, 0)); _lug(B, size)
	for i in n:
		var a := TAU * i / n; var hi := depth + 0.008
		match kind:
			0: for x in [-0.7, -0.23, 0.23, 0.7]: lug.call(a + (0.5 * TAU / n if absf(x) < 0.5 else 0.0), x * h, Vector3(h * 0.38, hi, step * 0.86), 0.0)
			1:
				for s in [-1.0, 1.0]: lug.call(a + s * 0.25 * TAU / n, s * h * 0.26, Vector3(h * 0.46, hi, step * 0.62), s * 0.45); lug.call(a - s * 0.25 * TAU / n, s * h * 0.8, Vector3(h * 0.46, hi, step * 0.66), s * 0.12, 0.006, s * -0.2)
			2:
				for s in [-1.0, 1.0]: lug.call(a + s * 0.25 * TAU / n, s * h * 0.3, Vector3(h * 0.66, hi, step * 0.4), s * 0.5); lug.call(a - s * 0.22 * TAU / n, s * h * 0.84, Vector3(h * 0.5, hi, step * 0.5), s * 0.1, 0.008, s * -0.28); lug.call(a - s * 0.22 * TAU / n, s * h * 1.0, Vector3(0.02, 0.075, step * 0.4), 0.0, 0.04)
	B.move = Transform3D()
	# rim: barrel, face, middle
	B.lathe("rims", [Vector2(rim * 0.96, h * 0.72), Vector2(rim * 1.02, h * 0.9), Vector2(rim * 1.03, h * 0.98), Vector2(rim * 0.97, h * 0.99), Vector2(rim * 0.9, h * 0.8), Vector2(rim * 0.86, h * 0.35)], o, X, 32); B.lathe("dark", [Vector2(rim * 1.0, -h * 0.8), Vector2(rim * 0.9, -h * 0.6), Vector2(rim * 0.88, h * 0.35)], o, X, 24); B.lathe("dark", [Vector2(0, -h * 0.75), Vector2(rim * 0.99, -h * 0.75)].map(func(q): return q), o, X, 24)
	var fx := h * 0.42; var fin := h * 0.2
	B.lathe("well", [Vector2(rim * 0.9, fin - 0.03), Vector2(0.0, fin - 0.03)], o, X, 24)
	if style == 0: B.lathe("rims", [Vector2(rim * 0.88, h * 0.45), Vector2(rim * 0.8, fx), Vector2(rim * 0.62, fx + 0.03), Vector2(rim * 0.4, fx + 0.035), Vector2(rim * 0.34, fx + 0.0), Vector2(0.0, fx + 0.0)], o, X, 32); for i in 8: var a := TAU * i / 8.0; B.lathe("well", [Vector2(rim * 0.095, 0.0), Vector2(rim * 0.095, 0.005), Vector2(0, 0.005)], Vector3(side * (fx + 0.018), cos(a) * rim * 0.7, sin(a) * rim * 0.7), Vector3(side, cos(a) * 0.35, sin(a) * 0.35), 12)
	else:
		var c: int = [0, 5, 6, 8][style]; var fat: float = [0.0, 0.3, 0.2, 0.15][style]
		for i in c: var a := TAU * i / c; B.box("rims", Vector3(0.035, rim * 0.68, rim * fat), Vector3(side * (fx + 0.012), cos(a) * rim * 0.56, sin(a) * rim * 0.56), Vector3(a, 0, 0), 0.012)
		B.lathe("rims", [Vector2(rim * 0.36, fin), Vector2(rim * 0.34, fx + 0.03), Vector2(rim * 0.26, fx + 0.04), Vector2(0, fx + 0.04)], o, X, 24)
	if style == 2: B.lathe("polish", [Vector2(rim * 0.88, h * 0.96), Vector2(rim * 0.9, h * 1.08), Vector2(rim * 1.05, h * 1.08), Vector2(rim * 1.07, h * 0.96)].map(func(q): return q), o, X, 32); for i in 20: var a := TAU * i / 20.0; B.lathe("iron", [Vector2(0.009, 0), Vector2(0.009, 0.01), Vector2(0, 0.01)], Vector3(side * h * 1.075, cos(a) * rim * 0.975, sin(a) * rim * 0.975), X, 6)
	B.lathe("trim", [Vector2(rim * 0.17, fx), Vector2(rim * 0.16, fx + 0.06), Vector2(rim * 0.12, fx + 0.075), Vector2(0, fx + 0.078)], o, X, 16)
	for i in 6: var a := TAU * (i + 0.5) / 6.0; B.lathe("steel", [Vector2(0.011, 0), Vector2(0.011, 0.022), Vector2(0, 0.024)], Vector3(side * (fx + (0.0 if style == 0 else 0.036)), cos(a) * rim * 0.25, sin(a) * rim * 0.25), X, 6)
	return B.mesh({}, _blank)
static func _lug(B: VehicleSculpt, size: Vector3) -> void:      # five sides are enough, nobody sees the bottom
	var o := B._buf("rubber"); var from := o.v.size(); var h := size * 0.5; var t := Vector3(h.x * 0.9, h.y, h.z * 0.88); var b := h * Vector3(1, -1, 1)
	var up := [Vector3(-t.x, t.y, -t.z), Vector3(t.x, t.y, -t.z), Vector3(t.x, t.y, t.z), Vector3(-t.x, t.y, t.z)]; var dn := [Vector3(-b.x, b.y, -b.z), Vector3(b.x, b.y, -b.z), Vector3(b.x, b.y, b.z), Vector3(-b.x, b.y, b.z)]
	B.quad(o, up[0], up[1], up[2], up[3], Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP)
	for i in 4: var j := (i + 1) % 4; var nn: Vector3 = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT][i]; B.quad(o, dn[i], dn[j], up[j], up[i], nn, nn, nn, nn)
	B._done(o, from)
