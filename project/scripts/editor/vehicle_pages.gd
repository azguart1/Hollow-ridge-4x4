class_name VehiclePages
extends RefCounted
## What stands on each page of the vehicle editor: every line, its limits, and what it means in plain words.

const PALETTE := [Color(0.03, 0.03, 0.035), Color(0.1, 0.1, 0.11), Color(0.28, 0.29, 0.3), Color(0.55, 0.57, 0.59), Color(0.7, 0.71, 0.73), Color(0.85, 0.83, 0.78), Color(0.95, 0.94, 0.92), Color(0.45, 0.02, 0.03), Color(0.75, 0.08, 0.05), Color(0.85, 0.35, 0.05), Color(0.9, 0.62, 0.1), Color(0.72, 0.6, 0.38), Color(0.4, 0.28, 0.16), Color(0.3, 0.33, 0.18), Color(0.14, 0.32, 0.18), Color(0.1, 0.42, 0.4), Color(0.12, 0.3, 0.6), Color(0.05, 0.1, 0.25), Color(0.38, 0.18, 0.5)]
const ENGINES := {"v8": "V8, deep", "v6": "V6, smooth", "i4": "Four cylinder", "i6": "Straight six", "diesel": "Diesel, rattling"}
const NAME_A := ["Rusty", "Lucky", "Muddy", "Old", "Big", "Little", "Wild", "Dusty", "Iron", "Lazy", "Happy", "Stubborn", "Loud", "Lonesome"]
const NAME_B := ["Badger", "Mule", "Goat", "Moose", "Beaver", "Pine", "Boulder", "Otter", "Hammer", "Biscuit", "Rooster", "Bear", "Toad", "Tractor"]
var ed: VehicleEditor
var _texts := {}

func kind() -> String: return "kit" if ed.d.has("kit") else "game" if str(ed.d.get("model", "")).begins_with("game:") else "model"
func names() -> Array: return (["Shape", "Parts", "Colors"] if kind() == "kit" else ["Model"] if kind() == "model" else ["Body"]) + ["Wheels", "Engine", "Weight", "Places", "Fitted", "Name"]
func file() -> String: return VehicleFiles.DIR.path_join(str(ed.d.id)) + "/" + str(ed.d.get("model", "x")).get_file()

# ---------- lines
static func _n(path: String, title: String, lo: float, hi: float, step: float, say: Callable, help: String) -> Dictionary: return {"t": "num", "path": path, "title": title, "lo": lo, "hi": hi, "step": step, "say": say, "help": help}
static func _c(path: String, title: String, names_: Array, help: String) -> Dictionary: return {"t": "choice", "path": path, "title": title, "names": names_, "help": help}
static func _h(text: String) -> Dictionary: return {"t": "head", "title": text}
static func _i(text: String) -> Dictionary: return {"t": "info", "title": text}
static func _a(title: String, f: Callable, help := "") -> Dictionary: return {"t": "act", "title": title, "do": f, "help": help}
static func m_(v: float) -> String: return "%.2f m" % v
func _kit(n: String) -> Dictionary:
	if VehicleKit.CHOICES.has(n): return _c("kit/" + n, VehicleKit.CHOICES[n][0], VehicleKit.CHOICES[n][1], _why(n))
	var a: Array = VehicleKit.NUMBERS[n]; var unit: String = a[4]; var say := func(v: float) -> String: return "%.2f m" % v if unit == "m" and a[3] >= 0.01 else "%.1f cm" % (v * 100.0) if unit == "m" else "%d°" % roundi(v) if unit == "°" else "%d %%" % roundi((v - a[0]) / (a[1] - a[0]) * 100.0)
	return _n("kit/" + n, a[5], a[0], a[1], a[3], say, a[6])
