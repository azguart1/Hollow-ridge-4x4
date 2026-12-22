class_name ObstacleFx
extends Node3D
## What rocks and logs sound, feel and look like: thuds, scraping, creaking wood, bark chips, stone dust and rumble. Only for the truck we drive.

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
	for k in ["thud", "knock", "creak", "scrape"]:
		var p := AudioStreamPlayer.new(); var s: AudioStreamWAV = load("res://sfx/%s.wav" % k); p.stream = s; add_child(p); snd[k] = p
		if k == "scrape": s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = s.data.size() / 2; p.volume_db = -60.0; p.play()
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
				if w.kind == "tire": _play("thud", -18.0 + s * 10.0, 0.75 - s * 0.15, 180)
				elif w.kind == "log": _play("knock", -17.0 + s * 12.0, 1.15 - s * 0.3, 160)
				else: _play("thud", -17.0 + s * 12.0, 1.2 - s * 0.35, 140)
				if s > 0.25: o.main.rumble(s * 0.35, s * 0.3, 0.09)
			if w.slip > 1.8 and w.load > 300.0 and w.slip > hard: hard = w.slip; throwing = w.kind; where = w.hit
			if w.kind == "log" and w.load > t.mass * 3.2 and v > 0.05 and v < 2.5: _play("creak", -13.0, 0.9, 1500)
		_was[i] = w.kind
	_rub = move_toward(_rub, 0.0, dt * 5.0)
	if v > 0.15 and o.rough(t):
		for b in t.get_colliding_bodies():
			if b.has_meta("kind"): _rub = minf(_rub + dt * 14.0, 1.0); _wood = b.get_meta("kind") == "log"
	snd.scrape.volume_db = lerpf(snd.scrape.volume_db, -60.0 if _rub < 0.05 else (-24.0 if _wood else -19.0) + minf(v * 3.0, 9.0), 1.0 - exp(-dt * 14.0)); snd.scrape.pitch_scale = (0.55 if _wood else 0.85) + minf(v * 0.08, 0.4)
	if _rub > 0.3 and v > 0.4: o.main.rumble(0.12, minf(v * 0.08, 0.3), 0.06)
	var col := Color.WHITE
	if throwing != "" and o.types.kinds.has(throwing): var c: Array = o.types.kinds[throwing].chips; col = Color(c[0], c[1], c[2])
	chips.emitting = throwing == "log" or throwing == "rock" and hard > 5.0; puff.emitting = throwing == "rock" or throwing == "log" and hard > 4.0
	if throwing != "": chips.global_position = where + Vector3.UP * 0.05; puff.global_position = where; chips.color = col; puff.mesh.material.albedo_color = Color(col.r, col.g, col.b).lerp(Color(0.75, 0.72, 0.66), 0.5)
