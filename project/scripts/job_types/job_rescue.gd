class_name JobRescue
extends JobType
## A truck in trouble off the beaten track. What is wrong with it and what has to happen, step by step, comes from the type's file.
## data: truck, paint, vic (its number), pose (where it lies), c (middle of the search circle), found

const STEPS := ["upright", "pull", "fuel", "repair", "bring"]
const STARTS := ["rolled", "stuck", "empty", "broken", "blown"]
var _calm := {}

static func read(r: TruckLibrary.Reader, d: Dictionary, o: Dictionary) -> void:
	o.circle = r.num(d, "circle", 20, 300, 75); o.heavy = r.num(d, "heavy", 500, 12000, 2600); o.trail_min = r.num(d, "trail_min", 0, 500, 16)
	var h := r.list(d, "home", 2, 2); o.home = h if h.all(func(x): return x is float) and h.size() == 2 else [120.0, 750.0]
	for k in r.things(d, "kinds", 16, 1):
		var e := {"id": r.word(k, "id"), "name": r.text(k, "name", 48), "start": r.word(k, "start"), "steps": [], "stars": int(r.num(k, "stars", 1, 4, 2)), "weight": r.num(k, "weight", 0.0, 100.0, 1.0), "work": r.num(k, "work", 0.0, 60.0, 4.0), "radio": JobLibrary.words(r, k, "radio")}
		if not e.start in STARTS: r.no("\"start\" must be one of %s" % str(STARTS))
		for s in r.list(k, "steps", 5, 1):
			if s in STEPS: e.steps.append(s)
			else: r.no("a step must be one of %s" % str(STEPS))
		o.kinds.append(e)
static func clean(d: Dictionary, j: Dictionary) -> bool:
	for k in ["paint", "vic"]: if not JobLibrary.whole(d.get(k)): return false
	if not d.get("truck") is String or not Truck.TRUCKS.has(d.truck) or not d.get("pose") is Array or d.pose.size() != 7 or not d.pose.all(func(x): return JobLibrary.whole(x)) or d.vic > Jobs.VIC or d.vic < Jobs.LAST_VIC: return false
	var c := JobLibrary.point(d.get("c")); var p := JobLibrary.point(d.pose.slice(0, 3))
	if c.is_empty() or p.is_empty() or Quaternion(d.pose[3], d.pose[4], d.pose[5], d.pose[6]).length() < 0.5: return false
	j.data = {"truck": d.truck, "paint": clampi(int(d.paint), 0, 15), "vic": int(d.vic), "pose": d.pose.duplicate(), "c": c, "found": d.get("found") == true}
	return true
func kind(j: Dictionary) -> Dictionary:
	for k in def.kinds: if k.id == j.kind: return k
	return def.kinds[0]
func fits(j: Dictionary) -> bool: return def.kinds.any(func(k): return k.id == j.kind)
func doing(j: Dictionary) -> String: var s: Array = kind(j).steps; return "" if j.done or j.step >= s.size() else s[j.step]
func victim(j: Dictionary) -> Victim: return jobs.victims.get(j.data.vic)

func offer(rng: RandomNumberGenerator, from: Vector3, lo: float, hi: float) -> Dictionary:
	var k := draw(rng, def.kinds.filter(func(x): return jobs.fuel_on() or not "fuel" in x.steps), str(jobs._last[1]) if jobs._last.size() > 1 else ""); var g := jobs.ground
	var want := {"steep": 0.16, "room": 4.5, "trail_min": def.trail_min, "away": jobs.away()}; var p = null
	if k.start == "stuck": var wet := want.duplicate(); wet.like = func(q): return jobs.hazards.mud_at(q) > 0.12; p = g.pick(rng, from, lo, hi, wet, 300)      # in real mud when there is some around
	if p == null: p = g.pick(rng, from, lo, hi, want)
	if p == null: return {}
	var out_ := way_out(from, p, hi); if out_ < 0.0: return {}
	var cars := VehicleFiles.game.keys().filter(func(t): return Truck.TRUCKS[t].mass <= def.heavy and not Truck.TRUCKS[t].has("secret"))      # friends may not have a player's own truck
	if cars.size() > 2: cars = cars.filter(func(t): return not jobs.crew().values().any(func(x): return x.id == t)) if cars.any(func(t): return not jobs.crew().values().any(func(x): return x.id == t)) else cars      # not a twin of ours
	if cars.is_empty(): return {}
	var out := {"kind": k.id, "at": Jobs.arr(p), "stars": k.stars, "par": minf(out_, 9.0) + k.work, "dest": k.id}
	if "bring" in k.steps:
		var best := []
		var near := jobs.stops.keys(); near.sort_custom(func(a, b): return Jobs.flat(jobs.stops[a].at, p) < Jobs.flat(jobs.stops[b].at, p))
		for id in near:
			var d: float = Jobs.flat(jobs.stops[id].at, p)
			if best.size() < 2 and d > def.home[0] and d < def.home[1]: var way := jobs.ground.route(p, jobs.stops[id].at); var m := Ground.length(way); if m > def.home[0] and m < def.home[1]: best.append([jobs.ground.secs(way), id])
		if best.is_empty(): return {}
		var b: Array = best[rng.randi() % best.size()]; out.to = Jobs.arr(jobs.stops[b[1]].at); out.dest = b[1]; out.par += b[0] * Pay.D.par.speed / Pay.D.par.tow_speed / 60.0
	var yaw := rng.randf() * TAU; var n: Vector3 = main.world.normal(p.x, p.z); var basis_ := Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, yaw)
	var y := 0.95
	if k.start == "rolled": var roof := rng.randf() < 0.35; basis_ = basis_ * Basis(Vector3.BACK, PI if roof else PI * 0.5 * (1 if rng.randf() < 0.5 else -1)); y = 1.5
	elif k.start == "stuck": basis_ = basis_ * Basis(Vector3.RIGHT, 0.1)
	var q := basis_.get_rotation_quaternion(); var a := rng.randf() * TAU; var off := rng.randf() * float(def.circle) * 0.65
	out.data = {"truck": cars[rng.randi() % cars.size()], "paint": rng.randi() % main.PAINTS.size(), "vic": jobs.free_vic(), "pose": [p.x, p.y + y, p.z, q.x, q.y, q.z, q.w], "c": Jobs.arr(g.on(p.x + cos(a) * off, p.z + sin(a) * off)), "found": false}
	return out

