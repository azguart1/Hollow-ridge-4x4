class_name Truck
extends RigidBody3D
## The truck: suspension, tires, engine, gearbox, water, damage and winch.

## Every truck in the game, by id. Read from res://trucks by truck_library.gd: that is the place to change or add one.
static var TRUCKS: Dictionary = TruckLibrary.all()
const UPGRADES := {
	"engine": {"name": "Engine", "costs": [600, 1400, 3000], "about": "More power for hills"},
	"tires": {"name": "Tires", "costs": [500, 1200, 2600], "about": "More grip in dirt, mud and snow"},
	"lift": {"name": "Suspension lift", "costs": [700, 1500, 2800], "about": "More clearance and wheel travel"},
	"lockers": {"name": "Diff lockers", "costs": [1600], "about": "Press L: wheels lock in high range too"},
	"winch": {"name": "Winch", "costs": [1200], "about": "Hold F to pull yourself out"},
	"armor": {"name": "Bumpers and skids", "costs": [500, 1300], "about": "Takes less damage"},
	"snorkel": {"name": "Snorkel", "costs": [900], "about": "Drive through deeper water"},
	"lights": {"name": "Roof light bar", "costs": [350], "about": "Press H for real night light"},
}
const GEARS := [3.7, 2.35, 1.8, 1.45, 1.2]        # high range: 36, 56, 74, 92 and 110 mph at the redline
const LOW_SET := [3.7, 2.3, 1.5]                # low range has three of its own
const FINAL := 4.1
const LOW := 3.32               # how much slower the wheels turn in low range. With LOW_SET and REDLINE that ends at 25 mph
const REDLINE := 5000.0
const HIGH_PULL := 1.45         # more twist in high range, so it gets to its top speed and holds it on a hill
var manual := false             # the driver changes gear
var shifted := 0.0              # seconds since the last change, and whether it was down
var shift_down := false
var _gain := 0.0                # smoothed acceleration along the truck
var _was_fwd := 0.0

class Wheel:
	var hard: Vector3      # where the spring starts, on the frame. It moves a little with the axle: see _hang
	var home: Vector3      # where it is when the truck just stands there
	var rate := 0.0        # how fast it moves up, metres a second
	var reach := 0.5       # how far it can hang down now: the other end of a solid axle, pushed up, pushes this one down
	var back := 0.0        # flat springs are longer and set the axle back a little. Only drawn: in the forces it took away the push a tire needs to climb a log
	func hub() -> Vector3: return hard - Vector3.UP * length + Vector3(0, 0, back)
	var front: bool
	var spin := 0.0        # wheel speed, rad/s
	var angle := 0.0
	var steer := 0.0
	var length := 0.5
	var load := 0.0
	var grounded := false
	var hit := Vector3.ZERO
	var normal := Vector3.UP
	var hold := Vector2.ZERO
	var slip := 0.0
	var drive := 0.0       # how hard it pushes the truck along, newtons
	var mu := 1.0
	var drag := 0.0
	var node: Node3D
	var on = null          # the trailer deck or loose log under this wheel, if any
	var lean := 0.0        # which side of the tire is squashed
	var flat := 0.0        # how squashed the tire looks
	var soft = null        # the old tire this wheel stands on, if it is one that gives way (soft_tires.gd)
	var give := 0.0        # how far the wheel has sunk into it, metres
	var kind := ""         # "rock" or "log" while it stands on one (see wheel_contact.gd)
	var fwd := Vector3.FORWARD
	var wall := Vector3.ZERO    # pressed sideways into something too tall to roll onto: which way out, and how deep
	var wall_at := Vector3.ZERO
	var wall_on: DownedLog = null
	var climb := false         # that wall is a log: see _climb
	var press := 0.0           # how hard it pushes, newtons
	# mud and water, worked out by mud.gd and river.gd
	var mud := 0.0         # metres of mud here
	var sink := 0.0        # how far we are down in it
	var thick := 0.0       # how hard it holds back, as a share of the load
	var yields := 0.25     # mud gives way slowly, whatever pushes: below this speed it holds back less, metres a second
	var pull := 0.0        # a rut pulling us to its middle
	var clog := 0.0        # tread full of mud, 0 to 1
	var soil := Vector4(1, 0, 0, 0)      # what kind of mud: slick, clay, bog, slop
	var churn := 0.0       # how much it spins in it, 0 to 1
	var weight := 0.0      # the load as the mud feels it: smoother
	var held := 0.0        # mud that took hold of a tire standing still, 0 to 1
	var own := Vector4()   # deep sticky mud, thick puddle, muddy water, and how much of the stronger sort (mud.gd place)
	var rocked := 0.0      # rocking back and forth works the mud loose around it, 0 to 1
	var went := 0.0        # which way it rolled last
	var bind := 0.0        # sticky mud around the wheel: this much twist is lost turning it
	var water := 0.0       # how deep this tire stands in water

var world                       # the main script: tells us ground type and water
var id := "ridgeback"
var spec: Dictionary
var up := {}
var paint := Color(0.72, 0.16, 0.12)
var wheels: Array[Wheel] = []
var travel := 0.5
var spring := 0.0
var damper := 0.0
var radius := 0.44

