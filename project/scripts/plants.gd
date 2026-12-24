class_name Plants
extends RefCounted
## The tree and bush designs, and which of them grow where. The list is data/plants.json: a design with "use": true takes the place of some of the old trees, where the old tree stood.
## With nothing switched on the maps are drawn exactly as before. The shapes are in plant_trees.gd and plant_bushes.gd. They use the trees' own material, so nothing new has to be warmed up.

const LIST := "res://data/plants.json"
const TREE_MOST := 400           # triangles a tree may have
const TREE_FAR := 110            # and far away
const BUSH_MOST := 320
const NEAR := 55.0               # bushes with all their leaves
const FAR := 118.0
const STEP := 5.0                # metres between places where a bush can stand
static var _all := {}
static var _made := {}           # "name lod" -> mesh
var trees := []                  # what is switched on: [name, row]
var bushes := []
var desert := false              # a tree that grows where nothing did, see big_world.gd
var soft: ShaderMaterial         # grass like ones sway more

static func list() -> Dictionary:
	if _all.is_empty(): _all = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	return _all
static func shape(nm: String, lod := 0) -> PlantShape:
	var s := PlantShape.new(absi(hash(nm)) % 9973, lod); var from := (PlantTrees as GDScript) if list().trees.has(nm) else (PlantBushes as GDScript); from.call(nm, s); return s
## Tree: 0 near, 1 far, 2 stands for five of them very far away. Bush: 0 near, 1 far.
static func mesh(nm: String, lod := 0) -> ArrayMesh:
	var k := "%s %d" % [nm, lod]
	if not _made.has(k): _made[k] = _crowd(nm) if lod == 2 else shape(nm, lod).mesh()
	return _made[k]
## One pointed or round lump with the size and colour of the tree itself. Bare ones become a few thin spikes.
static func _crowd(nm: String) -> ArrayMesh:
	var s := shape(nm, 1); var o := PlantShape.new(1, 1); var sum := Color(0, 0, 0); var top := 0.0; var wide := 0.0; var area := 0.0; var low := 1e9
	for i in range(0, s._v.size(), 3):
		var a := (s._v[i + 1] - s._v[i]).cross(s._v[i + 2] - s._v[i]).length(); area += a
		for q in 3: sum += s._c[i + q] * a / 3.0; top = maxf(top, s._v[i + q].y); var w := Vector2(s._v[i + q].x, s._v[i + q].z).length(); if w > wide and s._v[i + q].y > 1.0: wide = w
		low = minf(low, (s._v[i].y + s._v[i + 1].y + s._v[i + 2].y) / 3.0) if a > 1.5 else low
	var c := sum / maxf(area, 0.01); c.a = 1.0; low = clampf(low, 0.4, top * 0.5)
	if nm in ["grey_snag", "burnt_trunk", "moss_ghost", "giant_cactus"]:
		for q in 3: var p := PlantShape.at(q * 2.1, 1.4, 0.0); o.trunk([Vector4(p.x, 0, p.z, 0.3), Vector4(p.x * 1.1, top * (0.75 + q * 0.12), p.z, 0.0)], c, c, 3)
	elif list().trees[nm]["for"] == "needles" or nm == "snow_spruce": o.skirt(Vector3.ZERO, top * 0.96, low, wide * 1.02, 4, c.darkened(0.1), c.lightened(0.08), 0.0, 0.05)
	else: o.puff(Vector3(0, (top + low) * 0.5, 0), Vector3(wide * 1.05, (top - low) * 0.52, wide * 1.05), c, 4)
	return o.mesh()

## Reads what is switched on. A test can switch on others: --plants_on=all, or names with commas.
func start() -> void:
	var on := TestDriver.option("plants_on").split(",", false); var all := on.has("all")
	for nm in list().trees: if list().trees[nm].use or all or on.has(nm): trees.append([nm, list().trees[nm]])
	for nm in list().bushes: if list().bushes[nm].use or all or on.has(nm): bushes.append([nm, list().bushes[nm]])
	for t in trees: for lod in 3: mesh(t[0], lod)      # made now, because the squares of forest are filled in the background
	for b in bushes: for lod in 2: mesh(b[0], lod)
	desert = trees.any(func(t): return t[1].at.has("Red Rock Canyons") or t[1].at.has("Rattlesnake Mesa") or t[1].at.has("Sand Hills"))
	soft = ShaderMaterial.new(); soft.shader = load("res://shaders/tree.gdshader"); soft.set_shader_parameter("noise_t", load("res://tex/noise.png")); soft.set_shader_parameter("sway", 0.05)
