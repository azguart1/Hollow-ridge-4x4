class_name TrailSync
extends RefCounted
## The rules for drawing together, without any network: trail_net.gd carries the messages, trail_sync_test.gd plays them out between a few drawings in one game.
## The host decides the order. Every line, crossing, place and note has a key ("l:r12ab"). For each key there is a small record: when it was last changed, a sum of what is in it, or that it was taken out.
## Those records are kept next to the drawing, also while playing alone, so whoever joins later only has to compare: the last change wins, nothing doubles, and nothing goes missing just because a file was lost.
## Whose it is goes as in share_plan.gd: nothing for our own, a friend's number and name for his. That never changes, whoever edits it.

const CAP := {"l": SharePlan.MOST_LINES, "c": SharePlan.MOST_MARKS, "p": SharePlan.MOST_MARKS, "n": SharePlan.MOST_MARKS}      # so many of each in one drawing together
const LISTS := {"l": "lines", "c": "crossings", "p": "places", "n": "notes"}
const POINTS := 4000            # points in one line
const LONG := 60000.0            # metres in one line: a few points can make one that takes the game minutes to work out
const RAW := 60000              # bytes one thing may be, unpacked
const LIST := 300               # records in one piece of the list
const GONE := 2000              # things taken out that we remember
const TURN := 5                 # things in one turn, ten turns a second
const BYTES := 2500             # and about so many bytes
const LATE := 20.0              # no answer for this long: send it again
var plan: RoadPlan
var who := ""                   # our number, share_plan.gd me()
var by := "Driver"              # and name
var records := {}               # key -> [time of the last change (0: from before this was kept, 1: the same, but a main road moved or taken out), sum, gone]
var old := false                # the drawing is older than the records: what we took out back then is not in them
var skip := ""                  # the trail being driven right now: not finished, so it does not count yet
var hosting := false
var on := false
var tell := Callable()          # (player, what, [arguments]): puts a message on its way
var changed := Callable()       # (key, thing or null): a friend changed this in our drawing
var clock := func() -> float: return Time.get_unix_time_from_system()
var full := false               # something of ours did not fit in the shared drawing
var _map := {}                  # the crossings, places and notes that came with the map
var _seq := 0
var _out := {}                  # guest: key -> true when it only answers what the host asked for
var _wait := {}                 # guest: key -> [number, when]: sent, and the host has not said what became of it
var _to := {}                   # host: player -> {key: true} still to send
var _ack := {}                  # host: player -> {key: number of his last change we handled}
var _stamp := {}                # host: key -> goes up with every change
var _asked := {}                # host: player -> {key: the stamp when we asked for it}
var _order := 0
var _parts := {}                # host: player -> the pieces of his list so far

# ---------- what is in a drawing
static func key_ok(k) -> bool: return k is String and k.length() > 2 and k.length() <= 42 and k[1] == ":" and LISTS.has(k[0]) and _plain(k) == k
static func _plain(s: String) -> String:
	var o := ""
	for c in s: o += c if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127 else " "
	return o
static func who_ok(s) -> bool: return s is String and s.length() == 10 and s.is_valid_hex_number()
static func _t(v: float) -> int: return roundi(v * 10.0)
## What counts as the thing itself, without its number and who drew it.
static func body(k: String, o: Dictionary) -> Array:
	match k:
		"l":
			var d := []; var x := 0; var z := 0
			for q in o.points: var a := _t(q[0]); var c := _t(q[1]); d.append(a - x); d.append(c - z); x = a; z = c
			return [o.kind, o.name, d]
		"c": return [o.kind, _t(o.x), _t(o.z)]
		"p": return [o.type, o.name, _t(o.x), _t(o.z)]
	return [o.text, _t(o.x), _t(o.z)]
static func sum(k: String, o: Dictionary) -> String: return JSON.stringify(body(k, o)).md5_text().left(12)
## Everything in the drawing by its key. Whatever has no number yet, or one that is taken, gets one.
func things() -> Dictionary:
	var all := {}
	for k in LISTS:
		for o in plan.get(LISTS[k]):
			if str(o.get("id", "")) == "" or all.has(k + ":" + str(o.id)): o.id = RoadPlan.fresh_id()
			all[k + ":" + str(o.id)] = o
	return all