# controls, set by the player or by the test driver
var throttle := 0.0
var brake := 0.0
var steer_in := 0.0
var handbrake := false
const CRAWL_SLOW := 0.55         # metres a second in low range: Shift, the plain key, and the trigger at nine tenths
const CRAWL_KEY := 1.7
const CRAWL_TOP := 3.4
var crawl := 0.0                # the speed low range should hold, or 0 to drive as usual
var crawl_gas := 0.0            # what it takes to hold it
var mode := 1                   # 0 = 2H, 1 = 4H, 2 = 4L
var locked := false
var winching := false

var rpm := 800.0
var gear := 0
var reverse := false
var shift_wait := 0.0
var damage := 0.0
var fuel := 1.0              # 1 is a full tank
var dry := 0.0               # seconds out of the water after flooding
var flooded := false
var flood_time := 0.0
var depth := 0.0
var last_vel := Vector3.ZERO
var settle := 1.0
var steer_now := 0.0
var winch_on := false
var winch_point := Vector3.ZERO
var body_node: Node3D
var axles: Array = []         # solid axles, one piece from wheel to wheel, on two packs of leaf springs each (leafs.gd)
var leafs: Leafs
var wrap := [0.0, 0.0]        # how far each axle turns in its springs when it pulls
var xray := false             # the body as glass, to see it all work
## How stiff an axle is against leaning, compared to the wheels that each hung by themselves until 0.34. Leafs sit well inside the wheels, so they give way more easily when only one side goes up. More leafs and longer shackles with every lift.
const FLEX := [0.68, 0.55, 0.42, 0.3]
var tilt_k := 0.0             # that, in newtons per metre
var steady_k := 0.0           # when both axles lean the same way it is the body that leans, as on a side hill: then the frame and the shackles hold it as firmly as before. Crossed up, one axle this way and one that way, it stays soft
var lamps: Array = []
var lights_on := false
var move_to = null           # applied on the next physics step, so a teleport always sticks
var hook := 0                # the friend our rope is on, 0 for none
var hook_at := Vector3.ZERO  # where it holds on to them, and to us
var hook_from := Vector3.ZERO
var rope_pull := 0.0         # friends' trucks: how hard their rope pulls
var turn := Vector3.ZERO     # friends' trucks: how fast they turn
var tipped := false
var sides: Array = []
var under := Vector3.ZERO    # speed of the trailer deck we stand on
var towed := false           # being pulled or pushed, so the brakes let go
var roped := false           # our winch or strap is on a loose log (obstacles.gd)
var hit_time := 0.0          # seconds left of the last hard hit, and how much more it may hurt
var hit_left := 0.0
signal crashed(strength: float)
var hung := 0.0              # how much of our weight lies on axles and belly in the mud, 0 to 1
var load_kg := 0.0           # cargo from an objective, on top of its own weight

## A save or a friend may name a truck this copy does not have: give them the first one.
static func known(truck_id) -> String:
	return truck_id if truck_id is String and TRUCKS.has(truck_id) else TRUCKS.keys()[0]

func level(key: String) -> int:
	return maxi(int(up.get(key, 0)), int(spec.comes.get(key, 0))) if spec.has("comes") else int(up.get(key, 0))      # some leave the shop with upgrades on (vehicle editor)

func setup(w, truck_id: String, upgrades: Dictionary, color: Color, dmg: float) -> void:
	world = w; id = known(truck_id); spec = TRUCKS[id]; up = upgrades; paint = color; damage = dmg
	if w and w.wet: w.wet.bare(self)
	for c in get_children():
		c.free()
	wheels.clear(); lamps.clear(); axles.clear()
	mass = spec.mass; load_kg = 0.0
	can_sleep = false
	collision_layer = 2
	collision_mask = 1 | 2 | 8      # the ground, our other truck, our trailer
	continuous_cd = true
	var lift: float = spec.lift * level("lift")
	radius = spec.radius + 0.035 * level("tires")
	var long: float = spec.get("travel", 0.5); travel = long + 0.07 * level("lift")
	spring = mass * 9.81 / 4.0 / (travel * 0.42)
	damper = 2.0 * 0.42 * sqrt(spring * mass / 4.0)
	tilt_k = spring * 1.44 * float(spec.get("flex", 1.0)) * FLEX[mini(level("lift"), 3)]; steady_k = maxf(spring * 1.44 - tilt_k, 0.0) * 1.3
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = balance()
	inertia = spec.spin * mass
	var pm := PhysicsMaterial.new()
	pm.friction = 0.35; pm.bounce = 0.05
	physics_material_override = pm
	var kit: bool = spec.has("kit"); body_node = VehicleKit.build(self) if kit else TruckGlb.build(self) if spec.has("model") else TruckModel.build(self)
	add_child(body_node)
	var hard_y: float = 0.32 - lift - spec.get("ride", 0.0) + 0.58 * (long - 0.5)      # longer springs do not make it stand higher, `ride` does
	for i in 4:
		var wh := Wheel.new()
		wh.front = i < 2
		var side := -1.0 if i % 2 == 0 else 1.0
		wh.hard = Vector3(side * spec.track * 0.5, hard_y, (-0.5 if wh.front else 0.5) * spec.base); wh.home = wh.hard; wh.reach = travel
		wh.node = VehicleKit.wheel(spec, side, radius, level("tires")) if kit else TruckGlb.wheel(spec, i, radius) if spec.has("model") else VehicleKit.wheel(TruckModel.kit(spec), side, radius, level("tires"))
		add_child(wh.node)
		wh.length = travel * 0.6
		wheels.append(wh)
	for s in (TruckGlb.hull(spec) if spec.has("model") or kit else TruckModel.hull(spec)):
		add_child(s)
	leafs = Leafs.new(); add_child(leafs); leafs.build(self); _see_through()
	# solid sides for the wheels, only while lying down: that is what keeps a rolled truck rolled
	tipped = false; sides.clear()
	for wh in wheels:
		var c := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(0.3, radius * 1.5, radius * 1.5); c.shape = bx; c.disabled = true; c.set_meta("tip", true)
		c.position = Vector3(wh.hard.x + signf(wh.hard.x) * 0.02, wh.hard.y - travel * 0.6, wh.hard.z); add_child(c); sides.append(c)
	settle = 1.0; _process(0.0)      # the wheels to their places at once: in a menu everything stands still, and nothing else would do it
