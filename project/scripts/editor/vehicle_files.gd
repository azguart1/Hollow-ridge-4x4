class_name VehicleFiles
## Trucks made by players: user://trucks/<id>/ holds truck.json and maybe one .glb, in the same form as our own trucks. Lists, saves, copies, deletes, and packs them into a .zip and back.
## Nothing in such a folder is trusted: truck.json goes through TruckLibrary.Reader and a .glb through VehicleGlb, before anything is written or built.

const DIR := "user://trucks"
const STATE := "user://trucks.json"          # which ones are switched off, and which came from somebody else
const OUT := "user://trucks_export"
const IN := "user://trucks_import"
const MOST := 48
const DRAFT := "draft_in_editor"              # the truck being edited, while it is only a preview
const MAX_ZIP := 48 * 1024 * 1024
static var game := {}                          # our own trucks, so others may borrow their bodies
static var trouble := {}                       # folder -> why it was skipped
static var _state := {}

# ---------- reading
static func state() -> Dictionary:
	if _state.is_empty():
		_state = {"off": [], "got": [], "trying": "", "fine": {}}; var d = json(FileAccess.get_file_as_string(STATE)) if FileAccess.file_exists(STATE) else null
		if d is Dictionary:
			for k in ["off", "got"]: if d.get(k) is Array: _state[k] = d[k].filter(func(x): return x is String)
			if d.get("trying") is String: _state.trying = d.trying
			if d.get("fine") is Dictionary: _state.fine = d.fine
		if _state.trying != "":      # the game stopped while it was opening this model: leave it off, or it would never start again
			if not _state.off.has(_state.trying): _state.off.append(_state.trying)
			print("Truck %s is switched off: the game stopped while opening its model" % _state.trying); _state.trying = ""; keep()
	return _state
static func keep() -> void: _write(STATE, JSON.stringify(_state).to_utf8_buffer())
static func add_to(out: Dictionary) -> void:
	game = out.duplicate(); trouble.clear(); var found := []; var st := state()
	for folder in folders():
		var r := TruckLibrary.Reader.new(); var t := r.truck(DIR.path_join(folder))
		if r.wrong == "" and (out.has(t.id) or found.any(func(o): return o.id == t.id)): r.wrong = "its id \"%s\" is already used" % t.id
		if r.wrong != "": trouble[folder] = r.wrong; print("Truck folder %s skipped: %s" % [DIR.path_join(folder), r.wrong]); continue
		if st.off.has(t.id): continue
		if t.has("own_model"):      # a model is only looked through again when the file changed
			var file: String = VehicleGlb.how[t.model].file; var stamp := "%d" % FileAccess.get_modified_time(file)
			if st.fine.get(file) != stamp:
				var c := VehicleGlb.check(file)
				if c.wrong != "": trouble[folder] = c.wrong; print("Truck folder %s skipped: %s" % [DIR.path_join(folder), c.wrong]); continue
				st.fine[file] = stamp; keep()
		_own(t, folder); found.append(t)
	found.sort_custom(func(a, b): return a.name.naturalnocasecmp_to(b.name) < 0)
	for t in found: out[t.id] = t
static func _own(t: Dictionary, folder: String) -> void: t.own = true; t.got = state().got.has(t.id); t.dir = DIR.path_join(folder)
static func folders() -> Array:
	var d := DirAccess.open(DIR)
	if d == null: return []
	var a := Array(d.get_directories()).filter(func(f): return not f.begins_with(".")); a.sort(); return a.slice(0, MOST)
## Trucks that came with the game. Lists, rescues and medals only use these.
static func ours(id) -> bool: return game.has(id)
## A body from one of our own trucks: "model": "game:xj". The truck.json only names it, so our model never has to be copied around.
static func borrow(r: TruckLibrary.Reader, t: Dictionary, id: String) -> void:
	if not game.has(id): r.no("there is no truck \"%s\" in the game to take the body from" % id.left(24)); return
	t.kind = game[id].kind; t.from = id
	if game[id].has("model"): t.model = game[id].model