static func _why(n: String) -> String: return {"body": "The kind of truck it is. The sliders below fit themselves to it.", "back": "What stands behind the cab. Loads ride in a bed or on a deck.", "face": "Lamps and grille.", "top": "The middle of the hood.", "fender": "What covers the tires.", "bumper_f": "Tow hooks come with every bumper but the chrome one.", "bumper_r": "The back bumper.", "cage": "Pipes that keep the roof off your head. Only looks: a truck is as strong without.", "rack": "Room on the roof.", "bar": "How the light bar looks. If the truck has one is on the Fitted page.", "snork": "Which side the snorkel is on. If the truck has one is on the Fitted page.", "spare": "Where the spare tire hangs.", "steps": "Along the sides, below the doors.", "stripe": "Drawn in the second color.", "two_tone": "Where the second color goes.", "tire": "How the tread looks. Better tires from the garage look rougher too.", "rim": "The metal part of the wheels.", "extras": "Mirrors and other bits."}.get(n, "")
func _colour(path: String, title: String, help: String) -> Dictionary: return {"t": "colour", "path": path, "title": title, "help": help}
## Everything on a page, top to bottom.
func lines(page: String) -> Array:
	var s: Dictionary = ed.spec; var o: Dictionary = ed.nums; var out := []; var g: float = o.ground; var drop: float = float(ed.d.get("drop", 0.0)); var b := int(s.kit.body) if s.has("kit") else -1
	match page:
		"Shape":
			out = [_kit("body")]
			if b in [0, 1, 4]: out.append(_kit("back"))
			out.append(_h("Size")); for n in ["width", "belt", "nose", "tail"]: out.append(_kit(n))
			if b != 4: out.append_array([_kit("hood")] + ([_kit("hood_drop")] if b != 5 else []))
			out.append(_h("Cab")); out.append(_kit("wind")); if b in [0, 1, 4, 5]: out.append(_kit("cab"))
			out.append(_kit("roof")); if not b in [3, 5]: out.append(_kit("back_glass"))
			out.append_array([_kit("lean"), _kit("round")])
		"Parts":
			if b != 5: out.append(_kit("face"))
			if not b in [4, 5]: out.append(_kit("top"))
			out.append_array([_kit("fender"), _kit("fender_out"), _kit("arch")]); if b != 5: out.append_array([_kit("bumper_f"), _kit("bumper_r"), _kit("cage"), _kit("steps")])
			if not b in [3, 5]: out.append(_kit("rack"))
			out.append_array([_kit("spare"), _kit("bar"), _kit("snork"), _kit("extras")])
		"Colors": out = [_colour("paint", "Paint", "The color it comes in. In the garage it can be painted again."), _kit("gloss"), _colour("kit/trim", "Bumpers and trim", "Bumpers, fenders, cage and other small parts."), _colour("kit/rims", "Rims", "The metal of the wheels."), _h("Second color"), _colour("kit/second", "Second color", "For the roof, the lower sides, stripes, boxes and tool boxes."), _kit("two_tone"), _kit("stripe")]
		"Body":
			out = [_i("This truck wears a body of the game. It can not be reshaped, but everything else can be changed."), _c("from", "Body", VehicleFiles.game.values().map(func(t): return t.name), "Which of our trucks the body comes from."), _colour("paint", "Paint", "The color it comes in."), _a("Build a body from parts instead", to_kit, "Swaps this body for one from the kit. The wheels, engine and weight stay."), _a("Use my own 3D model", _pick, "A .glb file from Blender or another program.")]
		"Model": out = _model()
		"Wheels":
			out = [_n("base", "Wheelbase", 1.8, 5.2, 0.02, m_, "From the front wheels to the back wheels. Long is steady on hills, short turns quicker and does not hang up on humps."), _n("track", "Track", 1.2, 2.6, 0.01, m_, "From the left wheels to the right wheels. Wide is much harder to tip over, but may not fit between rocks."), _n("radius", "Tire size", 0.32, 0.8, 0.005, func(v): return "%.0f inch" % (v * 78.74), "Big tires roll over bigger rocks and lift the truck. They also raise the weight.")]
			if s.has("kit"): out.append_array([_kit("tire_wide"), _kit("tire"), _kit("rim"), _kit("rim_size")])
			out.append_array([_h("Springs"), _n("ride", "Ride height", -0.1, 0.45, 0.01, func(v): return "%+.0f cm" % (v * 100.0), "Lifts the body above the wheels. More room below, but tippier."), _n("travel", "Suspension travel", 0.3, 0.9, 0.01, func(v): return "%.0f cm" % (v * 100.0), "How far the wheels move up and down. Long keeps all four on the ground over rocks. It is softer too, so it leans more."), _n("lift", "Lift kit, each level", 0.0, 0.15, 0.005, func(v): return "%.1f cm" % (v * 100.0), "How much higher each suspension lift from the garage makes it.")])
		"Engine":
			out = [_n("torque", "Power", 120, 1600, 10, func(v): return "%d Nm" % v, "How hard the engine pulls. Too little will not climb, too much only spins the wheels."), _n("gearing", "Gears", 0.7, 1.6, 0.01, func(v): return "%.2f %s" % [v, "long" if v < 0.97 else "short" if v > 1.03 else "normal"], "Short gears pull harder and go slower. Long gears are for open ground."), _h("Sound"), _c("sound", "Engine", ENGINES.values(), "Only how it sounds. Listen to it below."), _a("Listen: standing still", ed.listen.bind("idle"), "Press again to stop."), _a("Listen: driving along", ed.listen.bind("medium"), "Press again to stop."), _a("Listen: pulling hard", ed.listen.bind("pull"), "Press again to stop.")]
		"Weight":
			out = [_i("The ball is the middle of all the weight. Low and between the wheels is good. Red means it falls over easily."), _n("mass", "Weight", 700, 7000, 50, func(v): return "%d kg" % v, "Heavy trucks push through and pull well, light ones climb and float better."), _n("weight_height", "How high the weight is", -0.35, 0.8, 0.01, func(v): return "%.0f cm up" % ((v - ed.nums.ground) * 100.0), "The most important number for not tipping over. Low is steady. A real truck has it a little above the axles."), _n("weight_back", "Front or back", -0.5, 0.5, 0.01, func(v): return "middle" if absf(v) < 0.005 else "%.0f cm %s" % [absf(v) * 100.0, "back" if v > 0 else "front"], "Weight in front keeps the nose down on steep hills. Weight in the back makes it light in front.")]
		"Places":
			var y := func(v: float) -> String: return "%.0f cm up" % ((v + drop - ed.nums.ground) * 100.0)
			var z := func(v: float) -> String: return "%.2f m %s" % [absf(v), "front" if v < 0.0 else "back"]
			var lo: float = g - drop + 0.1; var hi: float = o.top + g - drop + 0.6; var zf: float = o.f - 0.5; var zr: float = o.r + 0.5
			out = [_i("The blue dot shows the place you are moving."), _h("Hood camera: the driver's eye"), _n("eye/1", "Up and down", lo, hi, 0.01, y, "Where you look from with the hood camera."), _n("eye/2", "Forward and back", zf, zr, 0.01, z, "Where you look from with the hood camera. In front of the windshield you see no pillars.")]
			for q in [["front", "Front hook"], ["rear", "Back hook, and trailer hitch"]]: out.append_array([_h(q[1]), _n("hitch/%s/1" % q[0], "Up and down", lo, hi, 0.01, y, "Where ropes and trailers hold on. Low is safe: a high hook tips the truck."), _n("hitch/%s/2" % q[0], "Forward and back", zf, zr, 0.01, z, "It should be just outside the bumper.")])
			out.append_array([_h("Winch cable"), _n("cable/1", "Up and down", lo, hi, 0.01, y, "Where the cable comes out."), _n("cable/2", "Forward and back", zf, 0.0, 0.01, z, "Where the cable comes out."), _h("Headlamps"), _n("headlamp/0", "Apart", 0.1, 1.2, 0.01, m_, "From the middle to each lamp."), _n("headlamp/1", "Up and down", lo, hi, 0.01, y, "Where the light comes from."), _n("headlamp/2", "Forward and back", zf, 0.0, 0.01, z, "Just in front of the lamps, or they light up the hood."), _h("Light bar"), _n("roof_light/1", "Up and down", lo, hi, 0.01, y, "Where the light bar shines from."), _n("roof_light/2", "Forward and back", zf, zr, 0.01, z, "Where the light bar shines from.")])
			for q in [["bed", "Loads in the bed"], ["roof", "Loads on the roof"]]: if s.cargo.has(q[0]): out.append_array([_h(q[1]), _n("cargo/%s/at/1" % q[0], "Floor height", lo, hi, 0.01, y, "What the load stands on."), _n("cargo/%s/at/2" % q[0], "Forward and back", zf, zr, 0.01, z, "The middle of the load."), _n("cargo/%s/size/0" % q[0], "Width", 0.4, 2.4, 0.01, m_, "Room for the load."), _n("cargo/%s/size/1" % q[0], "Length", 0.4, 4.0, 0.01, m_, "Room for the load.")])
			if kind() != "game": out.append(_a("Work all of this out again", _again, "Puts every place on this page where the shape of the truck says it should be."))
		"Fitted":
			out = [_i("What it already has when you buy it. This makes it better, and worth more.")]
			for k in Truck.UPGRADES: var u: Dictionary = Truck.UPGRADES[k]; out.append(_c("comes_with/" + k, u.name, ["No", "Yes"] if u.costs.size() == 1 else ["No"] + range(u.costs.size()).map(func(i): return "Level %d" % (i + 1)), u.about.replace("Press L: a", "A") + "."))
		"Name": out = [{"t": "text", "path": "name", "title": "Name", "most": 32}, _a("Think of a name for me", _name_it, "Picks two words that go well together."), {"t": "text", "path": "about", "title": "What the garage says about it", "most": 120}, _n("price", "Price", 500, 40000, 100, func(v): return "$%d" % v, "What it costs in the garage. The fair price on the right goes by what it can do."), _a("Take the fair price", func(): ed.put("price", ed.nums.worth); ed.refresh(), "Sets the price to what a truck like this is worth."), _i("Do not use the name or the badge of a real car brand if you want to share it.")]
	return out
