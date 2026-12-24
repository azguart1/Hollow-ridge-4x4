class_name Trailer
extends RigidBody3D
## The car trailer: its own suspension, tires, brakes, tongue jack, back legs, ramps and the pin that joins it to a truck.
## `ghost` trailers belong to friends: haul.gd moves those, and here they only keep their deck, ramps and wheels looking right.

## Every trailer in the game, by id. Read from res://trailers by trailer_library.gd: that is the place to change or add one.
static var TRAILERS: Dictionary = TrailerLibrary.all()

class Foot:                     # anything that stands on the ground: a wheel, the jack or a leg
	var at: Vector3
	var length := 0.2
	var load := 0.0
	var hold := Vector2.ZERO
	var angle := 0.0
	var speed := 0.0
	var node: Node3D
	var rest := 0.5             # jack and legs: how far they are wound down
	var down := false
	var steer := 0.0            # which way this wheel points, radians. Left is more

var world                       # the main script
var id := ""
var spec: Dictionary
# from the spec
var empty := 1100.0             # kg with nothing on it
var wide := 1.13                # half the deck's width
var long := 2.8                 # half the deck's length
var top := 0.22                 # deck height above the frame's middle
var coupler := Vector3(0, 0.06, -4.25)
var axles := [0.08, 0.92]
var side := 1.27                # wheels stand outside the deck
var radius := 0.36
var travel := 0.24
var hard := 0.155
var spring := 74000.0           # per wheel: a loaded trailer sits about 12 cm into its travel
var ramp_long := 2.1
var ramp_x := 0.805
var ramp_wide := 0.65
var mid := 0.5                  # middle of the axles
var ghost := false
var owner_id := 0               # 0 for ours, else the friend's player number
var tow: Truck = null           # the truck in front, if hitched. Friends' trailers too, so the ball is drawn
var ramps_down := false
var ramp := 0.0                 # 0 up, 1 on the ground
var ramp_angle := [0.0, 0.0]
var load := 0                   # who is strapped down: 0 nobody, -1 the owner's parked truck, -2 the owner's own truck, else a player
var off := Transform3D.IDENTITY # where on the trailer it is held
var serial := 0                 # goes up with every strap down, so an old message cannot strap someone back on
var from := Transform3D.IDENTITY
var ease_in := 1.0
var straps: Node3D
var wheels: Array[Foot] = []
var feet: Array[Foot] = []      # jack, left leg, right leg
var move_to = null
var last_vel := Vector3.ZERO    # friends' trailers: speed and turn, as told
var turn := Vector3.ZERO
var body_node: Node3D
var deck: StaticBody3D
var ramp_nodes: Array = []
var ramp_shapes: Array = []
var ball_node: Node3D
var tail: StandardMaterial3D
var gate: CollisionShape3D      # stops trucks at the back edge while the ramps are up
var braking := false
var extra := 0.0                # kg of cargo from an objective
var rolling_off := false        # a stranded truck is on its way down the ramps
var calm := 1.0                 # seconds left of settling after being put somewhere
# trailers that somebody can sit on, steer and drive
var driver := 0                 # the player in the seat, or 0
var drv := Vector2.ZERO         # what they do: steer and gas, -1 to 1
var steer := 0.0                # where the back wheels point now
var _lead := 0.0                # which way the hitch is moving, seen from the trailer
var rider_node: Node3D
# trailers with supplies for the group
var fuel := 0.0; var kits := 0
var stands := false             # its axles are far enough apart to stand by itself
var _pin := RID()
var _pull := Vector3.ZERO           # eases to the coupler, so hitching slides the last bit instead of snapping

