class_name MapPacks
## Map packs: things players add to the map with the map editor. A pack is one folder with three files and nothing else is ever read from it:
##   pack.json    format number, id, name, author, about
##   things.json  rocks, logs, tires, signs, trees, buildings, trails, water and places without trees
##   ground.bin   how much higher or lower the ground is, and where there is mud, only where it changed
## They are data, never scripts or resources. Everything in them is untrusted: read() checks and limits all of it, and a bad pack is refused with a reason in plain words.
##
## Playing together: everybody needs the same packs. MapPacks.list_hash() is what to send when joining, MapPacks.missing(theirs) says in plain words what is different ("" when nothing is).

const FORMAT := 5                            # 5: says what kind of mud lies where. 4: has buildings and props, or more trees or things than older games allow. 3: has signposts with planks. 2: takes things of the map away, or has trees. Packs without that are still written as 1, so older games read them
const OWN := "user://maps"                   # what the player made or imported
const ROOTS := ["user://maps", "res://maps"]      # the Workshop folder can be added here
const AUTO := "user://maps_auto"             # work that was not saved yet
const OUT := "user://maps_export"
const IN := "user://maps_import"
const ON := "user://maps_on.json"            # which packs are played with
const FILES := ["pack.json", "things.json", "ground.bin"]
const MOST_PACKS := 64
const MOST_ON := 8
const MAX_BYTES := {"pack.json": 8192, "things.json": 2097152, "ground.bin": 4300000}
const MAX_ZIP := 6500000
const TILE := 16                             # ground.bin is made of squares of 16 x 16 points, 2 m apart
const HIGH := 2000                           # most the ground may go up or down, centimetres
const EDGE := 985.0
## How many of each a pack may have.
const LIMITS := {"rock": 1500, "log": 150, "loose": 80, "tire": 600, "sign": 40, "tree": 1500, "prop": 300, "gone": 3000, "trail": 12, "clear": 120, "water": 6000, "mud": 160, "mud_kind": 12000, "ground": 1500}
const OLD_TREES := 300                       # what games before format 4 allow
const OLD_THINGS := 2200
const MOST_THINGS := 4200
const WORDS := {"rock": "rocks", "log": "fixed logs", "loose": "loose logs and tires", "tire": "soft tires", "sign": "signs", "tree": "moved or new trees", "prop": "buildings and props", "gone": "deleted things of the map", "trail": "trails", "clear": "places without trees", "water": "water", "mud": "mud", "mud_kind": "special mud", "ground": "changed ground"}
static var _types := {}
static var _shapes := {}                     # rock name -> its number

# ---------- what there is
static func types() -> Dictionary:
	if _types.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/obstacle_types.json")); _types = d if d is Dictionary else {}
		for k in ["logs", "tires", "looks"]: _types.get_or_add(k, {})
	return _types
static func shapes() -> Dictionary:
	if _shapes.is_empty():
		for i in RockModel.all().size(): _shapes[RockModel.all()[i].id] = i
		var new := StoneModel.on("rocks")      # the new ones that are switched on
		if new.size(): for i in StoneModel.rocks().size(): if StoneModel.rocks()[i].id in new: _shapes[StoneModel.rocks()[i].id] = RockModel.all().size() + i
	return _shapes
static func forget_shapes() -> void: _shapes = {}
static func fresh(name_ := "My map pack") -> Dictionary: return {"id": new_id(name_), "name": name_, "author": "", "about": "", "things": [], "trails": [], "clear": [], "gone": [], "water": {}, "ground": {}, "mud": {}, "mud_kinds": {}}
static func new_id(name_: String) -> String:
	var s := ""
	for c in name_.to_lower(): s += c if c in "abcdefghijklmnopqrstuvwxyz0123456789" else "_"
	while "__" in s: s = s.replace("__", "_")
	s = s.trim_prefix("_").trim_suffix("_").left(16); return "%s_%04x" % [s if s != "" else "pack", randi() & 0xffff]
static func good_id(s) -> bool:
	if not s is String or s.length() < 3 or s.length() > 24: return false
	for c in s: if not c in "abcdefghijklmnopqrstuvwxyz0123456789_": return false
	return true
