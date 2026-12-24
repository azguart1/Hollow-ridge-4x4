class_name MudNet
extends Node
## The same ruts for everybody. Each PC sends the slots its own wheels pressed (mud.gd keeps them in `out`), 7 bytes a slot, about seven times a second.
## Somebody who joins gets the ruts that are already there from the host, packed, nearest and deepest first, a small piece at a time.

const EVERY := 0.15
const MOST := 120               # slots in one message: 840 bytes, below what a tunnel lets through
const PIECE := 800              # bytes in one piece of a packed square
const PACE := 0.12              # seconds between two pieces: about 7 KB a second to somebody new
const SQUARES := 80             # so many squares a newcomer gets at most
var main
var net: Net
var sent := 0                   # bytes, for the tests
var got := 0
var biggest := 0
var _t := 0.0
var _p := 0.0
var _todo := []                 # slots of friends, not pressed yet
var _give := []                 # host: [player, square] still to pack, nearest first
var _task := -1                 # packing one happens beside the game
var _packed := PackedByteArray()
var _now := []                  # the one that goes out: [player, square, piece, pieces]
var _lay := []                  # a square that came in and is laid down a few rows a step: [square, bytes, row]
var _half := {}                 # square -> pieces so far
var _fresh := true              # we still need the host's ruts

func _mud() -> Mud: return main.world.mud
func _physics_process(dt: float) -> void:
	if not net.on:
		_fresh = true; _todo.clear(); _give.clear(); _half.clear(); _lay.clear(); if _task < 0: _now = []
		return
	var mud := _mud()
	if _fresh and not net.hosting: _fresh = false; mud.smooth_out(); var p: Vector3 = main.truck.global_position; _want.rpc_id(1, p.x, p.z)
	_t += dt
	if _t >= EVERY and mud.out.size() > 0:
		_t = 0.0
		for k in range(0, mud.out.size(), MOST): var b := pack(mud.out.slice(k, k + MOST), mud.world.half); _count(b); _slots.rpc(b)
		mud.out.clear()
	var n := mini(_todo.size(), maxi(8, _todo.size() / 12))      # a few on each step, so a full message is no hiccup
	for i in n: var s: Array = _todo[i]; mud.slot(s[0], s[1], s[2], s[3], s[4], s[5])
	if n > 0: _todo = _todo.slice(n)
	_p += dt; _hand_out()
	if _lay.size() > 0: _lay_down()
## Host: pack the next square in the background, then send it piece by piece.
func _hand_out() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task): return
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1; _now[3] = ceili(_packed.size() / float(PIECE))
	if _now.is_empty():
		if _give.is_empty(): return
		var g: Array = _give.pop_front(); var b: Mud.Block = _mud()._used.get(g[1])
		if b and net.players.has(g[0]): _now = [g[0], g[1], 0, 0]; var raw := b.ruts.duplicate(); _task = WorkerThreadPool.add_task(func(): _packed = flat(raw).compress(FileAccess.COMPRESSION_ZSTD))
		return
	if _p < PACE: return
	_p = 0.0; var part := _packed.slice(_now[2] * PIECE, (_now[2] + 1) * PIECE)
	if net.players.has(_now[0]): _count(part); _square.rpc_id(_now[0], _now[1], _now[2], _now[3], part, _packed.size())
	_now[2] += 1
	if _now[2] >= _now[3]: _now = []
func busy() -> bool: return not _give.is_empty() or not _now.is_empty() or not _lay.is_empty()
func _exit_tree() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
func _count(b: PackedByteArray) -> void: sent += b.size(); biggest = maxi(biggest, b.size())

# ---------- slots
## 7 bytes: 15 + 15 bits place (6 cm steps), 8 bits depth, 6 angle, 4 width, 4 how much it spins (15 is an axle), 2 + 2 more bits place for a big map.
static func pack(l: Array, half := World.HALF) -> PackedByteArray:
	var b := PackedByteArray(); b.resize(l.size() * 7)
	for i in l.size():
		var s: Array = l[i]; var px := clampi(roundi((s[0] + half) * 16.0), 0, 131071); var pz := clampi(roundi((s[1] + half) * 16.0), 0, 131071); var v: int = (px & 32767) | (pz & 32767) << 15 | (px >> 15) << 52 | (pz >> 15) << 54 | clampi(roundi(s[2] / Mud.UNIT), 0, 255) << 30 | posmod(roundi(s[4] / TAU * 64.0), 64) << 38 | clampi(roundi((s[3] - 0.08) * 80.0), 0, 15) << 44 | (15 if s[5] < 0.0 else clampi(roundi(s[5] * 14.0), 0, 14)) << 48
		for q in 7: b[i * 7 + q] = v >> (q * 8) & 255
	return b
