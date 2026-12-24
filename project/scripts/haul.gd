class_name Haul
extends Node3D
## Everything about hauling: our trailer, our second truck that waits where we parked it, friends' trailers and parked trucks,
## the buttons (hitch, ramps, straps, switch trucks) and the messages that keep all PCs agreeing.
## The PC of a trailer's owner moves it and decides who is strapped down. Everyone else just follows that.

const REACH := 25.0             # metres you can be from your parked truck and still switch to it
const SPOTS := [Vector2(-9.5, -6), Vector2(-13.5, -6), Vector2(-17.5, -6), Vector2(-21.5, -6), Vector2(-9.5, 14), Vector2(-13.5, 14)]      # trailers at camp, metres from its middle
const BAYS := [Vector2(7, 15), Vector2(11, 15), Vector2(3, 17), Vector2(-1, 17), Vector2(15, 17), Vector2(-5, 17)]      # parked trucks at camp
var main
var net: Net
var mine: Trailer = null        # null until bought
var parked: Truck = null        # our second truck, waiting where we left it
var leave_it := false           # garage switch: leave this truck outside when picking another
var rigs := {}                  # player -> {d: what they told us, trailer, truck, ms, f, flags}
var refused := {}               # player -> the strap down number we got out of, so late news cannot grab us again
var _apart := {}
var _still := 0.0               # how long we have been standing
var _held := 0.0                # controller: how long D-pad right has been down
var _next_hit := 0
var _told := {}
var _me := 1                    # our player number; still good for tidying up after the connection is gone
var _leaving := false
var seat: Trailer = null        # the trailer we are sitting on, driving it
var gas := 0.0                  # our foot while we sit there, for the sound
var _asked := 0                 # when we asked a friend for their seat
var _heard := 0                 # when the friend in our seat last said something
var _say_in := 0.0

# ---------- buying, saving, loading
func load_rig() -> void:
	seat = null
	if mine: mine.free(); mine = null
	if parked: parked.free(); parked = null
	_apart.clear(); leave_it = false; _thaw(main.truck)
	var p = main.save.get("parked"); var t = main.save.get("trailer")
	if p is Dictionary and Truck.TRUCKS.has(str(p.get("truck", ""))) and str(p.truck) != main.save.truck:
		parked = _new_truck(str(p.truck), clampf(float(p.get("damage", 0.0)), 0.0, 1.0)); _to_bay(parked)
	if t is Dictionary and t.get("own", false):
		_make_mine(Trailer.known(t.get("kind", "")))
		if not mine.id in owned(): main.save.trailers.append(mine.id)
		mine.fuel = clampf(float(t.get("fuel", mine.spec.stock_fuel)), 0.0, mine.spec.stock_fuel); mine.kits = clampi(int(t.get("kits", mine.spec.stock_kits)), 0, mine.spec.stock_kits)
		if t.get("hitched", false): mine.follow(main.truck)
		if parked and t.get("loaded", false) and good_spot(t.get("spot")): _strap(mine, -1, to_spot(t.spot))
	tell()
func keep(save: Dictionary) -> void:
	save.parked = {"truck": parked.id, "damage": parked.damage} if parked else {}
	save.trailer = {}
	if parked: save.fuel[parked.id] = parked.fuel
	if mine: save.trailer = {"own": true, "kind": mine.id, "hitched": mine.tow == main.truck, "loaded": mine.load == -1, "spot": from_spot(mine.off), "fuel": mine.fuel, "kits": mine.kits}
## Trailers bought so far. They stay ours for good; one of them is outside at a time.
func owned() -> Array: return main.save.trailers
func buy(kind := "") -> void:
	var id := Trailer.known(kind)
	if id in owned() or int(main.save.money) < price(id) or not may_change(): return
	main.save.money -= price(id); main.save.trailers.append(id); bring_out(id); main.hud.toast("You own " + the(mine), "It is left of the garage. Back up to it to hitch it", 6.0)
## Not while something or somebody is on it.
func may_change() -> bool: return mine == null or mine.load == 0 and mine.extra <= 0.0 and mine.driver == 0
func bring_out(id: String) -> void:
	if not id in owned() or not may_change(): return
	if mine: 
		if mine.id == id: bring_back(); return
		if mine.tow: mine.unhitch()
		mine.free(); mine = null
	_make_mine(id); tell()
func buy_for_test() -> void: main.save.money += price(); buy()
## Without a name: the first in the list.
func the(tr: Trailer) -> String: return tr.spec.name if tr.spec.name.begins_with("The ") else "the " + tr.spec.name.left(1).to_lower() + tr.spec.name.substr(1) if tr.spec.name.contains(" t") else "the " + tr.spec.name
func price(id := "") -> int: return Trailer.TRAILERS[Trailer.known(id)].price
func bring_back() -> void:
	if mine.tow: mine.unhitch()
	_to_camp(mine); tell()
func _make_mine(id: String) -> void: mine = Trailer.new(); mine.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(mine); mine.setup(main, id); _to_camp(mine)
func _new_truck(id: String, dmg: float) -> Truck:
	var t := Truck.new(); t.process_mode = Node.PROCESS_MODE_PAUSABLE; main.add_child(t); t.setup(main, id, main.upgrades(id), main.PAINTS[main.paint_of(id)], dmg); t.fuel = clampf(float(main.save.fuel.get(id, 1.0)), 0.0, 1.0); t.handbrake = true; return t
func _free_spot(list: Array, room: float, me_: Node3D) -> Vector2:
	var there: Array = [mine, parked, main.truck] + net.ghosts.values()
	for r in rigs.values(): there.append_array([r.trailer, r.truck])
	var camp := Vector2(main.world.data.camp[0], main.world.data.camp[2]); list = list.map(func(q): return q + camp)
	for s: Vector2 in list:
		if there.all(func(o): return o == null or o == me_ or not o.visible or Vector2(o.global_position.x, o.global_position.z).distance_to(s) > room): return s
	return list[0]
func _to_camp(tr: Trailer) -> void: var s := _free_spot(SPOTS, 3.4, tr); tr.put_on_ground(s.x, s.y, PI)
func _to_bay(t: Truck) -> void: var s := _free_spot(BAYS, 3.4, t); t.place(Vector3(s.x, main.world.height(s.x, s.y) + 0.8, s.y), PI)