func setup(w, trailer_id: String, is_ghost := false) -> void:
	id = known(trailer_id); spec = TRAILERS[id]; empty = spec.mass; mid = 0.0
	for k in ["wide", "long", "top", "coupler", "axles", "side", "radius", "travel", "hard", "spring", "ramp_long", "ramp_x", "ramp_wide"]: set(k, spec[k])
	for z in axles: mid += z / axles.size()
	_pull = coupler; stands = axles.size() > 1 and absf(axles[-1] - axles[0]) > 2.0; fuel = spec.stock_fuel; kits = spec.stock_kits
	world = w; ghost = is_ghost; can_sleep = false; continuous_cd = true
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	var pm := PhysicsMaterial.new(); pm.friction = 0.1; pm.bounce = 0.0; physics_material_override = pm
	if ghost: freeze = true; freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC; collision_layer = 0; collision_mask = 0
	else: collision_layer = 8; collision_mask = 1 | 2
	for b in hull():
		var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = (b[1] as Vector3) * 2.0; c.shape = s; c.position = b[0]; add_child(c)
		if b.size() > 2: gate = c
	body_node = TrailerModel.build(self); add_child(body_node)
	# what truck tires feel. It is separate from the hull so friends' trailers can carry us too
	deck = _floor(self, Vector3(wide * 2.0, 0.1, long * 2.0), Vector3(0, top - 0.05, 0))
	for s in [-1.0, 1.0]:
		if not stands: _floor(self, Vector3(0.26, 0.1, fender() * 2.0 - 0.3), Vector3(s * side, hard + 0.255 + (radius - 0.36), mid))
		if not spec.ramps: continue
		var n := TrailerModel.ramp(ramp_wide, ramp_long); n.position = Vector3(s * ramp_x, top, long + 0.02); add_child(n); ramp_nodes.append(n)
		var f := _floor(n, Vector3(ramp_wide, 0.06, ramp_long), Vector3(0, -0.03, ramp_long * 0.5)); ramp_shapes.append(f.get_child(0)); f.get_child(0).disabled = true
	for z in axles:
		for s in [-1.0, 1.0]:
			var f := Foot.new(); f.at = Vector3(s * side, hard, z); f.node = TruckModel.wheel(radius, s, 2 if spec.style in ["runner", "tiller"] else 0, false); f.node.scale.x = 0.72; add_child(f.node); wheels.append(f)
	for p in [Vector3(0.0, 0.1, coupler.z + 0.53), Vector3(-0.42, top - 0.2, long - 0.18), Vector3(0.42, top - 0.2, long - 0.18)]:
		var f := Foot.new(); f.at = p; f.node = TrailerModel.leg(self, p, p.z < 0.0); f.node.visible = not (stands if p.z < 0.0 else not spec.ramps); feet.append(f)
	ball_node = TrailerModel.ball(); ball_node.top_level = true; ball_node.visible = false; add_child(ball_node)
	if spec.has_seat: rider_node = TrailerModel.person(); rider_node.position = spec.seat; rider_node.visible = false; add_child(rider_node)
	weigh(null)

