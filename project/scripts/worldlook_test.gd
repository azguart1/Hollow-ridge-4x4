class_name WorldLookTest
extends Node
## Checks for how the world looks: -- --worldlook   and on the big map: -- --worldlook=big. Pictures are in world_pics.gd.
var main
var bot: TestDriver
var bad := 0
func ok(nm: String, good: bool, note := "") -> void:
	if not good: bad += 1
	print("CHECK %s %s  %s" % ["ok  " if good else "FAIL", nm, note])
func tris(m: Mesh) -> int: return m.surface_get_array_len(0) / 3
func run() -> void:
	main.menu._go(); bot.active = true; for k in 5: await get_tree().process_frame
	var w: World = main.world; var plants: Undergrowth = w.get_node("Undergrowth")
	# trees
	var counts: Array = w._tree_looks.map(func(l): return l.map(tris)); ok("no tree is heavy to draw", counts.all(func(l): return l.max() <= 420), str(counts))
	if w is BigWorld:
		var a: Array = w.trees_in(-1900.0, -520.0, 128.0); ok("the woods stand where they stood", a.size() > 50 and hash(a) == hash(w.trees_in(-1900.0, -520.0, 128.0)), "%d trees" % a.size())
	else:
		var solid := 0; var drawn := 0
		for c in w.tree_nodes: for n in w.tree_nodes[c]:
			if n is StaticBody3D: solid += n.get_shape_owners().size()
			elif n.visibility_range_end < 300.0: drawn += n.multimesh.instance_count
		var raw: PackedFloat32Array = main.obstacles.thin(FileAccess.get_file_as_bytes("res://data/trees.bin").to_float32_array(), 5); ok("every tree is drawn once and solid once, where it stood", solid == raw.size() / 5 and drawn == solid and w.trees == raw, "%d trees" % solid)
	# plants
	ok("nothing in the undergrowth is solid", plants.find_children("*", "CollisionObject3D", true, false).is_empty() and plants.get_child_count() == Undergrowth.RINGS.size(), "%d draw calls, %d triangles" % [plants.get_child_count(), plants.get_children().reduce(func(s, n): return s + n.multimesh.instance_count * tris(n.multimesh.mesh), 0)])
	w.mud.depth_view = true; plants._process(0.0); var hid := not plants.visible; w.mud.depth_view = false; plants._process(0.0); ok("they are gone while the mud depth is shown", hid and plants.visible)
	# light: smooth over the whole day, and never glaring
	var last := []; var jump := 0.0; var top := 0.0; var low := 9.0; main.set_process(false)
	for k in 24 * 60:
		main.hour = k / 60.0; main._daylight(); w.weather.dim(main.sun, main.sky, main.env); var now := [main.sun.light_energy, main.env.ambient_light_energy, main.sky.sky_horizon_color.get_luminance(), main.env.fog_light_color.get_luminance()]
		if k > 0: for i in 4: jump = maxf(jump, absf(now[i] - last[i]))
		last = now; top = maxf(top, maxf(now[2], (main.day._said.lit as Color).get_luminance())); low = minf(low, now[1])
	ok("the light changes smoothly all day", jump < 0.06, "at most %.3f in a minute" % jump); ok("the sky is never glaring white, and the night never black", top < 0.9 and low > 0.5, "%.2f, %.2f" % [top, low])
	w.weather.rain(1.0, true); main.hour = 12.0; main._daylight(); w.weather.dim(main.sun, main.sky, main.env); ok("rain clouds cover the sky", main.sky.cover > 0.8 and main.day._said.cover > 0.8); w.weather.rain(0.0, true); main._daylight(); w.weather.dim(main.sun, main.sky, main.env); ok("and go away again", main.sky.cover == 0.0 and main.day._said.cover == 0.0)
	await get_tree().process_frame; await get_tree().process_frame; var sent: Dictionary = main.sky._sent; main.hour += 0.0004; main._daylight(); await get_tree().process_frame; ok("the sky is only drawn again when it changed", is_same(main.sky.get_shader_parameter("sky_top_color"), sent.sky_top_color) or main.sky.get_shader_parameter("sky_top_color") == sent.sky_top_color)
	main.set_process(true)
	# pictures and warmup
	var plain := []
	for t in ["turf", "soil", "crag", "litter", "gravel", "noise", "ripple", "snow", "mud"]: if not (load("res://tex/%s.png" % t) as Texture2D).get_image().has_mipmaps(): plain.append(t)
	ok("ground pictures are smooth far away", plain.is_empty(), str(plain))
	var warm := Warmup.new(); warm.main = main; warm._gather(main); var missing := []
	for s in ["tree", "leaf", "plants", "clouds", "ground_big" if w is BigWorld else "ground", "water_big" if w is BigWorld else "water", "bits"]: if not warm._seen.keys().any(func(k): return str(k).begins_with("res://shaders/%s.gdshader" % s)): missing.append(s)
	ok("every new material is prepared at the start", missing.is_empty(), str(missing)); for n in warm._show: n.free()
	warm.free(); print("WORLD LOOK TEST DONE %d bad" % bad); get_tree().quit(1 if bad else 0)
