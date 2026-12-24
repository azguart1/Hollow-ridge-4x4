class_name JobSupply
extends JobType
## Pick something up at one place and bring it to another, by any way you like. The load rides where you can see it, and hard hits break it or throw it off.
## data: cargo, cond (1 is as new), bits: for every piece [who has it, x, y, z]. Who is 0 for on the ground, a player number for their truck, minus that number for their trailer.

const DROP := 12.0
var _roll := 0.0
static func read(r: TruckLibrary.Reader, d: Dictionary, o: Dictionary) -> void:
	var t := r.list(d, "trip", 2, 2); o.trip = t if t.size() == 2 and t.all(func(x): return x is float) else [380.0, 2600.0]
static func clean(d: Dictionary, j: Dictionary) -> bool:
	if not JobLibrary.CARGO.has(d.get("cargo")) or not JobLibrary.whole(d.get("cond")) or not d.get("bits") is Array or d.bits.size() != JobLibrary.CARGO[d.cargo].pieces: return false
	var bits := []
	for b in d.bits:
		if not (b is Array and b.size() == 4 and JobLibrary.whole(b[0])) or JobLibrary.point(b.slice(1)).is_empty(): return false
		bits.append([int(b[0])] + JobLibrary.point(b.slice(1)))
	j.data = {"cargo": d.cargo, "cond": clampf(d.cond, 0.0, 1.0), "bits": bits}; return true
func cargo(j: Dictionary) -> Dictionary: return JobLibrary.CARGO[j.data.cargo]
func fits(j: Dictionary) -> bool: return jobs.stops.has(j.from) and jobs.stops.has(j.dest)
func offer(rng: RandomNumberGenerator, from: Vector3, lo: float, hi: float) -> Dictionary:
	var near := []
	for id in jobs.stops:
		var d := Jobs.flat(jobs.stops[id].at, from)
		if d >= lo * 0.4 and d <= hi and jobs.away().all(func(a): return a[1] < 100.0 or jobs.stops[id].at.distance_to(a[0]) > a[1] * 0.6): near.append(id)
	var bag := JobLibrary.CARGO.values().filter(func(c): return not c.trailer or jobs.crew().keys().any(func(pid): return main.net.haul.can_take(pid, c)))
	for k in 4:
		if near.is_empty(): return {}
		var a: String = near[rng.randi() % near.size()]; near.erase(a); var far := []
		for id in jobs.stops:
			if id == a or Jobs.flat(jobs.stops[id].at, jobs.stops[a].at) > def.trip[1] * 0.75: continue
			var m := jobs.between(a, id)
			if m >= def.trip[0] and m <= def.trip[1]: far.append([m, id])
		if far.is_empty() or bag.is_empty() or way_out(from, jobs.stops[a].at, hi) < 0.0: continue
		var b: Array = far[rng.randi() % far.size()]; var c := draw(rng, bag, str(jobs._last[1]) if jobs._last.size() > 1 else ""); var bits := []
		var way := jobs._away(jobs.stops[a].at); var base: Vector3 = jobs.stops[a].at + way * 3.6 + way.cross(Vector3.UP) * 2.6
		for i in c.pieces: var p: Vector3 = base + way * (i / 2) * (minf(c.size.z, 1.0) + 0.12) + way.cross(Vector3.UP) * (i % 2) * (c.size.x + 0.12); bits.append([0] + Jobs.arr(jobs.ground.on(p.x, p.z)))
		return {"kind": c.id, "at": Jobs.arr(jobs.stops[a].at), "to": Jobs.arr(jobs.stops[b[1]].at), "from": a, "dest": b[1], "stars": c.stars, "par": Pay.calm(jobs.takes(a, b[1])) + Pay.D.par.stop * 2.0, "conds": ["trailer"] if c.trailer else [], "data": {"cargo": c.id, "cond": 1.0, "bits": bits}}
	return {}

