class_name WetFx
extends Node3D
## What mud and water look and sound like on every truck in sight, ours and friends': dirt on the body that washes off, clods, spray,
## bow wave, foam behind, drips and steam. Also presses the ruts, and tells the player when they are really stuck.

const SEEN := 110.0             # metres: further trucks get no effects
const FOAM := 72
const CLAY := Color(0.27, 0.185, 0.115); const BOG := Color(0.17, 0.13, 0.1); const SOUP := Color(0.27, 0.19, 0.12, 0.55)      # thrown mud, dry clay to black bog
class Look:
	extends RefCounted
	var body: Node3D
	var dirt := 0.0             # 0 clean, 1 covered
	var wheels := 0.0
	var cake := 0.0             # how thick mud sits in the tread
	var gloss := 0.0            # still wet
	var drip := 0.0             # seconds
	var steam := 0.0
	var paint: ShaderMaterial
	var rubber: ShaderMaterial
	var on := false
	var fx := {}
	var bow: MeshInstance3D
	var push := 0.0
	var foam_at := Vector3.ZERO
var main
var looks := {}                 # truck -> Look
var strain := 1.0               # the engine's note while it works hard or coughs
var splash := 0.0               # how deep our wheels stand, for the sound
var stuck := false
var _stuck_for := 0.0
var _squelch: AudioStreamPlayer
var _squelch_db := -60.0
var _foam: MultiMesh
var _bits: Array = []           # foam patches: [place, age, life, size]
var _next := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_squelch = AudioStreamPlayer.new(); _squelch.stream = SoundBank.loop("mud", "roll"); _squelch.volume_db = -60.0; _squelch.bus = SoundBank.bus("Mud and water"); add_child(_squelch); _squelch.play()
	var q := PlaneMesh.new(); q.size = Vector2.ONE; var m := ShaderMaterial.new(); m.shader = load("res://shaders/foam.gdshader"); m.render_priority = 1; q.material = m
	_foam = MultiMesh.new(); _foam.transform_format = MultiMesh.TRANSFORM_3D; _foam.use_custom_data = true; _foam.mesh = q; _foam.instance_count = FOAM; _foam.visible_instance_count = 0
	var i := MultiMeshInstance3D.new(); i.multimesh = _foam; i.custom_aabb = AABB(Vector3.ONE * -3000, Vector3.ONE * 6000); i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i)
	for k in FOAM: _bits.append([Vector3.ZERO, 9.0, 1.0, 1.0])

func trucks() -> Array:
	var out: Array = [main.truck]
	if main.net.haul.parked: out.append(main.net.haul.parked)
	for g in main.net.ghosts.values():
		if g.visible: out.append(g)
	for r in main.net.haul.rigs.values():
		if r.truck and r.truck.visible: out.append(r.truck)
	return out

# ---------- ruts, on every physics step
## Our own trucks and trailer press what they feel. Friends' are pressed lightly from where we see them, until the ruts they really made arrive (mud_net.gd).
func _physics_process(_dt: float) -> void:
	if main.state != "play": return
	var mud: Mud = main.world.mud; var here: Vector3 = main.truck.global_position; var haul: Haul = main.net.haul; mud.share = main.net.on
	for t: Truck in trucks():
		var p := t.global_position; var ours: bool = t == main.truck or t == haul.parked
		if not ours and p.distance_squared_to(here) > SEEN * SEEN or mud.depth_at(p) == 0.0 and mud.depth_at(p - t.global_basis.z * 2.0) == 0.0 and mud.depth_at(p + t.global_basis.z * 2.0) == 0.0: continue
		if not ours and main.net.on and p.distance_squared_to(main.cam.global_position) > 45.0 * 45.0: continue      # further away their own ruts are soon enough
		var up := t.global_basis.y; var half := t.tire_width() * 0.5
		for w in t.wheels:
			var at := t.global_transform * (w.hard - Vector3.UP * w.length); var f := -t.global_basis.rotated(up, w.steer).z; var way := Vector2(f.x, f.z) * (signf(w.spin) if absf(w.spin) > 0.3 else 1.0)
			mud.press(w, at, at.y - t.radius * up.y, half, way, w.churn if ours and w.mud > 0.0 else 0.0, ours, not ours and main.net.on)
	var trailers := [haul.mine]
	for r in haul.rigs.values(): trailers.append(r.trailer)
	for tr in trailers:
		if tr == null or mud.depth_at(tr.global_position) == 0.0: continue
		for f in tr.wheels: var at: Vector3 = tr.global_transform * (f.at - Vector3.UP * f.length); mud.press(f, at, at.y - tr.radius * tr.global_basis.y.y, 0.13, Vector2(tr.global_basis.z.x, tr.global_basis.z.z), 0.0, tr == haul.mine, tr != haul.mine and main.net.on)

