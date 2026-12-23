class_name Mud
extends Node3D
## Mud: a soft layer on top of the hard ground. A wheel pushes mud down and aside: the rut sinks, banks rise beside it, spinning digs a hole.
## How deep it is comes from the green part of data/splat.png, the numbers from data/wet.json. Why it is built like this: tools/research/mud.md.
## Four numbers for every cell: how high (a rut or a bank), how worked (packed or churned), which way a tire rolled, and how deep water stands in it.
## Friends: mud_net.gd sends the slots our own wheels press, so everybody has the same ruts.
## Useful from outside: depth_at(pos), rut(x, z), soil(depth, x, z, water), wetness.

const BLOCK := 16.0             # ruts are kept in squares this big, only where there is mud
const RES := 0.125              # size of one rut cell
const CELLS := 128
const EDGE := 2                 # cells shared with the neighbours, so there are no seams
const W := CELLS + EDGE * 2
const UNIT := 0.005             # one step of a rut cell, metres. 128 is flat, lower is a rut, higher a bank
const EVEN := 0x00008080        # an untouched cell, all four numbers at once
const KINDS := ["slick", "clay", "bog", "slop"]      # a film on hard ground, sticky clay, a soft bog, soup under water. Always kept in this order
class Block:
	extends RefCounted
	var ruts: PackedByteArray   # four bytes to a cell: height, worked, way, water
	var tex: ImageTexture
	var used := false           # has ruts in it
	var box := Rect2i()         # the cells that were ever touched
	var row := 0                # where settling is
	var moved := false          # something changed since the last picture
	var left := false
	var seen_at := 0.0          # when settling last started here, and when the mud last flowed back one step
	var flow_at := 0.0
	var step := false
	var secs := 0.0
	var nodes := []; var mat: ShaderMaterial
var world: World
var rules: Dictionary
var full := 0.64                # depth where the map says 1
var bytes: PackedByteArray; var step := 3
var blocks := {}
var wetness := 0.0              # 0 dry, 1 soaked: deeper and more slippery. weather.gd eases this
var mats: Array[ShaderMaterial] = []
var out: Array = []             # slots our own wheels pressed, for mud_net.gd: [x, z, depth, half width, angle, churn]
var share := false              # somebody is there to send them to
var _of := {}                   # number from the rules -> its value for each kind of mud
var _spots := []                # places in the rules that ask for a kind of their own: [x, z, radius, kind]
var _last := {}                 # wheel -> where it last pressed, and how deep
var _used := {}                 # squares with ruts
var _dirty := {}                # squares whose picture is old
var _turn := 0                  # which square settles now
var _upload := 0.0
var _clock := 0.0

func setup(w: World, r: Dictionary) -> void:
	world = w; rules = r; full = w.data.get("mud_full", 0.64); bytes = w.splat.get_data(); step = bytes.size() / (World.N * World.N)
	for k in KINDS:
		for q in r.kinds[k]:
			if not _of.has(q): _of[q] = Vector4()
			_of[q][KINDS.find(k)] = float(r.kinds[k][q])
	for q in r.get("spots", []): _spots.append([q.at[0], q.at[1], q.r, q.kind])
	_close = _grid(128); _near = _grid(64); _far = _grid(16); _blank.resize(W * W * 4)
	for i in W * W: _blank.encode_u32(i * 4, EVEN)
	for k in w.data.get("mud_blocks", []): add_block(Vector2i(k[0], k[1]))