static func known(trailer_id) -> String: return trailer_id if trailer_id is String and TRAILERS.has(trailer_id) else TRAILERS.keys()[0]
func _floor(p: Node3D, size: Vector3, at: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = 4; b.collision_mask = 0; b.set_meta("deck", self); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = size; c.shape = s; c.position = at; b.add_child(c); p.add_child(b)
	return b
## Solid parts as [middle, half size]: deck, tongue, and low walls that keep a truck on the ground from driving through the side.
func fender() -> float: return (absf(axles[-1] - axles[0]) * 0.5 + radius + 0.12)      # half its length
func hull() -> Array:
	var out := [[Vector3(0, top - 0.085, 0), Vector3(wide, 0.055, long)], [Vector3(0, coupler.y + 0.03, (coupler.z + 0.3 - long) * 0.5), Vector3(0.16, 0.04, (-long - coupler.z - 0.3) * 0.5)]]
	if not stands:      # wheels that steer have no fenders to stand on
		for s in [-1.0, 1.0]: out.append([Vector3(s * side, hard + 0.165 + radius - 0.36, mid), Vector3(0.14, 0.14, fender())])
	var wall: float = {"runner": 0.3, "tiller": 0.12, "logs": 0.4, "service": 0.45}.get(spec.style, 0.21)
	for s in [-1.0, 1.0]: out.append([Vector3(s * wide, top - 0.03 + wall, 0), Vector3(0.03, wall, long)])
	out.append([Vector3(0, top - 0.03 + wall * 0.72, -long), Vector3(wide, wall * 0.72, 0.03)])
	out.append([Vector3(0, top - 0.03 + wall, long), Vector3(wide, wall, 0.03), "gate"]); return out
func boxes() -> Array: return hull().filter(func(b): return b.size() < 3 or gate and not gate.disabled)

## Where a truck carries its ball: at the rear hitch point from its truck.json, on a bar just long enough to clear the bumper.
static func ball(t: Truck) -> Vector3:
	var at: Vector3 = t.spec.hitch.rear; var z := at.z
	for b in Crew.boxes(t): z = maxf(z, b[0].z + b[1].z)
	return Vector3(at.x, at.y - 0.05, z + 0.16)
func speed_at(p: Vector3) -> Vector3:
	if ghost: return last_vel + turn.cross(p - global_position)
	return linear_velocity + angular_velocity.cross(p - global_transform * center_of_mass)
func ground_speed() -> float: return last_vel.length() if ghost else linear_velocity.length()

# ---------- what it weighs
## Count a strapped truck's weight, and give the trailer its outline so branches and rocks hit it.
func weigh(t: Truck) -> void:
	for c in get_children():
		if c is CollisionShape3D and c.has_meta("cargo"): c.free()
	var com := Vector3(0, 0.02, mid - 0.45); var inert := Vector3(3.55 * pow(long / 2.8, 2.0), 3.9 * pow(long / 2.8, 2.0), 0.73 * pow(wide / 1.13, 2.0)) * empty; var m := empty + extra; com += Vector3(0, 0.45, 0) * extra / m
	if t:
		var c2 := off * t.center_of_mass; var total := m + t.mass; var both := (com * m + c2 * t.mass) / total
		inert += t.inertia + _far(com - both) * m + _far(c2 - both) * t.mass; m = total; com = both
		if not ghost:
			for b in Crew.boxes(t):
				var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = (b[1] as Vector3) * 2.0; c.shape = s; c.transform = off * Transform3D(Basis.IDENTITY, b[0]); c.set_meta("cargo", true); add_child(c)
	mass = m; center_of_mass = com; inertia = inert
	if tow and not ghost: join(tow, _pull)
static func _far(d: Vector3) -> Vector3: return Vector3(d.y * d.y + d.z * d.z, d.x * d.x + d.z * d.z, d.x * d.x + d.y * d.y)
func show_straps(t: Truck) -> void:
	if straps: straps.free(); straps = null
	if t == null: return
	var tires := []
	for w in t.wheels: tires.append([off * (w.hard - Vector3.UP * w.length), t.radius])
	straps = TrailerModel.straps(tires, top); add_child(straps)

# ---------- hitching
func join(t: Truck, start := coupler) -> void:
	_unpin(); tow = t; feet[0].down = false; _pull = start; _pin = PhysicsServer3D.joint_create()
	PhysicsServer3D.joint_make_pin(_pin, t.get_rid(), ball(t), get_rid(), _pull)
func hitch(t: Truck) -> void: join(t, global_transform.affine_inverse() * (t.global_transform * ball(t)))
func unhitch() -> void: _unpin(); tow = null; _stand(feet[0])
func _unpin() -> void:
	if _pin.is_valid(): PhysicsServer3D.free_rid(_pin); _pin = RID()
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: _unpin()
func _stand(f: Foot) -> void: f.down = not (stands and f == feet[0]); f.rest = _reach(f); f.length = f.rest; f.hold = Vector2.ZERO
func _reach(f: Foot) -> float:
	var q := PhysicsRayQueryParameters3D.create(global_transform * f.at, global_transform * f.at - global_basis.y * 1.6, 1); var r := get_world_3d().direct_space_state.intersect_ray(q)
	return (q.from - r.position).length() if r else 1.6

## Put the trailer somewhere, standing still.
func put(xf: Transform3D) -> void:
	world.world.hold(xf.origin); move_to = xf; global_transform = xf; linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO; calm = 1.0
	for f in wheels + feet: f.hold = Vector2.ZERO; f.speed = 0.0
	if tow == null and not stands: feet[0].down = true; feet[0].rest = 0.55 + tall()
	drv = Vector2.ZERO; steer = 0.0
func put_on_ground(x: float, z: float, yaw: float) -> void:
	var n: Vector3 = world.world.normal(x, z); put(Transform3D(Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, yaw), Vector3(x, world.world.height(x, z), z) + n * 0.5))