# ---------- looks, every frame
func _process(dt: float) -> void:
	var here: Vector3 = main.truck.global_position; var all := trucks()
	for t in looks.keys():
		if not is_instance_valid(t) or not t in all: _forget(t)
	for t: Truck in all:
		if t != main.truck and t.global_position.distance_squared_to(here) > SEEN * SEEN: continue
		if not looks.has(t):
			looks[t] = Look.new()
			if not t.tree_exiting.is_connected(bare.bind(t)): t.tree_exiting.connect(bare.bind(t))
		_dress(t, looks[t], dt)
	if not main.world.mud.soups.is_empty():      # trailers part the soup too
		for tr in [main.net.haul.mine] + main.net.haul.rigs.values().map(func(r): return r.trailer):
			if tr: for f in tr.wheels: var at: Vector3 = tr.global_transform * (f.at - Vector3.UP * (f.length + tr.radius)); if main.world.mud.filled(at.x, at.z, -999.0) > at.y + 0.03: main.world.mud.soup.dip(f, at, 0.8)
	_draw_foam(dt)
	if main.state == "play": _own(dt)
func _forget(t) -> void:
	var l: Look = looks[t]
	for n in l.fx.values(): n.queue_free()
	if l.bow: l.bow.queue_free()
	looks.erase(t)

