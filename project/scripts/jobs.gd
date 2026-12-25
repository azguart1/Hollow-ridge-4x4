class_name Jobs
extends Node3D
## The open world's objectives. The host (or a player alone) keeps `board`, the one true list of what is going on, and sends it out whole after every change.
## What each kind of objective does lives in scripts/job_types, what there is to do lives in data/jobs. Everyone who took part is paid by their own PC into their own save.

const VIC := -10                # stranded trucks count down from here, so ropes, kits and trailers can name them like players
const LAST_VIC := -69
const NEAR := 9.0               # metres from which you can load, plant or take a picture
var main
var net: Net
var ground := Ground.new()
var hazards := Hazards.new()
var logic := {}                 # type id -> the JobType that runs it
var board: Array = []           # objectives, as plain dictionaries: see JobLibrary.clean
var props := {}                 # objective id -> its things in the world
var victims := {}               # victim number -> Victim
var stops := {}                 # place id -> {name, near, at}
var tracked := 0                # the objective this player follows
var now := 0.0                  # host: seconds of play
var receipts: Array = []        # host: the last finished objectives, for somebody who was away for a moment
var _pay_soon: Array = []
var lent := {"kits": 0, "cans": 0}      # given away since the last pay
var _tick := 0.0
var _next := 0.0
var _radio_at := -999.0
var radio := ""                 # the call on screen now
var radio_left := 0.0
var _rng := RandomNumberGenerator.new()
var _last := []                 # what was offered last: [type, kind or cargo]
var _near_time := {}            # "job tag" -> seconds that player has been at it
var _beacon: Node3D
var _vic_tick := 0.0
var _moves := {}                # clients: victim -> the last position we were told
var quiet := false              # tests: no new objectives by themselves
var _saved_board = null

func _ready() -> void:
	hazards.main = main; _rng.randomize(); process_mode = Node.PROCESS_MODE_PAUSABLE
	if str(main.settings.get("tag", "")).length() != 12: main.settings.tag = "%06x%06x" % [_rng.randi() & 0xffffff, _rng.randi() & 0xffffff]; main.keep_settings()
	for id in JobLibrary.TYPES: var l: JobType = JobLibrary.LOGIC[JobLibrary.TYPES[id].logic].new(); l.jobs = self; l.main = main; l.def = JobLibrary.TYPES[id]; logic[id] = l
	_beacon = JobArt.beacon(); add_child(_beacon)
	if main.world.bare or main.world.flat: set_process(false); set_physics_process(false); return      # nothing to do on a bare map
	ground.start(main.world)
func _exit_tree() -> void:
	if _legs_task >= 0: WorkerThreadPool.wait_for_task_completion(_legs_task); _legs_task = -1
	ground.finish()
func is_host() -> bool: return not net.on or net.hosting
func fuel_on() -> bool: return main.upkeep.fuel_on()
func has_victims() -> bool: return not victims.is_empty()

# ---------- who is who
func me() -> String: return main.settings.tag
func tag_of(pid: int) -> String: return me() if not net.on or pid == net.me() else str(net.players[pid].get("tag", "")) if net.players.has(pid) else ""
func pid_of(tag: String) -> int:
	if tag == me(): return net.me()
	for p in net.players:
		if net.players[p].get("tag", "") == tag: return p
	return 0
func truck_of(pid: int) -> Truck: return main.truck if pid == net.me() else net.ghosts.get(pid)
## player number -> truck, for everyone who can be seen
func crew() -> Dictionary:
	var out := {net.me(): main.truck}
	for id in net.ghosts:
		if net.ghosts[id].visible: out[id] = net.ghosts[id]
	return out
func nearest(p: Vector3) -> float:
	var d := 1e9
	for t in crew().values(): d = minf(d, flat(t.global_position, p))
	return d
static func flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
static func vec(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
static func arr(v: Vector3) -> Array: return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]
func job(id: int) -> Dictionary:
	for j in board:
		if j.id == id: return j
	return {}
func of(j: Dictionary) -> JobType: return logic[j.type]
## The words for where something is: the nearest known place, or a side of the map.
func where(p: Vector3) -> String:
	var best := 420.0; var s := ""
	for l in main.world.data.landmarks:
		var d := flat(vec(l.pos), p)
		if d < best and JobLibrary.PLACES.landmarks.has(l.name): best = d; s = JobLibrary.PLACES.landmarks[l.name].near
	for id in stops: if flat(stops[id].at, p) < best: best = flat(stops[id].at, p); s = stops[id].near
	if s == "" and main.world.big: return "over by " + str(main.world.region_at(p)).replace("The ", "the ")
	if s != "" or JobLibrary.PLACES.regions.is_empty(): return s
	return JobLibrary.PLACES.regions[wrapi(roundi(atan2(p.x - 0.0, -(p.z - 100.0)) / (PI * 0.25)), 0, 8)]