## Straight out behind a truck that was just put somewhere, with the coupler on the ball. `way` keeps the old direction where that makes sense.
func follow(t: Truck, way := Vector3.ZERO) -> void:
	var p := t.global_transform * ball(t); var back := way if way != Vector3.ZERO else t.global_basis.z; back.y = 0.0; back = back.normalized()
	var w: World = world.world; var lift := clampf(t.global_position.y - w.height(t.global_position.x, t.global_position.z) - 0.45, 0.05, 1.3); var a := p + back * (mid - coupler.z); var up := w.normal(a.x, a.z)
	a.y = w.height(a.x, a.z) + 0.46 + lift; var z := (a - p).normalized(); var x := up.cross(z).normalized(); var b := Basis(x, z.cross(x), z)
	put(Transform3D(b, p - b * coupler)); join(t)

## How much higher it stands than the first trailer.
func tall() -> float: return radius - 0.36 + 0.155 - hard
func rolled() -> bool: return global_basis.y.y < 0.4
func lower(down: bool) -> void:
	ramps_down = down and spec.ramps
	if not ghost: feet[1].down = false; feet[2].down = false

# ---------- every step
func _physics_process(dt: float) -> void:
	_move_ramps(dt)
	if ghost or wheels.is_empty(): return
	if move_to != null: global_transform = move_to; linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO; move_to = null; return
	calm -= dt
	if _pin.is_valid() and _pull != coupler:
		_pull = _pull.move_toward(coupler, dt * 1.4); PhysicsServer3D.pin_joint_set_local_b(_pin, _pull)
	var b := global_basis; var v := linear_velocity.length(); var brake := 1.0
	if tow:      # the trailer's brakes follow the truck's pedal, and hold while it stands still
		var pedal := tow.throttle if tow.reverse else tow.brake; var gas := tow.brake if tow.reverse else tow.throttle
		brake = clampf(pedal * 0.8, 0.0, 0.8)
		if tow.handbrake or gas < 0.05 and v < 0.7 and not tow.towed: brake = 1.0
		if _pull != coupler: brake = 0.0
	var push_ := _tiller(dt, b)
	if tow == null and driver != 0: brake = 0.0 if absf(push_) > 0.0 else 1.0 if v < 0.4 else 0.35
	elif tow and spec.force > 0.0 and driver != 0 and absf(push_) > 0.0: brake = 0.0
	braking = tow != null and brake > 0.1
	var depth: float = world.water_depth(global_position - b.y * (radius + 0.3))
	if depth > 0.0:      # river.gd: lift, drag and current at each wheel
		var spots := PackedVector3Array()
		for f in wheels: spots.append(f.at - Vector3.UP * (f.length + radius))
		world.world.river.push(self, spots)
	var space := get_world_3d().direct_space_state; var q := PhysicsRayQueryParameters3D.new(); q.collision_mask = 1
	var damper := 0.9 * sqrt(spring * mass / wheels.size())
	for f in wheels:
		var high := global_transform * f.at; var best := travel + 0.001; var hit := Vector3.ZERO; var n := Vector3.UP; var on := false; var bump := false
		for k in 3:
			var o := (k - 1) * 0.6 * radius; var rise := sqrt(radius * radius - o * o)
			q.from = high + b.z * o + b.y * 0.4; q.to = high + b.z * o - b.y * (travel + rise); var r := space.intersect_ray(q)
			if r:
				var l: float = (q.from - r.position).length() - 0.4 - rise
				if l < best: best = l; on = true; hit = r.position; n = r.normal; bump = r.collider.has_meta("kind")
		if not on: f.length = move_toward(f.length, travel, dt * 2.0); f.load = 0.0; f.hold = Vector2.ZERO; f.speed = move_toward(f.speed, 0.0, dt * 20.0); f.angle += f.speed * dt; continue
		var soft: Array = [best, 0.0] if bump else world.world.mud.roll(hit, f.load, best, v, radius); best = soft[0]      # mud: sinks in and drags
		var old := f.length; f.length = maxf(maxf(best, old - 1.6 * dt) if bump else best, -0.06)      # rocks and logs push a tire in softly, or a light trailer would be thrown over
		n = (((high - b.y * f.length) - hit).normalized() + n).normalized()
		if n.dot(b.y) < 0.25: n = (n + b.y).normalized()
		var push := spring * (travel - f.length) + damper * clampf((old - f.length) / dt, -4.0, 4.0)
		if f.length < 0.05: push += (0.05 - f.length) * spring * 8.0
		f.load = clampf(push, 0.0, mass * 38.0); apply_force(n * f.load, hit - global_position)
		var g: Array = world.ground_at(hit); _grip(f, hit, n, g[0] * 1.05, 0.015 + g[1] + soft[1], brake, dt, push_ / wheels.size())
	for a in range(0, wheels.size(), 2):      # keeps a tall load from leaning over too easily
		var lean := (wheels[a + 1].length - wheels[a].length) * spring * 0.5
		if wheels[a].load > 0.0 and wheels[a + 1].load > 0.0: apply_force(b.y * lean, b * wheels[a].at); apply_force(-b.y * lean, b * wheels[a + 1].at)
	# the jack holds the tongue up, the legs hold the tail while a truck climbs on
	for k in 3:
		var f := feet[k]
		if k == 0 and not f.down: continue
		if k > 0:
			if not ramps_down or ramp < 0.95: f.down = false; continue
			if not f.down or v > 0.5: _stand(f); f.load = 0.0; continue
		else: f.rest = move_toward(f.rest, 0.58 + tall(), dt * 0.12)      # wind the jack until the deck is level
		var from_ := global_transform * f.at; q.from = from_ + b.y * 0.2; q.to = from_ - b.y * f.rest; var r := space.intersect_ray(q)
		if not r: f.length = f.rest; f.load = 0.0; f.hold = Vector2.ZERO; continue
		var old := f.length; f.length = (q.from - r.position).length() - 0.2
		var stiff := 160000.0 if k == 0 else 260000.0
		f.load = clampf(stiff * (f.rest - f.length) + 14000.0 * clampf((old - f.length) / dt, -1.0, 1.0), 0.0, 60000.0)
		apply_force(r.normal * f.load, r.position - global_position); _grip(f, r.position, r.normal, 0.8, 0.0, 1.0, dt)
	apply_central_force(-linear_velocity * v * 0.7)
	if tow: apply_torque(b.y * -(angular_velocity - tow.angular_velocity).dot(b.y) * mass * 0.25)      # the hitch rubs a little, which stops it snaking

