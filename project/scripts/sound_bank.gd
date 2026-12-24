class_name SoundBank
## Which sound files to use. data/sounds.json holds the choices: change one letter there to switch a sound. The files are in sfx/<topic>/<letter>/.
## Then also change exclude_filter in export_presets.cfg: it leaves the letters that are not chosen out of the game. --sound checks that the two agree.
## Anything wrong in there is reported and falls back to the first letter that exists, so a typo can never make the game silent.

const FILE := "res://data/sounds.json"
const ENGINES := ["v8", "v6", "i4", "i6", "diesel"]
const TOPICS := ["mud", "water", "wood", "tires", "body", "gear", "outside"]
const BANDS := [12, 8, 6, 4, 3, 2]      # how long one engine turn is in each loop; loop 1 is idle, loop 6 is flat out

const BUS := {"tires": "Tires", "mud": "Mud and water", "water": "Mud and water", "wood": "Logs and hits", "body": "Logs and hits", "gear": "Winch and trailer", "outside": "Outside"}

static var sets: Dictionary = _json("res://data/sound_sets.json")
static var choice: Dictionary = check(_json(FILE))
static var _loops := {}

static func _json(file: String) -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
	if d is Dictionary: return d
	print("Sounds: %s cannot be read, using the standard ones" % file); return {}
## Clean choices out of whatever was in the file.
static func check(d: Dictionary) -> Dictionary:
	var out := {"trucks": {}}
	for k in ENGINES: out["engine_" + k] = _letter(d, "engine_" + k, letters(k))
	for k in TOPICS: out[k] = _letter(d, k, letters(k))
	var t = d.get("trucks", {})
	if t is Dictionary:
		for id in t:
			if t[id] is String and t[id] in ENGINES: out.trucks[id] = t[id]
			else: print("Sounds: there is no engine \"%s\" for the truck \"%s\"" % [t[id], id])
	return out
static func _letter(d: Dictionary, k: String, have: Array) -> String:
	var v = d.get(k, have[0])
	if v is String and v in have: return v
	print("Sounds: \"%s\" cannot be \"%s\", using %s" % [k, v, have[0]]); return have[0]
static func letters(topic: String) -> Array:
	if topic in ENGINES: var e := ["A", "B", "C"].filter(func(x): return ResourceLoader.exists("res://sfx/engine/%s/%s/off_1.wav" % [topic, x])); return e if e.size() > 0 else ["A"]
	var l = sets.get("topics", {}).get(topic, ["A"]); l = l.filter(func(x): return DirAccess.dir_exists_absolute("res://sfx/%s/%s" % [topic, x])) if l is Array else []; return l if l.size() > 0 else ["A"]
## The engines that are here, as "v8_A". The game players get has only the chosen ones: the others are left out in export_presets.cfg to keep it small.
static func engines_here() -> Array: return sets.get("engines", {}).keys().filter(func(id): return id.get_slice("_", 1) in letters(id.get_slice("_", 0)))

## Which engine a truck has: sounds.json may say so, else its own "sound", else a V8.
static func engine_of(t: Truck) -> String: return choice.trucks.get(t.id, engine_named(t.spec.get("sound")))
static func engine_named(v) -> String: return v if v is String and v in ENGINES else "v8"
static func engine_info(kind: String, letter := "") -> Dictionary:
	var d = sets.get("engines", {}).get("%s_%s" % [kind, letter if letter != "" else choice["engine_" + kind]], {}); return d if d is Dictionary else {}

## The volume group a sound belongs to: "Engine", "Tires", "Mud and water", "Logs and hits", "Winch and trailer", "Outside" or "Menu". Made when first asked for, so any script may ask first.
static func bus(name: String) -> StringName:
	if AudioServer.get_bus_index(name) < 0:
		_guard(); AudioServer.add_bus(); var i := AudioServer.bus_count - 1; AudioServer.set_bus_name(i, name); AudioServer.set_bus_send(i, &"Master")
	return StringName(name)
static func bus_of(topic: String) -> StringName: return bus(BUS.get(topic, "Menu"))
## A limiter at the very end. It does nothing in normal driving; when six trucks and a crash add up to too much it turns down for a moment instead of crackling.
static func _guard() -> void:
	for k in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, k) is AudioEffectHardLimiter: return
	var l := AudioEffectHardLimiter.new(); l.ceiling_db = -1.0; l.release = 0.15; AudioServer.add_bus_effect(0, l)

static func path(topic: String, name: String, ext := ".ogg", letter := "") -> String: return "res://sfx/%s/%s/%s%s" % [topic, letter if letter != "" else choice[topic], name, ext]
## A sound that goes round without a seam.
static func loop(topic: String, name: String) -> AudioStream:
	var s: AudioStreamOggVorbis = load(path(topic, name + "_loop")); s.loop = true; return s
## Engine loops. Godot plays the end point as well and then goes on from the second sample, so each file repeats its first sample at the end:
## without it there is a click or the loops slowly drift apart.
static func engine_loop(kind: String, letter: String, name: String) -> AudioStreamWAV:
	var f := "res://sfx/engine/%s/%s/%s.wav" % [kind, letter, name]
	if not _loops.has(f): var s: AudioStreamWAV = load(f); s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = roundi(s.get_length() * s.mix_rate) - 1; _loops[f] = s
	return _loops[f]
## Several takes of one short sound: never the same one twice running, and each time a little higher, lower, louder or softer.
static func takes(topic: String, name: String, pitch := 1.08, db := 1.5) -> AudioStreamRandomizer:
	var r := AudioStreamRandomizer.new(); r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS; r.random_pitch = pitch; r.random_volume_offset_db = db; var i := 1
	while ResourceLoader.exists(path(topic, "%s_%d" % [name, i])): r.add_stream(-1, load(path(topic, "%s_%d" % [name, i]))); i += 1
	return r
