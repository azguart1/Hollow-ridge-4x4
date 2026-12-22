class_name Crew
extends RefCounted
## What trucks do to each other: bumping, tow straps, winching and pulling a rolled friend back onto the wheels.
## Each PC only ever pushes its own truck. Both sides work out the same contact or rope pull, so it comes out even.

const STRAP := 12.0             # metres a tow strap reaches; every truck carries one
const CABLE := 28.0             # metres a winch reaches
const PULL := 36000.0           # the most a rope can pull, newtons
const ROLLED := 0.45            # below this, a truck is on its side or roof
var main
var net: Net
var apart := {}                 # id -> true once we have been clear of that truck, so spawning inside one does not fling us
var touching := {}
var rope := 0.0                 # rope length that is out
var pull := 0.0                 # how hard our rope is pulling now
var reel := false               # winch (true) or strap (false)
var pulled_by := 0
var _next_hit := 0
var _free := 0.0                # brakes stay off this long after the last pull or push

## Friends or stranded trucks around, so there is something to do each step.
func busy() -> bool: return net.on or main.jobs != null and main.jobs.has_victims()
static func rolled(t: Truck) -> bool: return t.global_basis.y.y < ROLLED
static func boxes(t: Truck) -> Array:
	if not t.has_meta("boxes") or t.get_meta("boxes_for") != t.body_node:
		var out := []
		for c in t.get_children():
			if c is CollisionShape3D and c.shape is BoxShape3D and not c.has_meta("tip"): out.append([c.position, c.shape.size * 0.5])
		t.set_meta("boxes", out); t.set_meta("boxes_for", t.body_node)
	return t.get_meta("boxes")

## How two boxes overlap: [direction that frees a, depth, where], or [] when they do not touch.
static func overlap(ta: Transform3D, a: Array, tb: Transform3D, b: Array) -> Array:
	var ca := ta * (a[0] as Vector3); var cb := tb * (b[0] as Vector3); var ha: Vector3 = a[1]; var hb: Vector3 = b[1]; var d := ca - cb
	if d.length() > ha.length() + hb.length(): return []
	var best := 1e9; var dir := Vector3.UP; var A := ta.basis; var B := tb.basis
	for n: Vector3 in [A.x, A.y, A.z, B.x, B.y, B.z]:
		var reach := absf(A.x.dot(n)) * ha.x + absf(A.y.dot(n)) * ha.y + absf(A.z.dot(n)) * ha.z + absf(B.x.dot(n)) * hb.x + absf(B.y.dot(n)) * hb.y + absf(B.z.dot(n)) * hb.z
		var s := d.dot(n); var o := reach - absf(s)
		if o <= 0.0: return []
		if o < best: best = o; dir = n if s >= 0.0 else -n
	var sum := Vector3.ZERO; var count := 0
	for pair in [[ta, a, tb, b], [tb, b, ta, a]]:
		var into: Transform3D = (pair[2] as Transform3D).affine_inverse() * (pair[0] as Transform3D); var c: Vector3 = pair[1][0]; var h: Vector3 = pair[1][1]; var c2: Vector3 = pair[3][0]; var h2: Vector3 = pair[3][1]
		for x in [-1.0, 0.0, 1.0]:
			for y in [-1.0, 1.0]:
				for z in [-1.0, -0.5, 0.0, 0.5, 1.0]:
					var p := c + Vector3(x, y, z) * h; var q := (into * p - c2).abs()
					if q.x <= h2.x + 0.01 and q.y <= h2.y + 0.01 and q.z <= h2.z + 0.01: sum += (pair[0] as Transform3D) * p; count += 1
	return [] if count == 0 else [dir, best, sum / count]

static func speed_at(t: Truck, p: Vector3) -> Vector3:
	if t.freeze: return t.last_vel + t.turn.cross(p - t.global_position)
	return t.linear_velocity + t.angular_velocity.cross(p - t.global_transform * t.center_of_mass)