var _close: ArrayMesh; var _near: ArrayMesh; var _far: ArrayMesh; var _blank := PackedByteArray(); var splat_tex: Texture2D = load("res://data/splat.png")
## One square of mud. Map packs (editor/map_layer.gd) add and remove them too.
func add_block(k: Vector2i) -> void:
	var w := world; var b := Block.new(); b.ruts = _blank.duplicate(); b.tex = ImageTexture.create_from_image(Image.create_from_data(W, W, false, Image.FORMAT_RGBA8, _blank)); blocks[k] = b
	var org := Vector3(k.x * BLOCK - World.HALF, 0, k.y * BLOCK - World.HALF); var m := ShaderMaterial.new(); m.shader = load("res://shaders/mud.gdshader"); m.set_shader_parameter("ruts", b.tex); m.set_shader_parameter("full", full); m.set_shader_parameter("heights", w.height_tex); m.set_shader_parameter("heights_smooth", w.height_tex); m.set_shader_parameter("splat", splat_tex); m.set_shader_parameter("mud_t", load("res://tex/mud.png")); m.set_shader_parameter("wet", wetness); m.set_shader_parameter("table", _of.table); mats.append(m); b.mat = m
	for q in _spots: if absf(q[0] - org.x - BLOCK * 0.5) < BLOCK * 0.5 + q[2] and absf(q[1] - org.z - BLOCK * 0.5) < BLOCK * 0.5 + q[2]: m.set_shader_parameter("spot", Vector4(q[0], q[1], q[2], KINDS.find(q[3])))
	if depth_view: MudDepth.paint(m, true)
	for q in [[_close, 0.0, 22.0], [_near, 22.0, 52.0], [_far, 52.0, 430.0]]:
		var i := MeshInstance3D.new(); i.mesh = q[0]; i.material_override = m; i.position = org; i.visibility_range_begin = q[1]; i.visibility_range_end = q[2]; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i); b.nodes.append(i)
	fit_block(k)
var depth_view := false         # the map editor shows how deep it is in colours
## How far a wheel with this much weight on it sinks when it stands in mud this deep. The same sum as under().
func parked(load: float, m: float, tires := 0) -> float: return minf(m, sunk(load, 0.32 + 0.02 * tires, 0.47 + 0.035 * tires, m, soil(m, 0.0, 0.0), 0.0))
## The box a square is drawn in follows the ground.
func fit_block(k: Vector2i) -> void:
	var lo := 1e9; var hi := -1e9
	for z in range(0, 17, 4):
		for x in range(0, 17, 4): var h := world.height(k.x * BLOCK - World.HALF + x, k.y * BLOCK - World.HALF + z); lo = minf(lo, h); hi = maxf(hi, h)
	for i in blocks[k].nodes: i.custom_aabb = AABB(Vector3(0, lo - 2, 0), Vector3(BLOCK, hi - lo + 4, BLOCK))
func drop_block(k: Vector2i) -> void:
	var b: Block = blocks[k]; mats.erase(b.mat); blocks.erase(k); _used.erase(k); _dirty.erase(k)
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
## How deep the rut is here, metres. Banks beside ruts come out below 0.
func rut(x: float, z: float) -> float:
	var gx := (x + World.HALF) / BLOCK; var gz := (z + World.HALF) / BLOCK; var k := Vector2i(floori(gx), floori(gz)); var b: Block = _used.get(k)
	if b == null: return 0.0
	return (128 - b.ruts[((int((gz - k.y) * CELLS) + EDGE) * W + int((gx - k.x) * CELLS) + EDGE) * 4]) * UNIT
## How worked the mud is here: -1 packed hard, 0 untouched, 1 churned to porridge.
func worked(x: float, z: float) -> float:
	var gx := (x + World.HALF) / BLOCK; var gz := (z + World.HALF) / BLOCK; var k := Vector2i(floori(gx), floori(gz)); var b: Block = _used.get(k)
	if b == null: return 0.0
	return (b.ruts[((int((gz - k.y) * CELLS) + EDGE) * W + int((gx - k.x) * CELLS) + EDGE) * 4 + 1] - 128) / 127.0
## How much of each kind of mud this is: slick, clay, bog, slop. They add up to 1. Thin is slick, thicker is clay, deep is bog, and under water it is slop.
func soil(m: float, x: float, z: float, water := 0.0) -> Vector4:
	var bog := smoothstep(0.25, 0.42, m); var slick := 1.0 - smoothstep(0.07, 0.13, m); var s := Vector4(slick, 1.0 - slick - bog, bog, 0.0)
	for q in _spots:
		var d := Vector2(x - q[0], z - q[1]).length()
		if d < q[2]: var own := Vector4(); own[KINDS.find(q[3])] = 1.0; s = s.lerp(own, (1.0 - slick) * smoothstep(q[2], q[2] * 0.8, d))
	return s if water <= 0.04 else s.lerp(Vector4(0, 0, 0, 1), smoothstep(0.04, 0.2, water))