func find(key: String): return SharePlan._find(plan.get(LISTS[key[0]]), key.substr(2))
## What came with the map belongs to nobody.
func shared(key: String) -> bool: return key.begins_with("l:main") or _map.has(key)
func _own(key: String, o: Dictionary) -> bool: return not o.has("who") and not shared(key)

# ---------- the records
## `s` is the file with the records, `when` the time the drawing was written.
func begin(p: RoadPlan, s: String, when: float) -> void:
	plan = p; records = {}; old = false; var came := RoadPlan.new(p.world); came.take(FileAccess.get_file_as_string(p.world.folder + "/main_roads.json")); _map = {}
	for k in ["c", "p", "n"]: for o in came.get(LISTS[k]): _map[k + ":" + str(o.id)] = true
	var all := things(); var j := JSON.new(); var d = j.data if s.length() < 4000000 and j.parse(s) == OK else null
	if not d is Dictionary or not d.get("items") is Dictionary:      # the first time
		for k in all: records[k] = [0.0, sum(k[0], all[k]), false]; old = old or k[0] == "l" and _own(k, all[k])
		for o in came.lines:
			var k: String = "l:" + str(o.id)
			if not all.has(k): records[k] = [1.0, "", true]
			elif records[k][1] != sum("l", o): records[k][0] = 1.0
		return
	old = d.get("old") == true and not all.is_empty()
	for k in d.items:
		var r = d.items[k]
		if not key_ok(k) or not r is Array or r.size() != 3 or not RoadPlan._num(r[0]) or not r[1] is String or not r[2] is bool: continue
		if r[2] and not all.has(k): records[k] = [clampf(r[0], 0.0, when + 1e6), "", true]
		elif all.has(k) and not r[2] and r[1] == sum(k[0], all[k]): records[k] = [clampf(r[0], 0.0, when + 1e6), r[1], false]
	for k in all: if not records.has(k): records[k] = [when, sum(k[0], all[k]), false]      # one that is missing from the drawing was not taken out by anybody: the file was lost or put back
func text() -> String: return JSON.stringify({"v": 1, "old": old, "items": records}, "", false)
## Compares the drawing with the records, and gives the keys of what is new, changed or gone.
func scan(when := -1.0) -> Array:
	var t: float = when if when >= 0.0 else clock.call(); var all := things(); var out := []
	for k in all:
		if k == skip: continue
		var h := sum(k[0], all[k]); var r = records.get(k)
		if r == null or r[2] or r[1] != h: records[k] = [t, h, false]; out.append(k)
	for k in records: if not records[k][2] and not all.has(k): records[k] = [t, "", true]; out.append(k)
	var g := records.keys().filter(func(k): return records[k][2])
	if g.size() > GONE:
		g.sort_custom(func(a, b): return records[a][0] < records[b][0])
		for k in g.slice(0, g.size() - GONE): records.erase(k)
	return out
## We changed something ourselves.
func mine() -> void:
	for k in scan():
		if not on: continue
		if hosting: _spread(k)
		else: _out[k] = false

# ---------- packing
static func squeeze(s: String) -> Array: var b := s.to_utf8_buffer(); return [b.size(), b.compress(FileAccess.COMPRESSION_DEFLATE)]
## Unpacks to at most `most` bytes, or gives null.
static func loosen(raw: int, b: PackedByteArray, most := RAW):
	if raw < 2 or raw > most or b.is_empty() or b.size() > most: return null
	var u := b.decompress(raw, FileAccess.COMPRESSION_DEFLATE); var j := JSON.new()
	return j.data if u.size() == raw and j.parse(u.get_string_from_utf8()) == OK else null
static func long(l: Dictionary) -> float:
	var s := 0.0
	for i in range(1, l.points.size()): s += Vector2(l.points[i][0] - l.points[i - 1][0], l.points[i][1] - l.points[i - 1][1]).length()
	return s