# ---------- two trucks
## The garage hands us another truck. The old one stays outside if the player asked for that.
func pick(id: String) -> void:
	if parked and parked.id == id: put_away()
	if not leave_it or parked: return
	leave_it = false; var old: Truck = main.truck; var fresh := _new_truck(id, 0.0); main.truck = fresh; parked = old; _swap_ears(old, fresh)
	_idle(old); var c: Array = main.world.data.camp
	if not old.freeze and Vector2(old.global_position.x - c[0], old.global_position.z - c[2]).length() < 9.0:      # not in the way of the new one
		if mine and mine.tow == old: old.place(Vector3(c[0] - 9.5, main.world.height(c[0] - 9.5, c[2] + 3.0) + 0.8, c[2] + 3.0), PI)
		else: _to_bay(old)
	if mine and mine.load == -2: mine.load = -1
func put_away() -> void:
	if mine and mine.tow == parked: mine.unhitch()
	if mine and mine.load == -1: _release(mine)
	main.save.fuel[parked.id] = parked.fuel; parked.free(); parked = null; tell()
func _idle(t: Truck) -> void: t.throttle = 0.0; t.brake = 0.0; t.steer_in = 0.0; t.handbrake = true; t.winching = false; t.winch_on = false; t.hook = 0
func _swap_ears(old: Truck, now: Truck) -> void:
	if old.crashed.is_connected(main._on_crash): old.crashed.disconnect(main._on_crash)
	if not now.crashed.is_connected(main._on_crash): now.crashed.connect(main._on_crash)
func can_swap() -> bool: return parked != null and not net.held() and held_by(main.truck) in [null, mine] and parked.global_position.distance_to(main.truck.global_position) < REACH
## Step out of this truck and into the one that is parked close by.
func swap() -> void:
	if parked == null: _say("No second truck", "In the garage, leave this truck outside and pick another"); return
	if riding() and held_by(main.truck) != mine: _say("Take the straps off first", ""); return
	if not can_swap(): _say("Too far from your other truck", "Get within %d m of it" % int(REACH)); return
	if main.truck.linear_velocity.length() > 1.0 and not main.truck.freeze: _say("Stop first", ""); return
	var old: Truck = main.truck; var now := parked; net.crew.let_go(old); _idle(old); now.handbrake = false
	main.truck = now; parked = old; _swap_ears(old, now); main.save.truck = now.id; main.trail_hurt += now.damage - old.damage
	if mine and mine.load < 0: mine.load = -1 if mine.load == -2 else -2
	main.snd.click.play(); _say("Driving the " + now.spec.name, "The %s waits here" % old.spec.name); net.push_info(); tell(); _still = 0.0

# ---------- who is on what
func trailers() -> Array:
	var out := [mine] if mine else []
	for r in rigs.values():
		if r.trailer and r.trailer.visible: out.append(r.trailer)
	return out
## The truck strapped to a trailer, or null.
func rider(tr: Trailer) -> Truck:
	if tr.load <= Jobs.VIC: return main.jobs.victims.get(tr.load)      # a stranded truck
	match tr.load:
		0: return null
		-1: return parked if tr == mine else rigs[tr.owner_id].truck
		-2: return main.truck if tr == mine else net.ghosts.get(tr.owner_id)
	if tr.load == _me: return main.truck if refused.get(tr.owner_id, -1) != tr.serial else null
	return net.ghosts.get(tr.load)
func held_by(t: Truck) -> Trailer:
	for tr in trailers():
		if rider(tr) == t: return tr
	return null
func riding() -> bool: return held_by(main.truck) != null
## The trailer a truck has wheels on, and how many.
func on_deck(t: Truck) -> Array:
	for tr in trailers():
		var inv: Transform3D = tr.global_transform.affine_inverse(); var n := 0; var ramp := false
		if t.global_basis.y.dot(tr.global_basis.y) < 0.7: continue
		for w in t.wheels:
			var p := inv * (t.global_transform * (w.hard - Vector3.UP * (w.length + t.radius)))
			if absf(p.x) < tr.wide + 0.05 and absf(p.z) < tr.long and p.y > 0.05 and p.y < 0.6: n += 1
			elif tr.ramp > 0.9 and absf(p.x) < tr.wide + 0.05 and p.z >= tr.long and p.z < tr.long + tr.ramp_long and p.y > -0.7 and p.y < 0.5: ramp = true
		if n > 0 or ramp: return [tr, n, ramp]
	return [null, 0, false]
func _speed(t: Truck, tr: Trailer) -> float: return ((t.last_vel if t.freeze else t.linear_velocity) - tr.speed_at(t.global_position)).length()
## A truck standing still on this trailer with all four wheels: its load number, or 0.
func loose(tr: Trailer) -> int:
	if tr == null or tr.load != 0 or tr.extra > 0.0: return 0
	var all := {-2: main.truck, -1: parked} if tr == mine else {net.me(): main.truck}
	if tr == mine:
		for id in net.ghosts: all[id] = net.ghosts[id]
	for k in all:
		var t: Truck = all[k]
		if t and t.visible and t != tr.tow: var o := on_deck(t); if o[0] == tr and o[1] == 4 and _speed(t, tr) < 0.6: return k
	return 0
func name_of(tr: Trailer, k: int) -> String:
	if k <= Jobs.VIC: return net.who(k)
	if k == -1: return "the " + parked.spec.name if parked and tr == mine else "the truck"
	return "your truck" if k == -2 or k == _me and tr != mine else net.who(k)

# ---------- a seat on the trailer
## Where the seat of this trailer is, in the world.
func seat_at(tr: Trailer) -> Vector3: return tr.global_transform * tr.spec.seat
## A trailer next to us with an empty seat, or null.
func near_seat() -> Trailer:
	var t: Truck = main.truck
	if seat or t.freeze or t.linear_velocity.length() > 0.6 or Crew.rolled(t): return null
	for tr: Trailer in trailers(): if tr.spec.has_seat and tr.driver == 0 and tr.load == 0 and not tr.rolled() and seat_at(tr).distance_to(t.global_position) < 8.0 and tr.speed_at(tr.global_position).length() < 0.6: return tr
	return null
## The E button. True when it was used up here.
func sit_key() -> bool:
	if seat:
		if seat.speed_at(seat.global_position).length() > 1.0: _say("Stop first", "Then get off")
		else: stand()
		return true
	var tr := near_seat()
	if tr == null: return false
	if main.trail >= 0 or net.in_run(): _say("Not during a trail", "Finish it, or leave it first"); return true
	if tr == mine and mine.tow == main.truck: _say("Your truck is pulling it", "Unhitch it to drive it by itself. A friend can sit here while you pull"); return true
	if tr == mine: mine.driver = net.me(); _take(mine); tell()
	else: _asked = Time.get_ticks_msec(); _ask.rpc_id(tr.owner_id, "sit", 1)
	return true