## Places cargo and trucks can be brought to: the ones from the data that a truck can really get to.
func _find_stops() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7; var list := []
	for l in main.world.data.landmarks:
		var e = JobLibrary.PLACES.landmarks.get(l.name)
		if e and e.stop: list.append([e.id, l.name, e.near, vec(l.pos), 11.0, false, l.name])
	for p in JobLibrary.PLACES.posts: list.append([p.id, p.name, p.near, ground.on(p.at.x, p.at.y), 0.0, true, p.say])
	for s in list:
		var at = ground.pick(rng, s[3], s[4], s[4] + 14.0, {"steep": 0.16, "room": 5.0}, 80)
		if at == null: at = ground.pick(rng, s[3], s[4], s[4] + 60.0, {"steep": 0.24, "room": 4.5}, 400)
		if at == null: print("Place %s has no spot a truck can get to" % s[0]); continue
		stops[s[0]] = {"id": s[0], "name": s[1], "near": s[2], "at": at, "say": s[6]}
		if s[5]: var n := JobArt.post(s[1]); add_child(n); var p: Vector3 = at + _away(at) * 5.5; n.position = ground.on(p.x, p.z); n.rotation.y = atan2(at.x - p.x, at.z - p.z); stops[s[0]].post = n; for d in n.get_children(): if d.has_meta("stands"): d.global_position.y = main.world.height(d.global_position.x, d.global_position.z) + float(d.get_meta("stands"))
## How far it is to drive between all the places, worked out in the background so nothing stutters later.
var _legs := {}
var _secs := {}
var _legs_task := -1
func _measure() -> void:
	var ids := stops.keys()
	for a in ids.size():
		for b in range(a + 1, ids.size()):
			if main.world.big and flat(stops[ids[a]].at, stops[ids[b]].at) > 5000.0: continue      # nobody is sent that far
			var way := ground.route(stops[ids[a]].at, stops[ids[b]].at); var k := "%s %s" % [ids[a], ids[b]]; _legs[k] = Ground.length(way); _secs[k] = ground.secs(way)
## A place by its id. Friends can hear about one a moment before their own map is worked out.
func stop(id: String) -> Dictionary: return stops.get(id, {"id": id, "name": "a place nearby", "near": "", "at": Vector3.ZERO, "say": "the drop"})
func between(a: String, b: String) -> float: return _legs.get("%s %s" % [a, b], _legs.get("%s %s" % [b, a], 0.0))
## And how long that takes at a calm pace, in seconds.
func takes(a: String, b: String) -> float: return _secs.get("%s %s" % [a, b], _secs.get("%s %s" % [b, a], 0.0))
## True once everything objectives need to know about the map is known.
func ready_to_go() -> bool:
	if not ground.check(): return false
	if stops.is_empty(): _find_stops(); _legs_task = WorkerThreadPool.add_task(_measure); return false
	if _legs_task >= 0:
		if not WorkerThreadPool.is_task_completed(_legs_task): return false
		WorkerThreadPool.wait_for_task_completion(_legs_task); _legs_task = -1; _next = now + float(JobLibrary.BOARD.first); _restore()
	return true
## A side of a place that is not toward the trail.
func _away(p: Vector3) -> Vector3:
	var best := Vector3.RIGHT; var most := -1.0
	for k in 8:
		var d := Vector3(cos(k * TAU / 8), 0, sin(k * TAU / 8)); var q := p + d * 12.0; var good := ground.off_trail(q) - absf(main.world.height(q.x, q.z) - p.y) * 4.0
		if good > most: most = good; best = d
	return best

# ---------- making new ones
func open() -> Array: return board.filter(func(j): return not j.done)
## Host: try to add one objective of this type between lo and hi metres from a player. Returns it, or {}.
func offer(type: String, from: Vector3, lo: float, hi: float, rng := _rng) -> Dictionary:
	var j := of({"type": type}).offer(rng, from, lo, hi)
	if j.is_empty(): return {}
	var full := {"id": rng.randi() & 0x7fffffff | 1, "type": type, "kind": "", "at": [], "to": [], "from": "", "dest": "", "par": 1.0, "stars": 1, "seed": rng.randi() & 0xffffff, "step": 0, "helps": 0, "assist": false, "done": false, "who": [], "eyes": [], "conds": [], "data": {}}
	full.merge(j, true)
	if full.to.is_empty(): full.to = full.at
	full = JobLibrary.clean(full)
	if not full.is_empty(): full.age = now
	return full
