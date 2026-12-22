class_name JobScout
extends JobType
## Go to a view point at the right time of day, or in the right weather, and take a picture. Small pay, no pressure.

static func read(r: TruckLibrary.Reader, d: Dictionary, o: Dictionary) -> void:
	for k in r.things(d, "kinds", 16, 1): o.kinds.append({"id": r.word(k, "id"), "name": r.text(k, "name", 32), "from": r.num(k, "from", 0, 24), "to": r.num(k, "to", 0, 24), "say": r.text(k, "say", 40), "night": k.get("night", false) == true, "rain": k.get("rain", false) == true})
static func clean(_d: Dictionary, j: Dictionary) -> bool: j.data = {}; return j.kind != ""
func kind(j: Dictionary) -> Dictionary:
	for k in def.kinds: if k.id == j.kind: return k
	return def.kinds[0]
func fits(j: Dictionary) -> bool: return def.kinds.any(func(k): return k.id == j.kind)
static func within(h: float, a: float, b: float) -> bool: return h >= a and h < b if a < b else h >= a or h < b
func open(k: Dictionary) -> bool: return within(main.hour, k.from, k.to) and (not k.rain or jobs.hazards.rain() > 0.3)
func offer(rng: RandomNumberGenerator, from: Vector3, lo: float, hi: float) -> Dictionary:
	# only times that are on now or come up within two hours on the game's clock, so nobody has to sit and wait
	var fit: Array = def.kinds.filter(func(k): return (not k.rain or jobs.hazards.can_rain()) and (within(main.hour, k.from, k.to) and within(fmod(main.hour + 1.5, 24.0), k.from, k.to) or within(fmod(main.hour + 2.0, 24.0), k.from, k.to)))
	if fit.is_empty(): return {}
	var k: Dictionary = fit[rng.randi() % fit.size()]; var list := []
	for l in main.world.data.landmarks: if JobLibrary.PLACES.landmarks.has(l.name): list.append([JobLibrary.PLACES.landmarks[l.name].id, Jobs.vec(l.pos)])
	for s in JobLibrary.SPOTS: if not JobLibrary.SPOTS[s].built and JobLibrary.SPOTS[s].stars <= 2: list.append(["spot " + s, jobs.ground.on(JobLibrary.SPOTS[s].at.x, JobLibrary.SPOTS[s].at.y)])
	list = list.filter(func(x): return Jobs.flat(x[1], from) > lo * 0.8 and Jobs.flat(x[1], from) < maxf(hi, 700.0) and x[0] != (jobs._last[1] if jobs._last.size() > 1 else ""))
	for n in 3:
		if list.is_empty(): return {}
		var c: Array = list[rng.randi() % list.size()]; list.erase(c); var p = jobs.ground.pick(rng, c[1], 0.0 if c[0].begins_with("spot ") else 12.0, 34.0, {"steep": 0.3, "room": 2.5, "away": jobs.away()}, 60)
		var out_ := way_out(from, p, hi) if p != null else -1.0
		if out_ >= 0.0: return {"kind": k.id, "at": Jobs.arr(p), "to": Jobs.arr(c[1]), "stars": def.stars, "par": minf(out_, 8.0) + 0.5, "conds": ["night"] if k.night else ["rain"] if k.rain else [], "dest": c[0]}
	return {}
func place(id: String) -> String:
	if id.begins_with("spot "): var s = JobLibrary.SPOTS.get(id.substr(5)); return s.name if s else "the hill"
	for l in JobLibrary.PLACES.landmarks: if JobLibrary.PLACES.landmarks[l].id == id: return l if main.save.found.has(l) else "somewhere " + JobLibrary.PLACES.landmarks[l].near      # no spoilers
	return "the view point"
func title(j: Dictionary) -> String: var p := place(j.dest); return "%s%s" % [kind(j).name, " " + p.trim_prefix("somewhere ") if p.begins_with("somewhere ") else ": " + p]
func goal(j: Dictionary) -> String: return title(j) if open(kind(j)) else "%s. %s" % [kind(j).name, when(j)]
func when(j: Dictionary) -> String: var k := kind(j); return "Wait for rain" if k.rain else "From %d:%02d to %d:%02d" % [k.from, fmod(k.from, 1.0) * 60, k.to, fmod(k.to, 1.0) * 60]
func about(j: Dictionary) -> String: return when(j)
func words(j: Dictionary) -> Dictionary: return {"place": place(j.dest), "when": kind(j).say}
func thanks(_r: Dictionary) -> String: return "Nice shot"
func grade(_j: Dictionary) -> int: return 2
func build(j: Dictionary) -> Node3D: var n := JobArt.camera_post(def.color); n.position = Jobs.vec(j.at); n.rotation.y = atan2(j.to[0] - j.at[0], j.to[2] - j.at[2]) if j.at != j.to else 0.0; var r := JobArt.ring(main.world, Jobs.vec(j.at), def.color, 2.8); n.add_child(r); r.rotation.y = -n.rotation.y; return n
func ready_here(j: Dictionary) -> bool: return here(Jobs.vec(j.at))
func hint(j: Dictionary) -> String:
	if not open(kind(j)): return "The light is not right yet. %s" % when(j)
	return "Press %s to take the picture.  Pays $%d" % [key(), pays(j)] if still() else "Stop here to take the picture"
func press(j: Dictionary) -> bool:
	if still() and open(kind(j)): main.snd.shutter.play(); main.hud.flash = 1.0; jobs.tell(j.id, "photo")
	return true
func act(j: Dictionary, pid: int, what: String, _arg: Array) -> bool:
	if what != "photo" or not open(kind(j)) or not there(pid, Jobs.vec(j.at)): return false
	jobs.took(j, pid); jobs.finish(j); return true
