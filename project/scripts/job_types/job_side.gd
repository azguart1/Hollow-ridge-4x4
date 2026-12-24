class_name JobSide
extends JobType
## Ride a side trail from one end to the other. side_trails.gd watches the driving and says "rode" when it is done.

static func clean(_d: Dictionary, j: Dictionary) -> bool: j.data = {}; return j.dest != ""
func side() -> SideTrails: return main.side
func offer(rng: RandomNumberGenerator, from: Vector3, lo: float, hi: float) -> Dictionary:
	var fit := []; var S := side(); var last: String = jobs._last[1] if jobs._last.size() > 1 else ""; var work: int = main.truck.level("tires") + main.truck.level("lift") + main.truck.level("engine")
	for i in S.list.size():
		var d := minf(Jobs.flat(S.point(i, 0), from), Jobs.flat(S.point(i, 9999), from)); var a: Dictionary = S.list[i]
		if d > lo * 0.5 and d < maxf(hi, 700.0) and a.name != last and (int(a.stars) < 4 or work >= 3): fit.append(i)
	for k in 12:
		if fit.is_empty(): return {}
		var i: int = fit[rng.randi() % fit.size()]
		if S.both(i) and k < 4: continue      # one that is not finished yet comes first
		var ends := [S.point(i, 2), S.point(i, S.list[i].pts.size() - 3)].filter(easy)      # not one that starts halfway up another side trail
		if ends.is_empty(): fit.erase(i); continue
		ends.sort_custom(func(x, y): return Jobs.flat(x, from) < Jobs.flat(y, from)); var a: Vector3 = ends[0]; var b := S.point(i, 0); if Jobs.flat(a, b) < 12.0: b = S.point(i, 99999)
		var ok := true
		for w in jobs.away(): ok = ok and a.distance_to(w[0]) > w[1]
		if ok: return {"kind": "ride", "at": Jobs.arr(a), "to": Jobs.arr(b), "stars": int(S.list[i].stars), "par": minf(Pay.trip(a.distance_to(from) * 1.8), 6.0) + S.par(i) * S.part(i, 1 if Jobs.flat(a, S.point(i, 0)) < Jobs.flat(a, S.point(i, 99999)) else -1), "dest": S.list[i].name}
	return {}
func easy(p: Vector3) -> bool: return jobs.ground.reach(p) and jobs.ground.steep(p) < 0.34 and jobs.ground.off_trail(p) < maxf(9.0, jobs.ground.size + 1.0)
func fits(j: Dictionary) -> bool: return side().find(j.dest) >= 0
func title(j: Dictionary) -> String: return "Ride %s" % j.dest
func goal(j: Dictionary) -> String: return "Ride %s all the way through" % j.dest if side().share(side().find(j.dest)) > 0.1 else title(j)
func about(j: Dictionary) -> String: var i := side().find(j.dest); return "" if i < 0 else "%s side trail, %d m, up to %d°" % [SideTrails.GRADE[j.stars], roundi(side().length(i)), int(side().list[i].steep)]
## Once we are on it, the mark is at the end we still have to reach.
func spot(j: Dictionary) -> Vector3:
	var S := side(); var i := S.find(j.dest)
	if i < 0 or not S.runs.has(i) or S.runs[i].seen.size() < 3: return Jobs.vec(j.at)
	return S.point(i, 99999) if int(S.runs[i].seen.keys().min()) < 3 else S.point(i, 0)
func words(j: Dictionary) -> Dictionary: return {"spot": j.dest, "near": jobs.where(Jobs.vec(j.at))}
func thanks(r: Dictionary) -> String: return "%s is still open. Thanks for looking" % r.dest
func build(j: Dictionary) -> Node3D: var n := JobArt.ring(main.world, Jobs.vec(j.at), def.color); n.position = Jobs.vec(j.at); return n
func act(j: Dictionary, pid: int, what: String, _arg: Array) -> bool:
	if what != "rode" or not (there(pid, Jobs.vec(j.at), 45.0) or there(pid, Jobs.vec(j.to), 45.0)): return false
	jobs.took(j, pid); jobs.finish(j); return true
