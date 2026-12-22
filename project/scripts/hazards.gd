class_name Hazards
extends RefCounted
## The one place where objectives touch rain, high water, mud and loose logs. Those live in other files: weather.gd, river.gd, mud.gd and obstacles.gd.
## Everything here still works when one of them is missing: then a simple stand-in is used, or the objective does not come up.
## What it uses, all found on the World node:
##   world.weather     falling: 0 to 1,  rain(amount)
##   world.river       raised: metres,   raise(metres)
##   world.mud         depth_at(pos) -> metres
##   world.obstacles   log_across(trail, point, rng) -> id,  log_clear(id),  remove_log(id),  log_at(id),  logs     (the host makes the log, friends get it by themselves)

var main
var pretend := {"rain": 0.0, "high": 0.0}      # stand-ins, and what tests set

func _part(part: String): var p = main.world.get(part); return p if p is Object else null
func can_rain() -> bool: return _part("weather") != null
func rain() -> float: var w = _part("weather"); return maxf(clampf(float(w.get("falling")), 0.0, 1.0), pretend.rain) if w else pretend.rain
func set_rain(x: float) -> void: var w = _part("weather"); if w: w.rain(clampf(x, 0.0, 1.0))
func high_water() -> float: var r = _part("river"); return maxf(float(r.get("raised")), pretend.high) if r else pretend.high
func raise(metres: float) -> void: var r = _part("river"); if r: r.raise(clampf(metres, 0.0, 0.4))
func mud_at(p: Vector3) -> float: var m = _part("mud"); return float(m.depth_at(p)) if m else 0.0

# ---------- a log over a trail
func real_logs() -> bool: var o = _part("obstacles"); return o != null and o.has_method("log_across")
## Returns something to remember the log by. With the real logs that is a number, which is the same on every PC.
func log_across(t: int, i: int, rng: RandomNumberGenerator):
	if real_logs(): return _part("obstacles").log_across(t, i, rng)
	var p: Vector3 = main.pt(t, i); var d: Vector3 = main.pt(t, i + 1) - main.pt(t, i - 1); var l := StandInLog.new(); l.trail = t; l.at = i; l.main = main; main.world.add_child(l)
	l.global_transform = Transform3D(Basis(Vector3.UP, atan2(d.x, d.z) + rng.randf_range(-0.2, 0.2)), p + d.cross(Vector3.UP).normalized() * rng.randf_range(-0.5, 0.5) + Vector3.UP * 0.46); return l
func exists(h) -> bool: return h is int and real_logs() and _part("obstacles").logs.has(h) or h is StandInLog and is_instance_valid(h)
func is_clear(h) -> bool: return exists(h) and (_part("obstacles").log_clear(h) if h is int else h.is_clear())
func node(h) -> Node3D: return (_part("obstacles").logs[h] if h is int else h) if exists(h) else null
func remove(h) -> void:
	if not exists(h): return
	if h is int: _part("obstacles").remove_log(h)
	else: h.queue_free()

## A plain log that can be pushed aside. Only used until the real ones are merged; it is not kept the same between PCs.
class StandInLog extends RigidBody3D:
	const LONG := 4.6; const R := 0.43      # fat enough for a bumper to push
	var main; var trail := 0; var at := 0
	func _ready() -> void:
		mass = 240.0; collision_layer = 1; collision_mask = 1 | 2 | 8; angular_damp = 5.0; linear_damp = 0.6; continuous_cd = true; sleeping = true
		var s := CylinderShape3D.new(); s.radius = R; s.height = LONG; var c := CollisionShape3D.new(); c.shape = s; c.rotation.z = PI * 0.5; add_child(c)
		var pm := PhysicsMaterial.new(); pm.friction = 0.7; physics_material_override = pm; add_child(JobArt.trunk(LONG, R))
	## Clear when a truck's width is free on one side of it.
	func is_clear() -> bool:
		var p: Vector3 = main.pt(trail, at); var best := 1e9
		for i in range(maxi(at - 12, 0), at + 13): var q: Vector3 = main.pt(trail, i); if q.distance_squared_to(global_position) < best: best = q.distance_squared_to(global_position); p = q
		if Vector2(p.x - global_position.x, p.z - global_position.z).length() > 6.0: return true
		var d: Vector3 = main.pt(trail, at + 1) - main.pt(trail, at - 1); d.y = 0.0; var sd := d.normalized().cross(Vector3.UP); var lo := 1e9; var hi := -1e9
		for s in [-1.0, 1.0]: var x := (global_transform * Vector3(s * LONG * 0.5, 0, 0) - p).dot(sd); lo = minf(lo, x - R); hi = maxf(hi, x + R)
		return lo > -3.2 + 2.5 or hi < 3.2 - 2.5