## How high the middle of the truck is over the ground when it stands on its springs.
func stands() -> float: return radius + travel * 0.58 - wheels[0].hard.y if wheels.size() else 1.1

func place(pos: Vector3, yaw: float, ground := Vector3.UP) -> void:
	if world: world.world.hold(pos)
	move_to = Transform3D(Basis(Quaternion(Vector3.UP, ground)) * Basis(Vector3.UP, yaw), pos)
	global_transform = move_to
	reset_physics_interpolation()
	linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO; last_vel = Vector3.ZERO
	for w in wheels:
		w.spin = 0.0; w.hold = Vector2.ZERO; w.sink = 0.0; w.clog = 0.0; w.held = 0.0; w.rocked = 0.0; w.went = 0.0
	settle = 1.0; reverse = false; gear = 0; steer_now = 0.0; winch_on = false; hook = 0; roped = false; flooded = false; flood_time = 0.0
	if world and world.net and world.net.haul: world.net.haul.placed(self)

## Where its own weight sits.
func balance() -> Vector3: return Vector3(0, weight_y(), spec.get("weight_back", 0.05) - 0.05 * level("winch") - 0.05 * level("armor"))      # a winch, its bumper and the front skid plate weigh on the nose: a built truck rears up later
## Cargo (jobs.gd): it squats on its springs, climbs slower and leans more. `at` is the middle of the load.
func carry(kg: float, at: Vector3) -> void:
	load_kg = kg; mass = spec.mass + kg; inertia = spec.spin * mass; center_of_mass = (balance() * spec.mass + at * kg) / mass
## Too broken to run until somebody patches it.
func dead() -> bool: return damage >= 0.999
func stalled() -> bool: return flooded or dead() or world != null and world.upkeep.fuel_on() and fuel <= 0.0
func hurt(amount: float) -> void:
	damage = clampf(damage + amount * (1.0 - 0.32 * level("armor")), 0.0, 1.0)
	TruckModel.dent(body_node, damage)
func hook_spot(p: Vector3) -> Vector3: return p.clamp(Vector3(-2, -1, -4), Vector3(2, 2, 4))
func speed() -> float:
	return linear_velocity.dot(-global_basis.z)

## Trigger to speed: most of its way is for the slow end.
static func crawl_speed(pull: float) -> float: return lerpf(0.35, CRAWL_TOP, pow(clampf(pull / 0.92, 0.0, 1.0), 1.7))
## Where the weight sits. A lift and big tires raise the body, but the heavy axles, wheels and skid plates stay low, and stickier tires tip a truck sooner: so upgrades bring it down.
## `planted` says how much of that: 1 cannot be rolled, 0 lifts all the weight with the body, 0.5 is what we drive.
func planted() -> float: return spec.get("planted", 0.5)
func weight_y() -> float: return spec.weight_height - planted() * (SETTLE * (spec.lift * level("lift") + 0.07 * level("lift") + 0.05 * level("tires")) + 0.03 * level("armor"))
const SETTLE := 0.95
func intake() -> float:
	return world.world.river.rules.intake_snorkel if level("snorkel") > 0 else world.world.river.rules.intake

## Width of a tire. A truck.json may say its own.
func tire_width() -> float: return float(spec.get("tire_width", spec.radius * 0.68)) + 0.02 * level("tires")
func ratio() -> float: return ratio_of(-1 if reverse else gear)
func ratio_of(g: int) -> float: return (-3.6 if g < 0 else LOW_SET[mini(g, 2)] if mode == 2 else GEARS[g]) * FINAL * (LOW * radius / 0.45 if mode == 2 else 1.0) * float(spec.get("gearing", 1.0))

func torque_at(r: float) -> float:
	var x := (r - 2500.0) / 3400.0
	var t: float = spec.torque * (1.0 + 0.22 * level("engine")) * (1.0 - x * x * 0.7)
	if r > REDLINE - 200.0: t *= clampf((REDLINE - r) / 200.0, 0.0, 1.0)
	return max(t, 0.0) * (1.0 - 0.45 * damage)