func _model() -> Array:
	var c := VehicleGlb.check(file()); var out := []
	if c.wrong != "": return [_i("There is no model yet, or it cannot be used: %s." % c.wrong), _a("Pick a .glb file", _pick, "A model of a truck, all in one .glb file.")] + _loose()
	var P: Dictionary = VehicleGlb.pieces(file()).get("pieces", {}); var s0: float = float(VehicleEditor.dig(ed.start, "fix/scale")) if VehicleEditor.dig(ed.start, "fix/scale") != null else float(ed.d.get("fix", {}).get("scale", 1.0)); var long := _long()
	out = [_i("%d pieces, %d thousand triangles, %s." % [P.size(), ceili(c.tris / 1000.0), "no pictures" if c.pictures == 0 else "1 picture" if c.pictures == 1 else "%d pictures" % c.pictures]), _colour("paint", "Paint", "The color for everything that is set to Truck paint."), _h("Turn and size"), _a("Turn around: front to back", func(): turn(1, 180.0), "The front must look away from you when you look at the back of the truck."), _a("Turn a quarter to the side", func(): turn(1, 90.0), "For models that lie sideways."), _a("Tip it over a quarter", func(): turn(0, 90.0), "For models that stand on their nose."), _a("Roll it a quarter", func(): turn(2, 90.0), "For models that lie on their side."),
		_n("fix/scale", "Size", s0 * 0.4, s0 * 2.5, s0 * 0.01, func(v): return "%.2f m long" % (long * v), "How long the whole truck is. Real ones are 3.5 to 6 metres."), _n("drop", "Body on its wheels", -1.2, 0.3, 0.005, func(v): return "%+d cm" % roundi((v - 0.03 + float(ed.spec.radius)) * 100.0), "Moves the whole model up or down over its wheels. 0 is how it was made."), _a("Guess everything again", _guess_again, "Looks for the wheels, the front and the size once more."), _a("Pick another .glb file", _pick, "Your changes to the wheels, engine and weight stay.")] + _loose()
	out.append(_h("Which piece is what")); for n in _worth_showing(P): out.append(_c("piece/" + n, n, VehicleGlb.ROLES.map(func(r): return VehicleGlb.ROLE_NAMES[r]), "The blue box shows this piece. Wheels turn, axles follow the wheels, everything else is Body."))
	if P.size() > MOST_PIECES: out.append(_i("Only the biggest pieces are listed. The small ones belong to the Body."))
	out.append(_h("What it is made of")); for n in c.mats: out.append(_c("look/" + n, n, VehicleGlb.LOOKS.map(func(l): return VehicleGlb.LOOK_NAMES[l]), "Set the body to Truck paint, and it takes the colors from the garage."))
	out.append(_h("Solid boxes")); out.append(_i("The orange boxes are what hits rocks and the ground."))
	for i in ed.spec.hull.size(): if i < 3: for q in [["size/2", "length", 0.3, 8.0], ["size/0", "width", 0.2, 3.0], ["size/1", "height", 0.1, 3.0], ["at/1", "up and down", -0.5, 4.0], ["at/2", "forward and back", -4.0, 4.0]]: out.append(_n("hull/%d/%s" % [i, q[0]], "Box %d, %s" % [i + 1, q[1]], q[2], q[3], 0.01, m_, "Keep the boxes a little inside the model, and clear of the tires."))
	return out