## Room to keep from other objectives, so they never pile up.
func away() -> Array:
	var out := []
	for j in open(): out.append([of(j).spot(j), JobLibrary.BOARD.gap])
	for p in main.starts: out.append([p, 40.0])
	return out
func count(type: String) -> int: return open().filter(func(j): return j.type == type).size()
## Which type comes next: by weight, never the same as the last one, not more than `most` at a time.
func _order(rng: RandomNumberGenerator) -> Array:
	var bag := []
	for id in JobLibrary.TYPES:
		var t: Dictionary = JobLibrary.TYPES[id]
		if count(id) < t.most and (_last.is_empty() or _last[0] != id) and t.weight > 0.0: bag.append([rng.randf() / t.weight * (1.0 + count(id)), id])
	bag.sort(); return bag.map(func(b): return b[1])
func fresh_one(rng := _rng, from = null) -> Dictionary:
	var B: Dictionary = JobLibrary.BOARD; var who: Array = crew().values(); var p: Vector3 = from if from != null else who[rng.randi() % who.size()].global_position; var close := true
	if from == null:
		for t in who:      # somebody with nothing to do close by goes first
			if not open().any(func(j): return j.type != "twist" and flat(of(j).spot(j), t.global_position) < B.near): p = t.global_position; close = false; break
	for r in ([B.close, B.far] if not close or from != null else [B.far, B.close]):
		for id in _order(rng):
			var j := offer(id, p, r[0], r[1], rng)
			if not j.is_empty(): _last = [id, j.kind]; return j
	return {}
func add(j: Dictionary, call_ := true) -> void:
	if j.is_empty(): return
	board.append(j); share()
	if call_: _call(j)
func _refill() -> void:
	if now < _next or quiet: return
	var B: Dictionary = JobLibrary.BOARD; var o := open(); var lonely := false
	for t in crew().values(): lonely = lonely or not o.any(func(j): return j.type != "twist" and flat(of(j).spot(j), t.global_position) < B.near)
	if o.size() >= int(B.live):
		if not lonely: return
		var old := {}      # full, but nothing close: let the one nobody cares about go
		for j in o:
			if j.who.is_empty() and j.eyes.is_empty() and nearest(of(j).spot(j)) > 250.0 and now - j.age > 60.0 and (old.is_empty() or j.age < old.age): old = j
		if old.is_empty(): _next = now + 10.0; return
		board.erase(old)
	_next = now + (3.0 if o.size() < 3 else float(B.every)); var j := fresh_one()
	if not j.is_empty(): add(j)
## Drop what has gone stale, and finished ones once everybody has moved on.
func _tidy() -> void:
	var B: Dictionary = JobLibrary.BOARD; var gone := []
	for j in board:
		var d := nearest(of(j).spot(j))
		if j.done:
			if d > 130.0 and not of(j).busy(j): gone.append(j)
		elif not j.eyes.is_empty() or d < 200.0 or of(j).busy(j): j.age = now
		elif now - j.age > (B.stale if j.who.is_empty() else B.forgotten): gone.append(j)
	if gone.is_empty(): return
	for j in gone: board.erase(j)
	share()

# ---------- every frame
func _process(dt: float) -> void:
	if main.state != "play": return
	if not ready_to_go(): return
	radio_left -= dt; _tick += dt
	if is_host():
		now += dt
		if _tick >= 0.25:
			for j in board.duplicate():
				if not j.done: _presence(j, _tick)
				of(j).step(j, _tick)
			_tick = 0.0; _tidy(); _refill(); _showers()
	for j in board: of(j).frame(j, dt)
	_load_up()
	for r in _pay_soon.duplicate(): _pay_soon.erase(r); _cash(r)
	_follow(dt)
	if main.menu.is_open(): return
	var h := hint()
	if h != "": main.hud.hint = h
func _physics_process(dt: float) -> void:
	if not is_host():
		for id in victims: _slide(victims[id], dt)
		return
	_vic_tick += dt
	if net.on and _vic_tick >= 0.08: _vic_tick = 0.0; _send_victims()
## Being there for a while counts as taking part.
func _presence(j: Dictionary, dt: float) -> void:
	var at := of(j).spot(j)
	for pid in crew():
		var tag := tag_of(pid)
		if tag == "" or j.who.has(tag) or flat(truck_of(pid).global_position, at) > 45.0 or j.who.is_empty(): continue
		var k := "%d %s" % [j.id, tag]; _near_time[k] = _near_time.get(k, 0.0) + dt
		if _near_time[k] > 15.0: took(j, pid)
func took(j: Dictionary, pid: int) -> void:
	var tag := tag_of(pid)
	if tag == "" or j.who.has(tag): return
	j.who.append(tag); share()
