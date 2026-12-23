class_name Mud
extends Node3D
## Mud: a soft layer on top of the hard ground. Tires sink in, spinning digs down, and ruts stay.
## How deep it is comes from the green part of data/splat.png, the numbers from data/wet.json.
## Nothing is sent to friends: every PC presses the ruts of every truck it sees from where the wheels are.
## Useful from outside: depth_at(pos), wetness.

const BLOCK := 16.0             # ruts are kept in squares this big, only where there is mud
const RES := 0.125              # size of one rut cell
const CELLS := 128
const EDGE := 2                 # cells shared with the neighbours, so there are no seams
const W := CELLS + EDGE * 2
const UNIT := 0.005             # one step of a rut cell, metres. 128 is flat, lower is a rut, higher a ridge
class Block:
	extends RefCounted
	var ruts: PackedByteArray
	var tex: ImageTexture
	var used := false           # has ruts in it
	var dirty := false
	var fade_row := 0
	var fade_at := 0.0
	var nodes := []; var mat: ShaderMaterial
var world: World
var rules: Dictionary
var full := 0.64                # depth where the map says 1
var bytes: PackedByteArray; var step := 3
var blocks := {}
var wetness := 0.0              # 0 dry, 1 soaked: deeper and more slippery. weather.gd eases this
var mats: Array[ShaderMaterial] = []
var _last := {}                 # wheel -> where it last pressed
var _upload := 0.0
var _clock := 0.0

func setup(w: World, r: Dictionary) -> void:
	world = w; rules = r; full = w.data.get("mud_full", 0.64); bytes = w.splat.get_data(); step = bytes.size() / (World.N * World.N)
	_near = _grid(64); _far = _grid(16); _blank.resize(W * W); _blank.fill(128)
	for k in w.data.get("mud_blocks", []): add_block(Vector2i(k[0], k[1]))
var _near: ArrayMesh; var _far: ArrayMesh; var _blank := PackedByteArray(); var splat_tex: Texture2D = load("res://data/splat.png")
## One square of mud. Map packs (editor/map_layer.gd) add and remove them too.
func add_block(k: Vector2i) -> void:
	var w := world; var b := Block.new(); b.ruts = _blank.duplicate(); b.tex = ImageTexture.create_from_image(Image.create_from_data(W, W, false, Image.FORMAT_R8, _blank)); blocks[k] = b
	var org := Vector3(k.x * BLOCK - World.HALF, 0, k.y * BLOCK - World.HALF); var m := ShaderMaterial.new(); m.shader = load("res://shaders/mud.gdshader"); m.set_shader_parameter("ruts", b.tex); m.set_shader_parameter("full", full); m.set_shader_parameter("heights", w.height_tex); m.set_shader_parameter("heights_smooth", w.height_tex); m.set_shader_parameter("splat", splat_tex); m.set_shader_parameter("mud_t", load("res://tex/mud.png")); m.set_shader_parameter("wet", wetness); mats.append(m); b.mat = m
	if depth_view: MudDepth.paint(m, true)
	for q in [[_near, 0.0, 42.0], [_far, 42.0, 430.0]]:
		var i := MeshInstance3D.new(); i.mesh = q[0]; i.material_override = m; i.position = org; i.visibility_range_begin = q[1]; i.visibility_range_end = q[2]; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i); b.nodes.append(i)
	fit_block(k)
var depth_view := false         # the map editor shows how deep it is in colours
## How far a wheel with this much weight on it sinks when it stands in mud this deep. The same sum as under().
func parked(load: float, m: float, tires := 0) -> float: return minf(m, float(rules.rest) * sqrt(maxf(load, 500.0) / 6000.0) * soft_of(m) * (1.0 - float(rules.tire_float) * tires))
## The box a square is drawn in follows the ground.
func fit_block(k: Vector2i) -> void:
	var lo := 1e9; var hi := -1e9
	for z in range(0, 17, 4):
		for x in range(0, 17, 4): var h := world.height(k.x * BLOCK - World.HALF + x, k.y * BLOCK - World.HALF + z); lo = minf(lo, h); hi = maxf(hi, h)
	for i in blocks[k].nodes: i.custom_aabb = AABB(Vector3(0, lo - 2, 0), Vector3(BLOCK, hi - lo + 4, BLOCK))
func drop_block(k: Vector2i) -> void:
	var b: Block = blocks[k]; mats.erase(b.mat); blocks.erase(k)
	for i in b.nodes: i.free()

static func _grid(n: int) -> ArrayMesh:
	var v := PackedVector3Array(); var nr := PackedVector3Array(); var ix := PackedInt32Array(); var w := n + 1
	for z in w:
		for x in w: v.append(Vector3(x, 0, z) * BLOCK / n); nr.append(Vector3.UP)
	for z in n:
		for x in n: var a := z * w + x; ix.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nr; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m