func _take(tr: Trailer) -> void:
	_asked = 0; seat = tr; _idle(main.truck); net.crew.let_go(main.truck); main.cam_yaw = 0.0; main.snd.click.play()
	_say("You are on " + the(tr), "You steer the back end. Gas helps push" if tr.tow else "Drive it like a truck. It turns on a dime")
## Get off. If the truck was left behind, it is brought along.
func stand(bring := true) -> void:
	if seat == null: return
	var tr := seat; seat = null
	if tr == mine: mine.driver = 0; mine.drv = Vector2.ZERO; tell()
	elif net.on and net.players.has(tr.owner_id): _ask.rpc_id(tr.owner_id, "sit", 0)
	var t: Truck = main.truck; t.handbrake = false
	if not bring or t.global_position.distance_to(tr.global_position) < 22.0: return
	for r in [5.5, 7.5, 10.0]:      # a clear spot next to it
		for a in 8:
			var d := Vector3(r, 0, 0).rotated(Vector3.UP, a * TAU / 8.0 + tr.global_rotation.y); var p: Vector3 = main.jobs.ground.on(tr.global_position.x + d.x, tr.global_position.z + d.z)
			if absf(p.y - tr.global_position.y) < 2.0 and main.jobs.ground.clear(p, 2.6): t.place(p + Vector3.UP * 0.9, tr.global_rotation.y, main.world.normal(p.x, p.z)); _say("Your truck was brought along"); return
	var q := tr.global_position + tr.global_basis.z * 8.0; t.place(Vector3(q.x, main.world.height(q.x, q.z) + 1.0, q.z), tr.global_rotation.y, main.world.normal(q.x, q.z)); _say("Your truck was brought along")
func _lose_seat(tr: Trailer) -> void:
	if seat == tr: seat = null; main.truck.handbrake = false; stand(false)
## Steering and gas while we sit there. Called instead of driving the truck.
func drive(steer_: float, gas_: float) -> void:
	var d := Vector2(steer_, gas_); gas = gas_
	if seat == mine: mine.drv = d
	elif net.on and net.players.has(seat.owner_id):
		if Time.get_ticks_msec() > _next_drive: _next_drive = Time.get_ticks_msec() + 45; _drive.rpc_id(seat.owner_id, d)
var _next_drive := 0
@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _drive(d: Vector2) -> void:
	if mine and mine.driver == multiplayer.get_remote_sender_id() and mine.driver != 0 and d.is_finite(): mine.drv = d.clamp(-Vector2.ONE, Vector2.ONE); _heard = Time.get_ticks_msec()
func _seat_step(_dt: float) -> void:
	if _asked > 0 and Time.get_ticks_msec() > _asked + 3000: _asked = 0
	if seat == mine and mine and seat: mine.driver = net.me()
	elif mine and mine.driver != 0:
		if not main.bot.active and (not net.on or not net.players.has(mine.driver)): mine.driver = 0; mine.drv = Vector2.ZERO; tell()
		elif Time.get_ticks_msec() > _heard + 600: mine.drv = Vector2.ZERO      # lost them for a moment: roll on without gas
	if seat: main.truck.handbrake = true; main.truck.throttle = 0.0; main.truck.brake = 0.0; main.truck.steer_in = 0.0
## What the player is in charge of now: their truck, or the trailer they sit on.
func focus() -> Node3D: return seat if seat else main.truck
func show_velocity() -> Vector3: return seat.speed_at(seat.global_position) if seat else main.truck.linear_velocity
func show_speed() -> float: return -seat.global_basis.z.dot(seat.speed_at(seat.global_position)) if seat else main.truck.speed()

# ---------- supplies for the group
## The service trailer next to us that has some of this left, or null.
func depot(what: String) -> Trailer:
	for tr: Trailer in trailers():
		if (tr.kits > 0 if what == "kits" else tr.fuel > 0.05) and tr.global_position.distance_to(main.truck.global_position) < 9.0 and not tr.rolled(): return tr
	return null
func use(tr: Trailer, what: String) -> void:
	if tr != mine: _ask.rpc_id(tr.owner_id, what, 0); return
	if what == "kits": mine.kits = maxi(mine.kits - 1, 0)
	else: mine.fuel = maxf(mine.fuel - Upkeep.CAN, 0.0)
	tell()

# ---------- straps
static func good_spot(a) -> bool:
	if not (a is Array or a is PackedFloat32Array) or a.size() != 7: return false
	for x in a:
		if not (x is float or x is int) or not is_finite(x): return false
	return absf(a[0]) < 1.5 and a[1] > -0.5 and a[1] < 3.0 and absf(a[2]) < 3.5 and Quaternion(a[3], a[4], a[5], a[6]).length() > 0.5
static func to_spot(a) -> Transform3D: return Transform3D(Basis(Quaternion(a[3], a[4], a[5], a[6]).normalized()), Vector3(a[0], a[1], a[2]))
static func from_spot(x: Transform3D) -> Array: var q := x.basis.get_rotation_quaternion(); return [x.origin.x, x.origin.y, x.origin.z, q.x, q.y, q.z, q.w]
func _strap(tr: Trailer, k: int, at: Transform3D) -> void:
	tr.load = k; tr.off = at.orthonormalized(); tr.serial += 1; _dress(tr)
func _release(tr: Trailer) -> void: tr.load = 0; tr.serial += 1; _dress(tr)
## Weight, straps and a smooth start for whatever is strapped on now.
func _dress(tr: Trailer) -> void:
	var t := rider(tr)
	if tr == mine: tr.weigh(t)
	if t: tr.from = tr.global_transform.affine_inverse() * t.global_transform; tr.ease_in = 0.0
	if t and not t is Victim and tr.from.origin.distance_to(tr.off.origin) > 1.5: tr.ease_in = 1.0
	if t: for w in t.wheels: w.length = clampf(w.length, 0.0, t.travel)
	tr.show_straps(null if t is Victim else t); tr.set_meta("dressed", t.body_node.get_instance_id() if t else 0)
	if t == main.truck: net.crew.let_go(t); main.truck.winch_on = false