static func unpack(b: PackedByteArray, half := World.HALF) -> Array:
	var l := []
	for i in b.size() / 7:
		var v := 0
		for q in 7: v |= b[i * 7 + q] << (q * 8)
		var c := v >> 48 & 15; l.append([(v & 32767 | (v >> 52 & 3) << 15) / 16.0 - half, (v >> 15 & 32767 | (v >> 54 & 3) << 15) / 16.0 - half, (v >> 30 & 255) * Mud.UNIT, (v >> 44 & 15) / 80.0 + 0.08, (v >> 38 & 63) / 64.0 * TAU, -1.0 if c == 15 else c / 14.0])
	return l
@rpc("any_peer", "call_remote", "reliable", 3)
func _slots(b: PackedByteArray) -> void:
	if not net.on or not net.players.has(multiplayer.get_remote_sender_id()) or b.size() > MOST * 7 or b.size() % 7 != 0 or _todo.size() > 4000: return
	got += b.size(); _todo.append_array(unpack(b, _mud().world.half))

# ---------- what was there before you came
@rpc("any_peer", "call_remote", "reliable", 3)
func _want(x: float, z: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not net.hosting or not net.players.has(id) or not is_finite(x + z) or _give.any(func(g): return g[0] == id): return
	var mud := _mud(); var l := []
	for k in mud._used:
		var b: Mud.Block = mud._used[k]; var deep := 0
		for i in range(b.box.position.y * Mud.W, b.box.end.y * Mud.W, 7): deep = maxi(deep, 128 - b.ruts[i * 4])
		if deep > 6: l.append([deep * Mud.UNIT / (20.0 + Vector2(k.x * Mud.BLOCK - mud.world.half - x, k.y * Mud.BLOCK - mud.world.half - z).length()), k])
	l.sort(); l.reverse()
	for q in l.slice(0, SQUARES): _give.append([id, q[1]])
## Heights in 2 cm steps, then how worked and which way in coarse steps: that packs into 1 or 2 KB a square.
static func flat(a: PackedByteArray) -> PackedByteArray:
	var n := Mud.W * Mud.W; var o := PackedByteArray(); o.resize(n * 2)
	for i in n:
		if a.decode_u32(i * 4) == Mud.EVEN: o[i] = 128; continue
		o[i] = clampi((a[i * 4] + 2) & ~3, 0, 252); o[n + i] = (a[i * 4 + 1] >> 5) << 5 | (a[i * 4 + 2] + 7) / 8 if a[i * 4 + 2] > 0 else (a[i * 4 + 1] >> 5) << 5
	return o
@rpc("authority", "call_remote", "reliable", 3)
func _square(k: Vector2i, i: int, n: int, part: PackedByteArray, size: int) -> void:
	var mud := _mud()
	if net.hosting or not mud.blocks.has(k) or n < 1 or n > 60 or i < 0 or i >= n or part.size() > PIECE or size > 60 * PIECE: return
	got += part.size()
	if not _half.has(k) or _half[k].size() != n: var e := []; e.resize(n); _half[k] = e
	_half[k][i] = part
	if _half[k].has(null): return
	var z := PackedByteArray()
	for p in _half[k]: z.append_array(p)
	_half.erase(k); var c := Mud.W * Mud.W; var raw := z.decompress(c * 2, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != c * 2: return
	_lay.append([k, raw, 0])
func _lay_down() -> void:
	var l: Array = _lay[0]; var mud := _mud(); var b: Mud.Block = mud.blocks.get(l[0]); var raw: PackedByteArray = l[1]; var c := Mud.W * Mud.W
	if b == null: _lay.pop_front(); return
	var a := b.ruts; var low := Vector2i(Mud.W, Mud.W); var high := Vector2i(-1, -1); var from: int = l[2] * Mud.W
	for q in range(from, mini(from + 12 * Mud.W, c)):
		var v := raw[q]
		if v == 128 and raw[c + q] == 0: continue
		var now := a[q * 4]; a[q * 4] = v if now == 128 else mini(v, now) if now < 128 else maxi(v, now) if v > 128 else v      # what friends pressed since then stays
		a[q * 4 + 1] = (raw[c + q] >> 5 << 5) + 16; a[q * 4 + 2] = maxi(1, (raw[c + q] & 31) * 8 - 3) if raw[c + q] & 31 else 0
		var at := Vector2i(q % Mud.W, q / Mud.W); low = low.min(at); high = high.max(at)
	if high.x >= low.x: mud.touched(l[0], b, Rect2i(low, high - low + Vector2i.ONE))
	l[2] += 12
	if l[2] >= Mud.W: _lay.pop_front()
