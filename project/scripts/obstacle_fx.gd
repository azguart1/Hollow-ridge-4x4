class_name ObstacleFx
extends Node3D
## What rocks and logs sound, feel and look like: thuds, scraping, creaking wood, bark chips, stone dust and rumble. Only for the truck we drive.

const HITS := {"drop": "tires", "knock": "wood", "creak": "wood"}
var o: Obstacles
var snd := {}
var chips: CPUParticles3D
var puff: CPUParticles3D
var _last := [0.5, 0.5, 0.5, 0.5]
var _was := ["", "", "", ""]
var _quiet := {}               # sound -> when it may play again
var _watched: Truck
var _rub := 0.0                # how hard the body drags over something
var _wood := false

func _ready() -> void:
	for k in HITS: var p := AudioStreamPlayer.new(); p.stream = SoundBank.takes(HITS[k], k, 1.06); p.bus = SoundBank.bus_of(HITS[k]); p.max_polyphony = 3; add_child(p); snd[k] = p
	for k in ["wood", "body"]: var p := AudioStreamPlayer.new(); p.stream = SoundBank.loop(k, "scrape"); p.bus = SoundBank.bus_of(k); p.volume_db = -60.0; add_child(p); p.play(); p.stream_paused = true; snd["scrape_" + k] = p
	chips = _spray(26, 0.9); var b := BoxMesh.new(); b.size = Vector3(0.05, 0.015, 0.09); var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 1.0; b.material = m; chips.mesh = b
	chips.angular_velocity_max = 700.0; chips.initial_velocity_max = 3.6; chips.gravity = Vector3(0, -9.0, 0); chips.scale_amount_min = 0.5; chips.scale_amount_max = 1.7
	puff = _spray(14, 1.1); puff.mesh = o.main.dust.mesh.duplicate(); puff.mesh.size = Vector2(0.7, 0.7); puff.mesh.material = puff.mesh.material.duplicate(); puff.color_ramp = o.main.dust.color_ramp; puff.gravity = Vector3(0, 0.15, 0); puff.initial_velocity_max = 1.1; puff.scale_amount_min = 0.5; puff.scale_amount_max = 1.5
func _spray(n: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new(); p.amount = n; p.lifetime = life; p.local_coords = false; p.direction = Vector3.UP; p.spread = 65.0; p.initial_velocity_min = 0.5; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 0.14; p.emitting = false; add_child(p); return p
func _play(k: String, db: float, pitch: float, gap: int) -> void:
	var now := Time.get_ticks_msec()
	if now < _quiet.get(k, 0): return
	_quiet[k] = now + gap; snd[k].volume_db = db; snd[k].pitch_scale = pitch * randf_range(0.92, 1.08); snd[k].play()
func _physics_process(dt: float) -> void:
	var t: Truck = o.main.truck
	if t != _watched: _watched = t; t.contact_monitor = true; t.max_contacts_reported = 6
	var v := t.linear_velocity.length(); var throwing := ""; var where := Vector3.ZERO; var hard := 0.0
	for i in t.wheels.size():
		var w := t.wheels[i]; var jump: float = (_last[i] - w.length) / dt; _last[i] = w.length
		if w.kind != "" and w.grounded:
			if jump > 1.6 or _was[i] == "" and v > 1.5:      # rolled onto an edge, or landed on it
				var s := clampf(maxf(jump, 1.0) * 0.12 + v * 0.05, 0.1, 1.0)
				# rubber on rock hardly makes a sound: a soft low thump, and only when it really drops. Old tires: truck_sounds.gd
				if w.kind == "log": _play("knock", -25.0 + s * 17.0, 1.05 - s * 0.25, 220)
				elif w.kind == "rock" and jump > 2.2: _play("drop", -27.0 + minf(jump * 2.6, 17.0), 1.12 - s * 0.3, 260)
				if s > 0.25: o.main.rumble(s * 0.35, s * 0.3, 0.09)
			if w.slip > 1.8 and w.load > 300.0 and w.slip > hard: hard = w.slip; throwing = w.kind; where = w.hit
			if w.kind == "log" and w.load > t.mass * 3.2 and v > 0.05 and v < 2.5: _play("creak", -17.0, 0.9, 4500)
		_was[i] = w.kind
	_rub = move_toward(_rub, 0.0, dt * 5.0)
	if v > 0.15 and o.rough(t):
		for b in t.get_colliding_bodies():
			if b.has_meta("kind"): _rub = minf(_rub + dt * 14.0, 1.0); _wood = b.get_meta("kind") == "log"
	for k in ["wood", "body"]:      # wood under the frame, or steel on stone
		var p: AudioStreamPlayer = snd["scrape_" + k]; var want := -60.0 if _rub < 0.05 or _wood != (k == "wood") else (-26.0 if _wood else -25.0) + minf(v * 3.0, 9.0)
		p.volume_db = lerpf(p.volume_db, want, 1.0 - exp(-dt * 14.0)); p.pitch_scale = 0.82 + minf(v * 0.05, 0.3); p.stream_paused = p.volume_db < -57.0
	if _rub > 0.3 and v > 0.4: o.main.rumble(0.12, minf(v * 0.08, 0.3), 0.06)
	var col := Color.WHITE
	if throwing != "" and o.types.kinds.has(throwing): var c: Array = o.types.kinds[throwing].chips; col = Color(c[0], c[1], c[2])
	chips.emitting = throwing == "log" or throwing == "rock" and hard > 5.0; puff.emitting = throwing == "rock" or throwing == "log" and hard > 4.0
	if throwing != "": chips.global_position = where + Vector3.UP * 0.05; puff.global_position = where; chips.color = col; puff.mesh.material.albedo_color = Color(col.r, col.g, col.b).lerp(Color(0.75, 0.72, 0.66), 0.5)