static func dir_of(id: String) -> String:
	if not good_id(id): return ""
	for r in ROOTS: if FileAccess.file_exists("%s/%s/pack.json" % [r, id]): return "%s/%s" % [r, id]
	return ""
static func own(id: String) -> bool: return dir_of(id).begins_with(OWN)
## Every pack folder: {id, name, author, about, on, own, wrong}. `wrong` says why a bad one cannot be used.
static func list() -> Array:
	var out := []; var seen := {}; var using := on()
	for root in ROOTS:
		var here := DirAccess.open(root)
		if here == null: continue
		for id in here.get_directories():
			if seen.has(id) or out.size() >= MOST_PACKS or id.begins_with(".") or here.file_exists("%s/map.json" % id): continue      # with a map.json it is a whole map of its own (big_world.gd)
			seen[id] = true; var got := read("%s/%s" % [root, id]); var p: Dictionary = got.pack
			out.append({"id": id, "name": p.get("name", str(id).left(24)), "author": p.get("author", ""), "about": p.get("about", ""), "on": using.has(id) and got.wrong == "", "own": root == OWN, "wrong": got.wrong})
	return out
## Packs that were being built when the game stopped and that were never saved: [{id, name}].
static func unsaved() -> Array:
	var out := []; var here := DirAccess.open(AUTO)
	if here == null: return out
	for id in here.get_directories():
		if out.size() >= 4 or not good_id(id) or dir_of(id) != "": continue
		var got := read("%s/%s" % [AUTO, id])
		if got.wrong == "": out.append({"id": id, "name": got.pack.name})
	return out
## The ids of the packs that are played with, always in the same order on every PC.
static func on() -> Array:
	var f := FileAccess.open(ON, FileAccess.READ); var out := []
	if f == null or f.get_length() > 8192: return out
	var js := JSON.new()
	if js.parse(f.get_as_text()) != OK or not js.data is Array: return out
	for id in js.data: if good_id(id) and not out.has(id) and out.size() < MOST_ON and dir_of(id) != "": out.append(id)
	out.sort(); return out
static func set_on(id: String, yes: bool) -> bool:
	var a := on(); a.erase(id)
	if yes and a.size() >= MOST_ON: return false
	if yes: a.append(id)
	var f := FileAccess.open(ON, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(a))
	return f != null
static func playing() -> Array:      # the packs themselves, checked
	var out := []
	for id in on(): var got := read(dir_of(id)); if got.wrong == "": out.append(got.pack)
	return out

# ---------- playing together
## [[id, name, hash], ...] of the packs we play with. Small enough to send with "hello".
static func list_hash() -> Array: return playing().map(func(p): return [p.id, p.name, hash_of(p)])
static func good_list(a) -> bool: return a is Array and a.size() <= MOST_ON and a.all(func(q): return q is Array and q.size() == 3 and good_id(q[0]) and q[1] is String and q[2] is String)
## What a player has to change before they can join, as one short line, or "" when nothing. Both lists may come over the network: they are checked here.
## The one who joins asks missing(the host's list). A host who wants to tell a joiner what is wrong asks missing(MapPacks.list_hash(), the joiner's list).
static func missing(theirs, mine = null) -> String:
	var here: bool = mine == null
	if here: mine = list_hash()
	if not good_list(theirs) or not good_list(mine): return "Could not read the list of map packs."
	var have := {}; var out := []; var seen := {}
	for a in mine: have[a[0]] = a
	for a in theirs:
		seen[a[0]] = true; var nm := text(a[1], 24)
		if a[0] == RockYard.PACK and not have.has(a[0]): out.append("Proving ground: %s" % ("the host is in it. Press F9 while driving, open it, then join again." if here else "open it first with F9."))
		elif not have.has(a[0]): out.append("You need the map pack \"%s\"%s." % [nm, " switched on" if here and dir_of(a[0]) != "" else ""])
		elif have[a[0]][2] != a[2]: out.append("Your map pack \"%s\" is another version." % nm)
	for id in have: if not seen.has(id): out.append("Leave the proving ground first, with F9." if id == RockYard.PACK else "Switch off your map pack \"%s\"." % text(have[id][1], 24))
	var line := ""; var n := 0      # short enough for the line that net.gd shows
	for t in out: if line == "" or (line + t).length() < 100: line += (" " if line != "" else "") + t; n += 1
	return line + (" And %d more." % (out.size() - n) if n < out.size() else "")