func _physics_process(dt: float) -> void:
	if wheels.is_empty() or freeze:
		return
	if move_to != null:
		global_transform = move_to; linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO; last_vel = Vector3.ZERO; move_to = null
		return
	var b := global_basis
	var upv := b.y
	if tipped != (upv.y < (0.6 if tipped else 0.4)):
		tipped = not tipped
		for c in sides: c.disabled = not tipped
	var v_fwd := (linear_velocity - under).dot(-b.z)      # on a trailer, only speed along its deck counts

	# steering gets slower and smaller with speed; damage pulls it to one side
	var max_steer: float = lerp(0.62, 0.13, clampf(absf(v_fwd) / 28.0, 0.0, 1.0))
	var want := steer_in * max_steer + damage * damage * 0.05
	steer_now = move_toward(steer_now, want, dt * (1.9 if absf(want) < absf(steer_now) else 1.35))

	# pedals: the brake pedal becomes reverse once stopped
	var gas := throttle
	var stop := brake
	if reverse:
		gas = brake; stop = throttle
		if v_fwd > -0.8 and throttle > 0.05 and brake < 0.05:
			reverse = false; gear = 0; gas = throttle; stop = 0.0
	elif brake > 0.05 and v_fwd < 0.8 and throttle < 0.05:
		reverse = true; gear = 0; gas = brake; stop = 0.0
	var held_back := 0.0
	if crawl > 0.0 and mode == 2:      # hold a wheel speed: no wheelspin on the way up, no running away on the way down
		var ws := 0.0
		for w in wheels: ws += w.spin * radius * 0.25
		ws *= -1.0 if reverse else 1.0; var miss := crawl - ws; crawl_gas = clampf(crawl_gas + clampf(miss, -0.5, 0.45) * dt * (1.1 if miss > 0.0 else 2.5), 0.0, 1.0)
		gas = clampf(crawl_gas + miss * 0.35, 0.0, 1.0); held_back = clampf(-miss * 4.0 - 0.1, 0.0, 0.9)
		if stop < 0.05: stop = held_back
	else: crawl_gas = 0.12
	if stalled():
		gas = 0.0
	elif self == world.truck: world.upkeep.burn(self, gas, dt)
	var idle_hold := gas < 0.05 and absf(v_fwd) < 0.7 and (linear_velocity - under).length() < 0.9

	# water
	depth = world.water_depth(global_position - upv * 0.35) if world else 0.0
	if world:      # lift, drag and current, wheel by wheel (river.gd)
		var spots := PackedVector3Array()
		for w in wheels: spots.append(w.hard - Vector3.UP * (w.length + radius))
		var wet: PackedFloat32Array = world.world.river.push(self, spots)
		for i in 4: wheels[i].water = wet[i] if wet.size() else 0.0
	if depth > intake():
		flood_time += dt
		if flood_time > world.world.river.rules.grace: flooded = true
		elif fmod(flood_time * 4.0, 1.0) > 0.45: gas *= 0.15      # it coughs first: time to back out
	else:
		flood_time = maxf(0.0, flood_time - dt * 2.0)
		dry = dry + dt if flooded and depth < 0.3 else 0.0
		if dry > 5.0: flooded = false; dry = 0.0      # pulled out and drained

	_springs(dt, b)
	if world: world.world.mud.belly(self, dt)

	# how the engine's twist is shared between the wheels
	var use_lock := tied()
	var driven := func(w: Wheel) -> bool: return mode > 0 or not w.front
	var n := 0; var avg := 0.0; var total_load := 0.0
	for w in wheels:
		if driven.call(w):
			n += 1; avg += w.spin; total_load += w.load
	avg /= n
	# the engine feels the wheels that are actually pushing, not one spinning in the air
	var slow := 1e9
	for w in wheels:
		if driven.call(w): slow = minf(slow, absf(w.spin))
	avg = signf(avg) * minf(absf(avg), slow + 14.0)
	var rt := ratio()
	var wheel_rpm := absf(avg * rt) * 9.549
	var target_rpm := maxf(wheel_rpm, 800.0 + gas * 1500.0)
	rpm = lerpf(rpm, clampf(target_rpm, 750.0, REDLINE + 200.0), 1.0 - exp(-dt * 12.0))
	shift_wait -= dt; shifted += dt; _gain = lerpf(_gain, (v_fwd - _was_fwd) / dt, 1.0 - exp(-dt * 4.0)); _was_fwd = v_fwd
	if gear >= top_gear() and gear > 0 and mode == 2: gear = top_gear() - 1
	if not manual and not reverse and shift_wait <= 0.0: _auto_shift(wheel_rpm, gas, v_fwd)
	var twist := torque_at(maxf(wheel_rpm, 1500.0 if gas > 0.05 else 800.0)) * gas * rt * pull_of(v_fwd)      # the wheels get as much as before in low, it is only slower
	if gas < 0.05 and wheel_rpm > 900.0:
		twist = -signf(avg) * 0.16 * float(spec.torque) * absf(rt)
	if wheel_rpm > REDLINE + 150.0 and absf(v_fwd / radius * rt) * 9.549 > REDLINE + 150.0 and signf(avg) == signf(rt): twist = -signf(avg) * 0.35 * float(spec.torque) * absf(rt)      # the engine will not turn faster: downhill it holds you
	if shift_wait > 0.5 and not reverse:
		twist *= 0.45

	for w in wheels:
		var t := 0.0
		if driven.call(w):
			if use_lock:
				t = twist * (w.load / total_load if total_load > 1.0 else 1.0 / n)
			else:
				# an ordinary diff gives both wheels what the slipperier one can hold
				var mate := wheels[(wheels.find(w) ^ 1)]
				var grip: float = minf(w.load * w.mu, mate.load * mate.mu) * radius
				var share := twist / n
				t = signf(share) * minf(absf(share), grip * 2.1 + mass * 0.22)
		var bt := stop * mass * 1.55
		if handbrake and not w.front:
			bt = mass * 2.5
		if towed: pass
		elif idle_hold and (not winching or hook != 0 or roped):
			bt = maxf(bt, mass * 1.6)
		elif throttle < 0.05 and brake < 0.05 and (not winching or hook != 0 or roped) and absf(v_fwd) < (9.0 if mode == 2 else 5.0):
			bt = maxf(bt, mass * (1.6 if mode == 2 and absf(v_fwd) < 1.5 else 0.62))      # foot off the pedals: creeps to a stop, even on a hill
		_tire(w, t, bt + w.bind, dt, b)
	if not use_lock:
		for a in [0, 2]:      # brakes nip a wheel that runs away, like modern traction control
			var l := wheels[a]; var r := wheels[a + 1]
			var cap := minf(absf(l.spin), absf(r.spin)) + 16.0
			l.spin = clampf(l.spin, -cap, cap); r.spin = clampf(r.spin, -cap, cap)
	if use_lock:
		var m := 0.0
		for w in wheels:
			if driven.call(w): m += w.spin
		m /= n
		for w in wheels:
			if driven.call(w): w.spin = lerpf(w.spin, m, 0.95 if mode == 2 else 0.6)

	apply_central_force(-linear_velocity * linear_velocity.length() * 0.95)
	_winch(dt)
	if world and world.net.crew.busy() and self == world.truck: world.net.crew.step(self, dt)

	# a sudden jolt means we hit something
	settle -= dt
	var jolt := (linear_velocity - last_vel).length()
	# one hit is counted for 0.4 seconds and can only hurt so much, and creeping over rocks never hurts
	var before := last_vel.length(); hit_time -= dt
	if settle <= 0.0 and jolt > 1.7 and before > 2.0:
		if hit_time <= 0.0: hit_time = 0.4; hit_left = minf(before * 0.022, 0.35); crashed.emit(jolt)
		var pain := minf((jolt - 1.7) * 0.035, hit_left); hit_left -= pain; hurt(pain)
	last_vel = linear_velocity