## Which one stands here: its number in `from`, or -1 for what was there before. `spots` goes from special to common, like ["water", "Home Valley"]. dice is 0 to 1.
static func much(row: Dictionary, spot: String) -> float: return float(row.many[spot]) if row.has("many") and row.many.has(spot) else float(row.share)      # "many": {"Home Valley": 2} says it for one region
static func pick(from: Array, spots: Array, dice: float, kind := -1) -> int:
	for spot in spots:
		var sum := 0.0; var can := []
		for i in from.size():
			var row: Dictionary = from[i][1]
			if not row.at.has(spot) or kind == 0 and row["for"] == "leaves" or kind == 1 and row["for"] == "needles": continue
			can.append(i); sum += much(row, spot)
		if can.is_empty(): continue
		var d := dice * maxf(sum, 10.0)
		for i in can: d -= much(from[i][1], spot); if d < 0.0: return i
		return -1
	return -1
func trunk(look: int) -> float: return trees[look][1].trunk if look >= 0 else 0.24
## Which way a tree is turned. What the wind has bent points the same way everywhere.
func turn(look: int, was: float) -> float: return 0.5 + sin(was) * 0.22 if look >= 0 and trees[look][0] == "wind_pine" else was
## The bushes of one square: a list for each design, twelve numbers each, for a MultiMesh around `org`. Safe in the background.
func bushes_in(w: World, x0: float, z0: float, size: float, org: Vector3) -> Array:
	var out := []
	for b in bushes: out.append(PackedFloat32Array())
	if bushes.is_empty(): return out
	for j in range(ceili(z0 / STEP - 0.5), ceili((z0 + size) / STEP - 0.5)):
		for i in range(ceili(x0 / STEP - 0.5), ceili((x0 + size) / STEP - 0.5)):
			var q := BigWorld._mix(i, j, 71); var x := (i + 0.5 + ((q & 255) / 255.0 - 0.5) * 0.9) * STEP; var z := (j + 0.5 + (((q >> 8) & 255) / 255.0 - 0.5) * 0.9) * STEP; var room := w.plant_room(x, z)
			if room <= 0.0 or ((q >> 16) & 255) / 255.0 > room: continue
			var k := pick(bushes, w.plant_spots(x, z), (BigWorld._mix(j, i, 73) & 1023) / 1024.0)
			if k < 0: continue
			var s := 0.7 + (BigWorld._mix(i, j, 79) & 255) / 255.0 * 0.6; var t := x * 5.0; var c := cos(t) * s; var d := sin(t) * s; out[k].append_array([c, 0.0, d, x - org.x, 0.0, s, 0.0, w.height(x, z) - 0.04 - org.y, -d, 0.0, c, z - org.z])
	return out
## Shows what bushes_in worked out, as children of `under`.
func show(w: World, lists: Array, org: Vector3, under: Node3D) -> Array:
	var nodes := []
	for k in lists.size():
		if lists[k].is_empty(): continue
		var gentle: bool = bushes[k][1].soft
		for lod in 2:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh(bushes[k][0], lod); mm.instance_count = lists[k].size() / 12; mm.buffer = lists[k]
			var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = soft if gentle else w.tree_mat; n.position = org - under.position; n.visibility_range_begin = NEAR if lod else 0.0; n.visibility_range_end = FAR if lod else NEAR
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lod == 0 and not gentle else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; under.add_child(n); nodes.append(n)
	return nodes
## For the loading screen: every way these are drawn.
static func samples(w: World) -> Node3D:
	var n := Node3D.new()
	for q in [[w.tree_mat, true], [w.tree_mat, false], [w.plants.soft, false]]:
		var i := MultiMeshInstance3D.new(); i.multimesh = MultiMesh.new(); i.multimesh.transform_format = MultiMesh.TRANSFORM_3D; i.multimesh.mesh = BoxMesh.new(); i.material_override = q[0]; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q[1] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(i)
	return n