## Deep mud is softer, so a bog swallows far more than its extra depth would say.
func soft_of(m: float) -> float: var q := m / 0.35; return 1.0 + float(rules.bog) * q * q * q
## Where a wheel comes to rest: the mud holds it when the ground under the tire carries the load. Wide and tall tires stand on more ground. Packed mud holds better, churned mud worse.
func sunk(load: float, wide: float, tall: float, m: float, s: Vector4, work: float) -> float:
	var r := rules; var press_ := maxf(load, 500.0) / 6000.0 * (0.32 / wide) * sqrt(0.47 / tall)
	return r.rest * pow(press_, r.press_power) * soft_of(m) * s.dot(_of.soft) * (1.0 + work * (r.loose if work > 0.0 else r.packed))

# ---------- what the tires feel. truck.gd calls these for each wheel on every physics step
## Mud holds the wheel up above the hard ground. Gives back the spring length, and works out how far the wheel has sunk.
func under(t: Truck, w: Truck.Wheel, length: float, dt: float) -> float:
	var m := thick(w.hit.x, w.hit.z)
	if m > 0.0: m = minf(m, world.height(w.hit.x, w.hit.z) + m - w.hit.y + 0.04)      # standing on a rock or a log in the mud
	if m < 0.015: w.mud = 0.0; w.sink = maxf(0.0, w.sink - dt); w.held = 0.0; w.weight = w.load; return length
	var r := rules; var tires := t.level("tires"); var v := t.linear_velocity.length(); var wide := t.tire_width(); var s := soil(m, w.hit.x, w.hit.z, w.water); w.soil = s; w.weight = lerpf(w.weight, w.load, 1.0 - exp(-dt * 6.0))      # mud gives way slowly: a bump in the load does not punch a hole
	var rest := minf(m, sunk(w.weight, wide, t.radius, m, s, worked(w.hit.x, w.hit.z)) / (1.0 + v / r.rest_speed) * (1.0 - r.tire_float * tires))
	var here := clampf(rut(w.hit.x, w.hit.z), 0.0, m) * 0.95
	if v > 0.3 and rest > 0.0:      # rolling in an old rut: one more pass goes a bit deeper, until it is packed or as deep as this weight can press
		var d := w.fwd * (0.24 * signf(t.speed())); var old := clampf(rut(w.hit.x + d.x, w.hit.z + d.z), 0.0, m)
		if old > 0.03: here = maxf(here, minf(m, old + r.pass_deeper * clampf(1.0 + worked(w.hit.x + d.x, w.hit.z + d.z), 0.0, 1.5) * clampf(1.0 - (old - rest) / (0.6 * rest), 0.0, 1.0)))
	var base := maxf(rest, here); var slides := 0.0 if w.load <= 0.0 else clampf((w.slip - r.dig_slip) / (r.dig_full - r.dig_slip), 0.0, 1.0)
	w.sink += (base - w.sink) * minf(1.0, maxf(v, minf(absf(w.spin) * t.radius, r.climb) if w.slip < 1.5 else 0.0) * dt / r.settle_dist + (dt * r.settle_time if base > w.sink else 0.0))
	w.sink += r.dig * slides * s.dot(_of.dig) * pow(clampf(w.load / 6000.0 * 0.32 / wide, 0.2, 3.0), 0.4) * (1.0 - w.sink / m) * (1.0 - r.tire_dig * tires) * (1.0 + 0.5 * wetness) * dt
	w.sink = clampf(w.sink, 0.0, m); w.mud = m; w.churn = slides
	return length - (m - w.sink)