## Everything in the players' folder for the list: [{folder, id, name, on, wrong, got, spec}]
static func all() -> Array:
	var out := []
	for f in folders():
		var r := TruckLibrary.Reader.new(); var t := r.truck(DIR.path_join(f))
		if r.wrong == "" and game.has(t.id): r.wrong = "its id is used by a truck of the game"
		if r.wrong == "": _own(t, f)
		out.append({"folder": f, "id": t.get("id", f), "name": t.get("name", f) if t.get("name", "") != "" else f, "on": r.wrong == "" and not state().off.has(t.id), "wrong": r.wrong, "got": r.wrong == "" and state().got.has(t.id), "spec": t})
	return out
## Reads the list again after something changed, and gives every other script the new one.
static func refresh() -> void:
	var guests := {}
	for k in Truck.TRUCKS: if Truck.TRUCKS[k].has("guest"): guests[k] = Truck.TRUCKS[k]
	Truck.TRUCKS = TruckLibrary.all(); Truck.TRUCKS.merge(guests)
static func set_on(id: String, on: bool) -> void:
	state().off.erase(id)
	if not on: _state.off.append(id)
	keep(); refresh()

# ---------- making and saving
static func _write(file: String, b: PackedByteArray) -> bool:      # first beside it, then in its place: a crash never leaves half a file
	var f := FileAccess.open(file + ".new", FileAccess.WRITE)
	if f == null: return false
	f.store_buffer(b); f.close(); return DirAccess.rename_absolute(ProjectSettings.globalize_path(file + ".new"), ProjectSettings.globalize_path(file)) == OK
static func free_id(name_: String) -> String:
	var s := ""
	for c in name_.to_lower():
		if c in "abcdefghijklmnopqrstuvwxyz0123456789": s += c
		elif s != "" and not s.ends_with("_"): s += "_"
	s = s.left(14).trim_suffix("_"); s = s if s != "" else "truck"; var id := ""; var used := folders()
	while id == "" or used.has(id) or game.has(id) or Truck.TRUCKS.has(id): id = "%s_%04x" % [s, randi() & 0xffff]      # the number keeps two players' trucks with the same name apart
	return id
## Reads JSON without a fuss: null when it is broken.
static func json(text: String): var j := JSON.new(); return j.data if j.parse(text) == OK else null
static func neat(d: Dictionary) -> String: return JSON.stringify(d, "  ", false)
## Writes a new or changed truck. Returns what is wrong, or nothing.
static func save(d: Dictionary) -> String:
	var r := TruckLibrary.Reader.new(); var id := r.word(d, "id"); var dir := DIR.path_join(id)
	if r.wrong == "": r.take(d, dir)
	if r.wrong != "": return r.wrong
	DirAccess.make_dir_recursive_absolute(dir)
	if not _write(dir + "/truck.json", neat(d).to_utf8_buffer()): return "the file could not be written. Is the disk full?"
	refresh(); return ""