## Owner only: strap down what is standing there, or let it go.
func _owner_straps(asked_by := 0) -> void:
	if mine.load == 0 and asked_by == 0 and loose(mine) == 0 and _to_board(): _board_victim(_to_board()); return
	if mine.load != 0:
		if mine.linear_velocity.length() > 1.5: _say("Stop first", "Then let the truck go"); return
		if mine.load <= Jobs.VIC and rider(mine):      # it has to go down the ramps
			if not mine.ramps_down: _say("Lower the ramps first", ""); return
			if mine.ease_in >= 1.0: _roll_off(rider(mine))
			return
		var who := name_of(mine, mine.load); _release(mine); tell(); main.snd.click.play(); _say("Straps off", who.left(1).to_upper() + who.substr(1) + " can roll off now"); return
	var k := loose(mine)
	if k == 0 or asked_by != 0 and k != asked_by: _say("Nothing to strap down", "All four wheels on the deck, and standing still"); return
	if k > 0 and rigs.has(k) and rigs[k].d.tow == 1: _say("%s has a trailer hitched" % net.who(k), "It has to come off first"); return
	var t: Truck = main.truck if k == -2 else parked if k == -1 else net.ghosts[k]
	_strap(mine, k, mine.global_transform.affine_inverse() * t.global_transform); tell(); main.snd.click.play(); var nm := name_of(mine, k); _say("Strapped down", nm.left(1).to_upper() + nm.substr(1) + " is not going anywhere")
## A truck was just put somewhere else (R, camp, checkpoint, garage): straps come off it, and a hitched trailer comes along.
func placed(t: Truck) -> void:
	if seat and t == main.truck: stand(false)
	var tr := held_by(t)
	if tr == mine and tr: _release(mine); tell()
	elif tr: refused[tr.owner_id] = tr.serial; tr.show_straps(null); _ask.rpc_id(tr.owner_id, "off", tr.serial)
	if t == main.truck or t == parked: _thaw(t)
	if mine and mine.tow == t:
		var c := mine.global_position; var way := Vector3.ZERO; var b := mine.global_basis.z
		if not mine.rolled() and c.distance_to(t.global_position) < 12.0 and b.dot(t.global_basis.z) > 0.5: way = b      # righted on the spot: the trailer stays where it was pointing
		mine.follow(t, way)
func _thaw(t: Truck, v := Vector3.ZERO) -> void:
	if not t.freeze: return
	t.freeze = false; t.collision_layer = 2; t.collision_mask = 1 | 2 | 8; t.linear_velocity = v; t.angular_velocity = Vector3.ZERO; t.last_vel = v; t.settle = 1.0
	for w in t.wheels: w.spin = 0.0; w.hold = Vector2.ZERO
## Strapped trucks go exactly where their trailer goes, on every PC.
func _carry(dt: float) -> void:
	var held := {}
	for tr: Trailer in trailers():
		var t := rider(tr)
		if tr.get_meta("dressed", 0) != (t.body_node.get_instance_id() if t else 0): _dress(tr)      # they left, or came back with a different truck
		if t == null: continue
		held[t] = tr; tr.ease_in = minf(tr.ease_in + dt * (2.5 if not t is Victim else 0.18), 1.0)
		if t is Victim: _carry_victim(tr, t); continue
		if t == main.truck or t == parked:
			if not t.freeze: t.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; t.freeze = true; t.collision_layer = 0; t.collision_mask = 0
			t.winch_on = false; t.hook = 0; t.rpm = move_toward(t.rpm, 800.0, dt * 2000.0); t.steer_now = move_toward(t.steer_now, 0.0, dt)
			for w in t.wheels: w.steer = t.steer_now if w.front else 0.0; w.slip = 0.0
		var k := smoothstep(0.0, 1.0, tr.ease_in); var at := tr.off if k >= 1.0 else tr.from.interpolate_with(tr.off, k)
		t.global_transform = tr.global_transform * at; t.last_vel = tr.speed_at(t.global_position); t.turn = tr.turn if tr.ghost else tr.angular_velocity; t.visible = true
	for t: Truck in [main.truck, parked]:
		if t and t.freeze and not held.has(t): _thaw(t)
	for v: Victim in main.jobs.victims.values():
		if v.riding and not held.has(v): v.riding = false; v.freeze = not v.ours; if v.ours: _thaw(v)
## A hand winch pulls a stranded truck up the ramps, and lets it roll down again when it is home.
func _carry_victim(tr: Trailer, v: Victim) -> void:
	if not v.freeze: v.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; v.freeze = true
	v.riding = true; v.collision_layer = 0; v.collision_mask = 0; v.steer_now = 0.0; for w in v.wheels: w.steer = 0.0; w.slip = 0.0
	var k: float = 1.0 - tr.ease_in if tr.rolling_off else tr.ease_in; v.global_transform = tr.global_transform * (v.climb(tr, k) if k < 1.0 else tr.off); v.last_vel = tr.speed_at(v.global_position); v.turn = tr.turn if tr.ghost else tr.angular_velocity
	if k >= 1.0 and tr.straps == null: tr.show_straps(v)
	elif k < 1.0 and tr.straps: tr.show_straps(null)
	if tr != mine: return
	var j: Dictionary = main.jobs.job(v.job_id)
	if not tr.rolling_off and k >= 1.0 and mine.ramps_down and (j.is_empty() or j.done): _roll_off(v)
	elif tr.rolling_off and k <= 0.31: v.settle = 1.0; tr.rolling_off = false; _release(mine); tell()
func _roll_off(_v: Victim) -> void: mine.rolling_off = true; mine.ease_in = 0.0; mine.serial += 1; tell(); main.snd.click.play()
## The stranded truck our trailer's winch can reach now, or null.
func _to_board() -> Victim:
	if mine == null or mine.load != 0 or mine.extra > 0.0 or not mine.ramps_down: return null
	for v: Victim in main.jobs.victims.values(): if not v.riding and v.reachable(mine): return v
	return null
func _board_victim(v: Victim) -> void:
	for t in [main.truck] + net.ghosts.values(): if t.hook == v.vic and t == main.truck: net.crew.let_go(t)
	mine.rolling_off = false; _strap(mine, v.vic, v.seat(mine)); tell(); main.snd.click.play(); _say("Winching it aboard", "It gets strapped down by itself")
## A stranded truck was taken out of the world.
func lost(vic: int) -> void:
	if mine and mine.load == vic: _release(mine); tell()
	if main.truck.hook == vic: net.crew.let_go(main.truck)
