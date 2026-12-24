class_name TruckLibrary
## The list of trucks. Each folder in res://trucks holds one truck: truck.json (numbers and places) and its .glb model.
## Everything in a truck.json is checked here. A bad folder is skipped with a printed reason; it can never stop the game.
## What each field means is in trucks/README.md.

## Where to look. A second place, such as "user://mods", only needs adding to this list.
const ROOTS := ["res://trucks"]
const MAX_JSON := 65536
const MAX_TRUCKS := 64
const PARTS := ["body", "bumper_f", "bumper_r", "axle_f", "axle_r", "wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]      # every model must have these

## name: [lowest, highest] or [lowest, highest, value when left out]
const NUMBERS := {"price": [0, 1000000], "mass": [500, 12000], "torque": [50, 5000], "base": [1.5, 6.0], "track": [1.0, 3.0], "radius": [0.25, 1.0], "drop": [-2.0, 2.0],
	"weight_height": [-0.5, 1.0, 0.0], "lift": [0.0, 0.3, 0.06], "order": [0, 1000, 100], "paint": [0, 15, 0],
	"travel": [0.3, 0.9, 0.5], "ride": [-0.15, 0.45, 0.0], "gearing": [0.6, 1.8, 1.0], "weight_back": [-0.6, 0.6, 0.05],
	"planted": [0.0, 1.0, 0.5], "sits": [-0.2, 0.2, 0.0]}      # this line: for the vehicle editor. Left out, a truck drives as it always did
const POINTS := ["eye", "cable", "headlamp", "roof_light"]
const UPGRADES := {"engine": 3, "tires": 3, "lift": 3, "lockers": 1, "winch": 1, "hook": 1, "armor": 2, "snorkel": 1, "lights": 1}      # and how many levels each can show
const FAR := 6.0               # no place on a truck is further out than this, metres

## The two trucks that truck_model.gd draws in code.
const BUILT_IN := {
	"homesteader": {"name": "Homesteader", "kind": "wagon", "sound": "v6", "order": 10, "paint": 2, "price": 4500, "mass": 1850.0, "torque": 380.0, "base": 2.6, "track": 1.6, "radius": 0.45, "about": "Short and nimble. Best on rocks.",
		"weight_height": -0.02, "spin": Vector3(1.9, 2.1, 0.75), "lift": 0.09, "eye": Vector3(0, 0.98, -0.75), "cable": Vector3(0, 0.22, -2.35), "hitch": {"front": Vector3(0, 0.1, -2.1), "rear": Vector3(0, 0.1, 2.15)}, "cargo": {"roof": {"at": Vector3(0, 1.39, 0.4), "size": Vector2(1.35, 0.95)}}},
	"oldmule": {"name": "Old Mule", "kind": "army", "sound": "diesel", "order": 40, "paint": 3, "price": 9000, "mass": 3400.0, "torque": 760.0, "base": 3.4, "track": 1.86, "radius": 0.56, "about": "Retired army truck. Slow, strong, hard to stop.",
		"weight_height": -0.02, "spin": Vector3(1.9, 2.1, 0.75), "lift": 0.09, "eye": Vector3(0, 0.98, -1.15), "cable": Vector3(0, 0.22, -2.75), "hitch": {"front": Vector3(0, 0.1, -2.5), "rear": Vector3(0, 0.1, 2.55)}, "cargo": {"roof": {"at": Vector3(0, 1.7, 1.7), "size": Vector2(1.7, 2.2)}}},
}

static func all() -> Dictionary:
	var found := BUILT_IN.duplicate(true); VehicleFiles.game = found      # so that one of ours can borrow the body of another
	for r in ROOTS: read_root(r, found)
	var ids := found.keys(); ids.sort_custom(func(a, b): return [found[a].order, a] < [found[b].order, b])
	var out := {}
	for id in ids: out[id] = found[id]
	VehicleFiles.add_to(out)      # what players made or got from the Workshop, after ours
	return out

static func read_root(root: String, into: Dictionary) -> void:
	var here := DirAccess.open(root)
	if here == null: return
	var folders := Array(here.get_directories()); folders.sort()
	for folder in folders:
		var dir := root.path_join(folder)
		if not FileAccess.file_exists(dir + "/truck.json"): print("Truck folder %s skipped: it has no truck.json" % dir); continue
		var r := Reader.new(); var t := r.truck(dir)
		if r.wrong == "" and into.has(t.id): r.wrong = "the id \"%s\" is already used" % t.id
		if r.wrong == "" and into.size() >= MAX_TRUCKS: r.wrong = "there are already %d trucks" % MAX_TRUCKS
		if r.wrong != "": print("Truck folder %s skipped: %s" % [dir, r.wrong])
		else: into[t.id] = t

## The model as a scene, or null. Models that came with the game are imported; others are read straight from the .glb.
## Never load() anything outside the game: a .import file beside somebody's model can make that open a scene with a script in it.
static func open_model(file: String) -> Node:
	if ours(file):
		var p := load(file) as PackedScene
		return p.instantiate() if p else null
	var st := GLTFState.new(); var doc := GLTFDocument.new()
	if not lone_glb(file) or doc.append_from_file(file, st) != OK: print("Truck model %s cannot be read" % file); return null
	return doc.generate_scene(st)
static func ours(file: String) -> bool: return file.begins_with("res://") and ResourceLoader.exists(file, "PackedScene")
## A .glb may point at other files. Ours must carry everything inside.
static func lone_glb(file: String) -> bool:
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null or f.get_length() < 20 or f.get_buffer(4).get_string_from_ascii() != "glTF": return false
	f.seek(12); var n := f.get_32(); f.get_32()
	if n > f.get_length() - 20: return false
	var d = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
	if not d is Dictionary: return false
	for k in ["buffers", "images"]:
		var l = d.get(k, [])
		if not l is Array: return false
		for x in l:
			if not x is Dictionary or x.has("uri"): return false
	return true

## Reads one truck.json. The first thing that is wrong ends up in `wrong`.
class Reader:
	var wrong := ""
	func no(s: String) -> void:
		if wrong == "": wrong = s
	func num(d: Dictionary, k: String, lo: float, hi: float, other = null) -> float:
		if not d.has(k) and other != null: return other
		var v = d.get(k)
		if not (v is float or v is int) or not is_finite(v) or v < lo or v > hi: no("\"%s\" must be a number from %s to %s" % [k, lo, hi]); return lo
		return v
	func vec(d: Dictionary, k: String, lo := -FAR, hi := FAR, other = null) -> Vector3:
		if not d.has(k) and other != null: return other
		var v = d.get(k)
		if not v is Array or v.size() != 3 or not v.all(func(x): return (x is float or x is int) and is_finite(x) and x >= lo and x <= hi): no("\"%s\" must be three numbers from %s to %s" % [k, lo, hi]); return Vector3.ZERO
		return Vector3(v[0], v[1], v[2])
	func text(d: Dictionary, k: String, most: int, other = null) -> String:
		if not d.has(k) and other != null: return other
		var v = d.get(k)
		if not v is String or v.strip_edges() == "" or v.length() > most: no("\"%s\" must be text of 1 to %d letters" % [k, most]); return ""
		return v.replace("\n", " ").strip_edges()
	func word(d: Dictionary, k: String, other = null) -> String:
		var s := text(d, k, 24, other)
		for c in s:
			if not c in "abcdefghijklmnopqrstuvwxyz0123456789_": no("\"%s\" may only use small letters, numbers and _" % k); break
		return s
	func group(d: Dictionary, k: String) -> Dictionary:
		var v = d.get(k, {})
		if not v is Dictionary: no("\"%s\" must be in { }" % k); return {}
		return v
	func list(d: Dictionary, k: String, most: int, least := 0) -> Array:
		var v = d.get(k, [])
		if not v is Array or v.size() < least or v.size() > most: no("\"%s\" must be a list of %d to %d" % [k, least, most]); return []
		return v
	func things(d: Dictionary, k: String, most: int, least := 0) -> Array:      # a list of { }
		var v := list(d, k, most, least)
		if v.all(func(x): return x is Dictionary): return v
		no("everything in \"%s\" must be in { }" % k); return []

	func truck(dir: String) -> Dictionary:
		var f := FileAccess.open(dir + "/truck.json", FileAccess.READ)
		if f == null or f.get_length() > MAX_JSON: no("truck.json cannot be opened or is too big"); return {}
		var js := JSON.new()
		if js.parse(f.get_as_text()) != OK: no("truck.json has a mistake on line %d: %s" % [js.get_error_line() + 1, js.get_error_message()]); return {}
		if not js.data is Dictionary: no("truck.json must be one { }"); return {}
		return take(js.data, dir)
	## The checks themselves. The vehicle editor asks them after every change.
	func take(d: Dictionary, dir: String) -> Dictionary:
		var t := {"kind": "model", "id": word(d, "id"), "name": text(d, "name", 32), "about": text(d, "about", 120)}
		for k in NUMBERS: t[k] = num(d, k, NUMBERS[k][0], NUMBERS[k][1], NUMBERS[k][2] if NUMBERS[k].size() > 2 else 0.0 if k == "drop" and d.has("kit") else null)
		for k in ["price", "order", "paint"]: t[k] = int(t[k])
		if d.get("secret") == true: t.secret = true      # secrets.gd
		t.sound = SoundBank.engine_named(d.get("sound"))      # which engine you hear. An unknown one is not a reason to refuse the truck
		if d.has("sound") and not (d.sound is String and d.sound == t.sound): print("Truck %s: there is no engine sound \"%s\", using %s" % [dir, d.sound, t.sound])
		var auto := {}      # places a truck built from the kit already knows by itself
		var file := "" if d.has("kit") else text(d, "model", 64)
		if d.has("kit"): t.kind = "kit"; t.kit = VehicleKit.read(self, group(d, "kit")); auto = VehicleKit.places(t) if wrong == "" else {}
		elif file.begins_with("game:"): VehicleFiles.borrow(self, t, file.trim_prefix("game:"))      # the body of one of our own trucks
		elif file != file.get_file() or not file.ends_with(".glb") or not file.is_valid_filename(): no("\"model\" must be the name of a .glb in the same folder")
		elif not (TruckLibrary.ours(dir.path_join(file)) or FileAccess.file_exists(dir.path_join(file))): no("the model %s is not there" % file)
		if t.kind == "model" and not t.has("model"): t.model = dir.path_join(file); VehicleGlb.read(self, d, t, dir)
		t.comes = {}; var fitted := group(d, "comes_with")      # upgrades it leaves the shop with
		for k in fitted: if UPGRADES.has(k) and k != "hook": t.comes[k] = int(num(fitted, k, 0, UPGRADES[k]))
		t.spin = vec(d, "spin", 0.2, 6.0, auto.get("spin", Vector3(1.9, 2.1, 0.75)))
		# places are measured in the model; the game wants them from the middle of the frame
		var down := func(v: Vector3) -> Vector3: return Vector3(v.x, snappedf(v.y + t.drop, 0.0001), v.z)
		for k in POINTS: t[k] = down.call(vec(d, k)) if d.has(k) or not auto.has(k) else auto[k]
		var h := group(d, "hitch"); t.hitch = {}
		for k in ["front", "rear"]: t.hitch[k] = down.call(vec(h, k)) if h.has(k) or auto.is_empty() else auto.hitch[k]
		t.cargo = auto.cargo.duplicate() if auto.has("cargo") and not d.has("cargo") else {}      # where loads go: a bed, a roof, or both. "at" is the middle of its floor, "size" is width and length
		for k in group(d, "cargo"):
			if not k in ["bed", "roof"]: no("\"cargo\" can have a \"bed\" and a \"roof\""); break
			var c := group(d.cargo, k); var z := list(c, "size", 2, 2)
			if z.size() != 2 or not z.all(func(x): return (x is float or x is int) and x > 0.3 and x < 8.0): no("\"size\" in \"cargo\" must be a width and a length"); break
			t.cargo[k] = {"at": down.call(vec(c, "at")), "size": Vector2(z[0], z[1])}
		t.hull = auto.get("hull", []).duplicate() if not d.has("hull") else []
		for x in things(d, "hull", 8, int(auto.is_empty() and not t.kind in ["wagon", "army"])): t.hull.append({"size": vec(x, "size", 0.05, 12.0), "at": down.call(vec(x, "at"))})
		t.materials = {}; var ms := group(d, "materials")
		if ms.size() > 16: no("there can be at most 16 \"materials\"")
		for k in ms:
			if not ms[k] is Dictionary: no("the material \"%s\" must be in { }" % k); break
			var c := vec(ms[k], "color", 0.0, 1.0); t.materials[k] = {"color": Color(c.x, c.y, c.z), "rough": num(ms[k], "rough", 0.0, 1.0, 0.6), "metal": num(ms[k], "metal", 0.0, 1.0, 0.0)}
		t.upgrades = {}; var ups := group(d, "upgrades")
		for k in ups:
			if not UPGRADES.has(k): no("there is no upgrade called \"%s\"" % k); break
			t.upgrades[k] = things(ups, k, UPGRADES[k]).map(level)
		return t
	func level(d: Dictionary) -> Dictionary:
		var o := {"on_bumper": d.get("on_bumper", false) == true, "parts": [], "boxes": [], "rods": []}
		for x in list(d, "parts", 8):
			if x is String: o.parts.append(x)
			else: no("\"parts\" must be names of parts in the model")
		for x in things(d, "boxes", 40): o.boxes.append({"size": vec(x, "size", 0.001, FAR), "at": vec(x, "at"), "turn": vec(x, "turn", -PI, PI, Vector3.ZERO), "material": word(x, "material", "dark")})
		for x in things(d, "rods", 40):
			var r := {"from": vec(x, "from"), "to": vec(x, "to"), "thick": num(x, "thick", 0.002, 0.5), "material": word(x, "material", "dark")}
			if r.from.distance_to(r.to) < 0.001: no("a rod needs two different ends")
			o.rods.append(r)
		return o
