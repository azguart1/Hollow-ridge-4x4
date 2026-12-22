class_name Net
extends Node
## Playing together. One player hosts, up to MAX play. Every PC drives its own truck and tells the others where it is.
## The host keeps the one true record of the group's trail run (the `run` dictionary) and sends it out whole after every change.

const MAX := 6                  # players, host included. Lower it any time; nothing else depends on it
static var PORT := 7777         # UDP. Tests can pass --port=N so several can run at once
const RATE := 0.04              # seconds between position messages
const COLORS := [Color(1.0, 0.62, 0.2), Color(0.4, 0.75, 1.0), Color(0.55, 0.9, 0.45), Color(1.0, 0.5, 0.75), Color(0.95, 0.9, 0.35), Color(0.75, 0.6, 1.0)]
var main
var on := false
var hosting := false
var note := ""                  # shown on the Play together page
var joining := 0.0
var players := {}               # id -> {name, truck, up, paint}
var ghosts := {}                # id -> the friend's truck on our screen
var snaps := {}                 # id -> the last few positions we were told
var lag := {}                   # id -> how far their clock is from ours, at best
var trip := {}                  # id -> ms a message takes to get here
var crew: Crew
var haul: Haul
var jobs: Jobs
var away := {}                  # host: tag -> what somebody who lost the connection had in the run
var run := {"state": "", "trail": 0, "gate": 0, "who": [], "here": [], "by": 0, "helps": 0, "done": false, "id": 0, "got": {}, "of": 0, "twist": "", "assist": false}
var go_at := 0
var fuel_on := true             # the host decides if the group uses fuel
var _lent := {}
var _count := 0
var _tick := 0.0
var _hour := 0.0
var _asked := 0.0

func version() -> String: return str(ProjectSettings.get_setting("application/config/version"))
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--port="): PORT = int(a.get_slice("=", 1))
	crew = Crew.new(); crew.main = main; crew.net = self
	name = "Net"; process_mode = Node.PROCESS_MODE_ALWAYS
	haul = Haul.new(); haul.name = "Haul"; haul.main = main; haul.net = self; add_child(haul)
	jobs = Jobs.new(); jobs.name = "Jobs"; jobs.main = main; jobs.net = self; main.jobs = jobs; add_child(jobs)
	multiplayer.peer_connected.connect(_steady)
	multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, version(), my_info()))
	multiplayer.connection_failed.connect(func(): _drop.call_deferred("Could not reach that game. Check the address, and that your friend is hosting."))
	multiplayer.server_disconnected.connect(func(): _drop.call_deferred(note if note != "" and not on else "The host closed the game."))
	multiplayer.peer_disconnected.connect(_gone)

## The network layer holds position messages back when timing gets uneven, which makes trucks jump. Ours are tiny: never hold them.
func _steady(id: int) -> void:
	var p = multiplayer.multiplayer_peer
	if p is ENetMultiplayerPeer and (hosting or id == 1): p.get_peer(id).throttle_configure(5000, 32, 0)

# ---------- starting and stopping
var _id := 1
func me() -> int:      # remembered, because the link can be gone a moment before we hear about it
	if on and multiplayer.multiplayer_peer and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED: _id = multiplayer.get_unique_id()
	return _id if on else 1
func my_info() -> Dictionary:
	return {"name": str(main.settings.name), "truck": main.save.truck, "up": main.upgrades(main.save.truck).duplicate(), "paint": main.paint_of(main.save.truck), "tag": jobs.me()}
func host() -> bool:
	leave()
	var p := ENetMultiplayerPeer.new()
	if p.create_server(PORT, MAX - 1) != OK:
		note = "Could not host. Another game or program is already using port %d." % PORT; return false
	multiplayer.multiplayer_peer = p; on = true; hosting = true; note = ""; players = {1: my_info()}
	return true
func join(address: String) -> bool:
	leave()
	var a := address.strip_edges().trim_prefix("udp://").trim_prefix("http://").trim_prefix("https://").trim_suffix("/"); var port := PORT
	if a.count(":") == 1: port = int(a.get_slice(":", 1)); a = a.get_slice(":", 0)
	if a == "" or port < 1 or port > 65535: note = "That address does not look right. It should look like name.ply.gg:12345"; return false
	var p := ENetMultiplayerPeer.new()
	if p.create_client(a, port) != OK: note = "Could not find that address."; return false
	multiplayer.multiplayer_peer = p; joining = 12.0; note = "Connecting..."
	return true