func car(j: Dictionary) -> String: return Truck.TRUCKS[j.data.truck].name
func title(j: Dictionary) -> String: return kind(j).name.format({"truck": car(j)})
func words(j: Dictionary) -> Dictionary: return {"truck": car(j), "near": jobs.where(Jobs.vec(j.at)), "to": place(j)}
func place(j: Dictionary) -> String: return jobs.stops[j.dest].say if jobs.stops.has(j.dest) else "camp"
func calls(j: Dictionary) -> Array: return kind(j).radio
func circle(j: Dictionary) -> float: return 0.0 if j.data.found else float(def.circle)
func spot(j: Dictionary) -> Vector3:
	if j.done or not j.data.found: return Jobs.vec(j.data.c) if not j.done else body(j)
	return Jobs.vec(j.to) if doing(j) == "bring" and moving(j) else body(j)
func body(j: Dictionary) -> Vector3: var v := victim(j); return v.global_position if v else Jobs.vec(j.at)
## On a rope or a trailer, so the way to go is the drop, not the truck.
func moving(j: Dictionary) -> bool: var v := victim(j); return v != null and (v.riding or v._hooked())
func goal(j: Dictionary) -> String:
	if not j.data.found: return "%s. Search the circle" % title(j)
	if doing(j) == "bring" and moving(j): return "Bring it to %s" % place(j)
	return title(j)
func about(j: Dictionary) -> String:
	return {"upright": "Get it back on its wheels with a strap or winch", "pull": "Pull it loose with a strap or winch", "fuel": "It needs a jerry can", "repair": "It needs a repair kit", "bring": "Tow it with a strap, or load it on a trailer"}.get(doing(j), "")
func thanks(r: Dictionary) -> String:
	for k in def.kinds: if k.id == r.kind: return {"bring": "Delivered safe and sound", "upright": "Back on its wheels", "pull": "Out and rolling again", "fuel": "Topped up and on its way", "repair": "Running again"}[k.steps[-1]]
	return "Rescue done"
func busy(j: Dictionary) -> bool: return moving(j)

func build(j: Dictionary) -> Node3D:
	var v := Victim.new(); v.process_mode = Node.PROCESS_MODE_PAUSABLE; jobs.add_child(v); v.start(jobs, j.id, j.data.vic, j.data.truck, main.PAINTS[mini(j.data.paint, main.PAINTS.size() - 1)], jobs.is_host()); jobs.victims[j.data.vic] = v; v.to_pose(j.data.pose)
	var k := kind(j)
	if k.start == "blown": v.blown = true; v.damage = 0.25
	elif k.start == "broken": v.damage = 1.0
	elif k.start == "empty": v.fuel = 0.0
	TruckModel.dent(v.body_node, 0.5 if k.start in ["rolled", "broken"] else v.damage)
	if k.start == "stuck": v.stuck_at = Jobs.vec(j.at)
	var n := Node3D.new(); n.add_child(JobArt.flag(Color(1.0, 0.5, 0.1), 2.6)); n.get_child(0).position = jobs.ground.on(j.at[0] + 3.2, j.at[2] + 1.5) - Vector3.ZERO      # somebody stuck a bright flag in the ground
	if k.start == "stuck" and jobs.hazards.mud_at(Jobs.vec(j.at)) < 0.1: n.add_child(JobArt.mud(main.world, jobs.ground.on(j.at[0], j.at[2]), v.global_rotation.y))      # real mud needs no help
	return n