const MOST_PIECES := 60
## The biggest pieces, and all that are wheels or something else than the body.
func _worth_showing(P: Dictionary) -> Array:
	if P.size() <= MOST_PIECES: return P.keys()
	var ps: Dictionary = ed.d.get("parts", {}); var first := []
	for r in ps:
		if r in ["body", "none"]: continue
		for n in ps[r]: if P.has(n) and first.size() < 40: first.append(n)
	var all := P.keys().filter(func(n): return not first.has(n)); all.sort_custom(func(a, b): return P[a].box.size.length() > P[b].box.size.length()); return first + all.slice(0, MOST_PIECES - first.size())
func _loose() -> Array: return VehicleFiles.models_in(ed.d.id).filter(func(f): return f != "model.glb").map(func(f): return _a("Use %s from the folder" % f, func(): ed.use_model(VehicleFiles.DIR.path_join(ed.d.id).path_join(f)), "A file you put in this truck's folder."))
func shape(page: String) -> String: return page + str(names()) + str(lines(page).map(func(l): return l.get("path", l.title)))

# ---------- on the screen
func fill(v: Node, page: String) -> void:
	_texts.clear(); ed.rows = []; var group := ""; var all := lines(page); ed._shape = page + str(names()) + str(all.map(func(l): return l.get("path", l.title)))
	for l in all:
		match l.t:
			"head": group = l.title; var x := ed._text(v, l.title, 18, VehicleEditor.AMB); x.custom_minimum_size.y = 32; x.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
			"info": ed._text(v, l.title, 16, VehicleEditor.SOFT, 520)
			"act": var b := ed._btn(v, l.title, l.do, true, 16); b.focus_entered.connect(func(): ed._focus = ""; if is_instance_valid(ed._help): ed._help_title.text = l.title; ed._help.text = l.help)
			"text":
				ed._text(v, l.title, 17, VehicleEditor.AMB); var e := LineEdit.new(); e.text = str(ed.d.get(l.path, "")); e.max_length = l.most; e.custom_minimum_size = Vector2(0, 42); e.add_theme_font_size_override("font_size", 17); v.add_child(e); _texts[l.path] = e
				e.text_changed.connect(func(t: String): if t.strip_edges() != "": ed._step(l.path); ed.d[l.path] = t.strip_edges(); ed.refresh())
			_:
				var r := VehicleRow.new(); r.kind = l.t; r.path = l.path; r.title = l.title; r.help = l.help; r.set_meta("group", group)
				if l.t == "num": r.lo = l.lo; r.hi = l.hi; r.step = l.step; r.say = l.say
				elif l.t == "choice": r.names = l.names
				else: r.colours = palette_of(l.path)
				r.value = ed.value(l.path); r.changed = ed.is_changed(l.path); r.moved.connect(func(x: float): ed.put(l.path, x)); r.reset.connect(func(): ed.reset(l.path)); r.picked.connect(func(): ed.focused(r)); v.add_child(r); ed.rows.append(r)