## Grip, and how hard the mud holds back. The deep part of a rut behind you is easier than the mud ahead: that is why backing up works.
func grip(t: Truck, w: Truck.Wheel, dt: float) -> void:
	var r := rules; var tires := t.level("tires"); var turns := absf(w.spin) * t.radius; var fling := clampf((turns - r.clean_from) / (r.clean_full - r.clean_from), 0.0, 1.0); w.pull = 0.0
	if w.on != null: w.mud = 0.0
	if w.mud <= 0.0:
		w.clog = maxf(0.0, w.clog - (0.12 + r.clog_clear * fling) * dt); w.thick = 0.0; w.churn = 0.0
		w.mu *= (1.0 - r.clog_after * w.clog) * (1.0 - world.weather.rules.road_grip * wetness)
		if w.water > 0.05: w.mu = minf(w.mu, world.river.rules.bed_grip * (1.0 + 0.13 * tires)); w.clog = maxf(0.0, w.clog - dt)
		return
	var z := w.sink; var hard := smoothstep(0.02, 0.12, w.mud); var s := w.soil; var press_ := clampf(w.load / 6000.0, 0.35, 4.0); var wide := t.tire_width()
	# the tread fills up, sticky clay the quickest. Wheel speed throws it clean, but the same wheel speed digs
	w.clog = clampf(w.clog + (r.clog_fill * s.dot(_of.stick) * clampf(z / 0.12, 0.0, 1.0) * (1.0 - fling) - r.clog_clear * fling) * dt, 0.0, 1.0)
	# grip comes from weight, and from the area that shears the mud: more area helps, more weight on the same area does not
	var area := wide / 0.32 * sqrt(t.radius * maxf(z, 0.02) / 0.07)
	var mu: float = (s.dot(_of.grip) + s.dot(_of.hold) * minf(area / press_, 2.0) - r.grip_loss * z) * (1.0 + 0.13 * tires) * (1.0 - r.clog_grip * w.clog) * (1.0 - r.spin_loss * clampf(w.slip / 6.0, 0.0, 1.0)) * (1.0 - r.rain_grip * wetness)
	mu = lerpf(mu, maxf(mu, r.floor_grip * (1.0 - 0.5 * r.clog_grip * w.clog)), smoothstep(0.04, 0.0, w.mud - z) * (1.0 - smoothstep(0.08, 0.2, w.mud)))      # through a thin film the tread reaches hard ground
	w.mu = lerpf(w.mu, maxf(mu, 0.12), hard)
	var f := -t.global_basis.rotated(t.global_basis.y, w.steer).z; var way := signf(w.spin) if absf(w.spin) > 0.3 else signf(t.speed()); var ahead := w.hit + f * way * t.radius * 1.15
	var front := rut(ahead.x, ahead.z); var wall := maxf(0.0, z - front * (0.9 if front > 0.0 else r.bank_wall))      # a bank in the way makes the wall higher
	var v := t.linear_velocity.length(); w.held = clampf(w.held + (dt / r.suck_secs if maxf(v, turns) < 0.15 else -maxf(v, turns) * dt / 0.35), 0.0, 1.0)      # sticky mud takes hold of a tire that stands still
	w.thick = minf(r.most_hold, (r.roll * hard + r.wall * s.dot(_of.drag) * wall * wall * clampf(sqrt(wide / 0.32 / press_), 0.6, 1.5) * (1.0 - r.loose_wall * maxf(0.0, worked(ahead.x, ahead.z)))) * (1.0 - r.tire_roll * tires) + r.suck * w.held * s.dot(_of.stick) * z)
	w.drag *= 1.0 - hard; w.yields = lerpf(r.yield_gentle, r.yield_spin, clampf((w.slip - 0.6) / 2.0, 0.0, 1.0))      # a wheel that turns with the truck shoves the mud away bit by bit, one that spins only digs
	var o := t.global_basis.x * (wide * 0.5 + 0.06); var lean := minf(z, rut(w.hit.x + o.x, w.hit.z + o.z)) - minf(z, rut(w.hit.x - o.x, w.hit.z - o.z)); w.pull = clampf(lean * r.rut_pull, -r.rut_most, r.rut_most)      # the wall of a rut pushes the side of the tire back
## Axles and belly on the ridge between the ruts: it carries some of the weight and drags. truck.gd calls this once a step.
func belly(t: Truck, dt: float) -> void:
	t.hung = 0.0
	if maxf(maxf(t.wheels[0].sink, t.wheels[1].sink), maxf(t.wheels[2].sink, t.wheels[3].sink)) < 0.15: return
	var r := rules; var b := t.global_basis; var com := b * t.center_of_mass; var weight := t.mass * 9.81
	for a in 2:
		var l := t.wheels[a * 2]; var q := t.wheels[a * 2 + 1]
		if l.mud <= 0.0 and q.mud <= 0.0: continue
		var p: Vector3 = t.global_transform * ((l.hard + q.hard) * 0.5 - Vector3.UP * ((l.length + q.length) * 0.5 + float(r.axle_low))); var m := thick(p.x, p.z)
		if m < 0.05: continue
		var over := world.height(p.x, p.z) + m - rut(p.x, p.z) - p.y
		if over <= 0.0: continue
		var v := t.linear_velocity + t.angular_velocity.cross(p - t.global_position - com); var up := clampf(over * float(r.belly_carry) - v.y * 0.06, 0.0, float(r.belly_most) * 0.5) * weight
		t.hung += up / weight; var flat := Vector3(v.x, 0.0, v.z); t.apply_force(Vector3.UP * up - flat.limit_length(0.25) * 4.0 * up * r.belly, p - t.global_position)
		press(t.get_instance_id() * 4 + a, p, p.y + 0.02, 0.16, Vector2(b.z.x, b.z.z), -1.0, share and t == world.obstacles.main.truck)      # it scrapes the ridge flat, so the way back is easier