# for cargo that needs a trailer
func trailer_of(pid: int) -> Trailer: return mine if pid == net.me() else rigs[pid].trailer if rigs.has(pid) else null
func has_trailer(pid: int) -> bool: return trailer_of(pid) != null
## May this cargo go on that trailer? Things too big for a truck fit every open deck that is long enough. The rest goes by its trailer.json.
func takes(tr: Trailer, c: Dictionary) -> bool:
	if c.size.z > tr.spec.bed[1] + 0.5 or c.size.x > tr.wide * 2.0 + 0.1: return false
	return tr.spec.any or c.id in tr.spec.carries or c.trailer and tr.spec.ramps
## The trailer a load would go on, or null for the truck itself.
func onto(pid: int, c: Dictionary) -> Trailer: var tr := empty_trailer(pid); return tr if tr and takes(tr, c) else null
func can_take(pid: int, c: Dictionary) -> bool: var tr := trailer_of(pid); return tr != null and takes(tr, c)
func empty_trailer(pid: int) -> Trailer:
	var tr := trailer_of(pid); return tr if tr and tr.load == 0 and (tr.tow == main.truck if tr == mine else rigs[pid].d.tow == 1) else null

# ---------- buttons
func _say(a: String, b := "") -> void: main.hud.toast(a, b)
## The trailer whose back end we are standing behind, or whose deck we are on.
func _near_tail(t: Truck) -> Trailer:
	var on = on_deck(t)[0]
	if on: return on
	for tr: Trailer in trailers():
		var p := tr.global_transform.affine_inverse() * t.global_position
		if p.z > tr.long and p.z < 14.0 and absf(p.x) < 5.0 and tr.tow != t: return tr
	return null
func _can_hitch(t: Truck) -> bool:
	if mine == null or mine.tow or t.freeze or on_deck(t)[0] or mine.rolled() or Crew.rolled(t): return false
	var d := t.global_transform * Trailer.ball(t) - mine.global_transform * mine.coupler
	return Vector2(d.x, d.z).length() < 1.1 and absf(d.y) < 0.9 and t.global_basis.z.dot(mine.global_basis.z) > 0.25 and t.linear_velocity.length() < 2.5
func press(k: Key) -> void:
	match k:
		KEY_G: _hitch_key()
		KEY_J: _ramp_key()
		KEY_K: _strap_key()
		KEY_N: swap()
		KEY_LAUNCH0:      # D-pad right: a tap does whatever fits where we are. Holding it unhitches, or switches trucks
			if _long() != KEY_NONE: _held = 0.001
			else: press(_short())
func _short() -> Key:
	var t: Truck = main.truck
	if mine and mine.tow == t: return KEY_K if loose(mine) != 0 or _to_board() else KEY_J if mine.spec.ramps else KEY_NONE
	if _can_hitch(t) or mine and mine.rolled() and mine.tow == null: return KEY_G
	return KEY_K if riding() or on_deck(t)[1] == 4 else KEY_J
## With the ramps down somebody is loading, so switching trucks is more useful than unhitching.
func _long() -> Key:
	if mine and mine.tow == main.truck and not (mine.ramps_down and can_swap()): return KEY_G
	return KEY_N if can_swap() else KEY_NONE
func _hitch_key() -> void:
	var t: Truck = main.truck
	if mine and mine.tow == t:
		if mine.linear_velocity.length() > 1.0: _say("Stop first", "Then unhitch"); return
		mine.unhitch(); main.snd.click.play(); _say("Trailer unhitched", "It stands on its jack"); tell()
	elif _can_hitch(t): mine.hitch(t); main.snd.click.play(); _say("Trailer hitched", "Take wide turns"); tell(); _still = 0.0
	elif mine and mine.rolled() and mine.tow == null and mine.global_position.distance_to(t.global_position) < 12.0:
		mine.put_on_ground(mine.global_position.x, mine.global_position.z, atan2(mine.global_basis.z.x, mine.global_basis.z.z)); main.snd.click.play(); _say("Trailer back on its wheels")
	elif mine == null: _say("No trailer yet", "Buy one in the garage")
	elif mine.tow: _say("Your other truck has the trailer", "")
	else: _say("Too far from the trailer", "Back up until your bumper is at its front end")
func _ramp_key() -> void:
	var t: Truck = main.truck; var tr: Trailer = mine if mine and mine.tow == t else _near_tail(t)
	if tr == null: _say("No trailer here", "Drive up behind one, or hitch yours"); return
	if not tr.spec.ramps: _say("This trailer has no ramps", ""); return
	if tr != mine: _ask.rpc_id(tr.owner_id, "ramps", int(not tr.ramps_down)); main.snd.click.play(); return
	_ramps(not mine.ramps_down)
func _ramps(down: bool) -> void:
	if down == mine.ramps_down: return
	if down and mine.linear_velocity.length() > 1.0: _say("Stop first", "Then lower the ramps"); return
	if not down:
		for t in [main.truck, parked] + net.ghosts.values():
			if t and on_deck(t)[0] == mine and on_deck(t)[2]: _say("A truck is on the ramps", ""); return
	mine.lower(down); main.snd.click.play(); _say("Ramps down" if down else "Ramps up", ""); tell()
func _strap_key() -> void:
	var t: Truck = main.truck; var on := held_by(t); var tr: Trailer = on if on else on_deck(t)[0]
	if tr == null and mine and (mine.tow == t or mine.global_position.distance_to(t.global_position) < 15.0): tr = mine
	if tr == null: _say("No trailer here", ""); return
	if tr == mine: _owner_straps(); return
	if on == null and loose(tr) == 0: _say("Not ready to strap down", "All four wheels on the deck, and standing still"); return
	_ask.rpc_id(tr.owner_id, "straps", tr.serial); main.snd.click.play()
## While on the ramps or the deck, and not steering, the truck lines itself up with the trailer.
func guide(steer: float) -> float:
	if absf(steer) > 0.08 or (mine == null and rigs.is_empty()): return steer
	var t: Truck = main.truck
	if t.freeze or absf(t.throttle - t.brake) < 0.03: return steer
	for tr: Trailer in trailers():
		if tr == mine and tr.tow == t: continue
		var x := tr.global_transform.affine_inverse() * t.global_transform; var nose := -x.basis.z; var toward := signf(nose.z)      # -1 facing the front, 1 facing the back
		if absf(x.origin.x) > 1.0 or x.origin.z < -2.0 or x.origin.z > 7.5 or x.origin.y < -0.8 or absf(nose.z) < 0.9 or tr.ramp < 0.9: continue
		var go := -1.0 if t.reverse else 1.0; var yaw := atan2(nose.x * -toward, absf(nose.z)); var side := x.origin.x * -toward      # both seen as if driving on forward
		return clampf(side * 0.9 + yaw * 2.2 * go, -0.7, 0.7)
	return steer