# ---------- asking about it
## How thick the mud is here, metres. 0 where there is none.
func thick(x: float, z: float) -> float:
	var fx := (x + World.HALF) / World.S; var fz := (z + World.HALF) / World.S; var ix := int(fx); var iz := int(fz)
	if fx < 0.0 or fz < 0.0 or ix > World.N - 2 or iz > World.N - 2: return 0.0
	var i := (iz * World.N + ix) * step + 1; var j := i + World.N * step; var a := bytes[i]; var b := bytes[i + step]; var c := bytes[j]; var d := bytes[j + step]
	if a + b + c + d == 0: return 0.0
	fx -= ix; fz -= iz
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz) / 255.0 * full * (1.0 + float(rules.rain_deeper) * wetness)
func depth_at(p: Vector3) -> float: return thick(p.x, p.z)
## How deep the rut is here, metres. Ridges beside ruts come out below 0.
func rut(x: float, z: float) -> float:
	var gx := (x + World.HALF) / BLOCK; var gz := (z + World.HALF) / BLOCK; var k := Vector2i(floori(gx), floori(gz)); var b: Block = blocks.get(k)
	if b == null or not b.used: return 0.0
	return (128 - b.ruts[(int((gz - k.y) * CELLS) + EDGE) * W + int((gx - k.x) * CELLS) + EDGE]) * UNIT

## Deep mud is softer, so a bog swallows far more than its extra depth would say.
func soft_of(m: float) -> float: var q := m / 0.35; return 1.0 + float(rules.bog) * q * q * q

# ---------- what the tires feel. truck.gd calls the first two for each wheel on every physics step
## Mud holds the wheel up above the hard ground. Gives back the spring length, and works out how far the wheel has sunk.
func under(t: Truck, w: Truck.Wheel, length: float, dt: float) -> float:
	var m := thick(w.hit.x, w.hit.z)
	if m > 0.0: m = minf(m, world.height(w.hit.x, w.hit.z) + m - w.hit.y + 0.04)      # standing on a rock or a log in the mud
	if m < 0.015: w.mud = 0.0; w.sink = maxf(0.0, w.sink - dt); return length
	var r := rules; var tires := t.level("tires"); var v := t.linear_velocity.length()
	var rest := minf(m, r.rest * sqrt(maxf(w.load, 500.0) / 6000.0) * soft_of(m) / (1.0 + v / r.rest_speed) * (1.0 - r.tire_float * tires))
	var base := maxf(rest, 0.85 * clampf(rut(w.hit.x, w.hit.z), 0.0, m))
	w.sink += (base - w.sink) * minf(1.0, maxf(v, minf(absf(w.spin) * t.radius, r.climb) if w.slip < 1.5 else 0.0) * dt / r.settle_dist + (dt * r.settle_time if base > w.sink else 0.0))
	w.sink += r.dig * clampf((w.slip - r.dig_slip) / (r.dig_full - r.dig_slip), 0.0, 1.0) * (1.0 - w.sink / m) * (1.0 - r.tire_dig * tires) * (1.0 + 0.5 * wetness) * dt
	w.sink = clampf(w.sink, 0.0, m); w.mud = m
	return length - (m - w.sink)
## Grip, and how hard the mud holds back. The deep part of a rut behind you is easier than the mud ahead: that is why backing up works.
func grip(t: Truck, w: Truck.Wheel, dt: float) -> void:
	var r := rules; var tires := t.level("tires"); var fling := clampf((absf(w.spin) * t.radius - 4.0) / 8.0, 0.0, 1.0); w.pull = 0.0
	if w.mud <= 0.0:
		w.clog = maxf(0.0, w.clog - (0.12 + r.clog_clear * fling) * dt); w.thick = 0.0
		w.mu *= (1.0 - r.clog_after * w.clog) * (1.0 - world.weather.rules.road_grip * wetness)
		if w.water > 0.05: w.mu = minf(w.mu, world.river.rules.bed_grip * (1.0 + 0.13 * tires)); w.clog = maxf(0.0, w.clog - dt)
		return
	var z := w.sink; var soft := smoothstep(0.02, 0.12, w.mud)
	w.clog = clampf(w.clog + (r.clog_fill * clampf(z / 0.12, 0.0, 1.0) - r.clog_clear * fling) * dt, 0.0, 1.0)
	var mu: float = (r.grip - r.grip_loss * z) * (1.0 + 0.13 * tires) * (1.0 - r.clog_grip * w.clog) * (1.0 - r.spin_loss * clampf(w.slip / 6.0, 0.0, 1.0)) * (1.0 - r.rain_grip * wetness)
	w.mu = lerpf(w.mu, mu, soft)
	var f := -t.global_basis.rotated(t.global_basis.y, w.steer).z; var way := signf(w.spin) if absf(w.spin) > 0.3 else signf(t.speed()); var ahead := w.hit + f * way * t.radius * 1.15
	var wall := maxf(0.0, z - maxf(0.0, rut(ahead.x, ahead.z)) * 0.9)
	w.thick = (r.roll * soft + r.wall * wall * wall) * (1.0 - r.tire_roll * tires) + r.belly * maxf(0.0, z - t.radius * 0.9) * clampf(wall / 0.3, 0.15, 1.0)
	w.drag *= 1.0 - soft
	var s := t.global_basis.x * 0.3; w.pull = clampf(rut(w.hit.x + s.x, w.hit.z + s.z) - rut(w.hit.x - s.x, w.hit.z - s.z), -0.25, 0.25) * r.rut_pull      # a rut likes to keep you in it