## The numbers of one of our own trucks as a new truck.json, with its body borrowed.
static func copy_of(id: String) -> Dictionary:
	var d := {}
	if TruckLibrary.BUILT_IN.has(id):
		var b: Dictionary = TruckLibrary.BUILT_IN[id]; var put := func(v: Vector3) -> Array: return [v.x, v.y, v.z]
		for k in ["about", "sound", "paint", "price", "mass", "torque", "base", "track", "radius", "weight_height", "lift"]: d[k] = b[k]
		for k in ["planted", "sits"]: if b.has(k): d[k] = b[k]
		for k in ["spin", "eye", "cable"]: d[k] = put.call(b[k])
		d.drop = 0.0; d.hitch = {"front": put.call(b.hitch.front), "rear": put.call(b.hitch.rear)}; d.cargo = {}
		for k in b.cargo: d.cargo[k] = {"at": put.call(b.cargo[k].at), "size": [b.cargo[k].size.x, b.cargo[k].size.y]}
		d.headlamp = [0.7, 0.4, -b.base * 0.5 - 0.97]; d.roof_light = [0.0, 1.5, -b.base * 0.5 + 1.1]
	elif game.has(id) and game[id].has("model"):
		var own := "res://trucks/%s/truck.json" % id; var j = json(FileAccess.get_file_as_string(own if FileAccess.file_exists(own) else str(game[id].model).get_base_dir() + "/truck.json"))      # some of ours wear the body of another
		if j is Dictionary: d = j
	if d.is_empty(): return {}
	d.model = "game:" + id; d.name = ("My " + game[id].name).left(32); d.erase("order"); d.erase("secret"); d.id = free_id(d.name)
	if int(d.price) < 500: d.price = int(VehicleNumbers.of(game[id]).worth)      # the first truck is free, a copy of it is not
	return d
## A copy of a player's truck, with its model.
static func twin(folder: String) -> String:
	var src := DIR.path_join(folder); var d = json(FileAccess.get_file_as_string(src + "/truck.json"))
	if not d is Dictionary: return "it cannot be read"
	d.name = (str(d.get("name", "Truck")).left(26) + " copy"); d.id = free_id(d.name); return _take_in(d, _glb_of(d, src), false)
static func _glb_of(d: Dictionary, dir: String) -> PackedByteArray:
	var m = d.get("model"); return FileAccess.get_file_as_bytes(dir.path_join(m)) if m is String and m == m.get_file() and m.ends_with(".glb") and FileAccess.file_exists(dir.path_join(m)) else PackedByteArray()
## Deletes one truck, and only files this game puts there.
static func remove(folder: String) -> void:
	if folder == "" or folder != folder.get_file() or folder.begins_with("."): return
	var dir := DIR.path_join(folder); var d := DirAccess.open(dir)
	if d == null: return
	for f in d.get_files(): if f == "truck.json" or f == "start.json" or f.ends_with(".glb") or f.ends_with(".new"): d.remove(f)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(dir)); state().off.erase(folder); state().got.erase(folder); keep(); refresh()