## The hint at the bottom of the screen.
func _hint() -> String:
	if seat: return "%s to get off" % main.say("E", "B") if seat.linear_velocity.length() < 0.6 and (seat.last_vel.length() < 0.6) else ""
	var t: Truck = main.truck; var h := func(k: String, b := "D-pad right") -> String: return main.say(k, b)
	var tr := held_by(t); var other: String = parked.spec.name if parked else ""; var swap_: String = "%s to drive the %s" % [h.call("N", "hold D-pad right"), other] if can_swap() else ""
	if tr == mine and tr: return "Strapped down. %s to let go%s" % [h.call("K"), ", " + swap_ if swap_ != "" else ""]
	if tr: return "Strapped on %s's trailer. %s to let go" % [net.who(tr.owner_id), h.call("K")]
	var on := on_deck(t)
	if on[0]:
		if loose(on[0]) != 0: return "Press %s to strap the truck down" % h.call("K")
		return "Get all four wheels on the deck, then stop" if on[1] < 4 or _still < 0.2 else ""
	if mine and mine.tow == t:
		var k := loose(mine)
		if k != 0: return "Press %s to strap down %s" % [h.call("K"), name_of(mine, k)]
		if _to_board(): return "Press %s to winch %s aboard" % [h.call("K"), name_of(mine, _to_board().vic)]
		if mine.ramps_down: return "Ramps are down. Press %s to raise them%s" % [h.call("J"), ", " + swap_ if swap_ != "" and mine.load == 0 else ""]
		if not mine.spec.ramps: return ("Hold D-pad right to unhitch" if main.using_pad else "Press G to unhitch") if _still > 0.5 and _still < 7.0 else ""
		if _still > 0.5 and _still < 7.0: return "D-pad right for the ramps. Hold it to unhitch" if main.using_pad else "Press J for the ramps, G to unhitch"
		return ""
	if _can_hitch(t): return "Press %s to hitch the trailer" % h.call("G")
	if mine and mine.tow == null and mine.rolled() and mine.global_position.distance_to(t.global_position) < 12.0: return "Press %s to put the trailer back on its wheels" % h.call("G")
	if _still > 0.3 and near_seat(): return "Press %s to sit on %s" % [main.say("E", "B"), the(mine) if near_seat() == mine else net.who(near_seat().owner_id) + "'s trailer"]
	var tail := _near_tail(t)
	if tail and tail.spec.ramps and t.linear_velocity.length() < 4.0: return "Drive up the ramps, or press %s to raise them" % h.call("J") if tail.ramps_down else "Press %s to lower the ramps" % h.call("J")
	if swap_ != "" and _still > 0.5 and _still < 7.0: return swap_.left(1).to_upper() + swap_.substr(1) if main.using_pad else "Press " + swap_
	return ""
func _process(dt: float) -> void:
	if main.state != "play": return
	_still = _still + dt if main.truck.linear_velocity.length() < 0.6 or main.truck.freeze else 0.0
	if _held > 0.0:
		_held += dt
		if _held > 0.55: _held = 0.0; press(_long())
		elif not main.held(JOY_BUTTON_DPAD_RIGHT):
			_held = 0.0; press(_short())
	if not main.menu.is_open(): var s := _hint(); if s != "": main.hud.hint = s
	if mine and mine.global_position.y < -20.0: bring_back()
	if mine and mine.spec.stock_kits > 0 and (mine.fuel < mine.spec.stock_fuel or mine.kits < mine.spec.stock_kits) and Vector2(mine.global_position.x - main.world.data.camp[0], mine.global_position.z - main.world.data.camp[2]).length() < 24.0:
		mine.fuel = mine.spec.stock_fuel; mine.kits = mine.spec.stock_kits; tell(); _say("Service trailer restocked", "Fuel and parts from the camp")

# ---------- every step
func _physics_process(dt: float) -> void:
	if net.on: _me = net.me()
	_seat_step(dt)
	for id in rigs: _slide(id, dt)
	_carry(dt)
	if mine and net.on:      # friends standing on our deck push down on it, straps or not
		for id in net.ghosts:
			var g: Truck = net.ghosts[id]; var o := on_deck(g)
			if g.visible and o[0] == mine and mine.load != id and o[1] > 0: mine.apply_force(Vector3.DOWN * g.mass * 9.81 * o[1] / 4.0, g.global_transform * g.center_of_mass - g.global_basis.y * 0.6 - mine.global_position)
	if net.on: _bumps()
## Trailers and parked trucks bump like trucks do in crew.gd: each PC pushes only its own.
func _bumps() -> void:
	var ours := []; var theirs := []
	for o in [main.truck, parked, mine]:
		if o and not o.freeze: ours.append(o)
	for id in rigs: theirs.append_array([rigs[id].trailer, rigs[id].truck])
	for v in main.jobs.victims.values(): if not v.ours and not v.riding: theirs.append(v)
	for a in ours:
		for b in theirs + (net.ghosts.values() if a != main.truck else []):
			if b == null or not b.visible or mine and a == mine and rider(mine) == b: continue
			var key := "%d %d" % [a.get_instance_id(), b.get_instance_id()]
			if a.global_position.distance_squared_to(b.global_position) > 110.0: _apart[key] = true; continue
			var hits := []
			for x in _boxes(a):
				for y in _boxes(b): var o := Crew.overlap(a.global_transform, x, b.global_transform, y); if o.size() > 0: hits.append(o)
			if hits.is_empty(): _apart[key] = true; continue
			if not _apart.get(key, false): continue      # put down on top of each other: let them drive apart first
			var m: float = a.mass * b.mass / (a.mass + b.mass); var hardest := 0.0
			for o in hits:
				var n: Vector3 = o[0]; var at: Vector3 = o[2]; var rel := _speed_at(a, at) - _speed_at(b, at); var closing := -rel.dot(n); var f := clampf(m * (110.0 * minf(o[1], 0.6) + 20.0 * closing), 0.0, m * 200.0) / hits.size()
				a.apply_force(n * f - (rel + n * closing).limit_length(1.0) * f * 0.35, at - a.global_position); hardest = maxf(hardest, closing)
			if a == main.truck and hardest > 1.2 and Time.get_ticks_msec() > _next_hit: _next_hit = Time.get_ticks_msec() + 700; a.hurt(maxf(hardest - 3.0, 0.0) * 0.025); a.crashed.emit(hardest)