## In low range all four wheels are locked together and turn as one. In high range the bought lockers do it.
func tied() -> bool: return mode == 2 or locked and level("lockers") > 0
## Extra twist for high range comes in with speed. At a walk it would only dig holes in mud.
func pull_of(v: float) -> float: return 2.6 / LOW if mode == 2 else lerpf(1.0, HIGH_PULL, smoothstep(3.0, 8.0, absf(v)))
func top_gear() -> int: return LOW_SET.size() if mode == 2 else GEARS.size()
## Push at the wheels in this gear at this speed with the pedal down, in newtons.
func pull_in(g: int, v: float) -> float:
	var r := ratio_of(g); return torque_at(maxf(absf(v) / radius * r * 9.549, 1500.0)) * r * pull_of(v) / radius
## A gear up only when the next one can hold this speed on this hill, and then it stays there for a while. That is what stops it from hunting.
func _auto_shift(now: float, gas: float, v: float) -> void:
	var g := gear; var after: float = now * ratio_of(mini(gear + 1, top_gear() - 1)) / ratio_of(gear)
	if gear < top_gear() - 1 and v > 1.2 and _grip_ok() and (crawl <= 0.0 or now > 3600.0):
		var need := pull_in(gear, v) * gas - mass * _gain      # what the hill, the ground and the air take right now
		var wants := now > lerpf(2300.0, 4300.0, clampf(gas * 1.15, 0.0, 1.0))
		if wants and after > 1250.0 and (gas < 0.05 or pull_in(gear + 1, v) > need * 1.12 + mass * 0.12) and (not shift_down or shifted > 2.5) or now > REDLINE - 350.0 and pull_in(gear + 1, v) > need and (not shift_down or shifted > 1.5): g = gear + 1
	if g == gear and gear > 0:
		var up_there: float = now * ratio_of(gear - 1) / ratio_of(gear)
		if up_there < REDLINE - 700.0 and (now < 1250.0 or gas > 0.6 and _gain < -0.3 and now < 3000.0 and (shift_down or shifted > 3.0) or gas > 0.9 and now < 2100.0 and shifted > 1.5): g = gear - 1
	if g != gear: _to_gear(g)
func _to_gear(g: int) -> void: shift_down = g < gear; gear = g; shifted = 0.0; shift_wait = 0.65 if not shift_down else 0.55
## The driver's own hand on the lever. Says no when it would tear the engine apart.
func shift(way: int) -> bool:
	var g := clampi(gear + way, 0, top_gear() - 1)
	if g == gear or reverse: return false
	if way < 0 and absf(speed()) / radius * ratio_of(g) * 9.549 > REDLINE + 600.0: return false
	_to_gear(g); return true
func _grip_ok() -> bool:
	var s := 0.0
	for w in wheels:
		s = maxf(s, w.slip)
	return s < 5.0