## Called by our truck on every physics step.
func step(t: Truck, dt: float) -> void:
	_free = maxf(0.0, _free - dt); t.towed = _free > 0.0; pulled_by = 0
	for id in net.ghosts:
		var g: Truck = net.ghosts[id]
		if not g.visible: continue
		_bump(t, g, id)
		if g.hook == net.me() and net.fresh(id): _get_pulled(t, g, id, dt)
	for id in main.jobs.victims:      # on the PC that moves them they are solid by themselves
		var v: Victim = main.jobs.victims[id]
		if not v.ours and not v.riding: _bump(t, v, id)
	_pull(t, dt)

## Stranded trucks use the same pushes and pulls (victim.gd), without touching what our own truck feels.
func nudge(v: Victim, g: Truck, key: String) -> void:
	var keep := _free; _bump(v, g, key)
	if _free > keep: v.tug = 0.3; v.towed = true
	_free = keep
func haul_on(v: Victim, g: Truck, dt: float) -> void:
	var keep := [_free, pulled_by]; _get_pulled(v, g, 0, dt); _free = keep[0]; pulled_by = keep[1]

# ---------- bumping
func _bump(t: Truck, g: Truck, id) -> void:
	if t.global_position.distance_squared_to(g.global_position) > 81.0: apart[id] = true; touching[id] = false; return
	var hits := []
	for a in boxes(t):
		for b in boxes(g):
			var o := overlap(t.global_transform, a, g.global_transform, b)
			if o.size() > 0: hits.append(o)
	if t.settle > 0.9: apart[id] = false      # one of us was just put here
	if hits.is_empty(): apart[id] = true; touching[id] = false; return
	if not apart.get(id, false): return
	var m := t.mass * g.mass / (t.mass + g.mass); var hardest := 0.0
	for o in hits:
		var n: Vector3 = o[0]; var at: Vector3 = o[2]; var rel := speed_at(t, at) - speed_at(g, at); var closing := -rel.dot(n)
		var f := clampf(m * (110.0 * minf(o[1], 0.6) + 20.0 * closing), 0.0, m * 200.0) / hits.size()
		var slide := rel + n * closing
		t.apply_force(n * f - slide.limit_length(1.0) * f * 0.35, at - t.global_position); hardest = maxf(hardest, closing)
		if f > 1500.0: _free = maxf(_free, 0.25); t.towed = true      # being pushed: do not stand on the brakes
	if not touching.get(id, false) and hardest > 1.2 and Time.get_ticks_msec() > _next_hit:      # nudges are free, real hits hurt
		_next_hit = Time.get_ticks_msec() + 700; t.hurt(maxf(hardest - 3.0, 0.0) * 0.025); t.crashed.emit(hardest)
	touching[id] = true

# ---------- ropes
func hitches(t: Truck) -> Array: return [t.spec.hitch.front, t.spec.hitch.rear]
## Where a rope goes on: the nearest end, or the high side of a truck that is lying down.
func _best_point(g: Truck, from: Vector3) -> Vector3:
	var spots := hitches(g)
	if rolled(g): spots = [Vector3(-0.8, 0.1, 0), Vector3(0.8, 0.1, 0), Vector3(-0.8, 0.1, 0.9), Vector3(0.8, 0.1, 0.9)]
	var best: Vector3 = spots[0]; var score := -1e9
	for s: Vector3 in spots:
		var p := g.global_transform * s; var v := p.y * 3.0 if rolled(g) else -p.distance_to(from)
		if v > score: score = v; best = s
	return best