func _boxes(o) -> Array: return o.boxes() if o is Trailer else Crew.boxes(o)
func _speed_at(o, p: Vector3) -> Vector3: return o.speed_at(p) if o is Trailer else Crew.speed_at(o, p)
## How far the camera moves back so a trailer does not fill the screen.
func cam_back() -> float: return 0.0 if mine == null or mine.tow != main.truck else 6.5 if mine.load == 0 else 8.0
## Rows of a lineup are further apart when somebody brings a trailer.
func row() -> int:
	if mine and mine.tow == main.truck: return 4
	for r in rigs.values():
		if r.d.tow == 1: return 4
	return 2

# ---------- messages
func _about() -> Dictionary:
	var d := {"own": mine != null, "kind": mine.id if mine else "", "ramps": false, "tow": 0, "load": 0, "serial": 0, "spot": PackedFloat32Array(), "truck": {}, "off": false, "driver": 0, "fuel": 0.0, "kits": 0}
	if parked: d.truck = {"name": "Parked", "truck": parked.id, "up": main.upgrades(parked.id).duplicate(), "paint": main.paint_of(parked.id), "card": VehicleShare.card(parked.id)}
	if mine: d.ramps = mine.ramps_down; d.tow = 0 if mine.tow == null else 1 if mine.tow == main.truck else 2; d.load = mine.load; d.serial = mine.serial; d.spot = PackedFloat32Array(from_spot(mine.off)); d.off = mine.rolling_off; d.driver = mine.driver; d.fuel = mine.fuel; d.kits = mine.kits
	return d
## Something changed: tell everyone.
func tell() -> void:
	if net.on and not _leaving: _rig.rpc(_about())
func greet(id: int) -> void:
	if net.on and net.players.has(id) and id != net.me() and not _told.has(id): _told[id] = true; _rig.rpc_id(id, _about())
