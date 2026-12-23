class_name TruckSounds
extends Node
## Everything you hear around our own truck: engine, tires on the ground, mud, water, winch, trailer, rocks and logs, wind and birds.
## main.gd calls step() every frame. It only listens: it reads the truck and never changes it. Which files play is in data/sounds.json.

const OFF := -60.0
const LOOPS := {"rock_slow": ["tires", "rock_slow"], "rock_roll": ["tires", "rock_roll"], "rock_slip": ["tires", "rock_slip"], "gravel_slow": ["tires", "gravel_slow"], "gravel_roll": ["tires", "gravel_roll"], "gravel_slip": ["tires", "gravel_slip"],
	"dirt_roll": ["tires", "dirt_roll"], "dirt_slip": ["tires", "dirt_slip"], "grass_roll": ["tires", "grass_roll"], "grass_slip": ["tires", "grass_slip"], "rubber_roll": ["tires", "rubber_roll"], "rubber_slip": ["tires", "rubber_slip"],
	"wood_roll": ["tires", "wood_roll"], "wood_slip": ["tires", "wood_slip"], "mud": ["mud", "spin"], "water": ["water", "wade"], "creek": ["water", "creek"], "winch": ["gear", "winch"], "rattle": ["gear", "rattle"],
	"wind": ["outside", "wind"], "forest": ["outside", "forest"], "night": ["outside", "night"]}
const HITS := {"crash": ["body", "crash"], "clunk": ["body", "clunk"], "splash": ["water", "splash"], "suck": ["mud", "suck"], "splat": ["mud", "splat"], "kick": ["tires", "kick"], "rub": ["tires", "rub"], "bounce": ["tires", "bounce"], "crack": ["wood", "crack"],
	"chain": ["gear", "chain"], "ramp": ["gear", "ramp"], "ratchet": ["gear", "ratchet"]}
const GROUNDS := ["rock", "gravel", "dirt", "grass", "rubber", "wood"]
const ROLL := [-12.0, -13.0, -13.0, -16.0, -12.0, -13.0]      # how loud all four wheels are on it at speed, dB
const SLIP := [-10.0, -9.0, -10.0, -12.0, -9.0, -10.0]      # and with the wheels spinning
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
var _roll := PackedFloat32Array([0, 0, 0, 0, 0, 0])      # how much each kind of ground is heard now, rolling and slipping
var _skid := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var _share := PackedFloat32Array([0, 0, 0, 0, 0, 0])

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k in LOOPS: _add(k, SoundBank.loop(LOOPS[k][0], LOOPS[k][1])); _db[k] = OFF; main.snd[k].volume_db = OFF; main.snd[k].play(randf() * 3.0); main.snd[k].stream_paused = true
	for k in HITS: _add(k, SoundBank.takes(HITS[k][0], HITS[k][1], 1.1, 1.5))
func _add(k: String, s: AudioStream) -> void: var p := AudioStreamPlayer.new(); p.stream = s; p.process_mode = Node.PROCESS_MODE_ALWAYS; p.max_polyphony = 3 if k in HITS else 1; p.bus = SoundBank.bus("Outside") if k == "creek" else SoundBank.bus_of(LOOPS[k][0] if k in LOOPS else HITS[k][0]); add_child(p); main.snd[k] = p
func _fit(kind: String) -> void:      # another truck: another engine
	if engine: engine.hub.queue_free()
	engine = EngineSound.new(kind).start(self); main.snd.engine = engine.voices[0]

func hit(k: String, db: float, gap := 0.12, pitch := 1.0) -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now < _next.get(k, 0.0): return
	_next[k] = now + gap; var p: AudioStreamPlayer = main.snd[k]; p.volume_db = db; p.pitch_scale = pitch; p.play()