## Is there room for this one that came in?
func _room(key: String, o: Dictionary) -> bool:
	var l: Array = plan.get(LISTS[key[0]]); var was = find(key)
	if was == null and l.size() >= CAP[key[0]]: return false
	if key[0] != "l": return true
	var all := long(o) - (long(was) if was != null else 0.0); var many: int = o.points.size() - (was.points.size() if was != null else 0)      # the same limits as a message with trails
	for q in l: all += long(q); many += q.points.size()
	return all < SharePlan.MOST_LONG and many <= SharePlan.MOST_POINTS
## A thing as [size, bytes], [0, nothing] when it is gone, or [] when it is too big to send.
func pack(key: String) -> Array:
	var o = find(key)
	if o == null: return [0, PackedByteArray()]
	if key[0] == "l" and (o.points.size() > POINTS or long(o) > LONG): return []
	var main_ := shared(key); var s := squeeze(JSON.stringify([body(key[0], o), "" if main_ else o.get("who", who), "" if main_ else o.get("by", by)], "", false)); return s if s[0] <= RAW else []
## What came in, checked and made whole by the same reader as a file, or null.
func open(key: String, raw: int, b: PackedByteArray):
	var a = loosen(raw, b)
	if not key_ok(key) or not a is Array or a.size() != 3 or not a[0] is Array or not a[1] is String or not a[2] is String: return null
	var c: Array = a[0]; var k := key[0]; var texts: int = {"l": 2, "c": 1, "p": 2, "n": 1}[k]
	if c.size() != (3 if k in ["l", "c", "n"] else 4): return null
	for i in c.size(): if i < texts and not c[i] is String or i >= texts and k != "l" and not RoadPlan._num(c[i]): return null
	var o := {"id": key.substr(2)}; var main_ := shared(key)
	if not main_:
		if not who_ok(a[1]): return null
		o.who = a[1]; o.by = _plain(a[2])
	match k:
		"l":
			if not RoadPlan.KIND.has(c[0]) or not c[2] is Array or c[2].size() < 4 or c[2].size() > POINTS * 2 or c[2].size() % 2 != 0 or not c[2].all(func(v): return RoadPlan._num(v)): return null
			o.kind = c[0]; o.name = _plain(c[1]); var p := []; var x := 0.0; var z := 0.0
			for i in range(0, c[2].size(), 2): x += c[2][i]; z += c[2][i + 1]; p.append([x / 10.0, z / 10.0])
			o.points = p
		"c": o.kind = c[0]
		"p": o.type = c[0]; o.name = _plain(c[1])
		"n": o.text = _plain(c[0])
	if k != "l": o.x = c[-2] / 10.0; o.z = c[-1] / 10.0
	var read := RoadPlan.new(plan.world); var d := {"format": "hollow_ridge_roads", "lines": []}; d[LISTS[k]] = [o]
	if not read.take(JSON.stringify(d)): return null
	var l: Array = read.get(LISTS[k])
	if l.size() != 1 or str(l[0].id) != o.id or k == "l" and long(l[0]) > LONG: return null
	if l[0].get("who", "") == who: l[0].erase("who"); l[0].erase("by")      # ours, on its way back
	return l[0]
## How long ago it was changed. The clocks of two PCs differ, so times go as ages. -1 and -2: from before there were records.
func age(key: String) -> float: var r = records.get(key); return -1.0 if r == null or r[0] <= 0.0 else -2.0 if r[0] <= 1.0 else maxf(0.0, clock.call() - r[0])
func _time(a: float) -> float: return 0.0 if a == -1.0 or not is_finite(a) else 1.0 if a < 0.0 else maxf(2.0, clock.call() - a)
## Puts it in our drawing. The thing keeps being the same object, so whoever has it picked or is naming it goes on.
func _apply(key: String, o, a: float) -> void:
	var l: Array = plan.get(LISTS[key[0]]); var was = find(key)
	if o == null:
		if was != null: l.remove_at(_index(l, was))
		records[key] = [_time(a), "", true]
	else:
		var h := sum(key[0], o)
		if was == null: l.append(o)
		else: was.clear(); was.merge(o); o = was
		records[key] = [_time(a), h, false]
	if changed.is_valid(): changed.call(key, o)
static func _index(l: Array, o) -> int:
	for i in l.size(): if is_same(l[i], o): return i
	return -1
