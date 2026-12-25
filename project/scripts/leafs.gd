class_name Leafs
extends Node3D
## The springs under every truck: two packs of leafs on each solid axle. The front eye of a pack is bolted to the frame, its back end hangs on a shackle that swings when the leafs flatten and get longer.
## truck.gd works out the forces (_leaf_*), here is where everything goes and how it bends. See data on real ones in truck.gd at FLEX.
const PAD := 0.075               # the pack sits this much over the middle of the axle
const LINK := 0.13               # the shackle
const BEND := 0.09              # how high the eyes stand over the middle on a stock truck at rest
static var _mesh := {}
var t: Truck
var packs := []                  # one dictionary for each of the four

static func rest(tr: Truck) -> float: return tr.travel * 0.58      # how far down the axle hangs when the truck just stands there
## How much higher than stock it stands: a third of that is more bend in the leafs, the rest comes from longer brackets.
static func raised(tr: Truck) -> float: return tr.spec.lift * tr.level("lift") + 0.0406 * tr.level("lift")
static func bend(tr: Truck, x: float) -> float: return BEND + raised(tr) * 0.35 + x - rest(tr)
## A leaf from eye to eye when it lies flat: about half the wheelbase, as on the real ones.
static func long(tr: Truck) -> float: return clampf(tr.spec.base * 0.49, 0.9, 1.6)
## From eye to eye when it is bent this high. The shackle can only swing so far, so the back eye never leaves it.
static func chord(tr: Truck, h: float) -> float: var L := long(tr); var rest_ := L - 8.0 * pow(bend(tr, rest(tr)), 2.0) / (3.0 * L); return clampf(L - 8.0 * h * h / (3.0 * L), rest_ - LINK * 0.85, rest_ + LINK * 0.8)
## Half the distance between the two packs.
static func side(tr: Truck) -> float: return tr.spec.track * 0.27
## Flat leafs are longer, and one end is fixed: so the axle moves back a little when it is pushed up.
static func shift(tr: Truck, x: float) -> float: return clampf((chord(tr, bend(tr, x)) - chord(tr, bend(tr, rest(tr)))) * 0.5, -0.07, 0.07)

