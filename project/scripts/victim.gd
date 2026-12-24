class_name Victim
extends Truck
## A stranded truck. It is a real Truck, so straps, winches, kits, cans and trailers work on it the way they do on a friend.
## The host's PC moves it. Everyone else sees a copy that follows, like friends' trucks. Nobody drives it: when it is pulled, whoever sits in it steers along and brakes when the rope goes slack.

const SIZE := 19                # numbers in one position message
var jobs: Jobs
var job_id := 0
var vic := 0
var blown := false              # the engine is gone: no kit helps
var stuck_at = null             # dug in here until it has been pulled clear
var ours := true                # we work out its physics
var riding := false             # on somebody's trailer
var tug := 0.0                  # seconds since... the brakes stay off this long after the last pull
var quiet_for := 0.0
var fixed := false
var _was := Vector3.ZERO
var _apart := {}

func start(j: Jobs, id: int, number: int, kind: String, colour: Color, mine: bool) -> void:
	jobs = j; job_id = id; vic = number; ours = mine; setup(j.main, kind, {}, colour, 0.0); fuel = 0.6; handbrake = true
	if not ours: freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC; freeze = true; collision_layer = 0; collision_mask = 0
func take_over() -> void:      # the host is gone, so it is ours now
	if ours: return
	ours = true; freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; collision_layer = 2; collision_mask = 1 | 2 | 8; wake()
func pose() -> Array: var q := global_basis.get_rotation_quaternion(); var p := global_position; return [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001), snappedf(q.x, 0.0001), snappedf(q.y, 0.0001), snappedf(q.z, 0.0001), snappedf(q.w, 0.0001)]
func to_pose(a: Array) -> void:
	var x := Transform3D(Basis(Quaternion(a[3], a[4], a[5], a[6]).normalized()), Vector3(a[0], a[1], a[2])); jobs.main.world.hold(x.origin); global_transform = x; _was = x.origin; last_vel = Vector3.ZERO; turn = Vector3.ZERO; reset_physics_interpolation()
	if ours: move_to = x; linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO; settle = 1.0; wake()
func hurt(_amount: float) -> void: pass      # it has been through enough
func stalled() -> bool: return blown and not fixed or super.stalled()
func awake() -> bool: return ours and not freeze or riding
func wake() -> void:
	quiet_for = 0.0
	if ours and freeze and not riding: jobs.main.world.hold(global_position); freeze = false; last_vel = Vector3.ZERO; linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO; settle = 1.0
func state() -> PackedFloat32Array:
	var q := global_basis.get_rotation_quaternion(); var p := global_position; var v := Vector3.ZERO if freeze else linear_velocity; var a := Vector3.ZERO if freeze else angular_velocity
	return PackedFloat32Array([vic, p.x, p.y, p.z, q.x, q.y, q.z, q.w, v.x, v.y, v.z, a.x, a.y, a.z, wheels[0].length, wheels[1].length, wheels[2].length, wheels[3].length, steer_now])

func _physics_process(dt: float) -> void:
	if not ours or wheels.is_empty() or riding: return
	var near := false
	for t in jobs.crew().values(): near = near or t.global_position.distance_squared_to(global_position) < 4900.0
	if freeze:
		if near and (_hooked() or _nudged()): wake()
		return
	quiet_for = quiet_for + dt if linear_velocity.length() < 0.08 and angular_velocity.length() < 0.08 and tug <= 0.0 and move_to == null else 0.0
	if quiet_for > (4.0 if near else 1.0) and not _hooked(): freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; freeze = true; last_vel = Vector3.ZERO; return
	tug = maxf(0.0, tug - dt); towed = tug > 0.0; handbrake = not towed; steer_in = 0.0
	_ropes(dt)
	super._physics_process(dt)
	if stuck_at != null:      # deep in it: a gentle tug does nothing, a real pull brings it out bit by bit
		var out: float = Jobs.flat(global_position, stuck_at)
		if out < 8.0: apply_central_force(-linear_velocity.limit_length(1.0) * mass * 3.6 * (1.0 - out / 11.0)); linear_velocity = linear_velocity.limit_length(2.6)
	if world.world.water_depth(global_position) > 1.6 and linear_velocity.length() < 1.0: _wet += dt
	else: _wet = 0.0
var _wet := 0.0
func sunk() -> bool: return _wet > 4.0
func _hooked() -> bool:
	for t in jobs.crew().values(): if t.hook == vic: return true
	return false
func _nudged() -> bool:      # a truck or trailer is right up against it
	for t in jobs.crew().values(): if t.global_position.distance_squared_to(global_position) < 49.0 and Crew.speed_at(t, t.global_position).length() > 0.3: return true
	return false
