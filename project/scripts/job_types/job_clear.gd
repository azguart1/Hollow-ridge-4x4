class_name JobClear
extends JobType
## A log lies across a trail. Get it off the track, any way you like.
## data: trail, i (which trail point), log (the number of the real log, 0 for a stand-in)

var logs := {}                  # objective -> our stand-in log
var _told := {}
static func clean(d: Dictionary, j: Dictionary) -> bool:
	if not JobLibrary.whole(d.get("trail")) or not JobLibrary.whole(d.get("i")) or d.trail < 0 or d.trail > 63 or d.i < 0 or d.i > 99999: return false
	j.data = {"trail": int(d.trail), "i": int(d.i), "log": int(d.log) if JobLibrary.whole(d.get("log")) else 0}; return true
func fits(j: Dictionary) -> bool: return j.data.trail < main.world.data.trails.size() and j.data.i < main.world.data.trails[j.data.trail].pts.size() - 4
func offer(rng: RandomNumberGenerator, from: Vector3, lo: float, hi: float) -> Dictionary:
	var fit := []
	for t in main.world.data.trails.size():
		if t == main.trail: continue      # not in the middle of somebody's run
		for i in range(24, main.world.data.trails[t].pts.size() - 20, 5):
			var p: Vector3 = main.pt(t, i); var d := Jobs.flat(p, from)
			if d < lo or d > hi or absf(main.pt(t, i + 2).y - main.pt(t, i - 2).y) > 0.9 or main.world.water_depth(p) > 0.0: continue
			var a: Vector3 = main.pt(t, i + 4) - p; var b: Vector3 = p - main.pt(t, i - 4)
			if a.angle_to(b) < 0.3 and jobs.away().all(func(w): return p.distance_to(w[0]) > w[1]): fit.append([t, i])
	for k in 4:
		if fit.is_empty(): return {}
		var c: Array = fit[rng.randi() % fit.size()]; var p: Vector3 = main.pt(c[0], c[1])
		if not jobs.ground.clear(p, 2.6) or _bank(c[0], c[1]) > 0.35: continue
		var out_ := way_out(from, p, hi)
		if out_ >= 0.0: return {"kind": "log", "at": Jobs.arr(p), "stars": def.stars, "par": minf(out_, 9.0) + 2.0, "dest": "log on " + main.world.data.trails[c[0]].name, "data": {"trail": c[0], "i": c[1]}}
	return {}
func _bank(t: int, i: int) -> float: var p: Vector3 = main.pt(t, i); var d: Vector3 = main.pt(t, i + 1) - main.pt(t, i - 1); var s := d.cross(Vector3.UP).normalized() * 5.0; return absf(main.world.height(p.x + s.x, p.z + s.z) - main.world.height(p.x - s.x, p.z - s.z)) / 10.0
func trail_name(j: Dictionary) -> String: return main.world.data.trails[j.data.trail].name
func title(j: Dictionary) -> String: return "Log on %s" % trail_name(j)
func about(_j: Dictionary) -> String: return "Push or pull it out of the way"
func words(j: Dictionary) -> Dictionary: return {"trail": trail_name(j)}
func thanks(_r: Dictionary) -> String: return "Trail is open again"
func build(j: Dictionary) -> Node3D:
	if not j.done and not jobs.hazards.real_logs(): _lay(j)
	return null
func _lay(j: Dictionary) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = j.seed; var h = jobs.hazards.log_across(j.data.trail, j.data.i, rng)
	if h is int: j.data.log = maxi(h, 0); logs[j.id] = h
	else: logs[j.id] = h
func the_log(j: Dictionary): return j.data.log if jobs.hazards.real_logs() else logs.get(j.id)
## The host puts the real log there, and again after loading a save or taking over from a host who left.
func step(j: Dictionary, _dt: float) -> void:
	if not j.done and jobs.hazards.real_logs() and not jobs.hazards.exists(j.data.log): _lay(j); jobs.share()
func gone(id: int) -> void:
	if logs.has(id): jobs.hazards.remove(logs[id]); logs.erase(id)
	_told.erase(id)
func frame(j: Dictionary, dt: float) -> void:
	if j.done or not here(Jobs.vec(j.at), 40.0): return
	_told[j.id] = _told.get(j.id, 0.0) + dt if jobs.hazards.is_clear(the_log(j)) else 0.0
	if _told[j.id] > 1.0: _told[j.id] = -5.0; jobs.tell(j.id, "clear")
func ready_here(j: Dictionary) -> bool: return here(Jobs.vec(j.at), 14.0) and main.truck.linear_velocity.length() < 3.0
func hint(j: Dictionary) -> String: return ("Get the log off the track. Push it, or press %s to hook it and drag it.  Pays $%d" % [main.say("F", "X"), pays(j)]) if jobs.hazards.real_logs() else "Push the log off to the side of the track.  Pays $%d" % pays(j)
func act(j: Dictionary, pid: int, what: String, _arg: Array) -> bool:
	if what != "clear" or not there(pid, Jobs.vec(j.at), 60.0): return false
	jobs.took(j, pid); jobs.finish(j); return true