## Follow what you start, and nothing else unless you picked it yourself.
func _follow(_dt: float) -> void:
	if tracked != 0:
		var t := job(tracked)
		if t.is_empty() or t.done: tracked = 0
	if tracked == 0 and main.waypoint == null and main.trail < 0:
		for j in open():
			if j.who.has(me()) or j.type != "twist" and flat(of(j).spot(j), main.truck.global_position) < 55.0: track(j.id); break
	var j := job(tracked); _beacon.visible = not j.is_empty() and of(j).circle(j) == 0.0 and flat(of(j).spot(j), main.truck.global_position) > 14.0
	if _beacon.visible: _beacon.position = of(j).spot(j); (_beacon.get_child(0).material_override as StandardMaterial3D).albedo_color = Color(of(j).def.color, 0.2)
func track(id: int) -> void:
	if id == tracked: return
	if tracked != 0: tell(tracked, "unwatch")
	tracked = id
	if id != 0: main.waypoint = null; tell(id, "watch")
## The objective whose spot we can do something at right now.
func at_hand() -> Dictionary:
	var t: Truck = main.truck
	if main.net.held() or Crew.rolled(t): return {}
	for j in open():
		if of(j).ready_here(j): return j
	return {}
func hint() -> String:
	var j := at_hand()
	if not j.is_empty(): return of(j).hint(j)
	for v in victims.values():
		if v.visible and flat(v.global_position, main.truck.global_position) < 22.0: var k := job(v.job_id); if not k.is_empty(): return of(k).advice(k, v)
	return ""
## The E button. True when it was used up here.
func press() -> bool:
	var j := at_hand()
	if j.is_empty(): return false
	return of(j).press(j)

# ---------- what players do
func tell(id: int, what: String, arg := []) -> void:
	if is_host(): _did(net.me(), id, what, arg)
	else: _act.rpc_id(1, id, what, arg)
@rpc("any_peer", "call_remote", "reliable")
func _act(id: int, what: String, arg: Array) -> void:
	var pid := multiplayer.get_remote_sender_id()
	if not net.hosting or not net.players.has(pid) or what.length() > 16 or arg.size() > 8: return
	for a in arg:
		if not (a is int or a is float or a is bool) or not is_finite(float(a)): return
	_did(pid, id, what, arg)
func _did(pid: int, id: int, what: String, arg: Array) -> void:
	var tag := tag_of(pid)
	if what in ["fell", "assist"]:      # about everything this player is in the middle of
		var any := false; var t := truck_of(pid)
		for j in open():
			if not j.who.has(tag): continue
			if what == "assist": j.assist = true; any = true
			elif t and flat(t.global_position, of(j).spot(j)) < 400.0: j.helps += 1; any = true
		if any: share()
		return
	var j := job(id)
	if j.is_empty() or j.done and what != "spill": return
	match what:
		"watch": if not j.eyes.has(tag): j.eyes.append(tag); share()
		"unwatch": j.eyes.erase(tag); share()
		_:
			if truck_of(pid) and of(j).act(j, pid, what, arg): took(j, pid); share()
## We used a recovery, or lent a friend a hand.
func fell() -> void: tell(0, "fell"); of_mine("dropped")
func assist() -> void: tell(0, "assist")
## Towed back to camp or to a checkpoint: what we were hauling stays behind, or a tow would be a free delivery. Call this before moving.
func towed() -> void:
	of_mine("towed"); var tr: Trailer = net.haul.mine
	if tr and tr.load <= VIC: tr.rolling_off = false; net.haul._release(tr); net.haul.tell()
func of_mine(what: String) -> void:
	for j in open(): of(j).mine(j, what)
func hit(strength: float) -> void:
	for j in open(): of(j).hit(j, strength)
## Host: this one is finished.
func finish(j: Dictionary) -> void:
	j.done = true; var g := of(j).grade(j); var conds: Array = j.conds.duplicate()
	for c in weather(j): if not conds.has(c): conds.append(c)
	for t in j.eyes: if pid_of(t) != 0 and flat(truck_of(pid_of(t)).global_position if truck_of(pid_of(t)) else Vector3.INF, of(j).spot(j)) < 120.0 and not j.who.has(t): j.who.append(t)
	var r := {"id": j.id, "type": j.type, "kind": j.kind, "dest": j.dest, "par": j.par, "stars": j.stars, "conds": conds, "grade": g, "assist": j.assist and j.helps == 0, "who": j.who.duplicate(), "got": {}, "of": 0, "helps": j.helps, "trail": -1}
	give(r); share()