## Sideways the tread always holds. Along the trailer it rolls freely, unless braked.
func _grip(f: Foot, hit: Vector3, n: Vector3, mu: float, drag: float, brake: float, dt: float, push := 0.0) -> void:
	var fwd := -global_basis.z.rotated(global_basis.y, f.steer); fwd = (fwd - n * fwd.dot(n)).normalized(); var across := fwd.cross(n); var v := speed_at(hit); var vx := v.dot(fwd); var vy := v.dot(across)
	var k := 0.336 / wheels.size() * mass / dt; var limit := mu * f.load; var p := Vector2(-k * vx, -k * vy)
	p.x = clampf(p.x, -limit * brake, limit * brake) + clampf(push, -limit * 0.95, limit * 0.95)
	if brake > 0.9 and v.length() < 0.35: f.hold += Vector2(vx, vy) * dt; p -= f.hold * mass * 22.0
	else: f.hold = Vector2.ZERO
	if p.length() > limit: p = p.normalized() * limit; f.hold = f.hold.limit_length(0.02)
	p.x -= clampf(vx, -3.0, 3.0) / 3.0 * f.load * drag
	f.speed = 0.0 if brake > 0.9 else vx / radius; f.angle += f.speed * dt
	apply_force(fwd * p.x + across * p.y, hit - global_position)

