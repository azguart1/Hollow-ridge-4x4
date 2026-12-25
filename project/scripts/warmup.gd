class_name Warmup
extends CanvasLayer
## The graphics card has to prepare every kind of material the first time it is drawn, and the game stands still while it does. So all of them are drawn once here, tiny, in front of the
## title camera and behind a loading screen: everything on the map, every truck, trailer, load and objective, in daylight and with lamps. The driver keeps the result, so it is only slow the first time.

const PER_FRAME := 4
var main
var done := 0
var total := 1
var finished := false
var _bar: ColorRect
var _text: Label
var _stage: Node3D
static var _seen := {}
static var kept := []           # materials drawn here stay in memory: when the last one of a kind goes, the card forgets it
var _show := []                 # what to draw: small nodes, not in the tree yet

func _ready() -> void:
	layer = 50; process_mode = Node.PROCESS_MODE_ALWAYS
	var back := ColorRect.new(); back.color = Color(0.09, 0.12, 0.1); back.set_anchors_preset(Control.PRESET_FULL_RECT); back.mouse_filter = Control.MOUSE_FILTER_STOP; add_child(back)
	_text = Label.new(); _text.text = "Getting the truck ready"; _text.add_theme_font_size_override("font_size", 30); _text.add_theme_color_override("font_color", Color(0.93, 0.9, 0.84)); _text.set_anchors_preset(Control.PRESET_CENTER); _text.position = Vector2(-300, -60); _text.custom_minimum_size.x = 600; _text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; back.add_child(_text)
	var rail := ColorRect.new(); rail.color = Color(0.2, 0.25, 0.21); rail.set_anchors_preset(Control.PRESET_CENTER); rail.position = Vector2(-200, 0); rail.size = Vector2(400, 8); back.add_child(rail)
	var ink := Ink.new(); ink.position = Vector2(8, 8); back.add_child(ink)
	_bar = ColorRect.new(); _bar.color = Color(0.91, 0.55, 0.14); _bar.size = Vector2(0, 8); rail.add_child(_bar)

func run() -> void:
	main.menu.process_mode = Node.PROCESS_MODE_DISABLED; await get_tree().process_frame; await get_tree().process_frame
	_stage = Node3D.new(); _stage.process_mode = Node.PROCESS_MODE_DISABLED; main.add_child(_stage)
	_gather(main); await get_tree().process_frame
	for make in _extras():      # things that are not on the map yet
		var n = make.call()
		if n is Node: _gather(n); n.free()
		await get_tree().process_frame
	print("Warmup: %d kinds of material" % _show.size())
	# high above the map, where no other lamp reaches and nothing else has to be drawn
	var eye := Camera3D.new(); eye.near = 0.12; eye.far = 400.0; main.add_child(eye); eye.global_position = Vector3(0, 900, 0); eye.make_current()
	total = maxi(1, _show.size() * 4); var lamps := _lamps()
	# four rounds: daylight, headlights, a lamp or a fire, and both, because lit and unlit are different work for the card
	for lit in 4:
		lamps[0].visible = lit & 1 != 0; lamps[1].visible = lit & 2 != 0
		for k in range(0, _show.size(), PER_FRAME):
			var now := _show.slice(k, k + PER_FRAME)
			for i in now.size(): _stage.add_child(now[i])
			for q in 2:      # twice: once arriving, once for the shadow
				_stage.global_transform = eye.global_transform * Transform3D(Basis(), Vector3(0, 0, -3.0))
				for i in now.size(): now[i].position = Vector3((i - 1.5) * 0.5, 0, 0)
				await get_tree().process_frame
			for n in now: _stage.remove_child(n)
			done += now.size(); _bar.size.x = 400.0 * done / total
	for n in _show: n.free()
	_show.clear(); _stage.queue_free(); main.cam.make_current(); eye.queue_free()
	# and the real thing, with headlights and in the rain
	for q in 3:
		main.truck.lights_on = q > 0; main.world.weather.rain(float(q == 2), true)
		for k in 4: await get_tree().process_frame
	main.truck.lights_on = false; main.world.weather.rain(0.0, true); main.menu.process_mode = Node.PROCESS_MODE_INHERIT; finished = true; main.menu.pad_mode(); queue_free()