func give(r: Dictionary) -> void:
	receipts.append(r)
	if receipts.size() > 12: receipts.pop_front()
	if net.on: _receipt.rpc(r)
	_pay_soon.append(r)
@rpc("authority", "call_remote", "reliable")
func _receipt(r: Dictionary) -> void:
	for k in ["id", "par", "stars", "grade", "of", "helps", "trail"]: if not JobLibrary.whole(r.get(k)): return
	for k in ["type", "kind", "dest"]: if not (r.get(k) is String) or r[k].length() > 40: return
	if not (r.get("got") is Dictionary and r.get("assist") is bool) or not r.got.values().all(func(x): return JobLibrary.whole(x)): return
	r.grade = clampi(int(r.grade), 0, 2)
	r.who = JobLibrary.tags(r.get("who")); r.conds = JobLibrary.tags(r.get("conds")); r.par = clampf(r.par, 0.0, 240.0); _pay_soon.append(r)
## Conditions that count because of when it is done.
func weather(j: Dictionary) -> Array:
	var out := []
	if is_night() and of(j).def.logic != "scout": out.append("night")
	if hazards.rain() > 0.3 and of(j).def.logic != "scout": out.append("rain")
	if hazards.high_water() > 0.4: out.append("high_water")
	return out
func is_night() -> bool: return main.hour > 19.0 or main.hour < 5.5

# ---------- showers: the host decides, everybody gets the same weather
var _wet_until := 0.0
var _wet_next := -1.0
func _showers() -> void:
	if not hazards.can_rain() or quiet: return
	var W: Dictionary = JobLibrary.BOARD.showers
	if _wet_next < 0.0: _wet_next = now + _rng.randf_range(W.every[0], W.every[1])
	if _wet_until > 0.0 and now > _wet_until: _wet_until = 0.0; _wet_next = now + _rng.randf_range(W.every[0], W.every[1]); _sky_to(0.0, 0.0)
	elif _wet_until == 0.0 and now > _wet_next:
		_wet_until = now + _rng.randf_range(W.last[0], W.last[1]); _sky_to(_rng.randf_range(0.5, 1.0), W.water)
func _sky_to(rain: float, water: float) -> void:
	_sky(rain, water)
	if net.on: _sky.rpc(rain, water)
@rpc("authority", "call_remote", "reliable")
func _sky(rain: float, water: float) -> void:
	if not is_finite(rain) or not is_finite(water): return
	hazards.set_rain(rain); hazards.raise(water)
	if rain > 0.3 and JobLibrary.BOARD.showers.radio.size() > 0: _say_radio(JobLibrary.BOARD.showers.radio[randi() % JobLibrary.BOARD.showers.radio.size()])

# ---------- money
func first_of(type: String) -> int: return int(Pay.D.first_of_type) if int(main.save.jobs.get(type, 0)) == 0 else 0
## What this would pay us now, done well.
func quote(j: Dictionary) -> int:
	if of(j).def.logic == "twist": return of(j).pays(j)
	var conds: Array = j.conds.duplicate(); for c in weather(j): if not conds.has(c): conds.append(c)
	return Pay.sum(j.par, j.stars, conds, of(j).grade(j), Pay.freshness(main.save, j.type, j.dest), first_of(j.type))
## Paid by our own PC into our own save, once.
func _cash(r: Dictionary) -> void:
	var id := int(r.id)
	if Pay.was_paid(main.save, id): return
	if int(r.trail) >= 0:      # we lost the connection just as the group finished a trail
		var n := int(r.got.get(me(), 0)); if n > 0 and int(r.of) > 0 and int(r.trail) < main.world.data.trails.size(): main.trail_pay(int(r.trail), 2 if int(r.helps) > 0 else 3, r.conds, clampf(float(n) / int(r.of), 0.0, 1.0), id, r.assist, "")
		return
	if not r.who.has(me()) or not logic.has(r.type): return
	var first := first_of(r.type); var pay := Pay.sum(r.par, int(r.stars), r.conds, int(r.grade), Pay.freshness(main.save, r.type, r.dest), first); var plus := Pay.help(pay) if r.assist else 0
	Pay.book(main.save, id, r.type, r.dest, pay + plus); main.snd.fanfare.play()
	if logic[r.type].def.logic == "reach" and not main.save.flags.has(r.dest): main.save.flags.append(r.dest)
	var small := "+$%d" % (pay + plus)
	if first > 0: small += "   First one: $%d of that" % first
	elif int(r.grade) < 2: small += "   %s" % ["A bit rough", "Nearly perfect"][int(r.grade)]
	if plus > 0: small += "   Helping hands: $%d" % plus
	main.hud.toast(logic[r.type].thanks(r), small, 6.0); paid_up()