static func hash_of(p: Dictionary) -> String:
	var h := HashingContext.new(); h.start(HashingContext.HASH_SHA256); h.update((str(format_of(p)) + things_text(p)).to_utf8_buffer()); h.update(ground_bytes(p)); return h.finish().hex_encode().left(16)

# ---------- reading, with every check
## {pack, wrong}. When `wrong` is not empty the pack must not be used.
static func read(dir: String) -> Dictionary:
	var files := {}
	for k in FILES:
		var f := FileAccess.open(dir + "/" + k, FileAccess.READ)
		if f == null:
			if k == "ground.bin": continue      # it may be left out
			return {"pack": {}, "wrong": "%s is missing" % k}
		if f.get_length() > MAX_BYTES[k]: return {"pack": {}, "wrong": "%s is too big" % k}
		files[k] = f.get_buffer(f.get_length())
	var got := parse(files)
	if got.wrong == "" and got.pack.id != dir.get_file(): got.wrong = "the folder must have the same name as the id, %s" % got.pack.id
	return got
static func parse(files: Dictionary) -> Dictionary:
	var r := Check.new(); var p := {}; var d := r.json(files, "pack.json"); var t := r.json(files, "things.json")
	if r.wrong == "": p = r.pack(d, t)
	if r.wrong == "" and files.has("ground.bin"): r.ground(files["ground.bin"], p)
	return {"pack": p, "wrong": r.wrong}
## Text that is safe to show: no line breaks, no letters that turn text around, not too long.
static func text(s: String, most: int) -> String:
	var out := ""
	for c in s.left(most * 4):
		var u := c.unicode_at(0)
		if u < 32 or u == 127 or u >= 0x80 and u < 0xa0 or u >= 0x200b and u <= 0x200f or u >= 0x2028 and u <= 0x202e or u >= 0x2060 and u <= 0x206f or u == 0xfeff: out += " "
		else: out += c
	return out.strip_edges().left(most)