func _dress(t: Truck, l: Look, dt: float) -> void:
	var river: River = main.world.river; var v := t.last_vel if t.freeze else t.linear_velocity; var speed := v.length()
	var muddy := 0.0; var deep := 0.0; var throw := 0.0; var clods := PackedVector3Array(); var spray := PackedVector3Array(); var into := t.global_transform.affine_inverse()
	var chunks := PackedVector3Array(); var slop := PackedVector3Array(); var lost := PackedVector3Array(); var mud: Mud = main.world.mud; var fling := 0.0; var turns := 0.0; var bog := 0.0; var clog := 0.0; var soupy := 0.0; var brown := 0.0
	for w in t.wheels:
		var at := t.global_transform * (w.hard - Vector3.UP * w.length); var low := Vector3(at.x, at.y - t.radius, at.z); var spin := absf(w.spin) * t.radius
		if t.freeze:
			w.water = river.depth_at(low); var m := mud.depth_at(low); w.mud = m; w.sink = clampf(main.world.height(low.x, low.z) + m - low.y, 0.0, m) if m > 0.0 else 0.0; spin = maxf(spin, speed); w.churn = clampf((spin - speed - 1.0) / 5.0, 0.0, 1.0)
			if m > 0.0: w.soil = mud.soil(m, low.x, low.z, w.water)
			w.own = mud.place(low.x, low.z)
			w.clog = clampf(w.clog + (0.4 if w.sink > 0.05 else -0.5) * dt, 0.0, 1.0)
		deep = maxf(deep, w.water); clog += w.clog * 0.25
		if w.water > 0.03 and w.own.y + w.own.z > 0.1:
			mud.soup.dip(w, low, 1.0 if spin > 0.5 or w.own.y > 0.1 else 0.3); soupy = maxf(soupy, w.own.y); brown = maxf(brown, w.own.y + w.own.z)
			if w.own.y > 0.3 and maxf(speed, spin) > 0.8:      # soup clings and flies in gobs
				var tail := into * (low + Vector3.UP * minf(w.water + 0.05, t.radius)) + Vector3(0, 0, t.radius * 0.6 * (signf(w.spin) if absf(w.spin) > 0.5 else 1.0)); slop.append(tail); clods.append(tail); muddy = maxf(muddy, 0.14 * w.own.y); throw = maxf(throw, maxf(spin, speed)); turns += signf(w.spin) if absf(w.spin) > 0.5 else 0.0
				if spin > 4.0: chunks.append(tail); fling = maxf(fling, spin)
		if w.water > 0.06: spray.append(into * (low + Vector3.UP * minf(w.water, t.radius)))
		elif w.sink > 0.03 and (t.freeze or w.grounded) and maxf(speed, spin) > 1.2:
			muddy = maxf(muddy, w.sink); throw = maxf(throw, maxf(spin, speed)); bog = maxf(bog, maxf(w.soil.z, w.own.x)); turns += signf(w.spin) if absf(w.spin) > 0.5 else 0.0
			var tail := into * low + Vector3(0, 0.1 + w.sink * 0.8, t.radius * 0.75 * (signf(w.spin) if absf(w.spin) > 0.5 else 1.0))      # it leaves the tire at the back, at the top of the mud
			clods.append(tail)
			if w.churn > 0.15 or spin > 5.0: chunks.append(tail); chunks.append(tail + Vector3(0.1, 0.12, 0)); fling = maxf(fling, spin)
			if w.sink > float(mud._of.table.dot(w.soil)) - 0.02: slop.append(tail)
		elif w.mud <= 0.0 and w.clog > 0.12 and spin > 2.5: lost.append(into * low + Vector3(0, 0.15, t.radius * 0.6))      # back on firm ground the tread throws off what it carries
	# dirt goes on in mud and comes off in water, or slowly in the rain
	var gain := muddy * clampf(throw / 6.0, 0.0, 1.5) * dt
	l.cake = lerpf(l.cake, clog * l.wheels, 1.0 - exp(-dt * 3.0)); l.dirt = clampf(l.dirt + gain * 0.4, 0.0, 1.0); l.wheels = clampf(l.wheels + gain * 6.0, 0.0, 1.0)
	if deep > 0.1: var wash := dt * (0.05 + minf(speed, 6.0) * 0.035) * clampf(deep * 1.6, 0.0, 1.6) * (1.0 - soupy) * (1.0 - 0.6 * brown); l.wheels = maxf(0.0, l.wheels - wash * 2.5); l.dirt = maxf(0.0, l.dirt - wash * clampf(deep - 0.15, 0.0, 1.0) * 1.6)
	l.dirt = maxf(0.0, l.dirt - dt * 0.006 * main.world.weather.falling)
	l.gloss = maxf(maxf(l.gloss - dt / 25.0, clampf(muddy * 8.0, 0.0, 1.0)), main.world.weather.falling)
	_paint(t, l)
	# clods and spray
	var fwd := -t.global_basis.z; var back := -signf(v.dot(fwd)) if speed > 0.8 else -1.0 if not t.reverse else 1.0; var out := 1.0 if turns >= 0.0 else -1.0
	_emit(t, l, "clods", clods if clods.size() > 0 else lost, throw > 1.6 and muddy > 0.03 or lost.size() > 0, out)
	_emit(t, l, "chunks", chunks, chunks.size() > 0, out, fling)
	_emit(t, l, "slop", slop, slop.size() > 0 and throw > 1.8, out, throw)
	for k in ["clods", "chunks", "slop"]: if l.fx.has(k): (l.fx[k].mesh.material as ShaderMaterial).set_shader_parameter("tint", (CLAY if k != "slop" else SOUP).lerp(BOG if k != "slop" else Color(0.1, 0.075, 0.05, 0.5), bog))
	_emit(t, l, "spray", spray, spray.size() > 0 and maxf(speed, _spin(t)) > 1.6, back)
	if l.fx.has("spray"): (l.fx.spray.mesh.material as ShaderMaterial).set_shader_parameter("tint", Color(0.86, 0.9, 0.9, 0.42).lerp(Color(0.42, 0.31, 0.2, 0.5), brown).lerp(Color(0.2, 0.145, 0.09, 0.75), soupy))
	if deep > 0.55: l.drip = 6.0; l.steam = 7.0 if t.rpm > 1000.0 else l.steam
	elif deep < 0.1: l.drip -= dt; l.steam -= dt
	_emit(t, l, "drips", PackedVector3Array([Vector3(-0.8, -0.1, 0.9), Vector3(0.8, -0.1, 0.9), Vector3(-0.8, -0.1, -0.9), Vector3(0.8, -0.1, -0.9), Vector3(0, -0.15, 1.9), Vector3(0.5, -0.15, -1.6)]), deep < 0.1 and l.drip > 0.0, 0.0)
	_emit(t, l, "steam", PackedVector3Array([Vector3(-0.4, 0.75, -t.spec.base * 0.5), Vector3(0.4, 0.75, -t.spec.base * 0.5), Vector3(0, 0.7, -t.spec.base * 0.5 - 0.4)]), deep < 0.5 and l.steam > 0.0 and l.steam < 6.9, 0.0)
	_bow(t, l, v, deep, dt)
	# foam patches left behind on the water
	if deep > 0.1 and brown < 0.3 and (speed > 0.9 or _spin(t) > 3.0) and (t.global_position.distance_to(l.foam_at) > 0.45 or randf() < dt * 5.0):
		l.foam_at = t.global_position
		for w in t.wheels:
			if w.water < 0.08 or randf() < 0.35: continue
			var p := t.global_transform * w.hard; _bits[_next] = [Vector3(p.x + randf_range(-0.2, 0.2), 0, p.z + randf_range(-0.2, 0.2)), 0.0, randf_range(1.6, 3.0), 0.7 + minf(speed, 7.0) * 0.16]; _next = (_next + 1) % FOAM