func _ease(k: String, want: float, dt: float, pitch := 1.0, quick := 9.0) -> void:
	want = maxf(want, OFF)
	if want <= OFF and _db[k] < OFF + 0.05: return      # already silent
	_db[k] = lerpf(_db[k], want, 1.0 - exp(-dt * quick)); var p: AudioStreamPlayer = main.snd[k]; p.stream_paused = _db[k] < -57.0; p.volume_db = _db[k]; p.pitch_scale = clampf(pitch, 0.4, 2.0)

func step(dt: float, on: bool) -> void:
	var t: Truck = main.truck; var kind := SoundBank.engine_of(t)
	if engine == null or engine.kind != kind: _fit(kind)
	engine.run(dt, t.rpm, EngineSound.load_of(t), on and not t.stalled(), -9.0 if main.net and main.net.haul.seat else 0.0, main.wet.strain)
	var v := t.linear_velocity.length(); var on_ground := 0; var slip := 0.0; var sink := 0.0; var deep := 0.0; var give := 0.0; var spin := 0.0; var bump := 0.0
	for i in 4:
		var w := t.wheels[i]; deep = maxf(deep, w.water); spin = maxf(spin, absf(w.spin) * t.radius)
		bump = maxf(bump, (_length[i] - w.length) / maxf(dt, 0.001)); _length[i] = w.length
		if not w.grounded: continue
		on_ground += 1; slip = maxf(slip, w.slip); give = maxf(give, w.give)
		if w.mud > 0.0: sink = maxf(sink, w.sink)
	_tires(dt, on, t, v)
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
	if on and absf(give - _give) > dt * 0.35 and give > 0.03 and v > 0.25: hit("rub", -23.0 + minf(v * 2.0, 8.0), randf_range(0.7, 1.6), randf_range(0.8, 1.05))
	if on and give > 0.05 and _give <= 0.05 and v > 0.5: hit("bounce", -18.0 + minf(v * 1.8, 10.0), 0.25)
	_give = lerpf(_give, give, 1.0 - exp(-dt * 9.0))
	if on and bump > 2.3 and on_ground > 0 and t.settle <= 0.0: hit("clunk", -27.0 + minf((bump - 2.3) * 4.0, 14.0), 0.22)
	_ease("winch", -17.0 if on and t.winching else OFF, dt, 1.12 - 0.22 * clampf(1.0 - v * 0.8, 0.0, 1.0), 11.0)
	_trailer(dt, on); _seats(dt, on)
	# outside
	var high := clampf(t.global_position.y / 40.0, 0.0, 9.0); var rain: float = main.world.weather.falling; var day := clampf(minf(main.hour - 5.6, 20.4 - main.hour) / 0.8, 0.0, 1.0); var hush := minf(v * 0.6, 7.0) + rain * 14.0
	_ease("wind", OFF if not on else -31.0 + high + v * 0.3, dt, 0.92 + v * 0.008, 3.0); _ease("forest", OFF if not on or day <= 0.02 else -33.0 - (1.0 - day) * 20.0 - hush - high, dt, 1.0, 2.0); _ease("night", OFF if not on or day >= 0.98 else -34.0 - day * 20.0 - hush - high, dt, 1.0, 2.0)