func _same(key: String, o) -> bool: var was = find(key); return was == null and o == null or was != null and o != null and sum(key[0], was) == sum(key[0], o)

# ---------- together
func start(as_host: bool) -> void:
	stop(); on = true; hosting = as_host
	if not hosting: scan(); _send_list()
func stop() -> void: on = false; hosting = false; full = false; _out.clear(); _wait.clear(); _to.clear(); _ack.clear(); _asked.clear(); _parts.clear(); _stamp.clear(); _order = 0
func joined(id: int) -> void: if hosting and not _to.has(id): _to[id] = {}; _ack[id] = {}; _asked[id] = {}
func left(id: int) -> void: for d in [_to, _ack, _asked, _parts]: d.erase(id)
func busy() -> bool: return not _out.is_empty() or not _wait.is_empty() or _to.values().any(func(d): return not d.is_empty())
func _spread(key: String) -> void:
	_order += 1; _stamp[key] = _order
	for id in _to: _to[id][key] = true
## Guest: what we have, so the host can tell what is new for whom. [key, age, sum, 1 it is ours + 2 it is gone]
func _send_list() -> void:
	var l := []
	for k in records:
		if k == skip: continue
		var o = find(k); l.append([k, snappedf(age(k), 0.01), records[k][1], int(o != null and _own(k, o)) + 2 * int(records[k][2])])
	var n := maxi(1, ceili(l.size() / float(LIST)))
	for i in n: var s := squeeze(JSON.stringify(l.slice(i * LIST, (i + 1) * LIST))); tell.call(1, "list", [who, old, i, n, s[0], s[1]])
func on_list(id: int, his: String, his_old: bool, i: int, n: int, raw: int, b: PackedByteArray) -> void:
	if not hosting or not _to.has(id) or not who_ok(his) or n < 1 or n > 30 or i < 0 or i >= n: return
	var a = loosen(raw, b)
	if not a is Array or a.size() > LIST: return
	if i == 0: _parts[id] = {"n": n, "next": 0, "items": {}}
	var p: Dictionary = _parts.get(id, {})
	if p.is_empty() or p.next != i or p.n != n: return
	for q in a:
		if q is Array and q.size() == 4 and key_ok(q[0]) and RoadPlan._num(q[1]) and q[2] is String and RoadPlan._num(q[3]): p.items[q[0]] = {"t": _time(q[1]), "h": q[2].left(12), "own": int(q[3]) & 1 == 1, "gone": int(q[3]) & 2 == 2}
	p.next += 1
	if p.next == n: _parts.erase(id); _compare(id, p.items, his, his_old)
## Who has the last word on this one: "same", "ours" or "his". Either may be null: never heard of it.
static func verdict(a, b) -> String:
	if a == null and b == null: return "same"
	if a == null: return "same" if b.gone else "his"
	if b == null: return "same" if a.gone else "ours"
	if a.gone and b.gone or not a.gone and not b.gone and a.h == b.h: return "same"
	if a.gone: return "his" if b.own or b.t >= a.t else "ours"      # what somebody drew himself does not disappear from his own drawing while he is away
	if b.gone: return "ours" if a.own or a.t >= b.t else "his"
	if a.t != b.t: return "ours" if a.t > b.t else "his"
	return "his" if b.own and not a.own else "ours"
func _compare(id: int, his: Dictionary, his_who: String, his_old: bool) -> void:
	var need := []; var all := his.duplicate(); all.merge(records)
	for k in all:
		if k == skip: continue
		var r = records.get(k); var o = find(k); var a = null if r == null else {"t": r[0], "h": r[1], "own": o != null and _own(k, o), "gone": r[2]}; var b = his.get(k)
		if b == null and o != null and his_old and r[0] == 0.0 and str(o.get("who", "")) == his_who: _apply(k, null, -1.0); _spread(k); continue      # one of his that he took out before there were records
		match verdict(a, b):
			"ours": _to[id][k] = true
			"his":
				if b.gone: _apply(k, null, clock.call() - b.t if b.t > 1.0 else -1.0 - b.t); _spread(k)
				else: _asked[id][k] = _stamp.get(k, 0); need.append(k)
	for i in range(0, need.size(), LIST): tell.call(id, "need", [PackedStringArray(need.slice(i, i + LIST))])