func _spin(t: Truck) -> float:
	var s := 0.0
	for w in t.wheels: s = maxf(s, absf(w.spin) * t.radius)
	return s

## Brown overlay on every part. Clean trucks do not pay for it.
func _paint(t: Truck, l: Look) -> void:
	var want := l.dirt > 0.015 or l.wheels > 0.03
	if l.body != t.body_node: l.body = t.body_node; l.on = false
	if want != l.on:
		l.on = want
		if l.paint == null:
			l.paint = ShaderMaterial.new(); l.paint.shader = load("res://shaders/dirt.gdshader"); l.rubber = l.paint.duplicate(); l.rubber.set_shader_parameter("wheel", 1.0)
		_overlay(t.body_node, l.paint if want else null)
		for a in t.axles: _overlay(a, l.paint if want else null)
		for w in t.wheels: _overlay(w.node, l.rubber if want else null)
	if not want: return
	l.paint.set_shader_parameter("to_truck", t.global_transform.affine_inverse()); l.paint.set_shader_parameter("dirt", l.dirt); l.paint.set_shader_parameter("gloss", l.gloss)
	l.rubber.set_shader_parameter("dirt", l.wheels); l.rubber.set_shader_parameter("cake", l.cake); l.rubber.set_shader_parameter("gloss", l.gloss)
func _exit_tree() -> void:
	for t in looks:
		if is_instance_valid(t): bare(t)
## Before a truck is rebuilt or thrown away: take our material off first.
func bare(t: Truck) -> void:
	if looks.has(t) and looks[t].on: looks[t].on = false; _overlay(t, null)
static func _overlay(n: Node, m: Material) -> void:
	if n is MeshInstance3D: n.material_overlay = m
	for c in n.get_children(): _overlay(c, m)

func _emit(t: Truck, l: Look, kind: String, spots: PackedVector3Array, go: bool, back: float, fast := -1.0) -> void:
	var p: CPUParticles3D = l.fx.get(kind)
	if not go or spots.is_empty():
		if p: p.emitting = false
		return
	if p == null: p = _particles(kind); add_child(p); l.fx[kind] = p
	if get_tree().get_frame() % 3 == 0 or not p.emitting: p.emission_points = spots
	p.global_transform = t.global_transform; p.emitting = true
	if kind in ["chunks", "slop"]:      # as fast as the tread that throws it
		var s := clampf(fast, 1.5, 14.0); var up := 0.62 if kind == "chunks" else 0.8; p.direction = Vector3(0, up, back); p.initial_velocity_min = s * 0.25; p.initial_velocity_max = 0.8 + s * (0.72 if kind == "chunks" else 0.5)
	elif kind in ["clods", "spray"]:
		var s := clampf(maxf(_spin(t), t.linear_velocity.length() if not t.freeze else t.last_vel.length()), 1.5, 11.0); p.direction = Vector3(0, 0.95, back * 0.8); p.initial_velocity_min = s * 0.2; p.initial_velocity_max = 0.8 + s * 0.62