class Check extends TruckLibrary.Reader:
	func json(files: Dictionary, k: String) -> Dictionary:
		if not files.get(k) is PackedByteArray or files[k].size() > MAX_BYTES[k]: no("%s is missing or too big" % k); return {}
		var js := JSON.new()
		if js.parse(files[k].get_string_from_utf8()) != OK: no("%s has a mistake on line %d" % [k, js.get_error_line() + 1]); return {}
		if not js.data is Dictionary: no("%s must be one { }" % k); return {}
		return js.data
	func line(d: Dictionary, k: String, most: int) -> String:
		var v = d.get(k, "")
		if not v is String: no("\"%s\" must be text" % k); return ""
		return MapPacks.text(v, most)
	func nums(v, n: int, lo: float, hi: float, what: String) -> Array:
		if not v is Array or v.size() != n or not v.all(func(x): return (x is float or x is int) and is_finite(x) and x >= lo and x <= hi): no("%s must be %d numbers from %s to %s" % [what, n, lo, hi]); return []
		return v.map(func(x): return float(x))
	func pack(d: Dictionary, t: Dictionary) -> Dictionary:
		var p := MapPacks.fresh("x"); num(d, "format", 1, 999)
		if wrong == "" and int(d.format) > MapPacks.FORMAT: no("it was made with a newer version of the game")
		p.id = d.get("id", "")
		if not MapPacks.good_id(p.id): no("the \"id\" must be 3 to 24 small letters, numbers or _")
		p.name = line(d, "name", 32); p.author = line(d, "author", 60); p.about = line(d, "about", 200)
		if p.name == "": no("it has no name")
		var count := {}
		for x in things(t, "things", MapPacks.MOST_THINGS):
			if wrong != "": return p
			var k = x.get("k"); count[k] = count.get(k, 0) + 1; var o := thing(x)
			if wrong == "" and count[k] > MapPacks.LIMITS[k]: no("it has more than %d %s" % [MapPacks.LIMITS[k], MapPacks.WORDS[k]])
			p.things.append(o)
		for x in things(t, "trails", MapPacks.LIMITS.trail):
			if wrong == "": p.trails.append(trail(x))
		for c in list(t, "clear", MapPacks.LIMITS.clear):      # circles where the map's trees and loose stones are gone: [x, z, radius]
			var a := nums(c, 3, -MapPacks.EDGE, MapPacks.EDGE, "a place without trees")
			if wrong == "" and (a[2] < 1.0 or a[2] > 40.0): no("a place without trees is too small or too big")
			if wrong != "": return p
			p.clear.append(a.map(func(v): return snappedf(v, 0.01)))
		for g in list(t, "gone", MapPacks.LIMITS.gone):      # things of the map itself that this pack takes away: [kind, type, x, z]
			if not g is Array or g.size() != 4 or not g[0] is String or not g[0] in MapOwn.KINDS or not g[1] is String or g[1].length() > 24: no("a deleted thing must be a kind, a type and a place"); return p
			var a := nums(g.slice(2), 2, -1100.0, 1100.0, "the place of a deleted thing")
			if wrong != "": return p
			p.gone.append([g[0], MapPacks.text(g[1], 24), snappedf(a[0], 0.01), snappedf(a[1], 0.01)])
		var n := 0
		for w in list(t, "water", MapPacks.LIMITS.water):      # squares of 2 m: [x, z, how many wide, how many long, how high the water stands]
			var a := nums(w, 5, -1.0, 1024.0, "water")
			if wrong != "": return p
			var x0 := int(a[0]); var z0 := int(a[1]); var wide := int(a[2]); var long := int(a[3]); n += wide * long
			if x0 < 0 or z0 < 0 or wide < 1 or long < 1 or x0 + wide > 1023 or z0 + long > 1023: no("water lies outside the map"); return p
			if n > MapPacks.LIMITS.water: no("it has too much water"); return p
			for i in wide: for j in long: p.water[Vector2i(x0 + i, z0 + j)] = snappedf(a[4], 0.01)
		var mk = t.get("mud_kinds", {}); n = 0      # what kind of mud: a name from mud.gd -> blocks of points of the 2 m grid, [x, z, how many wide, how many long]
		if not mk is Dictionary or mk.size() > Mud.NAMES.size(): no("\"mud_kinds\" must be names with lists"); return p
		for k in mk:
			if not Mud.NAMES.has(k): no("there is no kind of mud called \"%s\"" % str(k).left(20)); return p
			for w in list(mk, k, MapPacks.LIMITS.mud_kind):
				var a := nums(w, 4, 0.0, 1023.0, "a kind of mud")
				if wrong != "": return p
				n += int(a[2]) * int(a[3])
				if a[2] < 1.0 or a[3] < 1.0 or int(a[0]) + int(a[2]) > 1024 or int(a[1]) + int(a[3]) > 1024: no("a kind of mud lies outside the map"); return p
				if n > MapPacks.LIMITS.mud_kind: no("it has too much special mud"); return p
				for i in int(a[2]): for j in int(a[3]): p.mud_kinds[Vector2i(int(a[0]) + i, int(a[1]) + j)] = Mud.NAMES.find(k)
		return p
	func thing(x: Dictionary) -> Dictionary:
		var k = x.get("k"); var T := MapPacks.types()
		if not k is String or not k in ["rock", "log", "loose", "tire", "sign", "tree", "prop"]: no("there is no kind of thing called \"%s\"" % str(k).left(20)); return {}
		var at := nums(x.get("at"), 3, -MapPacks.EDGE, MapPacks.EDGE, "\"at\""); var q := nums(x.get("q"), 4, -1.01, 1.01, "\"q\"")
		if wrong != "": return {}
		if at[1] < -8.0 or at[1] > 30.0: no("a %s is too high above or below the ground" % k)
		var u := Quaternion(q[0], q[1], q[2], q[3])
		if absf(u.length() - 1.0) > 0.05: no("a %s is turned in a way that cannot be" % k); return {}
		var o := {"k": k, "at": at.map(func(v): return snappedf(v, 0.001)), "q": q.map(func(v): return snappedf(v, 0.0001))}
		if k == "sign":
			o.text = line(x, "text", 60)
			if x.has("planks"): o.planks = PlankSign.clean(x.planks, line); if o.planks.is_empty(): no("a sign has planks that cannot be")
			return o
		o.t = x.get("t") if x.get("t") is String else ""
		var known: bool = {"rock": MapPacks.shapes().has(o.t), "log": T.looks.has(o.t) or o.t in StoneModel.on("logs"), "loose": T.logs.has(o.t) or T.tires.has(o.t), "tire": T.tires.has(o.t), "tree": o.t in MapOwn.TREES, "prop": MapProps.KINDS.has(o.t)}[k]
		if not known: no("there is no %s called \"%s\"" % [k, str(o.t).left(20)]); return {}
		if k == "rock": o.s = nums(x.get("s"), 3, 0.02, 6.6, "the size of a rock").map(func(v): return snappedf(v, 0.001))
		elif k == "log":
			o.s = nums(x.get("s"), 2, 0.07, 14.0, "the size of a log").map(func(v): return snappedf(v, 0.001))
			if wrong == "" and (o.s[0] > 0.7 or o.s[1] < 1.0): no("a log has a size that cannot be")
			if x.has("x"): o.x = extra(group(x, "x"), o.s)
			o.root = x.get("root") == true; o.seed = float(int(num(x, "seed", 0, 9999, 1.0)))
		elif k == "tree": o.s = nums(x.get("s"), 1, 0.3, 2.5, "the size of a tree").map(func(v): return snappedf(v, 0.001))
		elif k == "prop": o.s = nums(x.get("s"), 1, MapProps.SMALL, MapProps.BIG, "the size of a building").map(func(v): return snappedf(v, 0.001))
		return o
	## The finer looks of a log that came from the map: only these, each within reason.
	func extra(d: Dictionary, s: Array) -> Dictionary:
		var o := {"bend": snappedf(num(d, "bend", 0.0, 0.6, 0.0), 0.001), "taper": snappedf(num(d, "taper", 0.5, 1.0, 0.86), 0.001), "moss": snappedf(num(d, "moss", 0.0, 1.0, 0.5), 0.001), "stubs": float(int(num(d, "stubs", 0, 8, 0.0))), "ends": ["cut", "cut"]}; var e := list(d, "ends", 2, 2)
		if not e.all(func(v): return v is String and v in ["cut", "broken", "root"]) or e.size() == 2 and e[1] == "root": no("the ends of a log must be cut, broken or root")
		if wrong == "": o.ends = e.duplicate()
		if d.has("notch") and wrong == "" and s.size() == 2:
			var n := nums(d.notch, 3, -7.0, 7.0, "a notch")
			if wrong == "" and (n[0] >= n[1] or n[0] < -s[1] * 0.5 or n[1] > s[1] * 0.5 or n[2] < 0.1 or n[2] > 1.0): no("a log has a notch that cannot be")
			if wrong == "": o.notch = n.map(func(v): return snappedf(v, 0.001))
		return o
	func trail(x: Dictionary) -> Dictionary:
		var o := {"name": line(x, "name", 24), "stars": float(int(num(x, "stars", 1, 4))), "width": snappedf(num(x, "width", 2.4, 8.0), 0.1), "pts": []}; var far := 0.0
		if o.name == "": no("a trail has no name")
		for p in list(x, "pts", 60, 2):
			var a := nums(p, 2, -MapPacks.EDGE, MapPacks.EDGE, "a point of a trail")
			if wrong != "": return o
			a = [snappedf(a[0], 0.01), snappedf(a[1], 0.01)]
			if o.pts.size() > 0: var d := Vector2(a[0] - o.pts[-1][0], a[1] - o.pts[-1][1]).length(); far += d; if d < 1.0 or d > 300.0: no("two points of a trail are too close or too far apart"); return o
			o.pts.append(a)
		if far > 2500.0: no("a trail is longer than 2500 m")
		return o
	## "HRZ1", the size when unpacked, then packed: "HRG1", number of ground squares, number of mud squares, and for each its place and 256 numbers.
	func ground(b: PackedByteArray, p: Dictionary) -> void:
		if b.size() < 12 or b.size() > MAX_BYTES["ground.bin"] or b.slice(0, 4).get_string_from_ascii() != "HRZ1": no("ground.bin is broken"); return
		var n := b.decode_u32(4); var most := 8 + (MapPacks.LIMITS.ground + 4096) * 514
		if n < 8 or n > most: no("ground.bin is broken"); return
		var a := b.slice(8).decompress(n, FileAccess.COMPRESSION_DEFLATE)
		if a.size() != n or a.slice(0, 4).get_string_from_ascii() != "HRG1": no("ground.bin is broken"); return
		var ng := a.decode_u16(4); var nm := a.decode_u16(6)
		if ng > MapPacks.LIMITS.ground or nm > 4096 or n != 8 + (ng + nm) * 514: no("ground.bin is broken or changes too much"); return
		var at := 8
		for i in ng + nm:
			var k := Vector2i(a[at], a[at + 1]); var into: Dictionary = p.ground if i < ng else p.mud; var lim := MapPacks.HIGH if i < ng else 255
			if k.x > 63 or k.y > 63 or into.has(k): no("ground.bin is broken"); return
			var v := PackedInt32Array(); v.resize(256)
			for q in 256:
				v[q] = a.decode_s16(at + 2 + q * 2)
				if absi(v[q]) > lim: no("the ground goes up or down more than %d m" % (MapPacks.HIGH / 100)); return
			into[k] = v; at += 514
		if MapPacks.mud_squares(p) > MapPacks.LIMITS.mud: no("it has too much mud")