func _springs(dt: float, b: Basis) -> void:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1 | 4 | SoftTires.OUTER      # 4 is trailer decks and ramps
	under = Vector3.ZERO; var decked := 0; var rough: bool = world != null and world.obstacles.rough(self)      # close to rocks or logs
	for w in wheels:
		var top := global_transform * w.hard
		var steer_basis := b.rotated(b.y, w.steer)
		var fwd := -steer_basis.z
		var more: float = world.world.mud.thick(top.x, top.z) if world else 0.0; w.reach = _reach(w); var best := w.reach + 0.001 + more      # the hard floor lies this much lower under mud, and the feelers have to reach it
		w.grounded = false; w.on = null; w.kind = ""; w.soft = null; w.fwd = fwd; w.wall = Vector3.ZERO; w.climb = false; w.press = 0.0
		# five feelers around the tread, so the wheel climbs over rocks instead of falling between them
		for k in 0 if rough else 5:
			var off := (k - 2) * 0.36 * radius
			var rise := sqrt(radius * radius - off * off)
			q.from = top + fwd * off + b.y * 0.35
			q.to = top + fwd * off - b.y * (w.reach + rise + more)
			var r := space.intersect_ray(q)
			if r:
				var len_c: float = (q.from - r.position).length() - 0.35 - rise
				if len_c < best:
					best = len_c; w.grounded = true; w.hit = r.position; w.normal = r.normal; w.on = r.collider.get_meta("deck") if r.collider.has_meta("deck") else null
		var old := w.length
		if rough and WheelContact.feel(self, space, q, w, top, fwd, b.y, dt): best = w.length
		if w.soft and w.grounded: w.give = w.soft.sink(w.give, w.load, w.normal.normalized(), dt); best += w.give * clampf(w.normal.normalized().dot(b.y), 0.3, 1.0)      # squish
		else: w.give = 0.0
		if w.wall != Vector3.ZERO: _shove(w)
		if w.grounded and w.on == null and w.soft == null and world: best = world.world.mud.under(self, w, best, dt)      # mud holds the wheel up
		if best > w.reach + 0.001: w.grounded = false      # above the mud
		if w.grounded:
			w.length = maxf(best, -0.05)
			var center := top - b.y * w.length
			var nrm := ((center - w.hit).normalized() + w.normal).normalized()
			if nrm.dot(b.y) < 0.25:
				nrm = (nrm + b.y).normalized()
			w.normal = nrm
			w.rate = lerpf(w.rate, clampf((old - w.length) / dt, -5.0, 5.0), 0.3)
			var f := _leaf_push(w) + _rub(w) + damper * clampf((old - w.length) / dt, -5.0, 5.0)
			if w.length < 0.08:
				f += (0.08 - w.length) * spring * 7.0
				if w.kind == "log" and best < -0.05: f += (-0.05 - best) * spring * 14.0      # out of travel: the body goes up, the wheel does not go into the wood
			w.load = clampf(f, 0.0, mass * 38.0)
			apply_force(nrm * w.load, w.hit - global_position)
			if w.on: w.on.apply_force(-nrm * w.load, w.hit - w.on.global_position)
			if w.on is Trailer: under += w.on.speed_at(w.hit); decked += 1
			var g: Array = world.ground_at(w.hit) if world else [1.0, 0.0]
			if w.kind != "": g = world.obstacles.grip(w, depth > 0.0, mode == 2, level("tires"))
			w.mu = g[0] * (1.0 + 0.13 * level("tires")); w.drag = g[1] * (1.0 - 0.15 * level("tires"))
			if world and w.soft == null: world.world.mud.grip(self, w, dt)      # mud, wet ground and clogged tread
		else:
			w.rate = 0.0; w.length = move_toward(w.length, w.reach, dt * 3.5); w.load = 0.0
	if decked > 0: under /= decked
	for w in wheels: if w.climb and w.press > 0.0: _both(w)
	_hang()

func other(w: Wheel) -> Wheel: var i := wheels.find(w); return wheels[i ^ 1]
## A solid axle on two springs. x is how far down this wheel is, y the one at the other end. The springs carry their share by where they are clamped, so pushing one end up presses the other end down.
func _leaf_push(w: Wheel) -> float:
	var o := other(w); var y := o.length if o.grounded else _balance(w.length); var f := spring * (travel - (w.length + y) * 0.5) - tilt_k * (w.length - y) * 0.5; var lean := _both_lean()
	var alone := lerpf(f if not o.grounded else spring * (travel - (w.length + _balance(w.length)) * 0.5) - tilt_k * (w.length - _balance(w.length)) * 0.5, spring * (travel - w.length), clampf(absf(lean) / 0.08, 0.0, 1.0))      # the uphill wheel is in the air or carries nothing: the downhill one holds the body up as firmly as before
	if not o.grounded: return alone
	return lerpf(alone, f - steady_k * lean * (1.0 if wheels.find(w) % 2 == 0 else -1.0), clampf(o.load / (mass * 0.6), 0.0, 1.0))