func build(tr: Truck) -> void:
	t = tr; name = "Leafs"; var s := side(t); var m := {"iron": TruckModel.mat(Color(0.075, 0.075, 0.08), 0.6, 0.3), "steel": TruckModel.mat(Color(0.5, 0.51, 0.53), 0.42, 0.7), "coat": TruckModel.mat(Color(0.045, 0.045, 0.05), 0.5, 0.1), "tube": TruckModel.mat(Color(0.62, 0.05, 0.04), 0.35, 0.2)}
	var eye := t.wheels[0].home.y - rest(t) + PAD + BEND + raised(t) * 0.35; var drop := 0.075 + raised(t) * 0.65
	for i in 4:
		var w: Truck.Wheel = t.wheels[i]; var x := s * (-1.0 if i % 2 == 0 else 1.0); var front := w.home.z - chord(t, bend(t, rest(t))) * 0.5; var d := {"x": x, "eye": Vector3(x, eye, front), "hang": Vector3(x, eye + LINK * 0.98, front + chord(t, bend(t, rest(t))) - 0.01)}
		var fixed := VehicleSculpt.new()      # brackets on the frame
		for e in [-1.0, 1.0]: fixed.box("coat", Vector3(0.012, drop + 0.05, 0.11), Vector3(x + e * 0.045, eye + drop * 0.5, front), Vector3.ZERO, 0.004); fixed.box("coat", Vector3(0.012, 0.09, 0.07), Vector3(x + e * 0.045, d.hang.y + 0.02, d.hang.z), Vector3.ZERO, 0.004)
		fixed.box("coat", Vector3(0.115, 0.03, 0.15), Vector3(x, eye + drop + 0.02, front), Vector3.ZERO, 0.006); fixed.box("coat", Vector3(0.115, 0.03, 0.12), Vector3(x, d.hang.y + 0.065, d.hang.z), Vector3.ZERO, 0.006)
		for p in [d.eye, d.hang]: fixed.tube("steel", [p - Vector3(0.062, 0, 0), p + Vector3(0.062, 0, 0)], 0.013, 8)
		add_child(fixed.node(m, "Hangers%d" % i))
		var pack := MeshInstance3D.new(); pack.name = "Pack%d" % i; pack.mesh = _pack(3 + mini(t.level("lift"), 3)); pack.material_override = steel(); pack.custom_aabb = AABB(Vector3(-0.2, -0.6, -0.9), Vector3(0.4, 1.4, 1.8)); add_child(pack); d.pack = pack
		var clamp_ := VehicleSculpt.new()      # what holds the axle to the leafs
		clamp_.box("coat", Vector3(0.1, 0.02, 0.17), Vector3(0, 0.016, 0), Vector3.ZERO, 0.004); clamp_.box("coat", Vector3(0.12, 0.018, 0.17), Vector3(0, -PAD - 0.06, 0), Vector3.ZERO, 0.004); clamp_.box("iron", Vector3(0.07, 0.035, 0.12), Vector3(0, -0.05, 0), Vector3.ZERO, 0.004)
		for z in [-0.055, 0.055]: for e in [-0.045, 0.045]: clamp_.tube("steel", [Vector3(e, 0.035, z), Vector3(e, -PAD - 0.085, z)], 0.007, 6)
		var c := clamp_.node(m, "Clamp%d" % i); add_child(c); d.clamp = c
		var link := VehicleSculpt.new()
		for e in [-1.0, 1.0]: link.box("iron", Vector3(0.01, LINK + 0.04, 0.034), Vector3(e * 0.041, -LINK * 0.5, 0), Vector3.ZERO, 0.004)
		link.tube("steel", [Vector3(-0.055, -LINK, 0), Vector3(0.055, -LINK, 0)], 0.012, 8); var k := link.node(m, "Shackle%d" % i); add_child(k); d.link = k
		# the shock: a tube on the axle, and a rod in it that comes down from the frame
		var low := VehicleSculpt.new(); low.tube("tube", [Vector3(0, 0.02, 0), Vector3(0, 0.33, 0)], 0.032, 12); low.tube("steel", [Vector3(0, 0.33, 0), Vector3(0, 0.345, 0)], 0.022, 10); var a := low.node(m, "Shock%d" % i); add_child(a); d.low = a
		var rod := VehicleSculpt.new(); rod.tube("steel", [Vector3(0, -0.52, 0), Vector3(0, 0, 0)], 0.011, 8); rod.tube("coat", [Vector3(0, -0.24, 0), Vector3(0, -0.02, 0)], 0.038, 12); var b := rod.node(m, "Rod%d" % i); add_child(b); d.rod = b
		d.top = Vector3(x * 0.93, eye + 0.4, w.home.z + (0.13 if w.front else -0.13)); packs.append(d)
	hang()