static func mud_squares(p: Dictionary) -> int:      # of 16 m, the size mud.gd works with
	var seen := {}
	for k in p.mud: for q in 256: if p.mud[k][q] > 0: seen[Vector2i((k.x * TILE + q % TILE) / 8, (k.y * TILE + q / TILE) / 8)] = true
	return seen.size()

# ---------- writing
static func things_text(p: Dictionary) -> String: return JSON.stringify({"things": p.things, "trails": p.trails, "clear": p.clear, "water": rects(p.water)}.merged({"gone": p.gone} if p.get("gone", []).size() > 0 else {}).merged({"mud_kinds": kinds_text(p.mud_kinds)} if p.get("mud_kinds", {}).size() > 0 else {}), "", true)
static func kinds_text(points: Dictionary) -> Dictionary:
	var out := {}
	for r in rects(points): out.get_or_add(Mud.NAMES[int(r[4])], []).append(r.slice(0, 4))
	return out
static func format_of(p: Dictionary) -> int:
	if p.get("mud_kinds", {}).size() > 0: return 5
	if p.things.size() > OLD_THINGS or p.things.any(func(o): return o.k == "prop") or p.things.size() > OLD_TREES and p.things.reduce(func(n, o): return n + int(o.k == "tree"), 0) > OLD_TREES: return 4
	return 3 if p.things.any(func(o): return o.has("planks")) else 2 if p.get("gone", []).size() > 0 or p.things.any(func(o): return o.k == "tree" or o.has("x")) else 1
