class_name TruckSounds
extends Node
## Everything you hear around our own truck: engine, tires on the ground, mud, water, winch, trailer, rocks and logs, wind and birds.
## main.gd calls step() every frame. It only listens: it reads the truck and never changes it. Which files play is in data/sounds.json.

const OFF := -60.0
const LOOPS := {"gravel": ["tires", "gravel"], "dirt": ["tires", "dirt"], "rock": ["tires", "rock"], "mud": ["mud", "spin"], "water": ["water", "wade"], "creek": ["water", "creek"], "winch": ["gear", "winch"], "rattle": ["gear", "rattle"],
	"wind": ["outside", "wind"], "forest": ["outside", "forest"], "night": ["outside", "night"]}
const HITS := {"crash": ["body", "crash"], "clunk": ["body", "clunk"], "splash": ["water", "splash"], "suck": ["mud", "suck"], "splat": ["mud", "splat"], "kick": ["tires", "kick"], "squeak": ["tires", "squeak"], "bounce": ["tires", "bounce"], "crack": ["wood", "crack"],
	"chain": ["gear", "chain"], "ramp": ["gear", "ramp"], "ratchet": ["gear", "ratchet"]}
var main
var engine: EngineSound
var _db := {}
var _next := {}                 # sound -> when it may play again
var _length := [0.5, 0.5, 0.5, 0.5]
var _wet := 0.0
var _give := 0.0
var _tow := [null, false, 0]    # the trailer as we last saw it: hitched to, ramps down, load
var _creek := OFF
var _look := 0.0
var _stuck := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k in LOOPS: _add(k, SoundBank.loop(LOOPS[k][0], LOOPS[k][1])); _db[k] = OFF; main.snd[k].volume_db = OFF; main.snd[k].play(randf() * 3.0); main.snd[k].stream_paused = true
	for k in HITS: _add(k, SoundBank.takes(HITS[k][0], HITS[k][1], 1.1, 1.5))
	_add("engine", null)
func _add(k: String, s: AudioStream) -> void: var p := AudioStreamPlayer.new(); p.stream = s; p.process_mode = Node.PROCESS_MODE_ALWAYS; p.max_polyphony = 3 if k in HITS else 1; add_child(p); main.snd[k] = p
func _fit(kind: String) -> void:      # another truck: another engine
	engine = EngineSound.new(kind); main.snd.engine.stream = engine.stream; main.snd.engine.volume_db = EngineSound.QUIET; main.snd.engine.play()