func _lamps() -> Array:
	var s := SpotLight3D.new(); s.spot_range = 12; s.position = Vector3(0, 0, 3); var o := OmniLight3D.new(); o.omni_range = 12; o.position = Vector3(0, 1, 2); _stage.add_child(s); _stage.add_child(o); return [s, o]

## One small copy of everything under n that looks different to the graphics card.
func _gather(n: Node) -> void:
	if n == _stage or n == self: return
	if n is GeometryInstance3D: _keep(n)
	for c in n.get_children(): _gather(c)
func _keep(g: GeometryInstance3D) -> void:
	if g is Label3D and _seen.has("label %s %s" % [g.no_depth_test, g.billboard]): return
	if not (g is Label3D or g is MeshInstance3D or g is MultiMeshInstance3D or g is CPUParticles3D): return
	if g is Label3D: _seen["label %s %s" % [g.no_depth_test, g.billboard]] = true; var l := Label3D.new(); l.text = "A"; l.billboard = g.billboard; l.no_depth_test = g.no_depth_test; l.fixed_size = g.fixed_size; l.pixel_size = g.pixel_size; l.outline_size = g.outline_size; l.shaded = g.shaded; l.double_sided = g.double_sided; _show.append(l); return
	var mesh: Mesh = g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else g.mesh if not g is MultiMeshInstance3D else null
	if mesh == null: return
	for i in mesh.get_surface_count():
		var m: Material = g.material_override if g.material_override else (g.get_surface_override_material(i) if g is MeshInstance3D and g.get_surface_override_material(i) else mesh.surface_get_material(i))
		for layer_ in [m, g.material_overlay]:
			if layer_ == null: continue
			var key := "%s %s %s" % [look(layer_), g.get_class(), g.cast_shadow]
			if _seen.has(key): continue
			_seen[key] = true; kept.append(layer_); var box := BoxMesh.new(); box.size = Vector3.ONE * 0.2; var out: GeometryInstance3D
			if g is MultiMeshInstance3D:
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = g.multimesh.use_colors; mm.use_custom_data = g.multimesh.use_custom_data; mm.mesh = box; mm.instance_count = 1; mm.set_instance_transform(0, Transform3D()); out = MultiMeshInstance3D.new(); out.multimesh = mm
			elif g is CPUParticles3D: out = CPUParticles3D.new(); out.mesh = box; out.amount = 4; out.preprocess = 0.5; out.process_mode = Node.PROCESS_MODE_ALWAYS
			else: out = MeshInstance3D.new(); out.mesh = box
			out.material_override = layer_; out.cast_shadow = g.cast_shadow; _show.append(out)
## What makes one material different work from another. Colours and pictures do not, switches do.
static func look(m: Material) -> String:
	if m is ShaderMaterial: return m.shader.resource_path if m.shader and m.shader.resource_path != "" else str(m.shader)
	if m is BaseMaterial3D:
		var s := ""
		for p in m.get_property_list():
			var v = m.get(p.name)
			if p.usage & PROPERTY_USAGE_STORAGE == 0 or p.name.begins_with("resource"): continue
			if v is bool or v is int and p.type == TYPE_INT and p.hint == PROPERTY_HINT_ENUM: s += "%s," % int(v)
			elif p.type == TYPE_OBJECT: s += "%s," % int(v != null)
		return s
	return "none"