## Water squares joined into as few blocks as possible: [x, z, wide, long, height].
static func rects(water: Dictionary) -> Array:
	var left := water.duplicate(); var out := []; var keys := water.keys(); keys.sort_custom(func(a, b): return a.y < b.y or a.y == b.y and a.x < b.x)
	for k in keys:
		if not left.has(k): continue
		var y: float = left[k]; var w := 1; var l := 1
		while w < 32 and left.get(k + Vector2i(w, 0)) == y: w += 1
		while l < 32:
			var all := true
			for i in w: if left.get(k + Vector2i(i, l)) != y: all = false; break
			if not all: break
			l += 1
		for i in w: for j in l: left.erase(k + Vector2i(i, j))
		out.append([float(k.x), float(k.y), float(w), float(l), y])
	return out
static func ground_bytes(p: Dictionary) -> PackedByteArray:
	var a := "HRG1".to_ascii_buffer(); a.resize(8 + (p.ground.size() + p.mud.size()) * 514); a.encode_u16(4, p.ground.size()); a.encode_u16(6, p.mud.size()); var at := 8
	for part in [p.ground, p.mud]:
		var keys: Array = part.keys(); keys.sort_custom(func(x, y): return x.y < y.y or x.y == y.y and x.x < y.x)
		for k in keys:
			a[at] = k.x; a[at + 1] = k.y; var v: PackedInt32Array = part[k]
			for q in 256: a.encode_s16(at + 2 + q * 2, v[q])
			at += 514
	return a