## The leafs of a pack lie on each other and rub. That takes the wobble out of an axle that leans, and lets a parked truck sit still.
func _rub(w: Wheel) -> float: var o := other(w); return clampf((w.rate - o.rate) * 0.5 * spring * 0.09, -mass * 0.35, mass * 0.35) if o.grounded else 0.0
func _both_lean() -> float: var a := (wheels[0].length - wheels[1].length) * 0.5; var b := (wheels[2].length - wheels[3].length) * 0.5; return signf(a) * minf(absf(a), absf(b)) if a * b > 0.0 else 0.0
## Where the other end comes to rest when nothing holds it up.
func _balance(x: float) -> float: return clampf((2.0 * spring * travel - x * (spring - tilt_k)) / (spring + tilt_k), 0.0, travel * 1.45)
func _reach(w: Wheel) -> float: var o := other(w); return maxf(_balance(o.length), travel) if o.grounded else travel
## How far an axle leans in the frame.
func lean_of(k: int) -> float: return atan2(wheels[k * 2].length - wheels[k * 2 + 1].length, spec.track)
## The axle is one piece: when it leans, its wheels come in a little, and flat springs push it back.
func _hang() -> void:
	for k in 2:
		var l := wheels[k * 2]; var r := wheels[k * 2 + 1]; var a := lean_of(k); var z := Leafs.shift(self, (l.length + r.length) * 0.5); var c := cos(a)
		for w: Wheel in [l, r]: w.hard.x = w.home.x * c; w.back = z
static var _glass: StandardMaterial3D
static func glass() -> StandardMaterial3D:
	if _glass == null: _glass = StandardMaterial3D.new(); _glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _glass.albedo_color = Color(0.62, 0.82, 1.0, 0.13); _glass.roughness = 0.1; _glass.metallic_specular = 0.7; _glass.rim_enabled = true; _glass.rim = 1.0; _glass.rim_tint = 0.2
	return _glass
func see_through(yes: bool) -> void: xray = yes; _see_through()
func _see_through() -> void:
	if body_node: for m in body_node.find_children("*", "MeshInstance3D", true, false): m.material_override = glass() if xray else null

## A tire pressed against something too tall pushes back like a stiff spring.
func _shove(w: Wheel) -> void:
	var deep := w.wall.length(); var n := w.wall / maxf(deep, 0.001); var at := w.wall_at - global_position; var v := linear_velocity + angular_velocity.cross(at - global_basis * center_of_mass)
	if w.wall_on: v -= w.wall_on.speed_at(w.wall_at)
	if w.climb: _climb(w, n, deep, at, v); return
	var f := clampf(spring * 2.0 * deep - v.dot(n) * mass * 2.5, 0.0, mass * 14.0) * (0.45 if w.soft else 1.0)      # rubber gives
	if w.wall_on: f = minf(f, w.wall_on.mass * 25.0); w.wall_on.apply_force(-n * f, w.wall_at - w.wall_on.global_position)
	apply_force(n * f, at)

## Pressed against a log: wood does not give.
func _climb(w: Wheel, n: Vector3, deep: float, at: Vector3, v: Vector3) -> void:
	var f := clampf(mass * (250.0 * maxf(deep - 0.02, 0.0) - 12.0 * v.dot(n)), 0.0, mass * 60.0)
	if w.wall_on: f = minf(f, w.wall_on.mass * 25.0); w.wall_on.apply_force(-n * f, w.wall_at - w.wall_on.global_position)
	apply_force(n * f, at); w.press = f
## The tread holds on to the ground and the log together, each as hard as the wheel presses on it. The more it leans on the log, the more its pull points up: that is how a tire climbs.
func _both(w: Wheel) -> void:
	var n := w.wall.normalized(); var ground := w.load if w.grounded else 0.0; var sum := w.normal * ground + n * w.press; var share := w.press / (w.press + ground); var g: Array = world.obstacles.grip_on("log", w, depth > 0.0, mode == 2, level("tires")) if world else [1.0, 0.0]
	var mu: float = g[0] * (1.0 + 0.13 * level("tires")); w.mu = lerpf(w.mu, mu, share) if ground > 0.0 else mu; w.drag = w.drag if ground > 0.0 else 0.01; w.hit = w.hit.lerp(w.wall_at, share) if ground > 0.0 else w.wall_at
	if share > 0.5: w.on = w.wall_on; w.kind = "log"
	w.grounded = true; w.normal = sum.normalized() if sum.length() > 0.001 else n; w.load = minf(sum.length(), mass * 38.0)