## Guest: the host does not have these, or older ones.
func on_need(keys: PackedStringArray) -> void:
	if hosting or not on or keys.size() > LIST: return
	for k in keys: if key_ok(k) and records.has(k) and not _out.has(k) and k != skip: _out[k] = true
## Ten times a second: send a few of what waits.
func turn() -> void:
	if not on: return
	if hosting:
		for id in _to:
			var bytes := 0
			for k in _to[id].keys().slice(0, TURN):
				if bytes > BYTES: break
				_to[id].erase(k); var s := pack(k)
				if s.is_empty() or k == skip:
					full = full or s.is_empty()
					if _ack[id].has(k): tell.call(id, "no", [k, _ack[id][k]]); _ack[id].erase(k)
					continue
				bytes += s[1].size(); tell.call(id, "now_is", [k, _ack[id].get(k, 0), age(k), s[0], s[1]]); _ack[id].erase(k)
		return
	var now := Time.get_ticks_msec() / 1000.0; var bytes_ := 0
	for k in _wait: if now - _wait[k][1] > LATE and not _out.has(k): _out[k] = false
	for k in _out.keys().slice(0, TURN):
		if bytes_ > BYTES: break
		var s := pack(k); var answer: bool = _out[k]; _out.erase(k)
		if s.is_empty() or k == skip: full = full or s.is_empty(); _wait.erase(k); continue
		_seq += 1; _wait[k] = [_seq, now]; bytes_ += s[1].size(); tell.call(1, "put", [_seq, k, age(k), answer, s[0], s[1]])
## Host: a friend changed something. Whatever we make of it, he hears how it is now.
func on_put(id: int, seq: int, key: String, a: float, answer: bool, raw: int, b: PackedByteArray) -> void:
	if not hosting or not _to.has(id) or not key_ok(key) or key == skip: return
	_ack[id][key] = seq
	if answer and _asked[id].has(key) and _stamp.get(key, 0) > _asked[id][key]: _to[id][key] = true; return      # somebody else changed it after we asked: that is newer
	var o = open(key, raw, b) if raw > 0 else null; var was = find(key)
	if raw != 0 and o == null or o != null and not _room(key, o): _ack[id].erase(key); tell.call(id, "no", [key, seq]); return
	if o != null and was == null and answer and old and a == -1.0 and _own(key, o) and not records.has(key): _apply(key, null, -1.0); _spread(key); return      # ours, from before there were records, and we have it no more: we took it out back then
	if o != null and was != null:      # who drew it stays who drew it
		for q in ["who", "by"]:
			o.erase(q); if was.has(q): o[q] = was[q]
	if _same(key, o): _to[id][key] = true; return
	_apply(key, o, a); _spread(key)
## Guest: this is how it is.
func on_set(key: String, seq: int, a: float, raw: int, b: PackedByteArray) -> void:
	if hosting or not on or not key_ok(key) or key == skip: return
	if _out.has(key) or _wait.has(key) and _wait[key][0] > seq: return      # ours is on its way and comes later, so it wins
	_wait.erase(key); var o = open(key, raw, b) if raw > 0 else null
	if raw != 0 and o == null or o != null and not _room(key, o): return
	if _same(key, o):
		records[key] = [_time(a), sum(key[0], o) if o != null else "", o == null]; return
	_apply(key, o, a)
## Guest: the host has no room for it. We keep ours.
func on_no(key: String, seq: int) -> void:
	if hosting or not on or not _wait.has(key) or _wait[key][0] > seq: return
	_wait.erase(key); full = true

# ---------- for Undo: a friend's change goes into what we remember too, so our Undo never takes it back
static func into(state: Array, key: String, o) -> void:
	var l: Array = state["lcpn".find(key[0])]; var id := key.substr(2)
	for i in l.size():
		if str(l[i].get("id", "")) == id:
			if o == null: l.remove_at(i)
			else: l[i] = o.duplicate(true)
			return
	if o != null: l.append(o.duplicate(true))