func hit(k: String, db: float, gap := 0.12, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now < _next.get(k, 0.0): return
	_next[k] = now + gap; var p: AudioStreamPlayer = main.snd[k]; p.volume_db = db; p.pitch_scale = pitch; p.play()
func _ease(k: String, want: float, dt: float, pitch := 1.0, quick := 9.0) -> void:
	_db[k] = lerpf(_db[k], want, 1.0 - exp(-dt * quick)); var p: AudioStreamPlayer = main.snd[k]; p.stream_paused = _db[k] < -57.0; p.volume_db = _db[k]; p.pitch_scale = clampf(pitch, 0.4, 2.0)

func step(dt: float, on: bool) -> void:
	var t: Truck = main.truck; var kind := SoundBank.engine_of(t)
	if engine == null or engine.kind != kind: _fit(kind)
	engine.run(dt, main.snd.engine, t.rpm, EngineSound.load_of(t), on and not t.stalled(), -9.0 if main.net and main.net.haul.seat else 0.0, main.wet.strain); main.snd.engine.stream_paused = engine.db < -75.0
	var v := t.linear_velocity.length(); var on_ground := 0; var slip := 0.0; var rock := 0.0; var sink := 0.0; var deep := 0.0; var give := 0.0; var spin := 0.0; var bump := 0.0; var pack := 0.0; var dry := 0
	for i in 4:
		var w := t.wheels[i]; deep = maxf(deep, w.water); spin = maxf(spin, absf(w.spin) * t.radius)
		bump = maxf(bump, (_length[i] - w.length) / maxf(dt, 0.001)); _length[i] = w.length
		if not w.grounded: continue
		on_ground += 1; slip = maxf(slip, w.slip); give = maxf(give, w.give)
		if w.kind == "rock": rock += 0.25
		if w.mud > 0.0: sink = maxf(sink, w.sink)
		if w.kind == "" and w.on == null and w.mud <= 0.0 and w.water < 0.1: dry += 1
	if on and dry > 0: pack = main.world.splat.get_pixelv(_spot(t.global_position)).r      # 1 on a trail, 0 in the grass
	var moving := v + minf(slip, 8.0)
	# tires
	var roll := OFF if not on or dry == 0 or moving < 0.5 else -33.0 + minf(v * 0.75 + slip * 1.3, 17.0)
	_ease("gravel", roll + lerpf(-14.0, -1.0, pack) if roll > OFF else OFF, dt, 0.82 + v * 0.016 + slip * 0.02); _ease("dirt", roll + lerpf(3.0, -2.0, pack) if roll > OFF else OFF, dt, 0.8 + v * 0.02)
	_ease("rock", OFF if not on or rock == 0.0 or moving < 0.3 else -30.0 + rock * 5.0 + minf(v * 1.5 + slip * 1.6, 13.0), dt, 0.75 + v * 0.03 + slip * 0.02)
	if on and dry > 0 and pack > 0.35 and (v > 6.0 or slip > 3.0) and randf() < dt * minf(v * 0.25 + slip * 0.7, 9.0): hit("kick", -29.0 + minf(v * 0.4 + slip * 0.7, 9.0), 0.05)
	# mud: wet_fx.gd rolls through it, here it spins, slings and holds on
	var churn := clampf((slip - 1.0) / 6.0, 0.0, 1.0) if sink > 0.02 else 0.0
	_ease("mud", OFF if not on or churn <= 0.0 else -27.0 + churn * 9.0 + clampf(sink * 14.0, 0.0, 4.0), dt, 0.86 + churn * 0.22)
	if on and churn > 0.15 and randf() < dt * churn * 9.0: hit("splat", -26.0 + churn * 9.0, 0.06)
	_stuck = _stuck + dt if on and sink > 0.12 and v < 1.0 and slip + absf(t.throttle - 0.0) > 0.3 else 0.0
	if _stuck > 0.5 and randf() < dt * 1.1: hit("suck", -17.0 + minf(sink * 16.0, 4.0), 1.0)
	# water
	if on and deep > 0.16 and _wet < 0.1 and v > 1.2: hit("splash", clampf(-20.0 + v * 1.7 + deep * 6.0, -20.0, -5.0), 0.7, clampf(1.12 - v * 0.03, 0.8, 1.1))
	_wet = deep if deep > _wet else lerpf(_wet, deep, 1.0 - exp(-dt * 1.5))
	var stir := maxf(v, minf(spin, 6.0) * 0.6)
	_ease("water", OFF if not on or deep <= 0.03 or stir < 0.2 else -30.0 + minf(stir * 2.3, 13.0) + minf(deep * 8.0, 6.0), dt, 1.08 - clampf(deep * 0.3, 0.0, 0.22) + v * 0.01)
	_look -= dt
	if _look <= 0.0: _look = 0.3; _creek = _hear_creek() if on else OFF      # the creek from the bank
	_ease("creek", _creek if on else OFF, dt, 1.0, 2.5)
	# old tires, springs
	if on and absf(give - _give) > dt * 0.35 and give > 0.03 and v > 0.25: hit("squeak", -27.0 + minf(v * 1.6, 6.0), randf_range(0.5, 1.3), randf_range(0.85, 1.15))
	if on and give > 0.05 and _give <= 0.05 and v > 0.8: hit("bounce", -19.0 + minf(v * 1.4, 8.0), 0.25)
	_give = lerpf(_give, give, 1.0 - exp(-dt * 9.0))
	if on and bump > 2.3 and on_ground > 0 and t.settle <= 0.0: hit("clunk", -27.0 + minf((bump - 2.3) * 4.0, 14.0), 0.22)
	_ease("winch", -17.0 if on and t.winching else OFF, dt, 1.12 - 0.22 * clampf(1.0 - v * 0.8, 0.0, 1.0), 11.0)
	_trailer(dt, on); _seats(dt, on)
	# outside
	var high := clampf(t.global_position.y / 40.0, 0.0, 9.0); var rain: float = main.world.weather.falling; var day := clampf(minf(main.hour - 5.6, 20.4 - main.hour) / 0.8, 0.0, 1.0); var hush := minf(v * 0.6, 7.0) + rain * 14.0
	_ease("wind", OFF if not on else -31.0 + high + v * 0.3, dt, 0.92 + v * 0.008, 3.0); _ease("forest", OFF if not on or day <= 0.02 else -33.0 - (1.0 - day) * 20.0 - hush - high, dt, 1.0, 2.0); _ease("night", OFF if not on or day >= 0.98 else -34.0 - day * 20.0 - hush - high, dt, 1.0, 2.0)
static func _spot(p: Vector3) -> Vector2i: return Vector2i(clampi(roundi((p.x + World.HALF) / World.S), 0, World.N - 1), clampi(roundi((p.z + World.HALF) / World.S), 0, World.N - 1))
func _hear_creek() -> float:
	var ear: Vector3 = main.cam.global_position; var best := 1e9
	for q in main.world.river.pts: best = minf(best, q.distance_squared_to(ear))
	var d := sqrt(best); return OFF if d > 65.0 else -22.0 - 20.0 * log(maxf(d, 6.0) / 6.0) / log(10.0) - smoothstep(45.0, 65.0, d) * 20.0

## The trailer rattles behind us, and speaks up when it is hitched, strapped or its ramps move. We only watch it.
func _trailer(dt: float, on: bool) -> void:
	var tr = main.net.haul.mine if main.net else null; var rattle := OFF
	if tr != null and is_instance_valid(tr):
		var v: float = tr.ground_speed(); var near: float = tr.global_position.distance_to(main.truck.global_position)
		if on and tr.tow == main.truck and v > 0.6:
			var shake := 0.0
			for f in tr.wheels: shake += absf(f.get_meta("was", f.length) - f.length); f.set_meta("was", f.length)
			rattle = -33.0 + minf(v * 0.7, 8.0) + minf(shake / maxf(dt, 0.001) * 1.5, 9.0) - (4.0 if tr.load != 0 else 0.0)
		if on and near < 25.0:
			if (tr.tow != null) != (_tow[0] != null): hit("chain", -13.0, 0.4)
			if tr.ramps_down != _tow[1]: hit("ramp", -11.0, 0.4)
			if tr.load != _tow[2]: hit("ratchet" if tr.load != 0 else "chain", -13.0, 0.4)
		_tow = [tr.tow, tr.ramps_down, tr.load]
	_ease("rattle", rattle, dt, 1.0, 7.0)

## A trailer somebody sits on and drives has a small engine of its own. It is heard where the trailer is, ours or a friend's.
func _seats(dt: float, on: bool) -> void:
	if main.net == null: return
	var h = main.net.haul
	for tr in h.trailers():
		if not tr.spec.has_seat: continue
		if not tr.has_meta("engine"):
			if tr.driver == 0: continue
			var own := EngineSound.new("i4"); var p := AudioStreamPlayer3D.new(); p.stream = own.stream; p.unit_size = 7.0; p.max_distance = 140.0; p.volume_db = EngineSound.QUIET; p.process_mode = Node.PROCESS_MODE_ALWAYS
			p.position = tr.spec.seat; tr.add_child(p); p.play(); tr.set_meta("engine", [own, p, 850.0])
		var e: Array = tr.get_meta("engine"); var v: float = tr.ground_speed()
		var gas: float = 0.0 if tr.driver == 0 else absf(h.gas) if h.seat == tr else absf(tr.drv.y) if tr == h.mine else clampf(v * 0.2, 0.0, 0.6)
		e[2] = lerpf(e[2], 850.0 + minf(v * 270.0, 1900.0) + gas * 700.0, 1.0 - exp(-dt * 3.5)); e[0].run(dt, e[1], e[2], gas, on and tr.driver != 0, -1.0); e[1].stream_paused = e[0].db < -75.0