static func _particles(kind: String) -> CPUParticles3D:
	var p := CPUParticles3D.new(); p.local_coords = false; p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.visibility_aabb = AABB(Vector3(-7, -3, -7), Vector3(14, 9, 14)); p.emitting = false
	var c := Curve.new(); c.add_point(Vector2(0, 0.7)); c.add_point(Vector2(0.4, 1.0)); c.add_point(Vector2(1, 0.45)); p.scale_amount_curve = c
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/bits.gdshader"); var q := QuadMesh.new(); q.material = m; p.mesh = q
	if kind in ["clods", "chunks", "slop"]: m.set_shader_parameter("slick", 1.0)
	match kind:
		"clods": p.amount = 56; p.lifetime = 0.8; p.spread = 26.0; p.gravity = Vector3(0, -9.8, 0); p.scale_amount_min = 0.02; p.scale_amount_max = 0.1; m.set_shader_parameter("tint", CLAY); m.set_shader_parameter("ragged", 1.0)
		"chunks": p.amount = 150; p.lifetime = 1.15; p.spread = 17.0; p.gravity = Vector3(0, -9.8, 0); p.scale_amount_min = 0.03; p.scale_amount_max = 0.24; p.explosiveness = 0.15; p.randomness = 0.6; m.set_shader_parameter("tint", CLAY); m.set_shader_parameter("ragged", 1.0)
		"slop": p.amount = 70; p.lifetime = 0.6; p.spread = 30.0; p.gravity = Vector3(0, -9.4, 0); p.scale_amount_min = 0.1; p.scale_amount_max = 0.42; m.set_shader_parameter("tint", SOUP); m.set_shader_parameter("ragged", 0.8)
		"dust": p.amount = 64; p.lifetime = 2.1; p.spread = 34.0; p.direction = Vector3(0, 1, 0.5); p.gravity = Vector3(0, -0.22, 0); p.initial_velocity_min = 0.5; p.initial_velocity_max = 2.0; p.damping_min = 0.5; p.damping_max = 1.0; p.scale_amount_min = 0.8; p.scale_amount_max = 2.6; c.set_point_value(0, 0.25); c.set_point_value(1, 0.7); c.set_point_value(2, 1.25); m.set_shader_parameter("tint", Color(0.60, 0.50, 0.37, 0.42)); m.set_shader_parameter("ragged", 0.28); m.set_shader_parameter("cloud", 1.0)
		"spray": p.amount = 110; p.lifetime = 0.8; p.spread = 38.0; p.gravity = Vector3(0, -9.0, 0); p.scale_amount_min = 0.1; p.scale_amount_max = 0.55; m.set_shader_parameter("tint", Color(0.74, 0.79, 0.80, 0.42)); m.set_shader_parameter("ragged", 0.75)
		"drips": p.amount = 26; p.lifetime = 0.45; p.spread = 4.0; p.gravity = Vector3(0, -9.8, 0); p.initial_velocity_max = 0.1; p.scale_amount_min = 0.03; p.scale_amount_max = 0.06; m.set_shader_parameter("tint", Color(0.8, 0.86, 0.88, 0.7))
		"steam": p.amount = 16; p.lifetime = 1.6; p.spread = 14.0; p.direction = Vector3.UP; p.gravity = Vector3(0, 0.5, 0); p.initial_velocity_min = 0.3; p.initial_velocity_max = 0.8; p.scale_amount_min = 0.4; p.scale_amount_max = 0.9; m.set_shader_parameter("tint", Color(0.9, 0.92, 0.93, 0.13))
	return p