## Each wheel is heard on what it stands on: two on rock and two on dirt sound like that. Rolling and slipping are kept apart.
func _tires(dt: float, on: bool, t: Truck, v: float) -> void:
	_roll.fill(0.0); _skid.fill(0.0)
	for w in t.wheels:
		if not on or not w.grounded: continue
		var dry := clampf(1.0 - w.water * 2.5, 0.0, 1.0) * (1.0 - clampf(w.sink * 14.0, 0.0, 1.0) if w.mud > 0.0 else 1.0)      # mud and water have their own sounds
		if dry < 0.02: continue
		ground(w, _share); var turning := absf(w.spin) * t.radius; var press := 0.25 * dry * clampf(w.load / (t.mass * 2.45), 0.25, 1.8)
		var going := pow(clampf(minf(turning, v) / 7.0, 0.0, 1.3), 0.85) if v > 0.08 else 0.0; var slide := pow(clampf((w.slip - 0.35) / 5.5, 0.0, 1.2), 1.3)
		for k in 6: _roll[k] += _share[k] * press * going; _skid[k] += _share[k] * press * slide
	var fast := smoothstep(1.0, 4.0, v); var slip := 0.0
	for w in t.wheels: slip = maxf(slip, w.slip if w.grounded else 0.0)
	for k in 6:
		var g: String = GROUNDS[k]; var r: float = ROLL[k] + 10.0 * log(_roll[k] + 0.000001) / log(10.0) if _roll[k] > 0.0 else OFF; var p := 0.92 + minf(v, 12.0) * (0.015 if k > 0 else 0.005)      # rock keeps its own pace: played faster it sounds like a pickaxe
		if k < 2: _ease(g + "_slow", r + linear_to_db(maxf(cos(fast * PI * 0.5), 0.001)), dt, p); _ease(g + "_roll", r + linear_to_db(maxf(sin(fast * PI * 0.5), 0.001)), dt, p)
		else: _ease(g + "_roll", r, dt, p)
		_ease(g + "_slip", SLIP[k] + 10.0 * log(_skid[k] + 0.000001) / log(10.0) if _skid[k] > 0.0 else OFF, dt, 0.9 + minf(slip, 10.0) * 0.018, 12.0)
	var stones := _roll[1] * 5.0 + _skid[1] * 12.0      # a pebble in the wheel arch now and then
	if stones > 0.4 and randf() < dt * minf(stones, 7.0): hit("kick", -33.0 + minf(stones * 1.6, 9.0), 0.06)
## What is under this wheel, as shares of GROUNDS that add up to 1.
func ground(w: Truck.Wheel, into: PackedFloat32Array) -> void:
	into.fill(0.0)
	if not is_instance_valid(w.on): w.on = null      # what it stood on was just taken away
	if w.soft or w.kind == "tire": into[4] = 1.0; return
	if w.kind == "log" or w.on is DownedLog: into[5] = 1.0; return
	if w.kind == "rock": into[0] = 1.0; return
	if w.on: into[5] = 0.5; into[4] = 0.5; return      # a trailer deck: hollow planks
	var world: World = main.world; var c := world.splat.get_pixelv(_spot(w.hit)); var path := maxf(c.r, smoothstep(0.4, 0.62, world.path_at(w.hit)))
	var loose := clampf(0.3 + 0.3 * sin(w.hit.x * 0.061 + 1.7 * sin(w.hit.z * 0.043)), 0.0, 1.0)      # trails are packed dirt with gravelly stretches
	if w.hit.y < 13.4: loose = maxf(loose, 0.75)      # the shore and the creek
	var bare := smoothstep(0.80, 0.68, world.normal(w.hit.x, w.hit.z).y) * (1.0 - c.b)      # steep ground shows its rock, like the picture does
	into[0] = bare * 0.7; into[1] = bare * 0.3 + (1.0 - bare) * path * loose; into[2] = (1.0 - bare) * path * (1.0 - loose); into[3] = (1.0 - bare) * (1.0 - path)
	if c.b > 0.0:      # snow is soft and quiet
		var s := c.b * 0.7; into[3] += (into[0] + into[1] + into[2]) * s
		for k in 3: into[k] *= 1.0 - s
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
			var own := EngineSound.new("i4"); var place := Node3D.new(); place.position = tr.spec.seat; tr.add_child(place); own.start(place, false); tr.set_meta("engine", [own, place, 850.0])
		var e: Array = tr.get_meta("engine"); var v: float = tr.ground_speed()
		var gas: float = 0.0 if tr.driver == 0 else absf(h.gas) if h.seat == tr else absf(tr.drv.y) if tr == h.mine else clampf(v * 0.2, 0.0, 0.6)
		e[2] = lerpf(e[2], 850.0 + minf(v * 270.0, 1900.0) + gas * 700.0, 1.0 - exp(-dt * 3.5)); e[0].hear(e[1].global_position, main.cam, dt); e[0].run(dt, e[2], gas, on and tr.driver != 0, -1.0)