## Trailer wheels: they sink and drag but never dig. Gives back [spring length, drag].
func roll(hit: Vector3, load: float, length: float, v: float, tall := 0.36) -> Array:
	var m := thick(hit.x, hit.z)
	if m < 0.015: return [length, 0.0]
	var s := soil(m, hit.x, hit.z); var here := clampf(rut(hit.x, hit.z), 0.0, m); var z := minf(m, maxf(sunk(load, 0.27, tall, m, s, worked(hit.x, hit.z)) / (1.0 + v / float(rules.rest_speed)), here))
	return [length - (m - z), 0.05 * smoothstep(0.02, 0.12, m) + minf(rules.wall * s.dot(_of.drag) * z * z * 0.8, 0.5)]

# ---------- ruts
## A wheel at this spot, its lowest point at `low`, half `width` wide, going along `way`. churn is how much it spins, 0 to 1: then `way` is where its tread pushes the truck. Below 0 it is no wheel but an axle.
## ours: note it down for the friends. rough: a friend's truck as we see it, which is a little off. It only presses lightly until their own ruts arrive.
func press(key, at: Vector3, low: float, width := 0.15, way := Vector2.ZERO, churn := 0.0, ours := false, rough := false) -> void:
	var m := thick(at.x, at.z)
	if m < 0.03: _last.erase(key); return
	var z := clampf(world.height(at.x, at.z) + m - low, 0.0, m)
	if rough: z = z * 0.9 - 0.02
	if z < 0.012: return
	var was = _last.get(key); var from := at; var n := 1; var had := z
	if was != null:
		var gone := Vector2(was.x - at.x, was.z - at.z).length()
		if gone < SPACE and z < was.y + 0.02: return
		if gone < 1.5 and gone > SPACE: n = ceili(gone / SPACE); from = was; had = was.y      # fill in the way, or a fast truck would leave dots
		if gone > 0.06 and churn <= 0.25: way = Vector2(at.x - was.x, at.z - was.z)
	_last[key] = Vector3(at.x, z, at.z); var angle := way.angle() if way != Vector2.ZERO else 0.0
	for i in range(1, n + 1):
		var k := i / float(n); var x := lerpf(from.x, at.x, k); var y := lerpf(from.z, at.z, k); var d := lerpf(had, z, k)
		slot(x, y, d, width, angle, churn, rough)
		if ours and share: out.append([x, y, d, width, angle, churn])