# ---------- where the pieces are
func at_drop(j: Dictionary, b: Array) -> bool: return b[0] == 0 and Vector2(b[1] - j.to[0], b[3] - j.to[2]).length() < DROP
func loose(j: Dictionary) -> Array: return j.data.bits.filter(func(b): return b[0] == 0 and not at_drop(j, b))
func held(j: Dictionary, pid: int) -> int: return j.data.bits.filter(func(b): return absi(b[0]) == pid).size()
func home(j: Dictionary) -> int: return j.data.bits.filter(func(b): return at_drop(j, b)).size()
func mine_(j: Dictionary) -> int: return held(j, main.net.me())
func spot(j: Dictionary) -> Vector3:
	if mine_(j) > 0: return Jobs.vec(j.to)
	var best := Jobs.vec(j.at); var l := loose(j); var d := 1e9
	for b in l: var p := Vector3(b[1], b[2], b[3]); if Jobs.flat(p, main.truck.global_position) < d: d = Jobs.flat(p, main.truck.global_position); best = p
	if l.is_empty(): return Jobs.vec(j.to)
	return best if Jobs.flat(best, Jobs.vec(j.at)) > 12.0 else Jobs.vec(j.at)
func title(j: Dictionary) -> String: return "%s to %s" % [upper(_short(j)), jobs.stop(j.dest).say if jobs.stops.has(j.dest) else "camp"]
func _short(j: Dictionary) -> String: var s: String = cargo(j).name; return s.trim_prefix("a stack of ").trim_prefix("an old ").trim_prefix("a ").trim_prefix("crates of ").trim_suffix(" for the cabins")
func goal(j: Dictionary) -> String:
	var n: int = j.data.bits.size()
	if mine_(j) > 0: return "Deliver %s to %s%s" % [_short(j), jobs.stop(j.dest).say, "" if j.data.cond > 0.84 else "   %d%% intact" % roundi(j.data.cond * 100)]
	if home(j) > 0 or loose(j).size() < n: return "Pick up what fell off" if loose(j).size() > 0 else title(j)
	return "Pick up %s at %s" % [_short(j), jobs.stop(j.from).say]
func about(j: Dictionary) -> String: return cargo(j).note if cargo(j).note != "" else "From %s" % jobs.stop(j.from).say
func words(j: Dictionary) -> Dictionary: return {"cargo": cargo(j).name, "from": jobs.stop(j.from).name, "to": jobs.stop(j.dest).name, "to_say": jobs.stop(j.dest).say}
func thanks(_r: Dictionary) -> String: return "Delivered"
func grade(j: Dictionary) -> int: return mini(2 if j.data.cond >= 0.85 else 1 if j.data.cond >= 0.5 else 0, 2 if home(j) == j.data.bits.size() or not j.done else 0)
func busy(j: Dictionary) -> bool: return j.data.bits.any(func(b): return b[0] != 0)

func build(j: Dictionary) -> Node3D:
	var n := Node3D.new(); var c := cargo(j)
	for i in j.data.bits.size():
		var p := JobArt.cargo(c); p.name = "Bit%d" % i; p.set_meta("who", null); p.set_meta("fly", 1.0); p.set_meta("last", j.data.bits[i].duplicate()); n.add_child(p)
	for q in [["at", j.at], ["to", j.to]]:
		var a := Jobs.vec(q[1]); var way := jobs._away(a); var pal := JobArt.pallet(); n.add_child(pal); var p: Vector3 = a + way * 4.0 + way.cross(Vector3.UP) * 2.9; pal.position = jobs.ground.on(p.x, p.z); pal.basis = Basis(Quaternion(Vector3.UP, main.world.normal(p.x, p.z))) * Basis(Vector3.UP, atan2(way.x, way.z))
	var r := JobArt.ring(main.world, Jobs.vec(j.to), def.color); r.name = "Ring"; r.position = Jobs.vec(j.to); n.add_child(r)
	return n
func changed(j: Dictionary) -> void:
	var n: Node3D = jobs.props.get(j.id)
	if n == null: return
	n.get_node("Ring").visible = not j.done and mine_(j) > 0
	for i in j.data.bits.size():
		var p: Node3D = n.get_node("Bit%d" % i); var b: Array = j.data.bits[i]; var was: Array = p.get_meta("last")
		if was[0] != b[0]: p.set_meta("fly", 0.0); p.set_meta("from", p.global_transform)
		p.set_meta("last", b.duplicate())