## After any pay: kits and cans given away come back, and mastery may have gone up.
func paid_up() -> void:
	for k in lent:
		var back: int = mini(lent[k], int(Pay.D.give_back)); main.save[k] = maxi(int(main.save[k]), mini(int(main.save[k]) + back, Upkeep.MOST)); lent[k] = 0
	var n := int(main.save.mastery.get(main.save.truck, 0))
	if Pay.level(n) > Pay.level(n - 1): var l: Dictionary = JobLibrary.MASTERY[Pay.level(n) - 1]; news.append(["%s: %s" % [main.truck.spec.name, l.title], "New paint in the garage: %s" % l.paint.name if not l.paint.is_empty() else "%d jobs done in this truck" % n])
	main.store()
var news: Array = []            # toasts that wait for the one on screen

# ---------- radio
## Fill in the words of a line from the data.
func words(j: Dictionary, line: String) -> String: return line.format(of(j).words(j))
func _call(j: Dictionary) -> void:
	if int(main.settings.get("radio", 2)) == 0 or main.state != "play": return
	if now - _radio_at < JobLibrary.BOARD.radio_gap and is_host() or radio_left > 0.0: return
	var lines: Array = of(j).calls(j)
	if lines.is_empty(): return
	_radio_at = now; _say_radio(words(j, lines[j.seed % lines.size()]))
func _say_radio(s: String) -> void:
	if int(main.settings.get("radio", 2)) == 0 or main.state != "play": return
	radio = s; radio_left = 9.0
	if int(main.settings.get("radio", 2)) == 2: main.snd.radio.play()

# ---------- keeping everybody the same
func share() -> void:
	_dress()
	if net.on and net.hosting: _board.rpc(board)
@rpc("authority", "call_remote", "reliable")
func _board(b: Array) -> void:
	if b.size() > 24: return
	var had := board.map(func(j): return j.id); var old := {}
	for j in board: old[j.id] = j
	board = []
	for d in b:
		var j := JobLibrary.clean(d)
		if not j.is_empty() and (of(j).def.logic == "supply" or of(j).fits(j)): j.age = 0.0; board.append(j)      # supply asks for places, and we may still be working those out
	net.report.reach("jobs", ": %d" % board.size()); _dress(); var new := board.filter(func(j): return not had.has(j.id) and not j.done)
	if had.size() > 0 and new.size() > 0: _call(new[-1])
## Make the world match the board: build what is new, take away what is gone.
func _dress() -> void:
	if stops.is_empty(): return
	for id in props.keys():
		if job(id).is_empty(): _undress(id)
	for j in board:
		if not props.has(j.id): props[j.id] = null; props[j.id] = of(j).build(j); if props[j.id] and not props[j.id].is_inside_tree(): add_child(props[j.id])
		of(j).changed(j)
func _undress(id: int) -> void:
	for l in logic.values(): l.gone(id)
	if props[id]: props[id].queue_free()
	props.erase(id)
func wipe() -> void:
	board = []; tracked = 0
	for id in props.keys(): _undress(id)
	for v in victims.values(): v.queue_free()
	victims.clear(); _moves.clear(); receipts.clear(); _near_time.clear(); lent = {"kits": 0, "cans": 0}; radio_left = 0.0
## Somebody joined: show them what is going on, and pay them for what finished while they were away.
func greet(pid: int) -> void:
	_board.rpc_id(pid, board); _sky.rpc_id(pid, hazards.rain(), hazards.high_water()); var tag := tag_of(pid)
	for r in receipts: if r.who.has(tag) or r.got.has(tag): _receipt.rpc_id(pid, r)
## A player left. What they carried stays where they were.
func left(pid: int, tag: String) -> void:
	if not is_host(): return
	for j in open(): of(j).left(j, pid); j.eyes.erase(tag)
	share()
## We start or stop playing with others. Joining takes over the host's list; when a game ends, everyone keeps the list they had and carries on alone.
func joining() -> void: wipe()
func alone(old_me: int) -> void:
	for j in board.duplicate():
		for pid in net.players: if pid != old_me: of(j).left(j, pid)
		of(j).renumber(j, old_me, 1); j.eyes = [me()] if tracked == j.id else []; j.age = now
	for v in victims.values(): v.take_over()
	_next = now + 20.0; _dress()
## The save keeps the list too, so a load in the bed is still there tomorrow.
func keep() -> Array: return board.filter(func(j): return not j.done).map(func(j): var c: Dictionary = j.duplicate(true); c.eyes = []; return c) if is_host() and known() else main.save.get("board", [])
func load_board() -> void:
	wipe(); _saved_board = main.save.get("board", [])
	if known(): _restore()
