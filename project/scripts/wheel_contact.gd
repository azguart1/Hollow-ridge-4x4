class_name WheelContact
## How a tire feels rocks and logs: 13 feelers instead of 5, some under its shoulders, with the bumps blended together.
## truck.gd only uses this near obstacles (obstacles.rough). On open ground it keeps its own 5 feelers.

## [along the wheel in radii, across in metres]
const FEEL := [[0.0, 0.0], [0.36, 0.0], [-0.36, 0.0], [0.72, 0.0], [-0.72, 0.0], [0.9, 0.0], [-0.9, 0.0], [0.0, 0.14], [0.0, -0.14], [0.6, 0.14], [0.6, -0.14], [-0.6, 0.14], [-0.6, -0.14]]
const BLEND := 0.07            # bumps this close to the highest one share the load, metres
const FACE := -0.1             # an edge higher than this above the hub (in radii) is a wall, not something to roll onto
const RISE := 3.0              # the wheel follows an edge at this speed instead of jumping onto it, m/s

## Fills in w.length, hit, normal, on, kind, grounded and wall. Returns true when it found something.
static func feel(t: Truck, space: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D, w: Truck.Wheel, top: Vector3, fwd: Vector3, up: Vector3, dt: float) -> bool:
	var R := t.radius; var side := fwd.cross(up); var best := t.travel + 0.001; var hits := []; var wall := -1e9; var wall_way := Vector3.ZERO; var wall_top := 0.0; var wood := false
	var hub := top - up * w.length; q.hit_from_inside = true
	for k in FEEL.size():
		var off: float = FEEL[k][0] * R; var rise := R * sqrt(1.0 - FEEL[k][0] * FEEL[k][0]); var out: Vector3 = fwd * off + side * FEEL[k][1]
		q.from = top + out + up * 0.35; q.to = top + out - up * (t.travel + rise)
		var r := space.intersect_ray(q)
		if r.is_empty(): continue
		var inside: bool = r.normal == Vector3.ZERO; var soft: bool = r.collider.has_meta("soft"); var high: float = (r.position - hub).dot(up) - (w.give + 0.14 if soft else 0.0)      # a wheel presses its way onto rubber
		if inside or high > FACE * R:
			if r.collider.get_meta("kind", "") == "log": wood = true
			if high > wall: wall = high; wall_top = high; wall_way = out if k > 0 else fwd * signf(w.spin + 0.001)
			if inside or high > 0.12 * R or absf(FEEL[k][0]) > 0.4: continue      # right under the hub it still holds us up; ahead of it, it is a wall
		var l: float = (q.from - r.position).length() - 0.35 - rise
		best = minf(best, l); hits.append([l, r.position, r.normal, r.collider])
	q.hit_from_inside = false; w.wall = Vector3.ZERO; w.climb = false
	if wood and _log(t, space, q, w, hub, up): pass
	elif wall > -1e8 and wall_way != Vector3.ZERO: _wall(t, space, q, w, hub, wall_way.normalized(), up, wall_top)
	if hits.is_empty(): return false
	var sum := 0.0; var hit := Vector3.ZERO; var nrm := Vector3.ZERO; var most := 0.0
	for h in hits:
		var share := maxf(0.0, best + BLEND - h[0]); share *= share; sum += share; hit += h[1] * share; nrm += h[2] * share
		if share > most: most = share; _touch(w, h[3])
	w.hit = hit / sum; w.normal = nrm.normalized() if nrm.length() > 0.001 else up; w.grounded = true
	# truck.gd leans the push halfway between this and the line to the hub. On an edge the line to the hub counts for more, so tall edges take real grip
	w.normal *= lerpf(0.3, 1.0, smoothstep(0.55, 0.95, (hub - w.hit).normalized().dot(w.normal)))
	w.length = maxf(best, w.length - w.give - maxf(RISE, 2.0 * t.linear_velocity.length()) * dt)
	return true
## What is under the wheel: a loose log pushes back, rock and wood have their own grip.
static func _touch(w: Truck.Wheel, c: Object) -> void:
	w.on = c if c is DownedLog else c.get_meta("deck") if c.has_meta("deck") else null
	w.kind = c.get_meta("kind") if c.has_meta("kind") else ""; w.soft = c.get_meta("soft") if c.has_meta("soft") else null
## A face too tall to roll onto: find how deep the tire is pressed into it. truck.gd pushes it back out.
static func _wall(t: Truck, space: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D, w: Truck.Wheel, hub: Vector3, way: Vector3, up: Vector3, high: float) -> void:
	var from := hub + up * minf(high - 0.04, 0.0); var reach := lerpf(0.17, t.radius * 0.97, absf(way.dot(w.fwd)))
	q.from = from; q.to = from + way * reach; var r := space.intersect_ray(q)
	if r.is_empty(): return
	var n: Vector3 = (r.normal as Vector3).slide(up); n = n.normalized() if n.length() > 0.1 else -way
	if n.dot(way) > -0.2: n = -way
	w.wall = n * (reach - from.distance_to(r.position)); w.wall_at = r.position; w.wall_on = r.collider if r.collider is DownedLog else null
## Against a log: feelers from the hub around the front and the back of the tire. What is pressed in deepest pushes straight back at the hub, so a round log lifts the wheel, and the tread pulls it up (truck.gd _shove).
static func _log(t: Truck, space: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D, w: Truck.Wheel, hub: Vector3, up: Vector3) -> bool:
	var most := 0.0; var n := Vector3.ZERO; q.from = hub; q.hit_from_inside = true
	for s in [1.0, -1.0]:
		for a in [-60.0, -45.0, -30.0, -15.0, 0.0, 15.0, 30.0]:
			var way: Vector3 = w.fwd * s * cos(deg_to_rad(a)) + up * sin(deg_to_rad(a)); q.to = hub + way * t.radius; var r := space.intersect_ray(q)
			if r.is_empty() or r.collider.get_meta("kind", "") != "log": continue
			var deep: float = t.radius - hub.distance_to(r.position); if r.normal == Vector3.ZERO: way = -up      # the hub itself is in the wood: only up is out
			n -= way * deep * deep
			if deep > most: most = deep; w.wall_at = r.position; w.wall_on = r.collider if r.collider is DownedLog else null
	q.hit_from_inside = false
	if most < 0.005 or n.length() < 1e-6: return false
	w.wall = n.normalized() * most; w.climb = true; return true