## Put every piece where it belongs right now. New holders and falls get a short arc, so nothing pops.
func frame(j: Dictionary, dt: float) -> void:
	var n: Node3D = jobs.props.get(j.id)
	if n == null: return
	var c := cargo(j)
	for i in j.data.bits.size():
		var p: Node3D = n.get_node("Bit%d" % i); var b: Array = j.data.bits[i]; var to := p.global_transform
		if b[0] == 0: to = Transform3D(Basis(Quaternion(Vector3.UP, main.world.normal(b[1], b[3]))) * Basis(Vector3.UP, j.seed * 0.7 + i * 0.13), Vector3(b[1], b[2], b[3]))
		else:
			var s := jobs.slot(absi(b[0]), b[0] < 0, j.id, i)
			if s.is_empty(): continue
			to = s[0] * s[1]
		var f: float = minf(p.get_meta("fly") + dt * 1.7, 1.0); p.set_meta("fly", f)
		if f < 1.0: var a: Transform3D = p.get_meta("from", to); to = a.interpolate_with(to, f); to.origin.y += sin(f * PI) * 0.9
		p.global_transform = to
	if mine_(j) > 0:      # on the roof: everything goes
		_roll = _roll + dt if main.truck.global_basis.y.y < 0.25 else 0.0
		if _roll > 0.7: _roll = 0.0; jobs.tell(j.id, "spill", [9, 0.2])

# ---------- what the player can do
func ready_here(j: Dictionary) -> bool:
	if mine_(j) > 0 and here(Jobs.vec(j.to), DROP): return true
	for b in loose(j): if here(Vector3(b[1], b[2], b[3]), Jobs.NEAR + 1.0): return true
	return mine_(j) == 0 and home(j) > 0 and loose(j).size() > 0 and here(Jobs.vec(j.to), DROP)
func hint(j: Dictionary) -> String:
	if mine_(j) > 0 and here(Jobs.vec(j.to), DROP): return "Press %s to unload" % key() if still() else "Stop here to unload"
	if loose(j).any(func(b): return here(Vector3(b[1], b[2], b[3]), Jobs.NEAR + 1.0)):
		if cargo(j).trailer and main.net.haul.onto(main.net.me(), cargo(j)) == null: return "This one needs a bigger trailer, hitched and empty.  Pays $%d" % pays(j) if main.net.haul.empty_trailer(main.net.me()) else "This one needs your trailer, hitched and empty.  Pays $%d" % pays(j)
		return "Press %s to load %s.  Pays $%d" % [key(), cargo(j).name if loose(j).size() == j.data.bits.size() else "what fell off", pays(j)] if still() else "Stop here to load %s.  Pays $%d" % [_short(j), pays(j)]
	return "Go back for the rest, or press %s to hand in what is here" % key()
func press(j: Dictionary) -> bool:
	if not still(): return true
	if mine_(j) > 0 and here(Jobs.vec(j.to), DROP): main.snd.click.play(); jobs.tell(j.id, "drop")
	elif loose(j).any(func(b): return here(Vector3(b[1], b[2], b[3]), Jobs.NEAR + 1.0)):
		if cargo(j).trailer and main.net.haul.onto(main.net.me(), cargo(j)) == null: return true
		main.snd.click.play(); jobs.tell(j.id, "load"); jobs.track(j.id)
		if cargo(j).note != "": main.hud.toast("Loaded", cargo(j).note)
	else: jobs.tell(j.id, "settle")
	return true