## What the truck was when it was made, for "reset this". Not part of the truck itself.
static func start_of(id: String) -> Dictionary:
	var f := DIR.path_join(id) + "/start.json"; var d = json(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else null; return d if d is Dictionary else {}
static func keep_start(d: Dictionary) -> void: DirAccess.make_dir_recursive_absolute(DIR.path_join(d.id)); _write(DIR.path_join(d.id) + "/start.json", neat(d).to_utf8_buffer())
## Puts a chosen .glb in the truck's folder. Returns what is wrong, or nothing.
static func bring_model(id: String, from: String) -> String:
	var c := VehicleGlb.check(from)
	if c.wrong != "": return c.wrong
	var dir := DIR.path_join(id); DirAccess.make_dir_recursive_absolute(dir)
	if ProjectSettings.globalize_path(from) == ProjectSettings.globalize_path(dir + "/model.glb"): return ""
	return "" if _write(dir + "/model.glb", FileAccess.get_file_as_bytes(from)) else "the model could not be copied. Is the disk full?"
static func models_in(id: String) -> Array: var d := DirAccess.open(DIR.path_join(id)); return Array(d.get_files()).filter(func(f): return f.to_lower().ends_with(".glb")) if d else []

## .zip files and folders somebody put in user://trucks_import.
static func waiting() -> Array:
	var h := DirAccess.open(IN); var out := []
	if h == null: return out
	for f in h.get_files(): if f.to_lower().ends_with(".zip"): out.append(f)
	for f in h.get_directories(): if FileAccess.file_exists(IN.path_join(f) + "/truck.json"): out.append(f)
	return out.filter(func(f): return not f.begins_with("done_")).slice(0, 32)
## 3D models that were put there, for the New truck page.
static func loose_models() -> Array: var h := DirAccess.open(IN); return Array(h.get_files()).filter(func(f): return f.to_lower().ends_with(".glb")).slice(0, 12) if h else []
## It has been taken in, or refused: it gets another name, so it is not offered again. Nothing of the player's is deleted.
static func seen(f: String) -> void: var h := DirAccess.open(IN); h.rename(f, "done_%d_%s" % [Time.get_unix_time_from_system(), f])
## After the editor closes: the truck being driven, or the one parked outside, may have changed or be gone.
static func settle(main) -> void:
	var h: Haul = main.net.haul; var t: Truck = main.truck
	if h.parked and not Truck.TRUCKS.has(h.parked.id): h.put_away()
	elif h.parked and Truck.TRUCKS[h.parked.id] != h.parked.spec: _again(main, h.parked)
	if not Truck.TRUCKS.has(t.id): main.save.truck = Truck.known(t.id); main.respawn_truck(true)
	elif Truck.TRUCKS[t.id] != t.spec: _again(main, t); main.net.push_info()
static func _again(main, t: Truck) -> void:
	var kg := t.load_kg; var at := (t.center_of_mass * t.mass - t.balance() * float(t.spec.mass)) / maxf(kg, 1.0); var on := t.lights_on; t.setup(main, t.id, main.upgrades(t.id), main.PAINTS[main.paint_of(t.id)], t.damage); t.lights_on = on
	if kg > 0.0: t.carry(kg, at)

# ---------- .zip
## One truck in one file, to give away. Returns [the file, what is wrong].
static func export_zip(folder: String) -> Array:
	var dir := DIR.path_join(folder); var r := TruckLibrary.Reader.new(); r.truck(dir)
	if r.wrong != "": return ["", r.wrong]
	DirAccess.make_dir_recursive_absolute(OUT); var file := OUT.path_join(folder.validate_filename() + ".zip"); var z := ZIPPacker.new(); var d: Dictionary = json(FileAccess.get_file_as_string(dir + "/truck.json")); var glb := _glb_of(d, dir)
	if z.open(file) != OK: return ["", "the .zip could not be made"]
	z.start_file("truck.json"); z.write_file(FileAccess.get_file_as_bytes(dir + "/truck.json")); z.close_file()
	if glb.size() > 0: z.start_file(str(d.model)); z.write_file(glb); z.close_file()
	z.close(); return [file, ""]
## Reads a .zip somebody else made. Only truck.json and the one .glb it names are taken, by content: nothing is ever unpacked to a path from inside the file.
static func import_zip(file: String) -> String:
	var l := zip_list(file)
	if l.is_empty(): return "this is not a .zip the game can read"
	var js := ""; var glbs := {}
	for n: String in l:
		if n.ends_with("/"): continue
		if ".." in n or n.begins_with("/") or "\\" in n or ":" in n or n.count("/") > 1: return "it has a file with a strange path in it: %s" % n.left(60)
		if n.get_file() == "truck.json":
			if js != "": return "it has more than one truck.json in it. Pack one truck in each .zip"
			js = n
		elif n.to_lower().ends_with(".glb"): glbs[n] = l[n]
	if js == "": return "there is no truck.json in it"
	if l[js] > TruckLibrary.MAX_JSON: return "its truck.json is too big"
	var z := ZIPReader.new()
	if z.open(file) != OK: return "this is not a .zip the game can read"
	var b := z.read_file(js); var d = json(b.get_string_from_utf8()) if b.size() <= TruckLibrary.MAX_JSON else null; var glb := PackedByteArray()
	if not d is Dictionary: z.close(); return "its truck.json cannot be read"
	var m = d.get("model"); var full := js.get_base_dir().path_join(str(m)) if js.get_base_dir() != "" else str(m)
	if m is String and not m.begins_with("game:") and not d.has("kit"):
		if not glbs.has(full): z.close(); return "the model \"%s\" is not in it" % str(m).left(40)
		if glbs[full] > VehicleGlb.MAX_FILE: z.close(); return VehicleGlb.BIG
		glb = z.read_file(full)
	z.close(); return _take_in(d, glb, true)
static func import_folder(dir: String) -> String:
	var f := FileAccess.open(dir.path_join("truck.json"), FileAccess.READ)
	if f == null: return "there is no truck.json in that folder"
	if f.get_length() > TruckLibrary.MAX_JSON: return "its truck.json is too big"
	var d = json(f.get_as_text())
	if not d is Dictionary: return "its truck.json cannot be read"
	var m = d.get("model"); var g := FileAccess.open(dir.path_join(m), FileAccess.READ) if m is String and m == m.get_file() and m.ends_with(".glb") else null
	if g and g.get_length() > VehicleGlb.MAX_FILE: return VehicleGlb.BIG
	return _take_in(d, _glb_of(d, dir), true)
## Checks a truck from somewhere else and gives it a folder of its own. A truck that is already here is kept, the new one gets a new id.
static func _take_in(d: Dictionary, glb: PackedByteArray, got: bool) -> String:
	if folders().size() >= MOST: return "there is room for %d trucks. Delete one first" % MOST
	var r := TruckLibrary.Reader.new(); var id := r.word(d, "id"); var text := ""
	if r.wrong != "": return r.wrong
	var there := DIR.path_join(id) + "/truck.json"
	if FileAccess.file_exists(there) or game.has(id):
		if json(FileAccess.get_file_as_string(there)) == d: return "you already have this one"
		d.id = free_id(str(d.get("name", "truck")))
	var tmp := "user://trucks_check"; DirAccess.make_dir_recursive_absolute(tmp); var has_glb := glb.size() > 0
	if has_glb: d.model = "model.glb"; if not _write(tmp + "/model.glb", glb): return "the disk may be full"
	r.take(d, tmp); text = r.wrong
	if text == "" and has_glb: text = VehicleGlb.check(tmp + "/model.glb").wrong
	for f in ["/model.glb", ""]: DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp + f))
	if text != "": return text
	var dir := DIR.path_join(d.id); DirAccess.make_dir_recursive_absolute(dir)
	if has_glb and not _write(dir + "/model.glb", glb): return "the disk may be full"
	if got and not state().got.has(d.id): _state.got.append(d.id); keep()
	return save(d)
