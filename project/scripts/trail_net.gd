class_name TrailNet
extends Node
## Drawing together on the big map: carries the messages for trail_sync.gd, and shows the trail that a friend is driving in while it grows.
## A finished line goes to the host, and the host tells everybody. A growing one goes straight to the others, as places of 4 bytes, and is only a picture until it is finished.
## Everything that comes in waits in line and is handled a few milliseconds a frame, so a friend with a big drawing is no hiccup.

const GROW := 0.4               # seconds between two looks at the trail being driven
const PIECE := 200              # points of it in one message: 800 bytes
const SOON := 2.0               # what friends changed is written to the file after this long
const EACH := 4000              # microseconds a frame for what came in
const QUEUE := 1500             # messages that may wait
var main
var net: Net
var ed: RoadEditor
var sync := TrailSync.new()
var unsaved := 0.0              # how long changes from friends wait to be written
var sent := 0                   # bytes, for the tests
var biggest := 0
var dropped := 0                # messages from somebody who sends too much
var _tick := 0.0
var _slow := 0.0
var _in := []                   # what came in: [function, arguments]
var _room := {}                 # player -> [messages, bytes, when]: what he may still send
var _grew := {}                 # player -> [number of the trail, its places]: what we told him
var _ended := {}                # player -> when his trail was finished. The line itself comes from the host
var _said_full := false

func begin(e: RoadEditor) -> void:
	ed = e; sync = TrailSync.new(); sync.who = SharePlan.me(); sync.by = _name(); sync.changed = _changed; sync.tell = _tell
	sync.begin(ed.plan, FileAccess.get_file_as_string(RoadEditor.LIVE) if FileAccess.file_exists(RoadEditor.LIVE) else "", float(FileAccess.get_modified_time(RoadEditor.AUTO)) if FileAccess.file_exists(RoadEditor.AUTO) else 0.0)
func _name() -> String: return TrailSync._plain(str(main.settings.name)).strip_edges().left(16)
func _exit_tree() -> void: if ed and unsaved > 0.0: ed.save()
## Our own drawing was changed by us.
func mine() -> void: sync.skip = _pen_key(); sync.by = _name(); sync.mine()
func _pen_key() -> String: return "l:" + str(main.pen.line.id) if main.pen and main.pen.on() else ""
func _changed(key: String, o) -> void:
	if key[0] == "l":
		for id in ed.growing.keys(): if str(ed.growing[id].id) == key.substr(2): ed.growing.erase(id); _ended.erase(id)
	unsaved = maxf(unsaved, 0.001); ed.friend_changed(key, o)
func _process(dt: float) -> void:
	if ed == null: return
	if unsaved > 0.0:
		unsaved += dt
		if unsaved > SOON: ed.save()
	if not net.on:
		if sync.on: _stop()
		return
	if not sync.on: _in.clear(); _room.clear(); _said_full = false; sync.skip = _pen_key(); sync.by = _name(); sync.start(net.hosting)
	for id in net.players: if id != net.me(): sync.joined(id)
	for id in sync._to.keys() + _grew.keys() + ed.growing.keys(): if not net.players.has(id): sync.left(id); _grew.erase(id); _drop(id); _room.erase(id)
	for id in _ended.keys(): if Time.get_ticks_msec() > _ended[id]: _drop(id)
	if not ed._drag.get("k", "") in ["point", "thing"]:      # not while we are moving something ourselves
		var stop := Time.get_ticks_usec() + EACH
		while not _in.is_empty() and Time.get_ticks_usec() < stop: var m: Array = _in.pop_front(); (m[0] as Callable).callv(m[1])
	_tick += dt; _slow += dt
	if _tick >= 0.1: _tick = 0.0; sync.skip = _pen_key(); sync.turn()
	if _slow >= GROW: _slow = 0.0; _tell_growing()
	if sync.full and not _said_full:
		_said_full = true; var s := "There is no room for more in the shared drawing. Yours is safe in your own"
		if ed.on: ed.say(s, 10.0)
		else: main.hud.toast("Not everything was shared", s, 6.0)
func _stop() -> void:
	sync.stop(); _in.clear(); _grew.clear(); _room.clear()
	for id in ed.growing.keys(): _drop(id)
	if unsaved > 0.0: ed.save()
	if ed.on: ed.say("Playing on your own now. All the trails are still here", 8.0)

# ---------- messages
func _tell(id: int, what: String, a: Array) -> void:
	for q in a: if q is PackedByteArray: sent += q.size(); biggest = maxi(biggest, q.size())
	callv("rpc_id", [id, "_" + what] + a)
## Is this somebody we play with, who does not send more than a game ever would? Ours sends at most 50 messages and about 30 KB a second.
func _may(bytes: int) -> int:
	var id := multiplayer.get_remote_sender_id()
	if ed == null or not net.on or not sync.on or not net.players.has(id): return 0
	var now := Time.get_ticks_msec() / 1000.0; var r: Array = _room.get(id, [300.0, 400000.0, now])
	r[0] = minf(300.0, r[0] + (now - r[2]) * 80.0) - 1.0; r[1] = minf(400000.0, r[1] + (now - r[2]) * 80000.0) - bytes; r[2] = now; _room[id] = r
	if r[0] < 0.0 or r[1] < 0.0 or _in.size() >= QUEUE: r[0] = maxf(r[0], -1.0); r[1] = maxf(r[1], -1.0); dropped += 1; return 0
	return id