func gone(id: int) -> void:
	for n in jobs.victims.keys():
		var v: Victim = jobs.victims[n]
		if v.job_id == id: jobs.victims.erase(n); jobs._moves.erase(n); main.net.haul.lost(n); v.queue_free()
func changed(j: Dictionary) -> void:
	var v := victim(j)
	if v == null or v.job_id != j.id: return
	if j.done and not v.fixed: v.fixed = not v.blown; v.damage = minf(v.damage, 0.2); v.fuel = maxf(v.fuel, 0.4); v.stuck_at = null
	elif j.step > 0 and doing(j) == "bring": v.blown = true
	if not jobs.is_host() and not jobs._moves.has(j.data.vic): v.to_pose(j.data.pose)
func frame(j: Dictionary, _dt: float) -> void:
	if not j.data.found and not j.done and Jobs.flat(main.truck.global_position, body(j)) < 34.0: jobs.tell(j.id, "found")
func advice(j: Dictionary, v: Victim) -> String:
	if j.done: return "Lower the ramps and it rolls off" if v.riding and not _down(v) else ""
	if v.riding: return ""
	var t: Truck = main.truck; var f: String = main.say("F", "X"); var name_ := car(j)
	if t.linear_velocity.length() > 3.0: return ""
	match doing(j):
		"upright": return "Get close, hook on with %s and pull it over.  Pays $%d" % [f, pays(j)]
		"pull": return "Hook on with %s and pull it loose.  Pays $%d" % [f, pays(j)]
		"fuel": return "Get next to it and hold %s to pour in a can.  Pays $%d" % [main.say("B", "left stick"), pays(j)] if int(main.save.cans) > 0 else "The %s needs fuel. Get a jerry can at the garage" % name_
		"repair": return "Get next to it and hold %s to patch it up.  Pays $%d" % [main.say("V", "right stick"), pays(j)] if int(main.save.kits) > 0 else "The %s needs a repair kit. Get one at the garage" % name_
		"bring": return "Tow it to %s. %s hooks a strap on.  Pays $%d" % [place(j), f, pays(j)]
	return ""
func _down(v: Victim) -> bool: var tr: Trailer = main.net.haul.held_by(v); return tr != null and tr.ramps_down
func act(j: Dictionary, pid: int, what: String, _arg: Array) -> bool:
	var v := victim(j)
	if v == null or not there(pid, v.global_position, 45.0): return false
	match what:
		"found":
			if j.data.found: return false
			j.data.found = true; jobs.share(); return false      # seeing it is not helping yet
		"repair": if v.damage > 0.99 and there(pid, v.global_position, 14.0): v.damage = 0.4; return true
		"pour": if v.fuel < 0.3 and there(pid, v.global_position, 14.0): v.fuel = 0.4; return true
	return false
func step(j: Dictionary, dt: float) -> void:
	var v := victim(j)
	if v == null: return
	for pid in jobs.crew(): if jobs.truck_of(pid).hook == j.data.vic and not j.done: j.data.found = true; jobs.took(j, pid)
	var tr: Trailer = main.net.haul.held_by(v)
	if tr and not j.done: jobs.took(j, tr.owner_id if tr.owner_id != 0 else main.net.me())
	if v.sunk(): v.to_pose([j.at[0], j.at[1] + 1.0, j.at[2], 0, 0, 0, 1])      # it rolled into the lake: fished out, back where it was
	if v.freeze and not v.riding or v.riding: j.data.pose = v.pose()
	if j.done: return
	var slow := v.riding or v.freeze or v.linear_velocity.length() < 0.6; var up := v.global_basis.y.y > 0.8; var good := false
	match doing(j):
		"upright": good = up and v.angular_velocity.length() < 0.8      # no need to stop pulling first
		"pull": good = up and v.stuck_at != null and Jobs.flat(v.global_position, v.stuck_at) > 8.0
		"fuel": good = v.fuel > 0.05
		"repair": good = v.damage < 0.95
		"bring": good = up and Jobs.flat(v.global_position, Jobs.vec(j.to)) < 15.0 and (slow if not tr else tr.ground_speed() < 0.5)
	_calm[j.id] = _calm.get(j.id, 0.0) + dt if good else 0.0
	if _calm[j.id] < 0.8: return
	_calm.erase(j.id); j.step += 1; j.data.pose = v.pose(); v.quiet_for = 0.0
	if j.step >= kind(j).steps.size(): jobs.finish(j)
	else: jobs.share()