static func to_files(p: Dictionary) -> Dictionary:
	var out := {"pack.json": JSON.stringify({"format": format_of(p), "id": p.id, "name": p.name, "author": p.author, "about": p.about}, "\t").to_utf8_buffer(), "things.json": things_text(p).to_utf8_buffer()}
	if p.ground.size() + p.mud.size() > 0:
		var raw := ground_bytes(p); var b := "HRZ1".to_ascii_buffer(); b.resize(8); b.encode_u32(4, raw.size()); b.append_array(raw.compress(FileAccess.COMPRESSION_DEFLATE)); out["ground.bin"] = b
	return out
## Write a pack to its own folder under `root`. New files are complete before the old ones go, so a crash never leaves half a pack. Returns "" or what went wrong.
static func write(p: Dictionary, root := OWN) -> String:
	if not good_id(p.id): return "the pack has a bad id"
	var files := to_files(p); var bad: String = parse(files).wrong
	if bad != "": return bad
	var dir := "%s/%s" % [root, p.id]
	if DirAccess.make_dir_recursive_absolute(dir) != OK: return "the folder cannot be made"
	for k in files:
		var f := FileAccess.open(dir + "/" + k + ".new", FileAccess.WRITE)
		if f == null or not f.store_buffer(files[k]): return "the disk is full or the folder is locked"
		f.close()
	for k in FILES:
		if FileAccess.file_exists(dir + "/" + k): DirAccess.remove_absolute(dir + "/" + k)
		if files.has(k) and DirAccess.rename_absolute(dir + "/" + k + ".new", dir + "/" + k) != OK: return "%s could not be written" % k
	return ""
## Take a pack folder away. Only folders this class made, and only the files it knows.
static func erase(id: String, root := OWN) -> void:
	if not good_id(id) or not root in [OWN, AUTO]: return
	if root == OWN: set_on(id, false); erase(id, AUTO)
	var dir := "%s/%s" % [root, id]
	for k in FILES: for e in ["", ".new"]: if FileAccess.file_exists(dir + "/" + k + e): DirAccess.remove_absolute(dir + "/" + k + e)
	DirAccess.remove_absolute(dir)      # stays when somebody put other files in it

# ---------- one file to share
## Pack a folder into user://maps_export/ID.zip. Returns [path, what went wrong].
static func export_zip(id: String) -> Array:
	var got := read(dir_of(id))
	if got.wrong != "": return ["", got.wrong]
	DirAccess.make_dir_recursive_absolute(OUT); var file := "%s/%s.zip" % [OUT, id]; var z := ZIPPacker.new()
	if z.open(file) != OK: return ["", "the file cannot be written"]
	var files := to_files(got.pack)
	for k in files:
		if z.start_file(id + "/" + k) != OK or z.write_file(files[k]) != OK: z.close(); return ["", "the disk is full"]
		z.close_file()
	z.close(); return [file, ""]
## Look inside a .zip or a folder without keeping anything: {pack, wrong}.
static func peek(path: String) -> Dictionary:
	if DirAccess.dir_exists_absolute(path):
		var files := {}
		for k in FILES:
			var f := FileAccess.open(path.path_join(k), FileAccess.READ)
			if f == null: continue
			if f.get_length() > MAX_BYTES[k]: return {"pack": {}, "wrong": "%s is too big" % k}
			files[k] = f.get_buffer(f.get_length())
		return parse(files)
	var inside := zip_list(path)
	if inside.wrong != "": return {"pack": {}, "wrong": inside.wrong}
	var z := ZIPReader.new()
	if z.open(path) != OK: return {"pack": {}, "wrong": "it is not a .zip that can be opened"}
	var files := {}
	for k in inside.names: files[k] = z.read_file(inside.names[k])      # the names inside are only used to read, never to write
	z.close(); return parse(files)
## The list we check must be the one that gets opened: right in front of the end mark `e`, and no second end mark for giant files (PK 6 7), or the sizes in it could be a lie.
static func one_list(b: PackedByteArray, e: int, before := 0) -> bool:
	if before + e != b.decode_u32(e + 12) + b.decode_u32(e + 16): return false
	var i := b.find(0x50, maxi(0, e - 65557))
	while i >= 0 and i + 4 <= b.size():
		if b.decode_u32(i) == 0x07064b50: return false
		i = b.find(0x50, i + 1)
	return true
