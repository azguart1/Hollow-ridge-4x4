class_name Soup
extends Node3D
## Draws the soup in thick puddles and the brown water in muddy holes. Where it is and how high it stands is worked out in mud.gd (soups).
## A wheel presses a hollow into it that closes again: the last places where wheels were go to the shader (soup.gdshader), nothing is kept.

const PARTS := 8                # a 2 m square is drawn as 8 x 8 small ones, so a hollow has a shape
const WAKES := 32
const AREA := 64.0              # one mesh for each square this big
var mud: Mud
var mat: ShaderMaterial
var _wakes := PackedVector4Array()      # x, z, seconds since, how strong
var _next := 0
var _any := false
var _last := {}                 # wheel -> where it last left one
static var _shared: ShaderMaterial

static func material() -> ShaderMaterial:
	if _shared == null: _shared = ShaderMaterial.new(); _shared.shader = load("res://shaders/soup.gdshader")
	return _shared
func _ready() -> void:
	mat = material(); _wakes.resize(WAKES); _wakes.fill(Vector4(0, 0, 99, 0)); _show()
func _show() -> void: mat.set_shader_parameter("wakes", _wakes)
func draw() -> void:
	for c in get_children(): c.free()
	if mud.soups.is_empty(): return
	var w := mud.world; var by := {}; mat = material(); mat.set_shader_parameter("heights", w.height_tex); mat.set_shader_parameter("splat", mud.splat_tex); mat.set_shader_parameter("full", mud.full); mat.set_shader_parameter("N", w.half + 1.0); mat.set_shader_parameter("bottoms", Vector3(mud._of1.bottom.y, mud._of2.bottom.y, mud._of1.bottom.z))
	if mud.get("green") != null: mat.set_shader_parameter("green", float(mud.get("green")))      # big maps keep the mud in a picture of its own
	for k in mud.soups: by.get_or_add(Vector2i(floori((k.x * World.S - w.half) / AREA), floori((k.y * World.S - w.half) / AREA)), []).append(k)
	for a in by:
		var v := PackedVector3Array(); var col := PackedColorArray(); var ix := PackedInt32Array(); var org := Vector3((a.x + 0.5) * AREA, 0, (a.y + 0.5) * AREA); var n := PARTS + 1
		for k: Vector2i in by[a]:
			var c := Vector2(k) * World.S - Vector2.ONE * w.half; var q0 := v.size(); var o := []
			for u in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i.ONE]: var p: int = mud.points.get(k + u, 0); o.append(Color(float(p == 3 or p == 4), float(p == 4), float(p == 5)))
			for z in n:
				for x in n: var fx := x / float(PARTS); var fz := z / float(PARTS); v.append(Vector3(c.x + fx * World.S, mud.soups[k], c.y + fz * World.S) - org); col.append(o[0].lerp(o[1], fx).lerp(o[2].lerp(o[3], fx), fz))
			for z in PARTS:
				for x in PARTS: var i := q0 + z * n + x; ix.append_array([i, i + 1, i + n, i + 1, i + n + 1, i + n])
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var i := MeshInstance3D.new(); i.mesh = m; i.material_override = mat; i.position = org; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.visibility_range_end = 320.0; add_child(i)
## A wheel stands in the soup here. wet_fx.gd calls it for every truck and trailer in sight.
func dip(key, at: Vector3, strong: float) -> void:
	var was = _last.get(key); var i: int = was[1] if was != null else -1
	if was != null and Vector2(was[0].x - at.x, was[0].z - at.z).length() < 0.32 and i >= 0 and _last[key][2] == _wakes[i].w: _wakes[i].z = 0.0; _any = true; return      # it stands still: the hollow stays open
	_wakes[_next] = Vector4(at.x, at.z, 0.0, clampf(strong, 0.1, 1.0)); _last[key] = [at, _next, _wakes[_next].w]; _next = (_next + 1) % WAKES; _any = true
	if _last.size() > 80: _last.clear()
func _process(dt: float) -> void:
	if not _any: return
	_any = false
	for i in WAKES: _wakes[i].z += dt; _any = _any or _wakes[i].z < 8.0
	_show()