static func steel() -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = load("res://shaders/leafpack.gdshader"); return m
## A stack of leafs, each shorter than the one above. UV.x is the place along it, the shader does the bending.
static func _pack(n: int) -> ArrayMesh:
	if _mesh.has(n): return _mesh[n]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(a: Array, b: Array, c: Array, d: Array, nn: Vector3, shade: float) -> void:      # each: [place, along]
		for q in [a, b, c, a, c, d]: st.set_normal(nn); st.set_uv(Vector2(q[1], shade)); st.add_vertex(q[0])
	for l in n + 1:
		var U: float = 1.0 if l == 0 else 0.97 if l == 1 else lerpf(0.88, 0.34, (l - 2.0) / maxf(n - 2.0, 1.0)); var y := -l * 0.0135; var h := 0.0055; var x := 0.033; var N := 14
		for i in N:
			var u0 := lerpf(-U, U, float(i) / N); var u1 := lerpf(-U, U, float(i + 1) / N); var g := 0.35 + 0.4 * (l % 2)
			quad.call([Vector3(-x, y + h, 0), u0], [Vector3(x, y + h, 0), u0], [Vector3(x, y + h, 0), u1], [Vector3(-x, y + h, 0), u1], Vector3.UP, g + 0.3)
			quad.call([Vector3(-x, y - h, 0), u1], [Vector3(x, y - h, 0), u1], [Vector3(x, y - h, 0), u0], [Vector3(-x, y - h, 0), u0], Vector3.DOWN, g)
			quad.call([Vector3(x, y - h, 0), u0], [Vector3(x, y - h, 0), u1], [Vector3(x, y + h, 0), u1], [Vector3(x, y + h, 0), u0], Vector3.RIGHT, g + 0.2)
			quad.call([Vector3(-x, y + h, 0), u0], [Vector3(-x, y + h, 0), u1], [Vector3(-x, y - h, 0), u1], [Vector3(-x, y - h, 0), u0], Vector3.LEFT, g + 0.2)
		for e in [-1.0, 1.0]:
			quad.call([Vector3(-x, y - h, 0), e * U], [Vector3(x, y - h, 0), e * U], [Vector3(x, y + h, 0), e * U], [Vector3(-x, y + h, 0), e * U], Vector3(0, 0, e), g_end)
	for e in [-1.0, 1.0]:      # the rolled eyes, and two straps around the pack
		for i in 12:
			var a0 := TAU * i / 12.0; var a1 := TAU * (i + 1) / 12.0; var p0 := Vector3(0, sin(a0), cos(a0)); var p1 := Vector3(0, sin(a1), cos(a1)); var r := 0.026
			for k in [[p0, -0.034], [p0, 0.034], [p1, 0.034], [p0, -0.034], [p1, 0.034], [p1, -0.034]]: st.set_normal(k[0]); st.set_uv(Vector2(e, 0.8)); st.add_vertex(Vector3(k[1], k[0].y * r, k[0].z * r))
			for sx in [-1.0, 1.0]: for q in ([Vector3.ZERO, p0, p1]): st.set_normal(Vector3(sx, 0, 0)); st.set_uv(Vector2(e, 0.5)); st.add_vertex(Vector3(sx * 0.034, q.y * r, q.z * r))
		var lo := -n * 0.0135 * 0.62 - 0.012; var hi := 0.011; var zz := 0.015; var xx := 0.04; var u: float = e * 0.42
		var c := [Vector3(-xx, lo, -zz), Vector3(xx, lo, -zz), Vector3(xx, hi, -zz), Vector3(-xx, hi, -zz), Vector3(-xx, lo, zz), Vector3(xx, lo, zz), Vector3(xx, hi, zz), Vector3(-xx, hi, zz)]
		for f in [[0, 1, 2, 3, Vector3(0, 0, -1)], [5, 4, 7, 6, Vector3(0, 0, 1)], [3, 2, 6, 7, Vector3.UP], [1, 5, 6, 2, Vector3.RIGHT], [4, 0, 3, 7, Vector3.LEFT]]: quad.call([c[f[0]], u], [c[f[1]], u], [c[f[2]], u], [c[f[3]], u], f[4], 0.9)
	_mesh[n] = st.commit(); return _mesh[n]
const g_end := 0.6

## Everything to where the axles are now. truck.gd calls this for every picture.
func hang() -> void:
	for i in packs.size():
		var d: Dictionary = packs[i]; var l: Truck.Wheel = t.wheels[i - i % 2]; var r: Truck.Wheel = t.wheels[i - i % 2 + 1]; var roll: float = t.lean_of(i / 2); var mid := (l.hub() + r.hub()) * 0.5; var up := Vector3(-sin(roll), cos(roll), 0); var way := Vector3(cos(roll), sin(roll), 0)
		var c: Vector3 = mid + way * d.x + up * PAD; var h: float = d.eye.y - c.y; var len_ := chord(t, h); var back: float = d.eye.z + len_; var dz := clampf(back - d.hang.z, -LINK * 0.95, LINK * 0.95); var end_y: float = d.hang.y - sqrt(LINK * LINK - dz * dz)
		c.z = d.eye.z + len_ * 0.5; var m: ShaderMaterial = d.pack.material_override; d.pack.position = c; var turn: float = t.wrap[i / 2]
		m.set_shader_parameter("arch", h); m.set_shader_parameter("chord", len_); m.set_shader_parameter("roll", roll); m.set_shader_parameter("wrap", turn); m.set_shader_parameter("tip", end_y - d.eye.y); m.set_shader_parameter("across", d.x - c.x)
		d.clamp.transform = Transform3D(Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, turn), c)
		d.link.transform = Transform3D(Basis(Vector3.RIGHT, -asin(dz / LINK)), d.hang)
		var foot: Vector3 = mid + way * (d.x * 0.93) + Vector3(0, -0.02, signf(d.top.z - t.wheels[i].home.z) * 0.07); var axis: Vector3 = (d.top - foot).normalized(); var side_ := axis.cross(Vector3.BACK).normalized(); var b := Basis(side_, axis, side_.cross(axis))
		d.low.transform = Transform3D(b, foot); d.rod.transform = Transform3D(b, d.top)