## Trailer wheels: they sink and drag but never dig. Gives back [spring length, drag].
func roll(hit: Vector3, load: float, length: float, v: float) -> Array:
	var m := thick(hit.x, hit.z)
	if m < 0.015: return [length, 0.0]
	var z := minf(m, maxf(rules.rest * 1.1 * sqrt(maxf(load, 500.0) / 6000.0) * soft_of(m) / (1.0 + v / float(rules.rest_speed)), 0.8 * clampf(rut(hit.x, hit.z), 0.0, m)))
	return [length - (m - z), 0.05 * smoothstep(0.02, 0.12, m) + rules.wall * z * z * 0.8]

# ---------- ruts
## A wheel at this spot, its lowest point at `low`. Called for every truck and trailer we can see.
func press(key, at: Vector3, low: float, width := 0.15) -> void:
	var m := thick(at.x, at.z)
	if m < 0.03: _last.erase(key); return
	var z := clampf(world.height(at.x, at.z) + m - low, 0.0, m)
	if z < 0.012: return
	var was = _last.get(key)
	if was != null:
		var gone := Vector2(was.x - at.x, was.z - at.z).length()
		if gone < 0.12 and z < was.y + 0.02: return
		if gone < 1.5:      # fill in the way, or a fast truck would leave dots
			for i in range(1, int(gone / 0.13) + 1): var p := at.lerp(Vector3(was.x, at.y, was.z), i * 0.13 / gone); _stamp(p.x, p.z, lerpf(z, was.y, i * 0.13 / gone), width)
	_last[key] = Vector3(at.x, z, at.z); _stamp(at.x, at.z, z, width)
func _stamp(x: float, z: float, deep: float, width: float) -> void:
	var gx := (x + World.HALF) / RES; var gz := (z + World.HALF) / RES; var reach := width + 0.3; var n := ceili(reach / RES)
	for bz in range(floori((gz - n - EDGE) / CELLS), floori((gz + n + EDGE) / CELLS) + 1):
		for bx in range(floori((gx - n - EDGE) / CELLS), floori((gx + n + EDGE) / CELLS) + 1):
			var b: Block = blocks.get(Vector2i(bx, bz))
			if b == null: continue
			var lx := gx - bx * CELLS + EDGE; var lz := gz - bz * CELLS + EDGE; var any := false
			for cz in range(maxi(0, int(lz) - n), mini(W, int(lz) + n + 1)):
				for cx in range(maxi(0, int(lx) - n), mini(W, int(lx) + n + 1)):
					var d := Vector2(cx + 0.5 - lx, cz + 0.5 - lz).length() * RES; var i := cz * W + cx; var old := b.ruts[i]
					if d < width + 0.1:
						var v := 128 - int(deep * (1.0 - smoothstep(width - 0.05, width + 0.1, d)) / UNIT)
						if v < old: b.ruts[i] = maxi(v, 1); any = true
					elif d < reach and old >= 128:
						var v := 128 + int(minf(deep * 0.3, 0.09) * sin((d - width - 0.1) / 0.2 * PI) / UNIT)
						if v > old: b.ruts[i] = mini(v, 255); any = true
			if any: b.dirty = true; b.used = true
## Take all ruts away, for a fresh start.
func smooth_out() -> void:
	for b in blocks.values():
		if b.used: b.ruts.fill(128); b.used = false; b.dirty = true
	_last.clear()
func _process(dt: float) -> void:
	_clock += dt; _upload += dt; var every: float = rules.rut_minutes * 60.0 / 110.0 / (1.0 + 2.0 * wetness); var budget := 6
	for b in blocks.values():      # the mud slowly flows back: a few rows at a time, so nobody notices the work
		if not b.used or budget <= 0 or _clock < b.fade_at: continue
		if b.fade_row == 0: b.set_meta("left", false)
		var left := false; var a: PackedByteArray = b.ruts
		while b.fade_row < W and budget > 0:
			for i in range(b.fade_row * W, (b.fade_row + 1) * W):
				var v := a[i]
				if v != 128: a[i] = v + (1 if v < 128 else -1); left = true
			b.fade_row += 1; budget -= 1
		b.ruts = a
		if left: b.set_meta("left", true); b.dirty = true
		if b.fade_row >= W: b.fade_row = 0; b.fade_at = _clock + every; b.used = b.get_meta("left")
	if _upload < 0.08: return
	_upload = 0.0; var sent := 0
	for b in blocks.values():
		if b.dirty and sent < 6: b.dirty = false; sent += 1; b.tex.update(Image.create_from_data(W, W, false, Image.FORMAT_R8, b.ruts))
func show_wet() -> void:
	for m in mats: m.set_shader_parameter("wet", wetness)
