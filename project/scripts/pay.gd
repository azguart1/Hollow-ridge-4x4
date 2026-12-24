class_name Pay
## All the money sums. Every rate lives in data/jobs/money.json; this file only does the arithmetic, so it can be tested by itself.
## pay = par minutes x rate for the stars x (1 + conditions) x grade x how fresh the kind of work is + first-time bonus, rounded.

static var D: Dictionary = JobLibrary.money()

static func by_stars(four: Array, stars: int) -> float: return four[clampi(stars, 1, 4) - 1]
static func rate(stars: int) -> float: return by_stars(D.rate, stars) * D.multiplier
static func extra(conds: Array) -> float:
	var s := 0.0
	for c in conds: s += D.conditions.get(c, 0.0)
	return minf(s, D.condition_cap)
## 1.25 when it is something else than your last two, half when it is the same trail or destination again.
static func freshness(save: Dictionary, type: String, dest: String) -> float:
	var other := true
	for r in save.get("recent", []):
		if r[1] == dest: return D.repeat
		if r[0] == type: other = false
	return D.fresh if other else 1.0
static func round_(x: float) -> int: return int(roundf(x / D.round) * D.round)
## grade is 0, 1 or 2: bronze, silver, gold. first is the bonus that still has to be earned.
static func sum(par: float, stars: int, conds: Array, grade: int, fresh: float, first := 0, share := 1.0) -> int:
	return maxi(round_((par * rate(stars) * (1.0 + extra(conds)) * D.grades[clampi(grade, 0, 2)] * fresh + first * D.multiplier) * share), 50 if share > 0.0 else 0)
## +10% for everyone when somebody lent a hand and nobody needed a recovery.
static func help(pay: int) -> int: return mini(round_(maxf(pay * D.help_share, D.round * 0.5)), int(D.help_most * D.multiplier))

# ---------- par times, in minutes
static func trip(metres: float) -> float: return metres / D.par.speed * D.par.slack / 60.0
## The same for a way that ground.gd timed.
static func calm(secs: float) -> float: return secs * D.par.slack / 60.0
static func trail_par(world: World, t: int) -> float:
	var info: Dictionary = world.data.trails[t]; var secs := float(D.trail_par.get(info.name, 0.0))
	if secs <= 0.0:      # a trail nobody timed yet: go by its length
		for i in range(1, info.pts.size()): secs += Vector3(info.pts[i][0], info.pts[i][1], info.pts[i][2]).distance_to(Vector3(info.pts[i - 1][0], info.pts[i - 1][1], info.pts[i - 1][2])) / [7.0, 6.5, 4.0, 3.8][int(info.stars) - 1]
	return secs * D.par.slack / 60.0
static func trail_first(save: Dictionary, name: String, stars: int, medal: int, back := false) -> int:
	var was := medal_of(save, name, back); var s := 0
	if was == 0: s += int(by_stars(D.first_finish, stars))
	if medal >= 3 and was < 3: s += int(by_stars(D.first_gold, stars))
	return s
## The best medal for one way along a trail. A save from before 0.19 only knew the way from the board.
static func medal_of(save: Dictionary, name: String, back: bool) -> int:
	var old: Dictionary = save.trails.get(name, {}); var w = old.get("ways"); return int(w.get("back" if back else "on", 0)) if w is Dictionary else 0 if back else int(old.get("medal", 0))
static func both_done(save: Dictionary, name: String) -> bool: return medal_of(save, name, false) > 0 and medal_of(save, name, true) > 0

# ---------- the two ways along a trail
## Metres up and metres down from its first point to its last.
static func climb(pts: Array) -> Vector2:
	var c := Vector2.ZERO
	for k in range(1, pts.size()): var h := float(pts[k][1]) - float(pts[k - 1][1]); c.x += maxf(h, 0.0); c.y += maxf(-h, 0.0)
	return c
## What each way is worth, for one of those numbers: [first point to last, last to first]. The harder way is the one that climbs more. A hard trail that climbs a lot either way is hard both ways.
static func ways(pts: Array, stars: int, from_board := false) -> Array:
	var c := climb(pts); var w: Dictionary = D.ways
	if stars >= int(w.both_from) and minf(c.x, c.y) >= maxf(c.x, c.y) * float(w.both_climb): return [w.right, w.right]
	return [w.right, w.wrong] if from_board or c.x >= c.y else [w.wrong, w.right]
static var _ways := {}
static func trail_way(world: World, t: int, back: bool) -> float:
	var i: Dictionary = world.data.trails[t]; if not _ways.has(i.name): _ways[i.name] = ways(i.pts, int(i.stars), true)
	return _ways[i.name][int(back)]
static func trail(world: World, save: Dictionary, t: int, medal: int, conds := [], share := 1.0) -> int:
	var info: Dictionary = world.data.trails[t]; var full := share >= 0.5      # less than half the trail does not count as having done it
	var back := conds.has("reverse"); var w := trail_way(world, t, back)
	return sum(trail_par(world, t) * w, int(info.stars), conds, medal - 1, freshness(save, "trail", dest(info.name, back)), int(trail_first(save, info.name, int(info.stars), medal, back) * w) if full else 0, share)
## The other way is another thing to do, so it does not count as doing the same again.
static func dest(name: String, back: bool) -> String: return name + (", back" if back else "")

# ---------- the save
static func was_paid(save: Dictionary, id: int) -> bool: return save.paid.any(func(x): return int(x) == id)
static func book(save: Dictionary, id: int, type: String, dest: String, pay: int) -> void:
	save.money += pay; save.earned = int(save.get("earned", 0)) + pay
	save.recent.append([type, dest]); save.paid.append(id)
	while save.recent.size() > 2: save.recent.pop_front()
	while save.paid.size() > 20: save.paid.pop_front()
	save.jobs[type] = int(save.jobs.get(type, 0)) + 1; save.mastery[save.truck] = int(save.mastery.get(save.truck, 0)) + 1
static func level(count: int) -> int:
	var n := 0
	for l in JobLibrary.MASTERY: n += int(count >= l.at)
	return n
static func title(count: int) -> String: return "" if level(count) == 0 else JobLibrary.MASTERY[level(count) - 1].title