## A curl of water in front of the bumper.
static var _bow_mesh: ArrayMesh
func _bow(t: Truck, l: Look, v: Vector3, deep: float, dt: float) -> void:
	var s := v.dot(-t.global_basis.z); l.push = lerpf(l.push, clampf(deep * 1.5 - 0.3, 0.0, 1.0) * clampf(absf(s) / 5.0, 0.0, 1.2), 1.0 - exp(-dt * 5.0))
	if l.push < 0.03:
		if l.bow: l.bow.visible = false
		return
	if l.bow == null:
		if _bow_mesh == null:
			var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); const N := 26; var row := []
			for i in N + 1:
				var a := i / float(N) * 2.0 - 1.0; var x := a * 1.45; var z := a * a * 1.7; var side := Vector3(a * 1.2, 0, -1.0 + absf(a) * 0.5).normalized(); var h := 0.5 * (1.0 - a * a * 0.75)
				row.append([[Vector3(x * 0.8, -0.05, z + 0.25), 0.0], [Vector3(x, h, z), 0.45], [Vector3(x, h * 0.45, z) + side * 0.35, 0.75], [Vector3(x, -0.04, z) + side * 0.95, 1.0]])
			for i in N:
				for j in 3:
					for q in [[i, j], [i + 1, j], [i, j + 1], [i + 1, j], [i + 1, j + 1], [i, j + 1]]: st.set_uv(Vector2(q[0] / float(N), row[q[0]][q[1]][1])); st.add_vertex(row[q[0]][q[1]][0])
			st.generate_normals(); _bow_mesh = st.commit()
		l.bow = MeshInstance3D.new(); l.bow.mesh = _bow_mesh; var m := ShaderMaterial.new(); m.shader = load("res://shaders/bow.gdshader"); m.render_priority = 1; l.bow.material_override = m; l.bow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(l.bow)
	var f := -t.global_basis.z * signf(s); f.y = 0.0; f = f.normalized(); var p: Vector3 = t.global_position + f * (t.spec.base * 0.5 + 0.55); var lv: float = main.world.river.level_at(p)
	l.bow.visible = lv > -900.0
	if l.bow.visible: l.bow.global_transform = Transform3D(Basis(f.cross(Vector3.UP), Vector3.UP, -f).scaled(Vector3(0.95, 0.3 + l.push * 0.55, 0.8 + l.push * 0.4)), Vector3(p.x, lv, p.z)); (l.bow.material_override as ShaderMaterial).set_shader_parameter("push", l.push)

func _draw_foam(dt: float) -> void:
	var n := 0; var river: River = main.world.river
	for b in _bits:
		if b[1] >= b[2]: continue
		b[1] += dt; var k: float = b[1] / b[2]; river._look(b[0].x, b[0].z)
		if river._lv < -900.0: b[1] = 9.0; continue
		b[0] += river._dir * dt * 0.8; var s: float = b[3] * (0.6 + 1.7 * sqrt(k))
		_foam.set_instance_transform(n, Transform3D(Basis(Vector3.UP, b[2] * 40.0).scaled(Vector3(s, 1, s)), Vector3(b[0].x, river._lv + 0.015, b[0].z))); _foam.set_instance_custom_data(n, Color(k, b[2], 0, 0)); n += 1
	_foam.visible_instance_count = n

# ---------- our own truck: sounds and hints
func _own(dt: float) -> void:
	var t: Truck = main.truck; var sink := 0.0; var thick := 0.0; var slip := 0.0; splash = 0.0
	for w in t.wheels:
		splash = maxf(splash, w.water)
		if w.grounded and w.mud > 0.0: sink += w.sink * 0.25; thick = maxf(thick, w.thick); slip = maxf(slip, w.slip)
	var gas := maxf(t.throttle, t.brake if t.reverse else 0.0); var v := t.linear_velocity.length(); var r: Dictionary = main.world.mud.rules
	if v > 1.2 or sink < 0.05: stuck = false; _stuck_for = maxf(0.0, _stuck_for - dt * 2.0)
	elif sink > r.stuck_depth and gas > 0.25 and v < 0.6: _stuck_for += dt; stuck = stuck or _stuck_for > r.stuck_secs
	if t.flood_time > 0.05 and not t.flooded: main.hud.hint = "Water is getting into the engine. Back out!"
	elif stuck and not t.stalled(): main.hud.hint = "Bogged down. Ease off the gas and back up%s" % (", or press %s to winch" % main.say("F", "X") if t.level("winch") > 0 else ", or get a friend to pull")
	# the engine works harder in the mud, and coughs before it drowns
	var want := 1.0 - clampf(thick * 0.55, 0.0, 0.22) * gas
	if t.flood_time > 0.0 and not t.flooded: want = 0.55 + 0.5 * float(fmod(t.flood_time * 4.0, 1.0) < 0.45)
	strain = lerpf(strain, want, 1.0 - exp(-dt * 14.0))
	var loud := -60.0 if sink < 0.02 or v + slip < 0.5 else -27.0 + clampf(sink * 26.0, 0.0, 8.0) + minf((v + slip) * 0.9, 9.0)
	_squelch_db = lerpf(_squelch_db, loud, 1.0 - exp(-dt * 7.0)); _squelch.volume_db = _squelch_db; _squelch.pitch_scale = clampf(0.75 + (v + slip * 0.4) * 0.05, 0.75, 1.4)
