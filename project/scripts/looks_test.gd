class_name LooksTest
extends Node
## Checks that new looks changed only the looks: -- --looks. The solid parts of every place, trailer and truck are compared with tools/looks/solid_before.json (from 0.23), the owner's own truck models with their fingerprints.
const OWN := {"k10/k10.glb": "36b6c92d4d860c27ba1f9dad9fb517c7", "k10/truck.json": "02de817f0ea89cf2b9253fbc4ccaf7c0", "k10_no_roll/truck.json": "083d6aaafff41632b9bc2bd9e079011d", "xj/xj.glb": "3928167bb9f53ec5897046876f72de77", "xj/truck.json": "6cdcd13fb9dc30e81dbf41b39a39f219", "yj/yj.glb": "218d44285970d443c9d0c38f91eb0b16", "yj/truck.json": "6d28f7fb47ecc5e6aecca9f2d3ace267", "yj_no_roll/truck.json": "a3091cffaa494e04fcb1e93732f5fa88"}
const KINDS := ["cabin", "tower", "flag", "mine", "plane", "mast", "wagon", "stones", "bigtree", "dock", "tents", "mill", "garage", "crate"]
var main
var fails := 0
func ok(nm: String, good: bool, note := "") -> void: fails += int(not good); print("CHECK %s %s  %s" % ["ok  " if good else "FAIL", nm, note])
static func solid(n: Node, at := Transform3D(), out := []) -> Array:
	var t: Transform3D = at * n.transform if n is Node3D else at
	if n is CollisionShape3D:
		var s = n.shape; var d := "box %s" % s.size.snapped(Vector3.ONE * 0.0001) if s is BoxShape3D else str(s)
		out.append("%s at %s rot %s off %s parent %s layer %d" % [d, t.origin.snapped(Vector3.ONE * 0.0001), t.basis.get_euler().snapped(Vector3.ONE * 0.0001), n.disabled, n.get_parent().get_class(), n.get_parent().collision_layer])
	for x in n.get_children(): solid(x, t, out)
	return out
static func count(n: Node, c := {"tris": 0, "draws": 0, "mats": {}}) -> Dictionary:
	if n is MeshInstance3D and n.mesh:
		for i in n.mesh.get_surface_count(): var a: Array = n.mesh.surface_get_arrays(i); c.draws += 1; c.tris += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3; c.mats[n.get_active_material(i)] = true
	for x in n.get_children(): count(x, c)
	return c
func truck(id: String, up := {}, hurt := 0.0) -> Truck: var t := Truck.new(); t.freeze = true; add_child(t); t.setup(null, id, up, Color(0.12, 0.25, 0.5), hurt); t.position.y = t.stands(); return t
func trailer(id: String) -> Trailer: var t := Trailer.new(); add_child(t); t.setup(null, id, true); t.set_process(false); t.position.y = t.radius + 0.14 - t.hard; return t
func same(k: String, n: Node, was: Dictionary) -> bool:
	var a := solid(n).map(func(s): return s.replace("-0.0,", "0.0,").replace("-0.0)", "0.0)")); var b: Array = was.get(k, []).map(func(s): return s.replace("-0.0,", "0.0,").replace("-0.0)", "0.0)")); a.sort(); b.sort()
	if a != b: print("   now ", a.filter(func(x): return not x in b), "\n   was ", b.filter(func(x): return not x in a))
	return a == b