func leave() -> void:
	var was := on and in_run(); haul.alone()
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer: multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null; joining = 0.0
	if main.truck and main.truck.hook != 0: crew.let_go(main.truck)
	if on: jobs.alone(_id)
	on = false; hosting = false; players.clear(); snaps.clear(); lag.clear(); trip.clear(); _count += 1
	for id in ghosts: ghosts[id].free()
	ghosts.clear(); run = _empty()
	if was: main.end_trail()
func _drop(why: String) -> void:
	var was := on; leave(); note = why
	if was: main.hud.toast("Playing on your own now", why, 6.0)
	main.menu.net_changed()
func _empty() -> Dictionary: return {"state": "", "trail": 0, "gate": 0, "who": [], "here": [], "by": 0, "helps": 0, "done": false, "id": 0, "got": {}, "of": 0, "twist": "", "assist": false}

# ---------- who is here
static func clean(i: Dictionary) -> Dictionary:
	var truck_id := Truck.known(str(i.get("truck", "")))
	var up := {}; var theirs = i.get("up", {})
	if theirs is Dictionary:
		for k in Truck.UPGRADES: up[k] = clampi(int(theirs.get(k, 0)), 0, Truck.UPGRADES[k].costs.size())
	var nm := str(i.get("name", "")).strip_edges().replace("\n", " ").left(16)
	return {"name": nm if nm != "" else "Driver", "truck": truck_id, "up": up, "paint": int(i.get("paint", 0)), "tag": str(i.get("tag", "")).left(16)}
@rpc("any_peer", "call_remote", "reliable")
func _hello(v: String, info: Dictionary) -> void:
	if not hosting: return
	var id := multiplayer.get_remote_sender_id()
	if v != version() or players.size() >= MAX and not players.has(id):
		_refused.rpc_id(id, "You have version %s and the host has %s. Both need the same one." % [v.left(12), version()] if v != version() else "That game is full.")
		await get_tree().create_timer(1.0).timeout
		if hosting and multiplayer.get_peers().has(id): multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	var fresh_face := not players.has(id); players[id] = clean(info)
	_share_players()
	if fresh_face: _run.rpc_id(id, run); _clock.rpc_id(id, main.hour, main.settings.fuel); jobs.greet(id); _back_again(id)
	_check()
@rpc("authority", "call_remote", "reliable")
func _refused(why: String) -> void: note = why.left(120)
func _share_players() -> void: _apply_players(players); _players.rpc(players)
@rpc("authority", "call_remote", "reliable")
func _players(p: Dictionary) -> void: _apply_players(p)
func _apply_players(p: Dictionary) -> void:
	var first := not on
	if first and not hosting: jobs.joining()
	on = true; joining = 0.0; note = ""
	var before := players if not hosting else {}
	players = p
	for id in p:
		if id == me(): continue
		if ghosts.has(id) and ghosts[id].get_meta("info") == p[id]: continue
		if not ghosts.has(id) and not first: main.hud.toast("%s joined" % p[id].name, "%d of %d players" % [p.size(), MAX])
		_make_ghost(id)
	for id in ghosts.keys():
		if not p.has(id):
			main.hud.toast("%s left" % (before[id].name if before.has(id) else ghosts[id].get_meta("info").name), "")
			haul.gone(id); ghosts[id].free(); ghosts.erase(id); snaps.erase(id); lag.erase(id); trip.erase(id)
	if first: main.menu.joined()
	main.menu.net_changed()
func _gone(id: int) -> void:
	if not hosting or not players.has(id): return
	var tag: String = jobs.tag_of(id); if run.who.has(id) and run.state in ["go", "count"]: away[tag] = {"run": run.id, "gate": run.gate}
	jobs.left(id, tag); players.erase(id); run.who.erase(id); run.here.erase(id)
	if run.by == id and run.who.size() > 0: run.by = run.who[0]
	_share_players(); _check()
## Our truck, paint or upgrades changed.
func push_info() -> void:
	if not on: return
	if hosting: players[1] = my_info(); _share_players()
	else: _hello.rpc_id(1, version(), my_info())
