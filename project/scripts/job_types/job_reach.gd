class_name JobReach
extends JobType
## Get to a hard place and plant a flag. The places are in data/jobs/spots.json; every one of them has been driven by the test driver.

static func clean(_d: Dictionary, j: Dictionary) -> bool: j.data = {}; return JobLibrary.SPOTS.has(j.dest)
func offer(rng: RandomNumberGenerator, from: Vector3, lo: float, hi: float) -> Dictionary:
	var fit := []; var last: String = jobs._last[1] if jobs._last.size() > 1 else ""
	for id in JobLibrary.SPOTS:
		var s: Dictionary = JobLibrary.SPOTS[id]; var d := Jobs.flat(jobs.ground.on(s.at.x, s.at.y), from)
		if d > lo and d < maxf(hi, 900.0) and id != last and (not s.built or strong()): fit.append(id)
	for k in 4:
		if fit.is_empty(): return {}
		var id: String = fit[rng.randi() % fit.size()]; fit.erase(id); var s: Dictionary = JobLibrary.SPOTS[id]; var p := jobs.ground.on(s.at.x, s.at.y); var ok := true
		for a in jobs.away(): ok = ok and p.distance_to(a[0]) > a[1]
		if not ok or not jobs.ground.clear(p, 2.0): continue
		var way := jobs.ground.climb(from, p)
		if way.size() > 1 and Ground.length(way) < maxf(hi, 700.0) * 2.4: return {"kind": id, "at": Jobs.arr(p), "stars": s.stars, "par": minf(Pay.calm(jobs.ground.secs(way)), 12.0) + s.secs * 0.5 / 60.0, "dest": id}
	return {}
## A spot marked "built" only comes up for a truck that has had some work.
func strong() -> bool: return main.truck.level("tires") + main.truck.level("lift") + main.truck.level("engine") >= 3
func name_(id: String) -> String: return JobLibrary.SPOTS[id].name if JobLibrary.SPOTS.has(id) else "the hill"
func title(j: Dictionary) -> String: return "Flag on %s" % name_(j.dest)
func about(j: Dictionary) -> String: return JobLibrary.SPOTS[j.dest].about if JobLibrary.SPOTS[j.dest].about != "" else "Pays best without any recovery"
func words(j: Dictionary) -> Dictionary: return {"spot": name_(j.dest)}
func thanks(r: Dictionary) -> String: return "Flag planted on %s" % name_(r.dest)
func build(j: Dictionary) -> Node3D: var n := JobArt.ring(main.world, Jobs.vec(j.at), def.color); n.position = Jobs.vec(j.at); return n
func changed(j: Dictionary) -> void:
	if j.done and jobs.props.get(j.id) and not jobs.props[j.id].has_node("Flag"): var f := JobArt.flag(def.color, 3.4); f.name = "Flag"; jobs.props[j.id].add_child(f); f.position = Vector3(1.6, 0, 0)
func ready_here(j: Dictionary) -> bool: return here(Jobs.vec(j.at), 6.0)
func hint(j: Dictionary) -> String: return "Press %s to plant the flag.  Pays $%d" % [key(), pays(j)] if still() else "Stop here to plant the flag"
func press(j: Dictionary) -> bool:
	if still(): main.snd.click.play(); jobs.tell(j.id, "plant")
	return true
func act(j: Dictionary, pid: int, what: String, _arg: Array) -> bool:
	if what != "plant" or not there(pid, Jobs.vec(j.at), 14.0): return false
	jobs.took(j, pid); jobs.finish(j); return true