## Checks the table of contents of a .zip before anything is unpacked, so a small file cannot fill the memory.
static func zip_list(path: String) -> Dictionary:
	var out := {"names": {}, "wrong": ""}; var f := FileAccess.open(path, FileAccess.READ)
	if f == null: out.wrong = "the file cannot be opened"; return out
	if f.get_length() > MAX_ZIP: out.wrong = "the file is too big"; return out
	var b := f.get_buffer(f.get_length()); var e := b.size() - 22
	while e >= 0 and b.size() - e < 65600 and b.decode_u32(e) != 0x06054b50: e -= 1
	if e < 0 or b.size() - e >= 65600: out.wrong = "it is not a .zip"; return out
	var n := b.decode_u16(e + 10); var at := b.decode_u32(e + 16)
	if n > 40: out.wrong = "there are too many files in it"; return out
	if not one_list(b, e): out.wrong = "the .zip is broken"; return out
	for i in n:
		if at < 0 or at + 46 > b.size() or b.decode_u32(at) != 0x02014b50: out.wrong = "the .zip is broken"; return out
		var big := b.decode_u32(at + 24); var ln := b.decode_u16(at + 28)
		if at + 46 + ln > b.size(): out.wrong = "the .zip is broken"; return out
		var nm := b.slice(at + 46, at + 46 + ln).get_string_from_utf8(); var parts := nm.split("/")
		if nm.begins_with("/") or "\\" in nm or ":" in nm or ".." in parts: out.wrong = "it has a file with an unsafe name"; return out
		if parts[-1] in FILES and parts.size() <= 2:
			if out.names.has(parts[-1]): out.wrong = "there is more than one pack in it"; return out
			if big > MAX_BYTES[parts[-1]]: out.wrong = "%s is too big" % parts[-1]; return out
			out.names[parts[-1]] = nm
		at += 46 + ln + b.decode_u16(at + 30) + b.decode_u16(at + 32)
	if not out.names.has("pack.json"): out.wrong = "there is no map pack in it"
	return out
## Bring in a .zip or a folder. Only what was checked is written, in our own words. Returns {id, wrong, have}; have = there already is another one with that id, call again with replace.
static func import(path: String, replace := false) -> Dictionary:
	var got := peek(path)
	if got.wrong != "": return {"id": "", "wrong": got.wrong, "have": false}
	var p: Dictionary = got.pack; var old := dir_of(p.id)
	if old != "":
		var was := read(old)
		if was.wrong == "" and hash_of(was.pack) == hash_of(p): return {"id": p.id, "wrong": "", "have": false}
		if not replace: return {"id": p.id, "wrong": "", "have": true}
	return {"id": p.id, "wrong": write(p), "have": false}
## .zip files and folders waiting in the import folder.
static func waiting() -> Array:
	DirAccess.make_dir_recursive_absolute(IN); var out := []; var d := DirAccess.open(IN)
	if d == null: return out
	for f in d.get_files(): if f.to_lower().ends_with(".zip") and out.size() < 12: out.append(IN + "/" + f)
	for f in d.get_directories(): if out.size() < 12 and d.file_exists(f + "/pack.json"): out.append(IN + "/" + f)
	return out

# ---------- trails
## The line through the clicked points, one point every 2 m.
static func curve(pts: Array) -> PackedVector2Array:
	var c := Curve2D.new(); c.bake_interval = 0.5; var n := pts.size(); var out := PackedVector2Array()
	for i in n:
		var p := Vector2(pts[i][0], pts[i][1]); var a := Vector2(pts[maxi(i - 1, 0)][0], pts[maxi(i - 1, 0)][1]); var b := Vector2(pts[mini(i + 1, n - 1)][0], pts[mini(i + 1, n - 1)][1])
		var way := ((p - a).normalized() + (b - p).normalized()).normalized() if i > 0 and i < n - 1 else (b - a).normalized(); c.add_point(p, -way * p.distance_to(a) / 3.0, way * p.distance_to(b) / 3.0)
	var far := c.get_baked_length(); var k := maxi(1, roundi(far / 2.0))
	for i in k + 1: out.append(c.sample_baked(far * i / k))
	return out
static func trail_length(pts: Array) -> float: return (curve(pts).size() - 1) * 2.0 if pts.size() > 1 else 0.0