func known() -> bool: return not stops.is_empty() and _legs_task < 0
func _restore() -> void:
	if not _saved_board is Array or not is_host():      # a guest already has the host's list, and only now knows the places
		_saved_board = null; _dress(); return
	for d in _saved_board.slice(0, 12):
		var j := JobLibrary.clean(d)
		if not j.is_empty() and of(j).fits(j): j.age = now; j.eyes = []; j.who = j.who.filter(func(t): return t == me()); of(j).renumber(j, -1, 1); board.append(j)
	_saved_board = null; share()

# ---------- stranded trucks
func free_vic() -> int:
	for k in range(VIC, LAST_VIC, -1):
		if not victims.has(k) and not board.any(func(j): return j.data.get("vic", 0) == k): return k
	return LAST_VIC
## A kit or can for a stranded truck.
func hand(vic: int, kind: String) -> void:
	if victims.has(vic): tell(victims[vic].job_id, kind)
func _send_victims() -> void:
	var f := PackedFloat32Array()
	for v: Victim in victims.values(): if v.awake(): f.append_array(v.state())
	if f.size() > 0: _vics.rpc(Time.get_ticks_msec(), f)
@rpc("authority", "call_remote", "unreliable", 1)
func _vics(ms: int, f: PackedFloat32Array) -> void:
	if is_host() or f.size() % Victim.SIZE != 0 or f.size() > Victim.SIZE * 12: return
	if not Net.sound(f): return
	for i in range(0, f.size(), Victim.SIZE):
		var id := int(f[i])
		if victims.has(id) and ms > _moves.get(id, {"ms": -1}).ms: _moves[id] = {"ms": ms, "f": f.slice(i, i + Victim.SIZE)}
func _slide(v: Victim, dt: float) -> void:
	if _moves.has(v.vic) and net.lag.has(1) and not v.riding:
		var m: Dictionary = _moves[v.vic]; v.follow(m.f, clampf((Time.get_ticks_usec() / 1000.0 - net.lag[1] - m.ms + net.trip.get(1, 40.0)) / 1000.0, 0.0, 0.35), dt)

# ---------- what is loaded where
## All pieces one player carries, laid out so they sit side by side: [the truck or trailer, where on it], for piece i of objective id.
func slot(pid: int, on_trailer: bool, id: int, i: int) -> Array:
	var host_: Node3D = net.haul.trailer_of(pid) if on_trailer else truck_of(pid)
	if host_ == null: return []
	var bed := {"at": Vector3(0, host_.top, host_.spec.bed[0]), "size": Vector2(host_.wide * 2.0 - 0.15, host_.spec.bed[1] - 0.3)} if on_trailer else JobArt.bed(host_); var roof := {} if on_trailer else JobArt.roof(host_)
	var used := {}; var rows := {}; var found := []      # row -> how wide it is filled, to put it in the middle
	for j in board:
		if of(j).def.logic != "supply": continue
		var s: Vector3 = JobLibrary.CARGO[j.data.cargo].size
		for k in j.data.bits.size():
			if j.data.bits[k][0] != (-pid if on_trailer else pid): continue
			var top: bool = not on_trailer and (bed.is_empty() or s.z > bed.size.y + 0.5 or s.x > bed.size.x); var a: Dictionary = roof if top else bed; var u: Array = used.get(top, [0.0, 0.0, 0.0, 0.0, 0.0])      # x and z already filled, row depth, floor, layer height
			if u[0] + s.x > a.size.x + 0.05 and u[0] > 0.0: u[0] = 0.0; u[1] += u[2] + 0.04; u[2] = 0.0
			if u[1] + s.z > a.size.y + 0.12 and u[1] > 0.0: u[0] = 0.0; u[1] = 0.0; u[2] = 0.0; u[3] += u[4]; u[4] = 0.0
			var row := "%s %.2f %.2f" % [top, u[1], u[3]]; rows[row] = u[0] + s.x
			if j.id == id and k == i: found = [row, a.at + Vector3(u[0] + s.x * 0.5, u[3] + (0.07 if top else 0.0), (-a.size.y * 0.5 + u[1] + s.z * 0.5) if s.z <= a.size.y + 0.12 else 0.0), top]
			u[0] += s.x + 0.04; u[2] = maxf(u[2], s.z); u[4] = maxf(u[4], s.y + 0.02); used[top] = u
	return [] if found.is_empty() else [host_.global_transform, Transform3D(Basis.IDENTITY, found[1] - Vector3(rows[found[0]] * 0.5, 0, 0)), found[2]]