func texts() -> void: for k in _texts: if is_instance_valid(_texts[k]) and _texts[k].text != str(ed.d.get(k, "")): _texts[k].text = str(ed.d.get(k, ""))
## One more sentence that goes with the value now.
func also(path: String, v: float) -> String:
	match path:
		"base", "track", "kit/width", "kit/cab", "kit/nose", "kit/tail": var i := roundi(v * 39.37); return "  (%d ft %d in)" % [i / 12, i % 12]
		"mass": return "  (%d lb)" % roundi(v * 2.2046)
		"torque": return "  About %d would suit this weight." % (roundi(ed.spec.mass * 0.2 / 10.0) * 10)
		"weight_height": return "  (%d in)" % roundi((v - ed.nums.ground) * 39.37)
	return ""

# ---------- values that are words, not numbers
func special(path: String) -> bool: return path in ["sound", "from"] or path.begins_with("piece/") or path.begins_with("look/")
func read(path: String, d: Dictionary) -> int:
	if path == "sound": return maxi(ENGINES.keys().find(d.get("sound", "v8")), 0)
	if path == "from": return maxi(VehicleFiles.game.keys().find(str(d.get("model", "")).trim_prefix("game:")), 0)
	var n := path.substr(path.find("/") + 1)
	if path.begins_with("look/"): return maxi(VehicleGlb.LOOKS.find(VehicleGlb.look_of(n, d.get("looks", {}))), 0)
	var ps: Dictionary = d.get("parts", {})
	for r in ps: if ps[r].has(n): return maxi(VehicleGlb.ROLES.find(r), 0)
	return VehicleGlb.ROLES.find("none") if not ps.is_empty() else maxi(VehicleGlb.ROLES.find(n), 0)