## Steering and the engine of a trailer that has them. Gives back the push along the wheels, in newtons.
## Behind a truck the back wheels go where the driver points them, and the front ones follow the hitch so nothing scrubs. With nobody in the seat they keep the tail in the truck's tracks.
## By itself it is a small four wheel steer crawler.
func _tiller(dt: float, b: Basis) -> float:
	if spec.steer <= 0.0: return 0.0
	var want := 0.0; var gas := drv.y if driver != 0 else 0.0; var local := b.inverse() * linear_velocity; var back: float = axles[-1]
	if tow:
		var at := b.inverse() * speed_at(global_transform * coupler); if Vector2(at.x, at.z).length() > 0.4: _lead = lerpf(_lead, clampf(atan2(-at.x * -signf(at.z), absf(at.z)), -0.6, 0.6), 1.0 - exp(-dt * 8.0))
		want = drv.x * spec.steer if driver != 0 else -0.55 * _lead if local.z < 0.3 else 0.0
		if driver == 0 and tow.mode == 2 and not tow.dead(): gas = (-tow.brake if tow.reverse else tow.throttle) * 0.7      # in low range it pushes along by itself
	else: want = -drv.x * spec.steer * 0.7 / (1.0 + absf(local.z) * 0.16)      # gentler when it goes fast
	steer = move_toward(steer, want, dt * 1.4)
	for f in wheels:
		if tow: f.steer = lerpf(_lead, steer, clampf((f.at.z - coupler.z) / (back - coupler.z), 0.0, 1.0))
		else: f.steer = lerpf(-steer / 0.7, steer, clampf((f.at.z - axles[0]) / maxf(back - axles[0], 0.1), 0.0, 1.0))
	var v := -local.z * signf(gas); var most: float = spec.speed * (1.0 if gas > 0.0 or tow else 0.45); return spec.force * gas * clampf((most - v) / (most * 0.4), 0.0, 1.0)

## Each ramp swings down until its own end finds the ground.
func _move_ramps(dt: float) -> void:
	ramp = move_toward(ramp, float(ramps_down), dt / 1.1)
	var flat := ramp > 0.97
	if gate and gate.disabled != (ramp > 0.5): gate.disabled = ramp > 0.5
	for k in ramp_nodes.size():
		if ramp_shapes[k].disabled == flat: ramp_shapes[k].disabled = not flat
		var want := 0.45
		if ramp > 0.0:
			var p: Vector3 = global_transform * Vector3(ramp_nodes[k].position.x, top + 0.5, long + ramp_long * 0.95); var q := PhysicsRayQueryParameters3D.create(p, p - global_basis.y * 3.0, 1); var r := get_world_3d().direct_space_state.intersect_ray(q)
			if r: want = clampf(asin(clampf((top - (global_transform.affine_inverse() * (r.position as Vector3)).y - 0.02) / ramp_long, -0.4, 0.8)), -0.4, 0.9)
		ramp_angle[k] = lerpf(ramp_angle[k], want, 1.0 - exp(-dt * 12.0))
		ramp_nodes[k].rotation.x = lerpf(-1.68, ramp_angle[k], smoothstep(0.0, 1.0, ramp))

func _process(dt: float) -> void:
	for f in wheels:
		f.node.rotation.y = f.steer; f.node.position = f.at - Vector3.UP * f.length; f.node.get_child(0).rotation.x = -f.angle
	if rider_node: rider_node.visible = driver != 0; (rider_node.get_node("Wheel") as Node3D).basis = Basis(Vector3.RIGHT, -0.9) * Basis(Vector3.UP, steer * 3.0)
	for k in 3:
		var f := feet[k]; var out: float = f.length if f.down and (k == 0 or ramp > 0.9) else 0.2
		if k > 0 and ramps_down and ramp > 0.9 and ghost: out = _reach(f)
		f.node.position.y = lerpf(f.node.position.y, f.at.y - out, 1.0 - exp(-dt * 14.0))
	ball_node.visible = is_instance_valid(tow) and tow.visible
	if ball_node.visible: ball_node.global_transform = tow.global_transform * Transform3D(Basis.IDENTITY, ball(tow))
	if tail: tail.emission_energy_multiplier = 2.2 if braking else 1.0 if is_instance_valid(tow) and tow.lights_on else 0.35