## Our own load has weight: the truck squats, climbs slower and leans more.
var sandbags := 0.0
var _sacks: Node3D
var _racks := {}
func _load_up() -> void:
	var kg := 0.0; var behind := 0.0; var at := Vector3.ZERO; var me_ := net.me()
	for j in board:
		if of(j).def.logic != "supply": continue
		for k in j.data.bits.size():
			var w: int = j.data.bits[k][0]
			if w == me_:
				var c: Dictionary = JobLibrary.CARGO[j.data.cargo]; kg += c.kg; var s := slot(me_, false, j.id, k); if s.size() > 0: at += ((s[1] as Transform3D).origin + Vector3.UP * c.size.y * 0.5) * c.kg
			elif w == -me_: behind += JobLibrary.CARGO[j.data.cargo].kg
	var t: Truck = main.truck
	if sandbags > 0.0: var b2 := JobArt.bed(t) if not JobArt.bed(t).is_empty() else JobArt.roof(t); kg += sandbags; at += (b2.at + Vector3.UP * 0.2) * sandbags
	if absf(t.load_kg - kg) > 0.5: t.carry(kg, at / maxf(kg, 1.0))
	if net.haul.parked and net.haul.parked.load_kg > 0.0: net.haul.parked.carry(0.0, Vector3.ZERO)
	if net.haul.mine and absf(net.haul.mine.extra - behind) > 0.5: net.haul.mine.extra = behind; net.haul.mine.weigh(net.haul.rider(net.haul.mine))
	# sandbags and roof racks, for looks
	if (sandbags > 0.0) != (_sacks != null):
		if _sacks: _sacks.queue_free(); _sacks = null
		else: _sacks = JobArt.sacks(); add_child(_sacks)
	if _sacks: var b3 := JobArt.bed(t) if not JobArt.bed(t).is_empty() else JobArt.roof(t); _sacks.global_transform = t.global_transform * Transform3D(Basis.IDENTITY, b3.at)
	var racks := {}
	for j in board:
		if of(j).def.logic == "supply":
			for k in j.data.bits.size():
				var w: int = j.data.bits[k][0]
				if w > 0 and truck_of(w): var s := slot(w, false, j.id, k); if s.size() > 2 and s[2]: racks[w] = truck_of(w)
	for w in _racks.keys(): if not racks.has(w): _racks[w].queue_free(); _racks.erase(w)
	for w in racks:
		var r := JobArt.roof(racks[w])
		if not _racks.has(w): _racks[w] = JobArt.rack(r.size); add_child(_racks[w])
		_racks[w].global_transform = racks[w].global_transform * Transform3D(Basis.IDENTITY, r.at)

# ---------- trails with a twist
func goal_at(): var j := job(tracked); return of(j).spot(j) if not j.is_empty() else null
func twist_on(t: int) -> Dictionary:
	for j in open(): if of(j).def.logic == "twist" and j.data.trail == t: return j
	return {}
## The twist counts for whoever picked it on the map. Everybody else just drives the trail.
func twist_for(t: int, tag: String) -> String:
	if t < 0: return ""
	var j := twist_on(t); return j.kind if not j.is_empty() and (j.eyes.has(tag) or tag == me() and tracked == j.id) else ""
func twist_name(how: String) -> String: return {"night": ", by night", "no_winch": ", no winch", "heavy_load": ", fully loaded", "reverse": ", the other way"}.get(how, "")
func begin_twist(how: String) -> void:
	sandbags = 0.0
	if how == "heavy_load":
		for l in logic.values():
			if l.def.logic == "twist": for k in l.def.kinds: if k.id == how: sandbags = k.kg
func twist_done(t: int, how: String) -> void:
	if how == "" or not is_host(): return
	var j := twist_on(t); if not j.is_empty() and j.kind == how: j.done = true; board.erase(j); share()
func sky_conds() -> Array:
	var out := ["night"] if is_night() else []
	if hazards.rain() > 0.3: out.append("rain")
	if hazards.high_water() > 0.4: out.append("high_water")
	return out
## Host: the group finished a trail. Kept for somebody who lost the connection right at the end.
func trail_receipt(run: Dictionary) -> void:
	receipts.append({"id": run.id, "type": "trail", "kind": "", "dest": "", "par": 0.0, "stars": 1, "conds": sky_conds() + ([run.twist] if run.twist != "" and run.twist != "no_winch" else []), "grade": 2, "assist": false, "who": [], "got": run.got.duplicate(), "of": run.of, "helps": run.helps, "trail": run.trail})
func start_line(t: int) -> String:
	var how: String = main.how_here(t); var name_: String = main.world.data.trails[t].name; var s := "Press %s to start %s%s.  Pays up to $%d" % [main.say("E", "B"), name_, twist_name(how), Pay.trail(main.world, main.save, t, 3, ([how] if how != "" else []) + sky_conds())]
	return s