func write(path: String, v: int) -> void:
	var d: Dictionary = ed.d
	if path == "sound": d.sound = ENGINES.keys()[v]; return
	if path == "from":
		var c := VehicleFiles.copy_of(VehicleFiles.game.keys()[v])
		for k in ["model", "drop", "eye", "cable", "hitch", "headlamp", "roof_light", "cargo", "hull", "upgrades", "materials", "base", "track", "radius", "spin"]:
			if c.has(k): d[k] = c[k]
			else: d.erase(k)
		return
	var n := path.substr(path.find("/") + 1)
	if path.begins_with("look/"): d.get_or_add("looks", {})[n] = VehicleGlb.LOOKS[v]; return
	var ps: Dictionary = d.get_or_add("parts", {})
	for r in ps: ps[r].erase(n)
	ps.get_or_add(VehicleGlb.ROLES[v], []).append(n)
	if VehicleGlb.ROLES[v].begins_with("wheel"): VehicleGlb.fit(file(), d)
func palette_of(path: String) -> Array: return ed.main.PAINTS.slice(0, 8) if path == "paint" else PALETTE if path in ["kit/trim", "kit/rims", "kit/second"] else []
func nearest(path: String, v) -> int:
	if path == "paint": return clampi(int(v) if v != null else 0, 0, 7)
	var best := 0; var far := 9.0
	for i in PALETTE.size(): var c: Color = PALETTE[i]; var q := Vector3(c.r, c.g, c.b).distance_to(Vector3(v[0], v[1], v[2])); if q < far: far = q; best = i
	return best