func color(id: int) -> Color:
	var k := players.keys(); k.sort(); return COLORS[maxi(k.find(id), 0) % COLORS.size()]
func who(id: int) -> String: return players[id].name if players.has(id) else "the " + jobs.victims[id].spec.name if jobs.victims.has(id) else "Someone"
## Friends' trucks, and the stranded ones objectives put in the world (those have numbers below zero).
func others() -> Dictionary: var all := ghosts.duplicate(); all.merge(jobs.victims); return all
func other(id: int) -> Truck: return ghosts.get(id, jobs.victims.get(id))

# ---------- friends' trucks
func _make_ghost(id: int) -> void:
	if ghosts.has(id): ghosts[id].free()
	var i: Dictionary = players[id]; var g := Truck.new(); g.freeze = true; g.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC; add_child(g)
	g.setup(main, i.truck, i.up, main.PAINTS[clampi(i.paint, 0, main.PAINTS.size() - 1)], 0.0); g.collision_layer = 0; g.collision_mask = 0
	g.set_meta("info", i.duplicate(true)); g.visible = snaps.has(id); ghosts[id] = g
	var l := Label3D.new(); l.name = "Tag"; l.text = i.name; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.fixed_size = true; l.pixel_size = 0.0011; l.font_size = 30; l.outline_size = 10; l.position.y = 2.5; l.modulate = color(id); l.no_depth_test = true; g.add_child(l)
	var s := AudioStreamPlayer3D.new(); s.name = "Engine"; var own := EngineSound.new(SoundBank.engine_of(g)); s.stream = own.stream; s.set_meta("own", own); s.unit_size = 7.0; s.max_distance = 140.0; s.volume_db = -8.0; g.add_child(s); s.play()
	var c := MeshInstance3D.new(); c.name = "Cable"; c.top_level = true; c.mesh = ImmediateMesh.new(); c.material_override = main.cable.material_override; g.add_child(c)
	haul.greet.call_deferred(id)      # after the player list has gone out, or they would not know who is talking
func _send() -> void:
	var t: Truck = main.truck; var q := t.global_basis.get_rotation_quaternion(); var p := t.global_position; var v := t.linear_velocity; var w := t.winch_point
	var f := PackedFloat32Array([p.x, p.y, p.z, q.x, q.y, q.z, q.w, v.x, v.y, v.z, t.steer_now, t.rpm, t.damage, w.x, w.y, w.z])
	for k in t.wheels: f.append(k.length)
	for k in t.wheels: f.append(k.spin)
	for x: Vector3 in [t.angular_velocity, t.hook_at, t.hook_from]: f.append_array([x.x, x.y, x.z])
	f.append(crew.pull); f.append(t.fuel)
	_state.rpc(Time.get_ticks_msec(), f, int(t.lights_on) | int(t.winch_on) << 1 | int(t.winch_on and t.winching) << 2 | int(t.flooded) << 3 | int(t.roped) << 4, t.hook)
	haul.send()