## Hook the friend we are pointing at, or one close by. Winch if we have one and they are in front, strap otherwise.
func hook(t: Truck) -> bool:
	var best := 0; var score := 1e9; var with_winch := false; var fwd := -t.global_basis.z
	var all := net.others()
	for id in all:
		var g: Truck = all[id]
		if not g.visible or g.hook == net.me() or g is Victim and (g.riding or g.fixed): continue
		var d := g.global_position - t.global_position; var l := d.length(); var ahead := d.normalized().dot(fwd) > 0.6; var w := t.level("winch") > 0 and ahead and l < CABLE + 3.0
		if (w or l < STRAP + 3.0) and l < score: score = l; best = id; with_winch = w
	if best == 0: return false
	var g: Truck = all[best]; t.hook = best; reel = with_winch; t.winch_on = true; pull = 0.0
	var ends := hitches(t); t.hook_from = ends[0]
	if not reel and (t.global_transform * (ends[1] as Vector3)).distance_to(g.global_position) < (t.global_transform * (ends[0] as Vector3)).distance_to(g.global_position): t.hook_from = ends[1]
	t.hook_at = _best_point(g, t.global_transform * t.hook_from); t.winch_point = g.global_transform * t.hook_at
	rope = maxf((t.global_transform * t.hook_from).distance_to(t.winch_point) + (0.1 if reel else 0.6), 2.5)
	return true
func let_go(t: Truck) -> void: t.hook = 0; t.winch_on = false; pull = 0.0; rope = 0.0
func _pull(t: Truck, dt: float) -> void:
	if t.hook == 0: pull = 0.0; return
	var g: Truck = net.other(t.hook)
	if g == null or not t.winch_on: let_go(t); return
	var a := t.global_transform * t.hook_from; var b := g.global_transform * t.hook_at; t.winch_point = b
	var d := b - a; var l := d.length(); var u := d / maxf(l, 0.01)
	if l > rope + 9.0 or l > 45.0: let_go(t); main.hud.toast("The rope came off", ""); return
	if reel and t.winching and pull < PULL * 0.92 and rope > 2.4: rope -= 1.15 * dt
	if l - rope > 1.2: rope = l - 1.2      # the drum slips rather than snapping the cable
	var stretch := l - rope; var want := 0.0
	if stretch > 0.0:
		var m := t.mass * g.mass / (t.mass + g.mass); want = clampf(m * (26.0 * stretch + 5.0 * (speed_at(g, b) - speed_at(t, a)).dot(u)), 0.0, PULL)
	pull = lerpf(pull, want, 1.0 - exp(-dt * 22.0))
	t.apply_force(u * pull, a - t.global_position)
	if pull > 2500.0 and t.throttle < 0.05 and not t.winching and not reel: t.towed = true
func _get_pulled(t: Truck, g: Truck, id: int, _dt: float) -> void:
	pulled_by = id
	var f := clampf(g.rope_pull, 0.0, PULL)
	if f < 300.0: return
	var at := t.global_transform * t.hook_spot(g.hook_at); var d := g.global_transform * g.hook_from - at; var u := d.normalized()
	if d.length() > 50.0: return
	_free = 1.2; t.towed = true
	if rolled(t):
		# roll it back over: twist toward upright, whichever side the friend is on
		var up := t.global_basis.y; var ax := up.cross(Vector3.UP); ax = ax.normalized() if ax.length() > 0.15 else t.global_basis.z
		ax = t.global_basis.z * signf(ax.dot(t.global_basis.z) + 0.001)
		t.apply_torque(ax * f * 1.9 - t.angular_velocity * t.mass * 1.6); t.apply_force(u * f * 0.35, at - t.global_position)
	else: t.apply_force(u * f, at - t.global_position)

## The line at the bottom of the screen while a rope is on.
func line(t: Truck) -> String:
	if t.hook != 0:
		var n := net.who(t.hook)
		return "Winch on %s. Hold %s to pull, %s to let go" % [n, main.say("F", "X"), main.say("X", "B")] if reel else "Strap on %s. Drive to pull, %s to let go" % [n, main.say("X", "B")]
	if pulled_by != 0: return "%s has a rope on you%s" % [net.who(pulled_by), "" if rolled(t) else ". Help with a little gas"]
	if rolled(t) and net.crewed(): return "Rolled over! A friend can pull you back up with a winch or strap"
	return ""