## The names in a .zip and how big each will be, read from its own list, so a file that would blow up to gigabytes is refused before it is opened.
static func zip_list(file: String) -> Dictionary:
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null or f.get_length() < 22 or f.get_length() > MAX_ZIP: return {}
	var n := mini(f.get_length(), 65557); f.seek(f.get_length() - n); var b := f.get_buffer(n); var i := b.size() - 22
	while i >= 0 and b.decode_u32(i) != 0x06054b50: i -= 1
	if i < 0: return {}
	var count := b.decode_u16(i + 10); var size := b.decode_u32(i + 12); var at := b.decode_u32(i + 16); var out := {}; var sum := 0
	if count == 0 or count > 64 or size > 65536 or at + size > f.get_length() or not MapPacks.one_list(b, i, f.get_length() - n): return {}
	f.seek(at); b = f.get_buffer(size); var p := 0
	for k in count:
		if p + 46 > b.size() or b.decode_u32(p) != 0x02014b50: return {}
		var big := b.decode_u32(p + 24); var ln := b.decode_u16(p + 28); var skip := b.decode_u16(p + 30) + b.decode_u16(p + 32)
		if p + 46 + ln > b.size(): return {}
		var nm := b.slice(p + 46, p + 46 + ln).get_string_from_utf8(); sum += big; p += 46 + ln + skip
		if nm == "" or out.has(nm) or sum > MAX_ZIP * 2: return {}
		out[nm] = big
	return out