const SPACE := 0.18             # metres between two slots along the way
const LONG := 0.11              # half as long as one
const THROW := 0.6             # a spinning wheel throws mud this far behind it
## Press one slot into the mud. What comes out is laid beside it, or behind it when the wheel spins, so the mud is moved and not lost.
func slot(x: float, z: float, deep: float, width: float, angle: float, churn := 0.0, rough := false) -> void:
	var gx := (x + World.HALF) / RES; var gz := (z + World.HALF) / RES; var s := soil(thick(x, z), x, z); var dx := cos(angle); var dz := sin(angle); var pit := churn > 0.25; var tall := 0.47
	var round_ := pit or deep > 0.22 and churn >= 0.0; var long := minf(sqrt(2.0 * tall * deep), 0.42) if round_ else LONG + 0.05; var reach := long + width + 0.07; var taken := 0
	var goal := 128.0 + 127.0 * (churn if pit else s.dot(_of.pass_work)); var rate := 0.35 if pit else 0.16; var print_ := 0 if pit or churn < 0.0 else 1 + int(fposmod(angle, PI) / PI * 254.0)
	for q in _squares(gx, gz, reach):
		var b: Block = q[0]; var lx: float = q[1]; var lz: float = q[2]; var a := b.ruts; var n := ceili(reach / RES); var any := false
		for cz in range(maxi(0, int(lz) - n), mini(W, int(lz) + n + 1)):
			var ez := (cz + 0.5 - lz) * RES; var own_z := cz >= EDGE and cz < W - EDGE
			for cx in range(maxi(0, int(lx) - n), mini(W, int(lx) + n + 1)):
				var ex := (cx + 0.5 - lx) * RES; var along := ex * dx + ez * dz; var side := absf(ez * dx - ex * dz)
				if absf(along) > long or side > width + 0.07: continue
				var i := (cz * W + cx) * 4; var was := a[i]; var d := deep
				if round_ and absf(along) > LONG: d -= tall - sqrt(tall * tall - along * along)      # deep down a wheel leaves its own round shape, so every swing back and forth presses the wall a bit further away
				var v := maxi(128 - int(d * (1.0 - smoothstep(width - 0.05, width + 0.07, side)) / UNIT), 1)
				if v < was:
					a[i] = v; any = true
					if own_z and cx >= EDGE and cx < W - EDGE: taken += was - v
				if churn < 0.0:
					if v < was: a[i + 2] = 0; a[i + 3] = 0
				elif side < width and not rough and d > 0.0:
					var g := a[i + 1]; var h := int(lerpf(g, goal, rate)); a[i + 1] = h; a[i + 2] = print_; a[i + 3] = a[i + 3] / 2; any = true
		if any: _touch(q[3], b, lx, lz, n)
	if taken < 4: return
	# the rest of it goes to the sides, and backwards from a wheel that spins
	var give := taken * (1.0 - s.dot(_of.squeeze)); var back := give * float(rules.throw_back) if pit else 0.0; give -= back
	var bank: float = rules.bank_wide; var cap: float = float(rules.bank_high) / UNIT; var per_side := give / (2.0 * 2.0 * long * bank / (RES * RES) * 0.6366); var per_back := back / (THROW * (2.0 * width + 0.1) / (RES * RES) * 0.6366); reach = maxf(long + (THROW if pit else 0.0), width + bank)
	for q in _squares(gx, gz, reach):
		var b: Block = q[0]; var lx: float = q[1]; var lz: float = q[2]; var a := b.ruts; var n := ceili(reach / RES); var ox: int = q[3].x * CELLS; var oz: int = q[3].y * CELLS
		for cz in range(maxi(0, int(lz) - n), mini(W, int(lz) + n + 1)):
			var ez := (cz + 0.5 - lz) * RES
			for cx in range(maxi(0, int(lx) - n), mini(W, int(lx) + n + 1)):
				var ex := (cx + 0.5 - lx) * RES; var along := ex * dx + ez * dz; var side := absf(ez * dx - ex * dz) - width - 0.04; var add := 0.0
				if side > 0.0 and side < bank and absf(along) <= long: add = per_side * sin(side / bank * PI)
				elif pit and side <= 0.01 and along < -long and along > -long - THROW: add = per_back * sin((-along - long) / THROW * PI) * (0.12 if a[(cz * W + cx) * 4] < 122 else 1.0)      # it mostly flies over the rut it came along, or nobody could ever back out
				if add <= 0.0: continue
				var i := (cz * W + cx) * 4; var was := a[i]
				if was > 128: add *= maxf(0.0, 1.0 - (was - 128) / cap)
				a[i] = mini(was + int(add + (((cx + ox) * 73856093 ^ (cz + oz) * 19349663) >> 5 & 255) / 256.0), 255); a[i + 1] = maxi(a[i + 1], 220 if pit else 150); a[i + 2] = 0      # uneven rounding, so small amounts are not lost
		_touch(q[3], b, lx, lz, n)
## The squares around a spot: [block, x and z in its cells, its place].
func _squares(gx: float, gz: float, reach: float) -> Array:
	var n := reach / RES + EDGE + 1; var found := []
	for bz in range(floori((gz - n) / CELLS), floori((gz + n) / CELLS) + 1):
		for bx in range(floori((gx - n) / CELLS), floori((gx + n) / CELLS) + 1):
			var k := Vector2i(bx, bz); var b: Block = blocks.get(k)
			if b: found.append([b, gx - bx * CELLS + EDGE, gz - bz * CELLS + EDGE, k])
	return found
func _touch(k: Vector2i, b: Block, lx: float, lz: float, n: int) -> void:
	var r := Rect2i(int(lx) - n, int(lz) - n, n * 2 + 1, n * 2 + 1).intersection(Rect2i(0, 0, W, W))
	if r.has_area(): touched(k, b, r)