@rpc("any_peer", "call_remote", "unreliable", 1)
func _state(ms: int, f: PackedFloat32Array, flags: int, hook: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not on or not ghosts.has(id) or f.size() != 35: return
	for x in f:
		if not is_finite(x): return
	var now := Time.get_ticks_msec(); var d := float(now - ms)
	lag[id] = d if not lag.has(id) else minf(lag[id] + 0.05, d)      # the quickest message seen; creeps up so it can follow a slower route
	if not snaps.has(id): snaps[id] = []
	var a: Array = snaps[id]
	var at := a.size()      # late messages still get put in their place
	while at > 0 and a[at - 1].ms > ms: at -= 1
	if at > 0 and a[at - 1].ms == ms or at == 0 and a.size() > 0: return
	a.insert(at, {"ms": ms, "f": f, "flags": flags, "hook": hook, "pos": Vector3(f[0], f[1], f[2]), "rot": Quaternion(f[3], f[4], f[5], f[6]).normalized(), "vel": Vector3(f[7], f[8], f[9])})
	if a.size() > 20: a.pop_front()
## Friends are drawn where they should be right now: the last message, rolled forward by its age, with the difference eased out.
func _move_ghosts(dt: float) -> void:
	for id in ghosts:
		var a: Array = snaps.get(id, [])
		if a.is_empty(): continue
		var g: Truck = ghosts[id]; var s: Dictionary = a[-1]; var f: PackedFloat32Array = s.f
		var age := clampf((Time.get_ticks_usec() / 1000.0 - lag[id] - s.ms + trip.get(id, 40.0)) / 1000.0, 0.0, 0.35)
		var turn := Vector3(f[24], f[25], f[26]).limit_length(8.0); var pos: Vector3 = s.pos + s.vel * age; var rot: Quaternion = s.rot
		if turn.length() > 0.01: rot = Quaternion(turn.normalized(), turn.length() * age) * rot
		var now_pos: Vector3 = g.global_position + s.vel * dt; var now_rot := g.global_basis.get_rotation_quaternion()
		if turn.length() > 0.01: now_rot = Quaternion(turn.normalized(), turn.length() * dt) * now_rot
		if not g.visible or now_pos.distance_to(pos) > 2.5 + s.vel.length() * 0.3: now_pos = pos; now_rot = rot; crew.apart[id] = false      # new, towed or teleported: jump, do not fly
		var k := 1.0 - exp(-dt * 11.0)
		g.visible = true; g.global_transform = Transform3D(Basis(now_rot.slerp(rot, k).normalized()), now_pos.lerp(pos, k)); g.last_vel = s.vel; g.turn = turn
		g.steer_now = lerpf(g.steer_now, f[10], k); g.rpm = lerpf(g.rpm, f[11], k); g.winch_point = Vector3(f[13], f[14], f[15])
		g.lights_on = s.flags & 1; g.winch_on = s.flags & 2; g.winching = s.flags & 4; g.flooded = s.flags & 8; g.roped = s.flags & 16
		g.hook = s.hook; g.hook_at = Vector3(f[27], f[28], f[29]); g.hook_from = Vector3(f[30], f[31], f[32]); g.rope_pull = f[33]; g.fuel = clampf(f[34], 0, 1)
		if g.hook != 0:
			var held_: Truck = main.truck if g.hook == me() else other(g.hook)
			if held_: g.winch_point = held_.global_transform * g.hook_at
		if absf(g.damage - f[12]) > 0.04: g.damage = clampf(f[12], 0, 1); TruckModel.dent(g.body_node, g.damage)
		for i in 4:
			var w: Truck.Wheel = g.wheels[i]; w.length = lerpf(w.length, clampf(f[16 + i], -0.1, 1.2), k); w.angle += clampf(f[20 + i], -110, 110) * dt; w.steer = g.steer_now if w.front else 0.0
func _dress_ghosts() -> void:
	for id in ghosts:
		var g: Truck = ghosts[id]
		var e: AudioStreamPlayer3D = g.get_node("Engine"); var own: EngineSound = e.get_meta("own"); var dt := get_physics_process_delta_time() if Engine.is_in_physics_frame() else get_process_delta_time(); own.run(dt, e, g.rpm, own.guess(g.rpm, dt), g.visible and not g.stalled(), 4.0)
		main.draw_cable(g, g.get_node("Cable").mesh)
		var far: float = g.global_position.distance_to(main.truck.global_position); g.get_node("Tag").text = players[id].name + trouble(g) + ("   %d m" % roundi(far) if far > 60 else "")
func trouble(g: Truck) -> String: return "   rolled over" if Crew.rolled(g) else "   broken down" if g.dead() else "   flooded" if g.flooded else "   out of fuel" if g.stalled() else ""
func fresh(id: int) -> bool: return snaps.has(id) and Time.get_ticks_msec() - lag[id] - snaps[id][-1].ms < 600.0
## How long messages take: asked once a second.
@rpc("any_peer", "call_remote", "unreliable", 1)
func _ping(ms: int) -> void:
	if on: _pong.rpc_id(multiplayer.get_remote_sender_id(), ms)
@rpc("any_peer", "call_remote", "unreliable", 1)
func _pong(ms: int) -> void:
	var id := multiplayer.get_remote_sender_id(); var one_way := clampf((Time.get_ticks_msec() - ms) * 0.5, 0.0, 250.0)
	trip[id] = one_way if not trip.has(id) or one_way < trip[id] else trip[id] + (one_way - trip[id]) * 0.1
## Playing with someone, so rescues are possible.
func crewed() -> bool: return racing() and run.who.size() > 1
func _physics_process(dt: float) -> void:
	if joining > 0.0:
		joining -= dt
		if joining <= 0.0: _drop("No answer from that game. Check the address, and that your friend is hosting.")
	if not on: return
	_move_ghosts(dt)
	_asked += dt
	if _asked > 1.0: _asked = 0.0; _ping.rpc(Time.get_ticks_msec())
	_tick += dt
	if _tick >= RATE:
		_tick = fmod(_tick, RATE); _send()
	if hosting:
		_hour += dt
		if _hour > 5.0: _hour = 0.0; _clock.rpc(main.hour, main.settings.fuel)
func _process(dt: float) -> void:
	if on: _dress_ghosts()
@rpc("authority", "call_remote", "reliable")
func _clock(h: float, uses_fuel: bool) -> void: main.hour = fmod(absf(h), 24.0); fuel_on = uses_fuel
func set_hour(h: float) -> void:
	main.hour = h
	if hosting: _clock.rpc(h, main.settings.fuel)
## Give a friend a repair or fuel. They only take it from somebody who is really next to them.
func lend(id: int, kind: String) -> void:
	if jobs.victims.has(id): jobs.hand(id, kind)
	elif on and players.has(id): _take.rpc_id(id, kind); jobs.assist(); _to_host(_lent_hand)
@rpc("any_peer", "call_remote", "reliable")
func _take(kind: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not on or not ghosts.has(id) or not kind in ["repair", "pour"] or ghosts[id].global_position.distance_to(main.truck.global_position) > 14.0 or Time.get_ticks_msec() < _lent.get(id, 0): return
	_lent[id] = Time.get_ticks_msec() + 1500; main.upkeep.received(kind, who(id))

# ---------- running a trail together
func in_run() -> bool: return on and run.state != "" and run.who.has(me())
func racing() -> bool: return in_run() and run.state == "go"
func held() -> bool: return in_run() and run.state in ["gather", "count"]      # lined up, brakes on
func waiting() -> Array: return run.who.filter(func(id): return not run.here.has(id))
func names(ids: Array) -> String: return ", ".join(ids.map(func(id): return who(id)))
## What the big line at the bottom should say, or "".
func line(near: int) -> String:
	if not on: return ""
	var trail_name: String = main.world.data.trails[run.trail].name; var key: String = main.say("E", "B")
	match run.state:
		"gather":
			if not in_run(): return "%s is starting %s. Press %s to line up" % [who(run.by), trail_name, key]
			var late := players.keys().filter(func(id): return not run.who.has(id))
			return "Waiting for %s.%s" % [names(late), "  Press %s to go without them" % key if run.by == me() else ""]
		"count": return "Starting in %d" % maxi(1, ceili((go_at - Time.get_ticks_msec()) / 1000.0)) if in_run() else ""
		"go":
			if in_run():
				if run.here.has(me()): return "Checkpoint reached. Waiting for " + names(waiting())
				return "Everyone is waiting for you at the checkpoint" if run.here.size() > 0 and waiting().size() == 1 else ""
			if near >= 0: return "Press %s to join the group on %s" % [key, trail_name]
	return ""
## The start button was pressed. True means it was used up here.
func press(near: int) -> bool:
	if not on: return false
	if run.state == "gather" or near >= 0 and not in_run(): _to_host(_want, [maxi(near, 0)]); return true
	return in_run()
func leave_run() -> void: _to_host(_leave_run)
func at_gate(g: int) -> void: _to_host(_here, [g])
func helped() -> void:
	if racing(): _to_host(_help)
func _to_host(f: Callable, args := []) -> void:
	if hosting: f.callv(args)
	else: callv("rpc_id", [1, f.get_method()] + args)
func _sender() -> int:
	var id := multiplayer.get_remote_sender_id(); return 1 if id == 0 else id
@rpc("any_peer", "call_remote", "reliable")
func _want(t: int) -> void:
	var id := _sender()
	if not hosting or not players.has(id) or t < 0 or t >= main.world.data.trails.size(): return
	match run.state:
		"": run = _empty(); run.state = "gather"; run.trail = t; run.by = id; run.who = [id]; run.id = randi() & 0x3fffffff | 1; run.twist = jobs.twist_for(t, jobs.tag_of(id)); run.of = main.gates_of(t).size(); away.clear()
		"gather":
			if not run.who.has(id): run.who.append(id)
			elif run.by == id: _start(); return
		"go", "count":
			if run.who.has(id): return
			run.who.append(id)
	_check()
@rpc("any_peer", "call_remote", "reliable")
func _leave_run() -> void:
	var id := _sender()
	if not hosting or not run.who.has(id): return
	run.who.erase(id); run.here.erase(id)
	if run.by == id and run.who.size() > 0: run.by = run.who[0]
	_check()
@rpc("any_peer", "call_remote", "reliable")
func _here(g: int) -> void:
	var id := _sender()
	if hosting and run.state == "go" and g == run.gate and run.who.has(id) and not run.here.has(id): run.here.append(id); _check()
@rpc("any_peer", "call_remote", "reliable")
func _help() -> void:
	var id := _sender()
	if hosting and run.state == "go" and run.who.has(id): run.helps += 1; _share_run()
func _start() -> void:
	run.state = "count"; _count += 1; var mine := _count; _share_run()
	if run.twist == "night": set_hour(21.0)
	await get_tree().create_timer(3.0).timeout
	if hosting and mine == _count and run.state == "count": run.state = "go"; _check()
## Host only: move the run along if everybody is where they need to be, then tell everyone.
func _check() -> void:
	if not hosting: return
	if run.state != "" and run.who.is_empty(): run = _empty(); _count += 1
	if run.state == "gather" and run.who.size() == players.size(): _start(); return
	if run.state == "go" and run.here.size() >= run.who.size():
		run.gate += 1; run.here = []
		for id in run.who: var tag: String = jobs.tag_of(id); run.got[tag] = int(run.got.get(tag, 0)) + 1
		if run.gate >= main.gates_of(run.trail).size(): run.state = ""; run.done = true; jobs.trail_receipt(run)
	_share_run()
## Somebody lost the connection in the middle of a run and is back: they carry on with the group, and the checkpoints they missed still count.
func _back_again(id: int) -> void:
	var tag: String = jobs.tag_of(id); var a = away.get(tag)
	if a == null or tag == "": return
	away.erase(tag)
	if a.run != run.id or run.state != "go": return
	run.got[tag] = int(run.got.get(tag, 0)) + run.gate - a.gate; run.who.append(id); _share_run()
## A friend was given something, or pulled out: the group gets a little extra if nobody needs a recovery.
@rpc("any_peer", "call_remote", "reliable")
func _lent_hand() -> void:
	if hosting and run.state == "go" and run.who.has(_sender()): run.assist = true
func _share_run() -> void: _run.rpc(run); _apply_run(run)
@rpc("authority", "call_remote", "reliable")
func _run(r: Dictionary) -> void: _apply_run(r)
var _old := _empty()
func _apply_run(r: Dictionary) -> void:
	var old := _old; _old = r.duplicate(true); run = r if hosting else r.duplicate(true)
	if not on: return
	var was: bool = old.state != "" and old.who.has(me()); var now: bool = r.state != "" and r.who.has(me())
	if r.state == "count" and old.state != "count": go_at = Time.get_ticks_msec() + 3000; if now: main.snd.click.play()
	if now and r.state in ["gather", "count"] and not was: main.line_up(r.trail, r.who.find(me()), r.twist)
	if now and r.state == "go" and main.trail < 0:
		main.begin_trail(r.trail, r.twist)
		if r.gate > 0 or old.state == "go": main.to_checkpoint(r.gate, r.who.find(me()))
	if now and r.state == "go" and r.gate != main.gate: main.set_gate(r.gate)
	if now and r.helps > old.helps and old.state == "go": main.trail_help = r.helps; main.hud.toast("The group used a recovery", "%d so far" % r.helps)
	if was and not now:
		if r.done: main.trail_help = r.helps; main._finish(old.who.size(), clampf(float(r.got.get(jobs.me(), r.of)) / maxf(r.of, 1.0), 0.0, 1.0), r.id, r.assist)
		else: main.end_trail()
	if r.state == "gather" and old.state != "gather" and not now: main.snd.chime.play()

var test_step := 0              # only the test driver uses this, to keep two copies in step
@rpc("any_peer", "call_remote", "reliable")
func _test_step(n: int) -> void: test_step = maxi(test_step, n)
@rpc("any_peer", "call_remote", "reliable")
func _test_spot(a: Vector3, b: Vector3) -> void: set_meta("spot", [a, b])