@rpc("any_peer", "call_remote", "reliable")
func _rig(d: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not net.on or not net.players.has(id): return
	for k in ["own", "ramps", "off"]: if not (d.get(k) is bool): return
	for k in ["tow", "load", "serial", "driver", "kits"]: if not (d.get(k) is int): return
	if not (d.get("fuel") is float) or not is_finite(d.fuel) or d.driver != 0 and not net.players.has(d.driver): return
	if d.tow < 0 or d.tow > 2 or d.load < -2 and (d.load > Jobs.VIC or d.load < Jobs.LAST_VIC) or d.load == id or d.load > 0 and not net.players.has(d.load) or not (d.get("truck") is Dictionary): return
	if d.load != 0 and not good_spot(d.get("spot")): return
	var had: bool = rigs.has(id)
	if not had: rigs[id] = {"d": {}, "trailer": null, "truck": null, "ms": -1, "f": PackedFloat32Array(), "flags": 0}
	var r: Dictionary = rigs[id]; var info: Dictionary = Net.clean(d.truck) if not d.truck.is_empty() else {}
	if r.trailer and d.own and r.trailer.id != Trailer.known(d.get("kind")): _lose_seat(r.trailer); r.trailer.free(); r.trailer = null; r.f = PackedFloat32Array()      # they brought out another one
	if d.own and r.trailer == null: r.trailer = Trailer.new(); refused.erase(id); add_child(r.trailer); r.trailer.setup(main, Trailer.known(d.get("kind")), true); r.trailer.owner_id = id; r.trailer.visible = false
	elif not d.own and r.trailer: _lose_seat(r.trailer); r.trailer.free(); r.trailer = null
	if r.truck and (info.is_empty() or r.truck.get_meta("info") != info): r.truck.free(); r.truck = null
	if not info.is_empty() and r.truck == null:
		var g := Truck.new(); g.freeze = true; g.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC; add_child(g); g.setup(main, info.truck, info.up, main.PAINTS[clampi(info.paint, 0, main.PAINTS.size() - 1)], 0.0); g.collision_layer = 0; g.collision_mask = 0; g.visible = false; g.set_meta("info", info); r.truck = g
	r.d = {"tow": d.tow, "truck": info}
	if r.trailer:
		var tr: Trailer = r.trailer; tr.ramps_down = d.ramps and tr.spec.ramps; tr.driver = d.driver; tr.fuel = clampf(d.fuel, 0.0, tr.spec.stock_fuel); tr.kits = clampi(d.kits, 0, tr.spec.stock_kits)
		if d.driver == net.me() and seat == null and _asked > 0: _take(tr)
		elif seat == tr and d.driver != net.me(): stand(false)
		if tr.load != d.load or tr.serial != d.serial:
			var was_me: bool = rider(tr) == main.truck; tr.load = d.load; tr.serial = d.serial
			if d.off: tr.off = to_spot(d.spot); tr.rolling_off = true; tr.ease_in = 0.0; return      # same truck, on its way down
			tr.rolling_off = false
			if d.load != 0: tr.off = to_spot(d.spot)
			_dress(tr)
			if rider(tr) == main.truck and not was_me: main.snd.click.play(); _say("Strapped down on %s's trailer" % net.who(id), "Sit back and enjoy the ride")
			elif was_me and rider(tr) != main.truck: main.snd.click.play(); _say("Straps off", "You can drive off now")
## A friend asks the owner to work the ramps or straps, or says they are gone from the deck.
@rpc("any_peer", "call_remote", "reliable")
func _ask(what: String, n: int) -> void:
	var id := multiplayer.get_remote_sender_id(); var g: Truck = net.ghosts.get(id)
	if not net.on or mine == null or g == null: return
	match what:
		"off": if mine.load == id and n == mine.serial: _release(mine); tell()
		"straps": if n == mine.serial and (mine.load == id or loose(mine) == id): _owner_straps(id)
		"ramps": if g.global_position.distance_to(mine.global_position) < 20.0: _ramps(n == 1)
		"sit":
			if n == 0:
				if mine.driver == id: mine.driver = 0; mine.drv = Vector2.ZERO; tell(); _say("%s got off your trailer" % net.who(id))
			elif mine.spec.has_seat and mine.driver == 0 and not mine.rolled() and g.global_position.distance_to(mine.global_position) < 14.0: mine.driver = id; mine.drv = Vector2.ZERO; _heard = Time.get_ticks_msec(); tell(); _say("%s is on your trailer" % net.who(id), "They steer the back and can push")
		"fuel", "kits": if g.global_position.distance_to(mine.global_position) < 16.0: use(mine, what)
## Where our trailer and parked truck are, sent along with our own position.
func send() -> void:
	if mine == null and parked == null: return
	var f := PackedFloat32Array()
	for o in [mine, parked]:
		if o == null: continue
		var q: Quaternion = o.global_basis.get_rotation_quaternion(); var p: Vector3 = o.global_position; var v: Vector3 = Vector3.ZERO if o.freeze else o.linear_velocity; var a: Vector3 = Vector3.ZERO if o.freeze else o.angular_velocity
		f.append_array([p.x, p.y, p.z, q.x, q.y, q.z, q.w, v.x, v.y, v.z, a.x, a.y, a.z])
		for w in 4: f.append(o.wheels[mini(w, o.wheels.size() - 1)].length)      # always four numbers: one axle says it twice, a third copies the second
		f.append(o.steer if o is Trailer else 0.0)
	_move.rpc(Time.get_ticks_msec(), f, int(mine != null) | int(parked != null) << 1 | int(mine != null and mine.braking) << 2)
@rpc("any_peer", "call_remote", "unreliable", 1)
func _move(ms: int, f: PackedFloat32Array, flags: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not net.on or not rigs.has(id) or f.size() != 18 * ((flags & 1) + (flags >> 1 & 1)) or f.is_empty() or not Net.sound(f): return
	if ms > rigs[id].ms: rigs[id].ms = ms; rigs[id].f = f; rigs[id].flags = flags
## Friends' trailers are drawn where they should be right now, the same way net.gd does it for trucks.
func _slide(id: int, dt: float) -> void:
	var r: Dictionary = rigs[id]; var f: PackedFloat32Array = r.f
	if f.is_empty() or not net.lag.has(id): return
	var age := clampf((Time.get_ticks_usec() / 1000.0 - net.lag[id] - r.ms + net.trip.get(id, 40.0)) / 1000.0, 0.0, 0.35); var i := 0
	for part in 2:
		if not (r.flags >> part & 1): continue
		var o = [r.trailer, r.truck][part]; var j := i; i += 18
		if o == null: continue
		var vel := Vector3(f[j + 7], f[j + 8], f[j + 9]).limit_length(60.0); var turn := Vector3(f[j + 10], f[j + 11], f[j + 12]).limit_length(8.0); var pos := Vector3(f[j], f[j + 1], f[j + 2]) + vel * age; var rot := Quaternion(f[j + 3], f[j + 4], f[j + 5], f[j + 6])
		if rot.length() < 0.5: continue
		rot = rot.normalized(); var now_pos: Vector3 = o.global_position + vel * dt; var now_rot: Quaternion = o.global_basis.get_rotation_quaternion()
		if turn.length() > 0.01: var ax := turn.normalized(); rot = Quaternion(ax, turn.length() * age) * rot; now_rot = Quaternion(ax, turn.length() * dt) * now_rot
		if not o.visible or now_pos.distance_to(pos) > 2.5 + vel.length() * 0.3:
			now_pos = pos; now_rot = rot; o.visible = true
			for key in _apart.keys():
				if str(o.get_instance_id()) in key: _apart[key] = false
		var k := 1.0 - exp(-dt * 11.0); o.global_transform = Transform3D(Basis(now_rot.slerp(rot, k).normalized()), now_pos.lerp(pos, k)); o.last_vel = vel; o.turn = turn
		for w in o.wheels.size():
			o.wheels[w].length = lerpf(o.wheels[w].length, clampf(f[j + 13 + (w if w < 4 else w - 2)], -0.1, 1.2), k)
			if part == 0: o.wheels[w].angle += vel.dot(-o.global_basis.z) / o.radius * dt
		if part == 0 and o.spec.steer > 0.0:
			o.steer = clampf(f[j + 17], -0.9, 0.9)
			for w in o.wheels: w.steer = o.steer if w.at.z > 0.0 else 0.0 if o.tow else -o.steer
	if r.trailer:
		var tr: Trailer = r.trailer; tr.braking = r.flags >> 2 & 1; tr.tow = null if r.d.tow == 0 else net.ghosts.get(id) if r.d.tow == 1 else r.truck
		if tr.tow and tr.tow.visible:      # both are guesses, so close the last centimetres at the hitch
			var gap := tr.tow.global_transform * Trailer.ball(tr.tow) - tr.global_transform * tr.coupler
			if gap.length() < 0.8: tr.global_position += gap
		if mine and mine.tow == null and mine.load == 0 and net.me() > id and not r.has("met") and mine.global_position.distance_to(tr.global_position) < 3.0: _to_camp(mine)      # two trailers in the same spot at camp
		r.met = true
## A player left. Whatever they had goes with them.
func gone(id: int) -> void:
	_told.erase(id); refused.erase(id)
	if mine and mine.driver == id: mine.driver = 0; mine.drv = Vector2.ZERO; tell()
	if mine and mine.load == id: _release(mine); tell()
	if not rigs.has(id): return
	var r: Dictionary = rigs[id]; var on: bool = r.trailer != null and rider(r.trailer) == main.truck; rigs.erase(id)
	if r.trailer: _lose_seat(r.trailer); r.trailer.free()
	if r.truck: r.truck.free()
	if on: _step_down()
## The trailer under us is gone: set down gently where we are.
func _step_down() -> void:
	var t: Truck = main.truck; var p := t.global_position; t.place(Vector3(p.x, main.world.height(p.x, p.z) + 0.7, p.z), t.global_rotation.y, main.world.normal(p.x, p.z)); _say("The trailer is gone", "You are back on your own wheels")
## We stopped playing together.
func alone() -> void:
	if seat and seat != mine: stand(false)
	_leaving = true
	for id in rigs.keys(): gone(id)
	if mine and mine.load > 0: _release(mine)
	if mine and mine.driver > 0 and seat != mine: mine.driver = 0; mine.drv = Vector2.ZERO
	_told.clear(); refused.clear(); _apart.clear(); _leaving = false
