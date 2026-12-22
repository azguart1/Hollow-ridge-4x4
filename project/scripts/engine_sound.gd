class_name EngineSound
extends RefCounted
## One truck's engine. Twelve loops run in step: six engine speeds, each with the foot off and with the foot down. Rpm and load decide which are heard.
## All loops start at the same point of the engine's turn and their lengths are simple multiples, so their pulses always land together.

const TURN := 6                 # engine cycles a second at pitch 1, which is 720 rpm
const QUIET := -80.0
var kind := ""
var letter := ""
var stream: AudioStreamSynchronized
var rpm := 800.0                # eased, what you hear
var load_ := 0.0
var db := QUIET                 # how loud the whole engine is, before the player's own volume
var pitch := 1.0
var gains := PackedFloat32Array()
var _unit := 420.0
var _off := []                  # how alike neighbouring loops are, -1 to 1
var _on := []
var _both := []
var _time := randf() * 100.0
var _was := 800.0

func _init(k: String, l := "") -> void:
	kind = SoundBank.engine_named(k); letter = l if l != "" else SoundBank.choice["engine_" + kind]; var info := SoundBank.engine_info(kind, letter)
	_unit = clampf(float(info.get("unit", 420)), 100.0, 5000.0); _off = _list(info, "alike_off", 5); _on = _list(info, "alike_on", 5); _both = _list(info, "alike_load", 6)
	gains.resize(12); stream = AudioStreamSynchronized.new(); stream.stream_count = 12
	for i in 12:
		var s := SoundBank.engine_loop(kind, letter, "%s_%d" % ["off" if i < 6 else "on", i % 6 + 1]); s.mix_rate = int(_unit) * SoundBank.BANDS[i % 6] * TURN
		stream.set_sync_stream(i, s); stream.set_sync_stream_volume(i, QUIET)
static func _list(d: Dictionary, k: String, n: int) -> Array:
	var v = d.get(k)
	return v if v is Array and v.size() == n and v.all(func(x): return x is float or x is int) else Array([0.4, 0.4, 0.4, 0.4, 0.4, 0.4]).slice(0, n)

## How far down the foot is, for the sound. Changing gear lifts it for a moment, a drowning engine misses.
static func load_of(t: Truck) -> float:
	var gas := maxf(t.throttle, t.brake if t.reverse else 0.0)
	if t.shift_wait > 0.45 and not t.reverse: gas *= 0.2
	if t.flood_time > 0.0 and fmod(t.flood_time * 4.0, 1.0) > 0.45: gas *= 0.15
	return clampf(gas, 0.0, 1.0)
## Friends only send their rpm: climbing or held high means foot down.
func guess(now: float, dt: float) -> float:
	var up := (now - _was) / maxf(dt, 0.001); _was = now
	return clampf(load_ + (clampf((now - 1100.0) / 1600.0, 0.0, 0.8) + clampf(up / 900.0, -1.0, 0.6) - load_) * 0.5, 0.0, 1.0)

## Fade weights at an engine speed: sum of squares is 1 when the loops have nothing in common, and less where they add up.
func weigh(at: float, down: float) -> void:
	gains.fill(0.0); var speed := at / 9000.0 * 12.0      # loop 1 is made at 750, loop 6 at 4500
	var i := 0
	while i < 4 and speed > 12.0 / SoundBank.BANDS[i + 1]: i += 1
	var lo: float = 12.0 / SoundBank.BANDS[i]; var hi: float = 12.0 / SoundBank.BANDS[i + 1]
	var u := smoothstep(0.12, 0.88, clampf(log(speed / lo) / log(hi / lo), 0.0, 1.0)) * PI * 0.5; var d := clampf(down, 0.0, 1.0) * PI * 0.5
	var a := cos(u); var b := sin(u); var off := cos(d); var on := sin(d); var rl := lerpf(_both[i], _both[i + 1], b * b)
	var nd := 1.0 / sqrt(maxf(1.0 + 2.0 * rl * off * on, 0.3)); var n0 := nd / sqrt(maxf(1.0 + 2.0 * _off[i] * a * b, 0.3)); var n1 := nd / sqrt(maxf(1.0 + 2.0 * _on[i] * a * b, 0.3))
	gains[i] = a * off * n0; gains[i + 1] = b * off * n0; gains[i + 6] = a * on * n1; gains[i + 7] = b * on * n1

## Every frame. `player` is an AudioStreamPlayer or AudioStreamPlayer3D; `loud` is added to its volume, `strain` bends the note.
func run(dt: float, player: Node, at: float, down: float, alive: bool, loud := 0.0, strain := 1.0) -> void:
	_time += dt; var k := 1.0 - exp(-dt * 14.0)
	load_ = lerpf(load_, down, 1.0 - exp(-dt * (11.0 if down > load_ else 8.0)))
	var idle := 1.0 - clampf((at - 850.0) / 600.0, 0.0, 1.0)      # never quite steady when it idles
	rpm = lerpf(rpm, clampf(at * strain, 350.0, 5600.0) * (1.0 + idle * (0.011 * sin(_time * 2.3) + 0.008 * sin(_time * 5.9))), k)
	db = lerpf(db, (-10.0 + 7.0 * load_ + 4.5 * clampf((rpm - 800.0) / 3700.0, 0.0, 1.0) + loud) if alive else QUIET, 1.0 - exp(-dt * (9.0 if alive else 5.0)))
	weigh(rpm, load_)
	for i in 12: stream.set_sync_stream_volume(i, linear_to_db(gains[i]) if gains[i] > 0.0002 else QUIET)
	# the audio server counts in steps of 1/65536 sample; whole multiples keep all twelve exactly in step for hours
	var unit := _unit * TURN / AudioServer.get_mix_rate() * 65536.0
	pitch = (maxf(roundf(rpm / 720.0 * (420.0 / _unit) * unit), 1.0) + 0.02) / unit
	player.pitch_scale = pitch; player.volume_db = db