func run() -> void:
	await get_tree().process_frame; var was: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/looks/solid_before.json")); var bad := []
	for k in OWN: if FileAccess.get_md5("res://trucks/" + k) != OWN[k]: bad.append(k)
	ok("K10, Cherokee, Wrangler and the No-Roll trucks are untouched", bad.is_empty(), str(bad))
	bad = []; var most := 0; var draws := 0
	for k in KINDS:
		var n := Places.make(k); add_child(n); var c := count(n); most = maxi(most, c.tris); draws = maxi(draws, c.draws); print("   %s %d triangles, %d draws" % [k, c.tris, c.draws])
		if not same("place:" + k, n, was): bad.append(k)
		n.free()
	ok("every place is as solid as before", bad.is_empty(), str(bad)); ok("places are cheap to draw", most < 20000 and draws <= 4, "%d triangles, %d draws at most" % [most, draws])
	bad = []; most = 0
	for id in Trailer.TRAILERS:
		if not was.has("trailer:" + id): continue
		var t := trailer(id); var c := count(t); most = maxi(most, c.tris); print("   %s %d triangles, %d draws" % [id, c.tris, c.draws]); if not same("trailer:" + id, t, was): bad.append(id)
		if not t.tail is StandardMaterial3D or not t.find_children("*", "MeshInstance3D", true, false).any(func(x): return x.material_override == t.tail): bad.append(id + " has no brake lamps")
		t.free()
	ok("decks, ramps and walls of all six trailers are where they were", bad.is_empty(), str(bad)); ok("trailers are cheap to draw", most < 40000, "%d triangles at most" % most)
	bad = []; var weak := []
	for id in ["homesteader", "oldmule"]:
		var t := truck(id); var c := count(t); print("   %s %d triangles, %d draws" % [id, c.tris, c.draws]); if not same("truck:" + id, t, was): bad.append(id)
		var plain: int = c.tris; if t.lamps.size() != 3 or t.axles.size() != 2: weak.append(id + " lamps or axles")
		for u in ["armor", "winch", "snorkel", "lights"]: var q := truck(id, {u: 1}); if count(q).tris <= plain: weak.append("%s %s" % [id, u]); q.free()
		var hurt := truck(id, {}, 0.8); if hurt.body_node.get_node("FrontBumper").rotation.z == 0.0 or hurt.body_node.get_node("Shell").scale.x == 1.0 or hurt.body_node.get_node("RearBumper").rotation.z == 0.0: weak.append(id + " dents")
		var high := truck(id, {"lift": 3, "tires": 3}); if high.stands() <= t.stands(): weak.append(id + " lift")
		var lo := t.body_node.get_node("Shell").get_aabb() as AABB; print("   %s from %s to %s" % [id, lo.position.snapped(Vector3.ONE * 0.01), lo.end.snapped(Vector3.ONE * 0.01)])
		var painted := false; for m in count(t).mats: painted = painted or m is StandardMaterial3D and m.albedo_color.b > m.albedo_color.r + 0.05 and m.clearcoat_enabled
		if not painted: weak.append(id + " paint")
		for x in [t, hurt, high]: x.free()
	ok("both trucks are as solid as before", bad.is_empty(), str(bad)); ok("upgrades, dents, lift and paint show on them", weak.is_empty(), str(weak))
	var a := Places.make("crate"); var b := Places.make("crate"); ok("all crates share one mesh", a.get_child(0).mesh == b.get_child(0).mesh); a.free(); b.free()
	var n2 := Places.make("cabin"); add_child(n2); Craft.night(1.0); var l: Array = n2.find_children("*", "OmniLight3D", true, false); var lit: bool = l.size() > 0 and l[0].visible and Craft.mat().get_shader_parameter("glow") > 0.9; Craft.night(0.0); ok("lamps come on at night and go out by day", lit and not l[0].visible); n2.free(); main._daylight()
	var stop: Node3D = JobArt.post("Mill"); ok("a stop still has three drums to put on the ground", stop.get_children().filter(func(d): return d.has_meta("stands")).size() == 3); stop.free()
	bad = []
	for k in JobLibrary.CARGO:      # nothing may stick out of the box that the game loads it as
		var o := JobArt.cargo(JobLibrary.CARGO[k]); var z: Vector3 = JobLibrary.CARGO[k].size; var x: AABB = o.get_child(0).get_aabb(); if x.end.y > z.y + 0.13 or x.position.y < -0.05 or x.size.x > z.x + 0.17 or x.size.z > z.z + 0.12: bad.append("%s %s of %s" % [k, x.size.snapped(Vector3.ONE * 0.01), z])
		o.free()
	ok("cargo keeps its size", bad.is_empty(), str(bad)); print("LOOKS DONE, ", fails, " failed"); get_tree().quit(int(fails > 0))