func _extras() -> Array:
	var out := []
	for id in Truck.TRUCKS:
		for level in [0, 9]: out.append(func():
			var up := {}
			for k in Truck.UPGRADES: up[k] = mini(level, Truck.UPGRADES[k].costs.size())
			var t := Truck.new(); t.freeze = true; t.collision_layer = 0; t.collision_mask = 0; _stage.add_child(t); t.setup(main, id, up, Color.WHITE, 0.6 if level else 0.0); _stage.remove_child(t); return t)
	for id in Trailer.TRAILERS: out.append(func(): return _trailer(id))
	for id in JobLibrary.CARGO: out.append(func(): return JobArt.cargo(JobLibrary.CARGO[id]))
	var at: Vector3 = main.truck.global_position
	out.append_array([func(): return JobArt.beacon(), func(): return JobArt.ring(main.world, at, Color.ORANGE), func(): return JobArt.flag(Color.ORANGE, 2.0), func(): return JobArt.post("A"), func(): return JobArt.pallet(), func(): return JobArt.camera_post(Color.ORANGE),
		func(): return JobArt.ribbon(Color.ORANGE), func(): return JobArt.trunk(3.0, 0.3), func(): return JobArt.mud(main.world, at, 0.0), func(): return JobArt.rack(Vector2.ONE), func(): return JobArt.sacks()])
	out.append(func():      # packs of others in the map editor are tinted
		var n := Node3D.new(); var a := MeshInstance3D.new(); a.mesh = BoxMesh.new(); a.material_override = RockModel.mat(); a.material_overlay = MapLayer.tint(); n.add_child(a); var b := MultiMeshInstance3D.new(); b.multimesh = MultiMesh.new(); b.multimesh.transform_format = MultiMesh.TRANSFORM_3D; b.multimesh.mesh = BoxMesh.new(); b.material_override = RockModel.mat(); b.material_overlay = MapLayer.tint(); n.add_child(b); var c := MeshInstance3D.new(); c.mesh = BoxMesh.new(); c.material_override = main.world.tree_mat; n.add_child(c); return n)
	out.append(func(): var i := MeshInstance3D.new(); i.mesh = BoxMesh.new(); i.material_override = Truck.glass(); return i)      # the see-through body
	out.append(func(): return MapProps.sample())      # buildings of map packs
	if not (main.world.plants.trees + main.world.plants.bushes).is_empty(): out.append(func(): return Plants.samples(main.world))
	out.append(func(): return VehicleGlb.samples()); out.append(func(): return VehicleShare.sample(_stage, main))      # what the vehicle editor can bring in later
	out.append(func(): var l := Label3D.new(); l.text = "A"; l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.no_depth_test = true; l.fixed_size = true; l.pixel_size = 0.0011; l.outline_size = 10; return l)      # the name over a friend's truck
	for k in ["clods", "chunks", "slop", "spray", "drips", "steam", "dust"]: out.append(func(): return WetFx._particles(k))
	if main.world.data.trails.size() > 0: out.append(func(): return PlankSign.build({"planks": [{"text": "A", "arrow": "both", "tag": str(main.world.data.trails[0].name)}]}, main.signs))      # typed signs of map packs
	for s in ["foam", "bow", "dirt", "rain", "bits", "mud", "water", "tire", "stone", "log", "crag", "timber", "bare", "leaf", "sign", "murk", "soup", "road_line", "road_line_hidden", "craft", "clouds", "plants", "tree", "leafpack"]: out.append(func():
		var i := MeshInstance3D.new(); i.mesh = BoxMesh.new(); var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % s); i.material_override = m; return i)
	return out
func _trailer(id: String) -> Node:
	var t := Trailer.new(); t.freeze = true; t.collision_layer = 0; t.collision_mask = 0; _stage.add_child(t); t.setup(main, id, true); _stage.remove_child(t); return t

## The dashboard's kinds of lines and shapes, drawn once in a corner.
class Ink extends Control:
	func _process(_dt: float) -> void: queue_redraw()
	func _draw() -> void:
		var c := Color(0.1, 0.13, 0.11); var f := ThemeDB.fallback_font; draw_rect(Rect2(0, 0, 4, 4), c); draw_rect(Rect2(0, 0, 4, 4), c, false, 1.0); draw_circle(Vector2(8, 2), 2, c); draw_arc(Vector2(14, 2), 2, 0, 5, 12, c, 1.0, true); draw_line(Vector2(18, 0), Vector2(22, 4), c, 1.0, true); draw_line(Vector2(18, 4), Vector2(22, 0), c)
		draw_polyline(PackedVector2Array([Vector2(24, 0), Vector2(28, 4), Vector2(30, 0)]), c, 1.5, true); draw_colored_polygon(PackedVector2Array([Vector2(32, 0), Vector2(36, 0), Vector2(34, 4)]), c); draw_string_outline(f, Vector2(38, 6), "A", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, 2, c); draw_string(f, Vector2(38, 6), "A", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, c); draw_texture_rect(load("res://data/map.png"), Rect2(50, 0, 1, 1), false)