func _ropes(dt: float) -> void:
	var c: Crew = jobs.net.crew; var all := jobs.crew()
	for id in all:
		var g: Truck = all[id]
		if g != jobs.main.truck: c.nudge(self, g, "%d %d" % [vic, id])      # our own truck bumps it by itself
		if g.hook != vic: continue
		if g == jobs.main.truck: g.rope_pull = c.pull
		var at := global_transform * g.hook_at; var to := g.global_transform * g.hook_from; var d := to - at; var front := g.hook_at.z < 0.0
		if g.rope_pull > 300.0: tug = 1.0; towed = true; c.haul_on(self, g, dt)
		elif not Crew.rolled(self) and tug > 0.0:      # slack: do not run into the one who pulls
			var closing := (Crew.speed_at(self, at) - Crew.speed_at(g, to)).dot(d.normalized())
			if closing > 0.15 or d.length() < 3.5: tug = 0.0
		if not Crew.rolled(self) and front: var l := global_transform.affine_inverse() * to; steer_in = clampf(atan2(-l.x, -l.z) * 1.8, -1.0, 1.0)

## Copies on other PCs: go where it should be right now, with the difference eased out.
func follow(f: PackedFloat32Array, age: float, dt: float) -> void:
	var vel := Vector3(f[8], f[9], f[10]).limit_length(40.0); var spin_ := Vector3(f[11], f[12], f[13]).limit_length(8.0); var pos := Vector3(f[1], f[2], f[3]) + vel * age; var rot := Quaternion(f[4], f[5], f[6], f[7])
	if rot.length() < 0.5: return
	rot = rot.normalized(); var p := global_position + vel * dt; var r := global_basis.get_rotation_quaternion()
	if spin_.length() > 0.01: rot = Quaternion(spin_.normalized(), spin_.length() * age) * rot; r = Quaternion(spin_.normalized(), spin_.length() * dt) * r
	if p.distance_to(pos) > 3.0 + vel.length() * 0.3: p = pos; r = rot
	var k := 1.0 - exp(-dt * 11.0); global_transform = Transform3D(Basis(r.slerp(rot, k).normalized()), p.lerp(pos, k)); last_vel = vel; turn = spin_; steer_now = lerpf(steer_now, clampf(f[18], -0.7, 0.7), k)
	for i in 4: wheels[i].length = lerpf(wheels[i].length, clampf(f[14 + i], -0.1, 1.2), k); wheels[i].steer = steer_now if wheels[i].front else 0.0
func _process(dt: float) -> void:
	if freeze:      # wheels turn as far as it has moved
		var d := (global_position - _was).dot(-global_basis.z)
		if absf(d) < 1.0: for w in wheels: w.angle += d / radius
	_was = global_position
	lights_on = fixed or fmod(Time.get_ticks_msec() * 0.001, 1.0) < 0.5 and jobs.is_night()
	super._process(dt)

# ---------- onto a trailer
## How high its middle sits above the ground it stands on.
func tall() -> float: return (wheels[0].length + wheels[2].length) * 0.5 + radius - wheels[0].hard.y
## Where on the trailer it ends up.
func seat(tr: Trailer) -> Transform3D:
	var same := global_basis.z.dot(tr.global_basis.z) > 0.0; return Transform3D(Basis(Vector3.UP, 0.0 if same else PI), Vector3(0, tr.top + tall(), 0.0))
## Can the hand winch on this trailer reach it?
func reachable(tr: Trailer) -> bool:
	if Crew.rolled(self) or tr.ramp < 0.95: return false
	var p := tr.global_transform.affine_inverse() * global_position; return p.z > tr.long and p.z < tr.long + 12.0 and absf(p.x) < 4.5
## The way up: k from 0 (where it stood) to 1 (on the deck). In the trailer's own space.
func climb(tr: Trailer, k: float) -> Transform3D:
	var half: float = spec.base * 0.5; var foot := tr.long + tr.ramp_long + half + 0.5; var inv := tr.global_transform.affine_inverse()
	var ground := func(z: float) -> float: var w := tr.global_transform * Vector3(0, 0, z); return (inv * Vector3(w.x, jobs.main.world.height(w.x, w.z), w.z)).y
	var floor_ := func(z: float) -> float: return tr.top if z <= tr.long else lerpf(tr.top, ground.call(tr.long + tr.ramp_long), (z - tr.long) / tr.ramp_long) if z < tr.long + tr.ramp_long else ground.call(z)
	var at := func(z: float) -> Transform3D:
		var a: float = floor_.call(z - half); var b: float = floor_.call(z + half); var face := tr.off.basis; return Transform3D(Basis(Vector3.RIGHT, atan2(a - b, half * 2.0)) * face, Vector3(0, (a + b) * 0.5 + tall(), z))
	if k < 0.3: return tr.from.interpolate_with(at.call(foot), smoothstep(0.0, 1.0, k / 0.3))
	return at.call(lerpf(foot, tr.off.origin.z, smoothstep(0.0, 1.0, (k - 0.3) / 0.7)))
