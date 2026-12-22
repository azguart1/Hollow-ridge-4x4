class_name Pay
## All the money sums. Every rate lives in data/jobs/money.json; this file only does the arithmetic, so it can be tested by itself.
## pay = par minutes x rate for the stars x (1 + conditions) x grade x how fresh the kind of work is + first-time bonus, rounded.

static var D: Dictionary = JobLibrary.money()

static func rate(stars: int) -> float: return D.rate[clampi(stars, 1, 4) - 1] * D.multiplier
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
static func trail_par(world: World, t: int) -> float:
	var info: Dictionary = world.data.trails[t]; var secs := float(D.trail_par.get(info.name, 0.0))
	if secs <= 0.0:      # a trail nobody timed yet: go by its length
		for i in range(1, info.pts.size()): secs += Vector3(info.pts[i][0], info.pts[i][1], info.pts[i][2]).distance_to(Vector3(info.pts[i - 1][0], info.pts[i - 1][1], info.pts[i - 1][2])) / [7.0, 6.5, 4.0, 3.8][int(info.stars) - 1]
	return secs * D.par.slack / 60.0
static func trail_first(save: Dictionary, name: String, stars: int, medal: int) -> int:
	var old: Dictionary = save.trails.get(name, {}); var s := 0
	if old.is_empty(): s += D.first_finish * stars
	if medal >= 3 and int(old.get("medal", 0)) < 3: s += D.first_gold * stars
	return s
static func trail(world: World, save: Dictionary, t: int, medal: int, conds := [], share := 1.0) -> int:
	var info: Dictionary = world.data.trails[t]; var full := share >= 0.5      # less than half the trail does not count as having done it
	return sum(trail_par(world, t), int(info.stars), conds, medal - 1, freshness(save, "trail", info.name), trail_first(save, info.name, int(info.stars), medal) if full else 0, share)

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