func colour_value(path: String, i: int): return i if path == "paint" else [snappedf(PALETTE[i].r, 0.001), snappedf(PALETTE[i].g, 0.001), snappedf(PALETTE[i].b, 0.001)]
## Things that follow from a change.
func after(path: String) -> void:
	if path == "fix/scale": VehicleGlb.fit(file(), ed.d); ed._places_again(ed.d)
	if kind() == "model" and path.get_slice("/", 0) in ["cable", "roof_light", "hitch"]: ed.d.upgrades = VehicleGlb.extras(ed.d)
	if path in ["kit/body", "kit/back", "from"] or path.begins_with("piece/"): _redraw.call_deferred()
func _redraw() -> void:
	if ed.mode != "edit": return
	if ed._stale: ed._stale = false; ed.apply()
	if shape(ed.page) != ed._shape: ed.show_edit()

# ---------- buttons
func _long() -> float: var o := VehicleGlb.pieces(file()); return VehicleGlb.box_of(o, o.pieces.keys(), Transform3D(Basis.from_euler(Vector3.ONE * 0.0 + _turn_of() * PI / 180.0), Vector3.ZERO)).size.z if not o.is_empty() else 1.0
func _turn_of() -> Vector3: var t: Array = ed.d.get("fix", {}).get("turn", [0, 0, 0]); return Vector3(t[0], t[1], t[2])
func turn(axis: int, deg: float) -> void:
	ed._step("turn"); ed._last = ""; var d: Dictionary = ed.d; var f: Dictionary = d.get_or_add("fix", {"scale": 1.0, "turn": [0, 0, 0], "move": [0, 0, 0]}); var way := Vector3.ZERO; way[axis] = 1.0
	var now := (Basis(way, deg_to_rad(deg)) * Basis.from_euler(_turn_of() * PI / 180.0)).get_euler() * 180.0 / PI; f.turn = [snappedf(now.x, 0.01), snappedf(now.y, 0.01), snappedf(now.z, 0.01)]; f.move = [0, 0, 0]; VehicleGlb.sort_wheels(file(), d); VehicleGlb.fit(file(), d); ed._places_again(d); ed.apply()
func _guess_again() -> void: ed._step("guess"); ed._last = ""; var keep := {"mass": ed.d.mass, "torque": ed.d.torque}; ed.d = ed._guessed(ed.d); ed.d.merge(keep, true); ed.apply(); var n := ed.note; ed.show_edit(); ed.say(n)
func _pick() -> void: ed._file_dialog("Pick a 3D model", false, "*.glb;3D model", ed.use_model)
func _again() -> void:
	ed._step("again"); ed._last = ""
	if kind() == "kit": for k in VehicleEditor.AUTO: ed.d.erase(k)
	else: ed._places_again(ed.d)
	ed.apply(); ed.show_edit()
func _name_it() -> void: ed._step("name"); ed._last = ""; ed.d.name = "%s %s" % [NAME_A.pick_random(), NAME_B.pick_random()]; texts(); ed.refresh()
func to_kit() -> void:
	ed._step("kit"); ed._last = ""; var d: Dictionary = ed.d; var was: String = str(d.get("model", "")).trim_prefix("game:"); var k: Dictionary = VehiclePresets.ALL[{"homesteader": 2, "xj": 2, "yj": 3, "oldmule": 5}.get(was, 0)].kit.duplicate(true)
	for q in VehicleEditor.AUTO + ["model", "drop", "upgrades", "materials", "parts", "fix", "looks"]: d.erase(q)
	d.kit = k; ed.page = "Shape"; ed.apply(); ed.show_edit(); ed.say("Now it is a kit truck: change its shape as you like. Undo brings the old body back.")
func piece_box(n: String) -> AABB: var o := VehicleGlb.pieces(file()); return VehicleGlb.box_of(o, [n], VehicleGlb._fix(ed.d)) if not o.is_empty() and o.pieces.has(n) else AABB()
