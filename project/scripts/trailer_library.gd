class_name TrailerLibrary
## The list of trailers. Each folder in res://trailers holds one trailer.json. Works like truck_library.gd and borrows its checks.
## What each field means is in trailers/README.md.

const ROOTS := ["res://trailers"]
const MOST := 32

static func all() -> Dictionary:
	var found := {}
	for r in ROOTS: read_root(r, found)
	var ids := found.keys(); ids.sort_custom(func(a, b): return [found[a].order, a] < [found[b].order, b])
	var out := {}
	for id in ids: out[id] = found[id]
	return out

static func read_root(root: String, into: Dictionary) -> void:
	var here := DirAccess.open(root)
	if here == null: return
	for folder in here.get_directories():
		var dir := root.path_join(folder); var r := TruckLibrary.Reader.new(); var t := read(r, dir + "/trailer.json")
		if r.wrong == "" and into.has(t.id): r.wrong = "the id \"%s\" is already used" % t.id
		if r.wrong == "" and into.size() >= MOST: r.wrong = "there are already %d trailers" % MOST
		if r.wrong != "": print("Trailer folder %s skipped: %s" % [dir, r.wrong])
		else: into[t.id] = t

static func read(r: TruckLibrary.Reader, file: String) -> Dictionary:
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null or f.get_length() > TruckLibrary.MAX_JSON: r.no("trailer.json is missing or too big"); return {}
	var js := JSON.new()
	if js.parse(f.get_as_text()) != OK or not js.data is Dictionary: r.no("trailer.json has a mistake on line %d" % (js.get_error_line() + 1)); return {}
	var d: Dictionary = js.data; var deck := r.group(d, "deck"); var w := r.group(d, "wheels"); var p := r.group(d, "ramps")
	var t := {"id": r.word(d, "id"), "name": r.text(d, "name", 32), "about": r.text(d, "about", 120), "order": int(r.num(d, "order", 0, 1000, 100)), "price": int(r.num(d, "price", 0, 1000000)), "mass": r.num(d, "mass", 300, 6000),
		"wide": r.num(deck, "width", 1.6, 3.5) * 0.5, "long": r.num(deck, "length", 3.0, 10.0) * 0.5, "top": r.num(deck, "height", 0.05, 1.0), "coupler": r.vec(d, "coupler", -9.0, 9.0),
		"side": r.num(w, "side", 0.6, 2.2), "radius": r.num(w, "radius", 0.2, 0.7), "hard": r.num(w, "height", -0.5, 1.0), "travel": r.num(w, "travel", 0.08, 0.6), "spring": r.num(w, "spring", 10000, 400000),
		"ramp_long": r.num(p, "length", 1.0, 4.0), "ramp_wide": r.num(p, "width", 0.3, 1.5), "ramp_x": r.num(p, "side", 0.3, 1.5), "axles": r.list(d, "axles", 3, 1)}
	if not t.axles.all(func(z): return (z is float or z is int) and is_finite(z) and absf(z) < t.long): r.no("\"axles\" must be places under the deck")
	if t.coupler.z > -t.long - 0.6: r.no("the \"coupler\" must be in front of the deck")
	return t
