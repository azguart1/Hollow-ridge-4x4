class_name JobTwist
extends JobType
## One of the ordinary trails, done differently. Starting that trail from its board while this is on offer uses the twist. The trail pays, with the extra on top.
## data: trail

static func read(r: TruckLibrary.Reader, d: Dictionary, o: Dictionary) -> void:
	for k in r.things(d, "kinds", 16, 1):
		var e := {"id": r.word(k, "id"), "name": r.text(k, "name", 48), "say": r.text(k, "say", 90), "kg": r.num(k, "kg", 0, 2000, 0), "trails": JobLibrary.words(r, k, "trails")}
		if not e.id in ["night", "no_winch", "heavy_load", "reverse"]: r.no("there is no twist called \"%s\"" % e.id)
		o.kinds.append(e)
static func clean(d: Dictionary, j: Dictionary) -> bool:
	if not JobLibrary.whole(d.get("trail")) or d.trail < 0 or d.trail > 63: return false
	j.data = {"trail": int(d.trail)}; return true
func fits(j: Dictionary) -> bool: return j.data.trail < main.world.data.trails.size() and def.kinds.any(func(k): return k.id == j.kind)
func kind(j: Dictionary) -> Dictionary:
	for k in def.kinds: if k.id == j.kind: return k
	return def.kinds[0]
func offer(rng: RandomNumberGenerator, _from: Vector3, _lo: float, _hi: float) -> Dictionary:
	if main.trail >= 0: return {}
	var k: Dictionary = def.kinds[rng.randi() % def.kinds.size()]; var fit := []
	for t in main.world.data.trails.size(): if main.world.data.trails[t].name in k.trails and not (k.id == "night" and jobs.is_night()): fit.append(t)
	if fit.is_empty(): return {}
	var t: int = fit[rng.randi() % fit.size()]; var i: Dictionary = main.world.data.trails[t]
	return {"kind": k.id, "at": Jobs.arr(start(t, k.id)), "stars": int(i.stars), "par": Pay.trail_par(main.world, t), "conds": [k.id], "dest": i.name, "data": {"trail": t}}
func start(t: int, k: String) -> Vector3: return main.starts[t] if k != "reverse" else main.pt(t, main.world.data.trails[t].pts.size() - 13)
func title(j: Dictionary) -> String: return kind(j).name.format({"trail": main.world.data.trails[j.data.trail].name})
func about(j: Dictionary) -> String: return kind(j).say
func words(j: Dictionary) -> Dictionary: return {"name": title(j), "say": kind(j).say}
func pays(j: Dictionary) -> int: return Pay.trail(main.world, main.save, j.data.trail, 3, j.conds)
func build(j: Dictionary) -> Node3D: var n := JobArt.ribbon(def.color); var t: int = j.data.trail; var p := Jobs.vec(j.at); var d: Vector3 = main.pt(t, 9) - main.pt(t, 5); d.y = 0; p += d.normalized().cross(Vector3.UP) * (3.6 if j.kind != "reverse" else 5.0); n.position = jobs.ground.on(p.x, p.z); n.rotation.y = atan2(-d.x, -d.z); return n