func _tire(w: Wheel, t: float, bt: float, dt: float, b: Basis) -> void:
	var inert := 1.4 * (radius / 0.44) * (radius / 0.44) * (mass / 2100.0) * 1.6
	w.steer = steer_now if w.front else 0.0; w.drive = 0.0
	if not w.grounded:
		w.spin += t * dt / inert
		w.spin = move_toward(w.spin, 0.0, (bt + 25.0) * dt / inert)
		w.spin = clampf(w.spin, -90.0, 90.0); w.hold = Vector2.ZERO; w.slip = absf(w.spin * radius)
		w.angle += w.spin * dt
		return
	var fwd := -b.rotated(b.y, w.steer).z
	fwd = (fwd - w.normal * fwd.dot(w.normal)).normalized()
	var side := fwd.cross(w.normal)
	var rel := w.hit - global_position
	var v := linear_velocity + angular_velocity.cross(rel - global_basis * center_of_mass)
	if w.on: v -= w.on.speed_at(w.hit)
	var vx := v.dot(fwd); var vy := v.dot(side)
	var k := 0.42 * (mass * 0.2) / dt; var firm := 1.0
	if w.on is DownedLog: firm = w.on.give() / (w.on.give() + mass * 0.4); k *= firm      # a light log cannot be gripped harder than it weighs
	var eff := inert + k * radius * radius * dt
	var s := (inert * w.spin + t * dt + k * radius * vx * dt) / eff
	s = move_toward(s, 0.0, bt * dt / eff)
	var f := Vector2(k * (s * radius - vx), -k * vy)
	# standing still: the tread grips one spot instead of creeping downhill
	if absf(s) < 0.02 and v.length() < 0.35:
		w.hold += Vector2(vx, vy) * dt
		f -= w.hold * mass * 22.0 * firm
	else:
		w.hold = Vector2.ZERO
	var limit := w.mu * w.load
	w.slip = absf(s * radius - vx)
	if f.length() > limit:
		var bite := 1.0 - 0.18 * clampf(w.slip / 6.0, 0.0, 1.0)
		f = f.normalized() * limit * bite
		w.hold = w.hold.limit_length(0.02)
		s = w.spin + (t - f.x * radius) * dt / inert
		s = move_toward(s, 0.0, bt * dt / inert)
	w.spin = clampf(s, -110.0, 110.0)
	w.angle += w.spin * dt
	f.x -= clampf(vx, -3.0, 3.0) / 3.0 * w.load * (0.012 + w.drag)
	if w.thick > 0.0: f += Vector2(-clampf(vx / w.yields, -1.0, 1.0) * w.thick, w.pull * clampf(absf(vx), 0.0, 1.0)) * w.load      # plowing through mud
	# at speed the sideways grip pulls a bit higher up, so a hard swerve slides before it rolls. At a crawl nothing changes
	var high := maxf(0.0, (global_basis * center_of_mass - rel).dot(b.y)) * 0.4 * planted() * clampf((linear_velocity.length() - 3.0) / 7.0, 0.0, 1.0)
	w.drive = f.x
	apply_force(fwd * f.x, rel); apply_force(side * f.y, rel + b.y * high)
	if w.on: w.on.apply_force(-(fwd * f.x + side * f.y), w.hit - w.on.global_position)

func winch_attach() -> bool:
	if level("winch") == 0:
		return false
	var from := global_transform * Vector3(0, 0.45, -spec.base * 0.5 - 0.95)
	var p = world.find_anchor(from, -global_basis.z)
	if p == null:
		return false
	winch_point = p; winch_on = true
	return true

func _winch(_dt: float) -> void:
	if roped: world.obstacles.pull(self, _dt); return
	if not winch_on or hook != 0:      # ropes to friends are worked out in crew.gd
		return
	var from := global_transform * Vector3(0, 0.35, -spec.base * 0.5 - 0.7)
	var d := winch_point - from
	if d.length() > 45.0:
		winch_on = false
		return
	if winching and d.length() > 2.5:
		var toward := linear_velocity.dot(d.normalized())
		var pull := clampf((1.3 - toward) * mass * 14.0, 0.0, mass * 11.5)
		apply_force(d.normalized() * pull, from - global_position)

func _process(dt: float) -> void:
	if freeze: _hang()
	for w in wheels:
		# the tire flattens a little under its load, more on an edge
		var flat := clampf(w.load / (mass * 9.81) * (0.17 if w.kind != "" else 0.09), 0.0, 0.15) if w.grounded else 0.0
		w.flat = lerpf(w.flat, flat, 1.0 - exp(-dt * 14.0))
		w.node.position = w.hub() - Vector3.UP * w.flat * radius
		# squashed toward whatever it presses on, bulging out at the sides
		var turn := Basis(Vector3.BACK, lean_of(0 if w.front else 1)) * Basis(Vector3.UP, w.steer); var push: Vector3 = (global_basis * turn).inverse() * w.normal if w.grounded else Vector3.UP; w.lean = lerp_angle(w.lean, clampf(atan2(push.z, push.y), -1.3, 1.3), 1.0 - exp(-dt * 12.0)); var tip := Basis(Vector3.RIGHT, w.lean)
		w.node.basis = turn * tip * Basis.from_scale(Vector3(1.0 + w.flat * 1.1, 1.0 - w.flat, 1.0 + w.flat * 0.25)) * tip.inverse()
		w.node.get_child(0).rotation.x = -w.angle
	for k in axles.size():
		var l := wheels[k * 2].node.position; var r := wheels[k * 2 + 1].node.position
		axles[k].position = (l + r) * 0.5; axles[k].rotation.z = atan2(r.y - l.y, r.x - l.x)
		var pull := 0.0; for w: Wheel in [wheels[k * 2], wheels[k * 2 + 1]]: pull += w.drive * radius
		wrap[k] = lerpf(wrap[k], clampf(pull / (mass * 9.81 * radius) * 0.22, -0.13, 0.13), 1.0 - exp(-dt * 9.0)); axles[k].rotation.x = wrap[k]
	if leafs: leafs.hang()
	if body_node:
		var shake := sin(Time.get_ticks_msec() * 0.06) * 0.0012 * (0.0 if stalled() else 1.0)
		body_node.position.y = shake + spec.get("sits", 0.0)      # `sits` moves only what you see
	for l in lamps:
		l.visible = lights_on and (not l.has_meta("roof") or level("lights") > 0)