@rpc("any_peer", "call_remote", "reliable", 4)
func _list(who: String, old: bool, i: int, n: int, raw: int, b: PackedByteArray) -> void: var id := _may(b.size()); if id and net.hosting: _in.append([sync.on_list, [id, who, old, i, n, raw, b]])
@rpc("any_peer", "call_remote", "reliable", 4)
func _put(seq: int, key: String, age: float, answer: bool, raw: int, b: PackedByteArray) -> void: var id := _may(b.size()); if id and net.hosting: _in.append([sync.on_put, [id, seq, key, age, answer, raw, b]])
@rpc("authority", "call_remote", "reliable", 4)
func _now_is(key: String, seq: int, age: float, raw: int, b: PackedByteArray) -> void: if _may(b.size()): _in.append([sync.on_set, [key, seq, age, raw, b]])
@rpc("authority", "call_remote", "reliable", 4)
func _need(keys: PackedStringArray) -> void: if _may(keys.size() * 20): _in.append([sync.on_need, [keys]])
@rpc("authority", "call_remote", "reliable", 4)
func _no(key: String, seq: int) -> void: if _may(20): _in.append([sync.on_no, [key, seq]])

# ---------- the trail somebody is driving in
func _places(l: Dictionary) -> PackedInt32Array:
	var o := PackedInt32Array(); var h: float = main.world.half
	for q in l.points: o.append(clampi(roundi((q[0] + h) / (h * 2.0) * 65535.0), 0, 65535) << 16 | clampi(roundi((q[1] + h) / (h * 2.0) * 65535.0), 0, 65535))
	return o
func _tell_growing() -> void:
	var l: Dictionary = main.pen.line if main.pen else {}; var now := _places(l) if not l.is_empty() else PackedInt32Array()
	for id in net.players:
		if id == net.me(): continue
		var g: Array = _grew.get(id, ["", PackedInt32Array()])
		if g[0] != "" and (l.is_empty() or g[0] != l.id): _grown.rpc_id(id, SharePlan._find(ed.plan.lines, g[0]) != null); _grew.erase(id); g = ["", PackedInt32Array()]
		if l.is_empty() or now.size() < 2: continue
		var was: PackedInt32Array = g[1]; var k := 0
		while k < was.size() and k < now.size() and was[k] == now[k]: k += 1
		if k == now.size() and k == was.size(): continue
		var part := now.slice(k, k + PIECE); var b := PackedByteArray(); b.resize(part.size() * 4)
		for i in part.size(): b.encode_u32(i * 4, part[i] & 0xffffffff)
		_grow.rpc_id(id, str(l.id), k, b); sent += b.size(); biggest = maxi(biggest, b.size()); _grew[id] = [str(l.id), now.slice(0, k + part.size())]
## From place number `from` on it goes like this. What came after that before is gone: he went back a bit.
@rpc("any_peer", "call_remote", "reliable", 4)
func _grow(line: String, from: int, b: PackedByteArray) -> void:
	var id := _may(b.size())
	if id == 0 or not TrailSync.key_ok("l:" + line) or line.begins_with("main") or b.size() > PIECE * 4 or b.size() % 4 != 0 or from < 0: return
	if SharePlan._find(ed.plan.lines, line) != null or ed.growing.keys().any(func(q): return q != id and str(ed.growing[q].id) == line): return      # that one is finished, or somebody else's
	var l: Dictionary = ed.growing.get(id, {})
	if l.is_empty() or l.id != line:
		if from != 0: return
		_drop(id); l = {"id": line, "kind": "trail", "name": "", "points": []}; ed.growing[id] = l
	if from > l.points.size() or from + b.size() / 4 > TrailSync.POINTS: return
	_ended.erase(id); l.points.resize(from); var h: float = main.world.half
	for i in range(0, b.size(), 4): var v := b.decode_u32(i); l.points.append([ed.plan.inside((v >> 16) / 65535.0 * h * 2.0 - h), ed.plan.inside((v & 65535) / 65535.0 * h * 2.0 - h)])
	for i in range(maxi(from, 1), l.points.size()):
		if Vector2(l.points[i][0] - l.points[i - 1][0], l.points[i][1] - l.points[i - 1][1]).length() > 100.0: _drop(id); return      # nobody drives like that
	ed._changed(l)
## It is finished, or it was thrown away.
@rpc("any_peer", "call_remote", "reliable", 4)
func _grown(kept: bool) -> void:
	var id := _may(4)
	if id == 0 or not ed.growing.has(id): return
	if kept: _ended[id] = Time.get_ticks_msec() + 15000
	else: _drop(id)
func _drop(id: int) -> void:
	_ended.erase(id)
	if not ed.growing.has(id): return
	var line: String = ed.growing[id].id; ed.growing.erase(id)
	if SharePlan._find(ed.plan.lines, line) == null: ed._drop_node(line)