func act(j: Dictionary, pid: int, what: String, arg: Array) -> bool:
	var t := jobs.truck_of(pid); var p := t.global_position
	match what:
		"load":
			var on: Trailer = main.net.haul.onto(pid, cargo(j)); var tr := on != null; var any := false      # a trailer that can take it is used before the truck's own bed
			if cargo(j).trailer and not tr: return false
			if tr and cargo(j).id in on.spec.best_for and not j.conds.has("right_trailer"): j.conds.append("right_trailer")
			for b in j.data.bits: if b[0] == 0 and not at_drop(j, b) and Jobs.flat(p, Vector3(b[1], b[2], b[3])) < Jobs.NEAR + 8.0: b[0] = -pid if tr else pid; any = true
			return any
		"drop":
			if not there(pid, Jobs.vec(j.to), DROP + 7.0) or held(j, pid) == 0: return false
			var way := jobs._away(Jobs.vec(j.to)); var c := cargo(j); var base := Jobs.vec(j.to) + way * 3.6 + way.cross(Vector3.UP) * 2.6
			for i in j.data.bits.size():
				var b: Array = j.data.bits[i]
				if absi(b[0]) == pid: var q: Vector3 = base + way * (i / 2) * (minf(c.size.z, 1.0) + 0.12) + way.cross(Vector3.UP) * (i % 2) * (c.size.x + 0.12); j.data.bits[i] = [0] + Jobs.arr(jobs.ground.on(q.x, q.z))
			jobs.took(j, pid)
			if home(j) == j.data.bits.size(): jobs.finish(j)
			return true
		"settle":
			if home(j) == 0 or not there(pid, Jobs.vec(j.to), DROP + 7.0): return false
			jobs.took(j, pid); jobs.finish(j); return true
		"hit":
			if arg.size() < 1 or held(j, pid) == 0: return false
			j.data.cond = clampf(j.data.cond - clampf(float(arg[0]), 0.0, 1.0), 0.0, 1.0); return true
		"spill":
			if arg.size() < 2 or held(j, pid) == 0: return false
			var n := clampi(int(arg[0]), 1, 9); j.data.cond = clampf(j.data.cond - clampf(float(arg[1]), 0.0, 1.0) * minf(cargo(j).fragile + 0.2, 1.0), 0.0, 1.0); _scatter(j, pid, n); return true
	return false
## Pieces land behind and beside the truck, on ground they can be fetched from.
func _scatter(j: Dictionary, pid: int, n: int) -> void:
	var t := jobs.truck_of(pid); var k := 0
	for i in range(j.data.bits.size() - 1, -1, -1):
		if absi(j.data.bits[i][0]) != pid or k >= n: continue
		var p := Jobs.vec(j.at)      # nowhere dry: it washes up where it came from
		for try_ in 12:
			var a := randf() * TAU; var q := t.global_position + t.global_basis.z * 2.0 + Vector3(cos(a), 0, sin(a)) * randf_range(2.2, 4.0)
			if main.world.water_depth(jobs.ground.on(q.x, q.z)) < 0.1: p = q; break
		j.data.bits[i] = [0] + Jobs.arr(jobs.ground.on(p.x, p.z)); k += 1
func hit(j: Dictionary, s: float) -> void:
	if mine_(j) == 0: return
	if main.net.haul.mine and j.data.bits.any(func(b): return b[0] == -main.net.me()): s *= lerpf(0.4, 1.0, main.net.haul.mine.spec.gentle)      # soft springs
	if s > 6.0 and j.data.bits.size() > 1: jobs.tell(j.id, "spill", [1 if s < 8.0 else 2, 0.15]); main.hud.toast("Something fell off", "Stop next to it to load it again")
	elif s > 2.0 and cargo(j).fragile > 0.0:
		jobs.tell(j.id, "hit", [(s - 1.7) * 0.11 * cargo(j).fragile])
		if (s - 1.7) * 0.11 * cargo(j).fragile > 0.08: main.hud.toast("Careful with the load", "")
func mine(j: Dictionary, what: String) -> void:
	if what == "towed" and mine_(j) > 0: jobs.tell(j.id, "spill", [9, 0.0])
	if what == "dropped" and mine_(j) > 0: jobs.tell(j.id, "hit", [0.12])
func left(j: Dictionary, pid: int) -> void:
	if held(j, pid) == 0: return
	var t := jobs.truck_of(pid); var p := t.global_position if t and t.visible else Jobs.vec(j.at)
	if main.world.water_depth(p) > 0.3: p = Jobs.vec(j.at)
	var i := 0
	for b in j.data.bits:
		if absi(b[0]) == pid: var q := jobs.ground.on(p.x + 2.4 + i * 0.7, p.z + 1.0); b[0] = 0; b[1] = q.x; b[2] = q.y; b[3] = q.z; i += 1
func renumber(j: Dictionary, old: int, new: int) -> void:
	for b in j.data.bits:
		if absi(b[0]) == old: b[0] = new * signi(b[0])
		elif old == -1 and b[0] != 0: b[0] = new * signi(b[0])      # from a save: whoever we were then, it is us now