func touched(k: Vector2i, b: Block, r: Rect2i) -> void:
	if not b.used: b.used = true; _used[k] = b; b.box = r; b.row = 0; b.seen_at = _clock; b.flow_at = _clock
	else: b.box = b.box.merge(r)
	_dirty[k] = b
## Take all ruts away, for a fresh start.
func smooth_out() -> void:
	for k in _used: var b: Block = _used[k]; b.ruts = _blank.duplicate(); b.used = false; b.row = 0; _dirty[k] = b
	_used.clear(); _last.clear(); out.clear()

# ---------- what mud does by itself: steep walls slump, water seeps in, and in the end it flows shut
func _process(dt: float) -> void:
	_clock += dt; _upload += dt
	if not _used.is_empty(): _settle(Time.get_ticks_usec() + int(rules.settle_ms * 1000.0))
	if _upload < 0.033: return
	_upload = 0.0; var sent := 0
	for k in _dirty.keys():
		if sent >= 4: break
		var b: Block = _dirty[k]; _dirty.erase(k); sent += 1; b.tex.update(Image.create_from_data(W, W, false, Image.FORMAT_RGBA8, b.ruts))
## A few rows at a time, one square after the other, so nobody notices the work.
func _settle(until: int) -> void:
	var keys := _used.keys(); _turn = _turn % keys.size(); var k: Vector2i = keys[_turn]; var b: Block = _used[k]
	if b.row == 0:
		b.row = b.box.position.y; b.moved = false; b.left = false; b.secs = minf(_clock - b.seen_at, 20.0); b.seen_at = _clock
		var m := thick(k.x * BLOCK - World.HALF + 8.0, k.y * BLOCK - World.HALF + 8.0); var every: float = rules.rut_minutes * 60.0 / 110.0 / (1.0 + 2.0 * wetness); b.step = _clock - b.flow_at >= every
		if b.step: b.flow_at = _clock
	var a := b.ruts; var x0 := b.box.position.x; var x1 := b.box.end.x; var z1 := b.box.end.y; var org := Vector2(k) * BLOCK - Vector2.ONE * World.HALF; var line := W * 4
	while b.row < z1:
		var z := b.row; var i := (z * W + x0) * 4; var inside := z >= EDGE * 2 and z < W - EDGE * 2 - 1; var s := Vector4(); var at := -99; var steep := 40; var table := 40; var seep := 1
		for x in range(x0, x1):
			if a.decode_u32(i) != EVEN:
				if x - at > 8:      # what kind of mud it is, looked up every metre
					at = x; var wx := org.x + (x - EDGE) * RES; var wz := org.y + (z - EDGE) * RES; s = soil(thick(wx, wz), wx, wz); steep = int(tan(deg_to_rad(s.dot(_of.steep))) * RES / UNIT); table = int((s.dot(_of.table) - rules.rain_table * wetness) / UNIT); seep = maxi(1, int(b.secs * s.dot(_of.seep) / UNIT))
				var h := a[i]
				if inside and x >= EDGE * 2 and x < W - EDGE * 2 - 1:
					for j in [i + 4, i + line]:
						var d := h - a[j]
						if d > steep: var go := (d - steep + 5) / 6; h -= go; a[j] += go; b.moved = true
						elif -d > steep: var go := (-d - steep + 5) / 6; h += go; a[j] -= go; b.moved = true
					a[i] = h
				var want := clampi(128 - h - table, 0, 255); var w := a[i + 3]
				if w != want: a[i + 3] = mini(w + seep, want) if w < want else want; b.moved = true
				if b.step:
					if h != 128: a[i] = h + (1 if h < 128 else -1)
					var g := a[i + 1]
					if absi(g - 128) > 2: a[i + 1] = g + (2 if g < 128 else -2)
					elif h == 128: a.encode_u32(i, EVEN)
					b.moved = true
				b.left = true
			i += 4
		b.row += 1
		if Time.get_ticks_usec() > until: break
	if b.row >= z1:
		b.row = 0; _turn += 1
		if b.moved: _dirty[k] = b
		if not b.left: b.used = false; b.ruts = _blank.duplicate(); _used.erase(k); _dirty[k] = b
func show_wet() -> void:
	for m in mats: m.set_shader_parameter("wet", wetness)
