class_name TrailPen
extends Control
## Drawing a trail from the driver's seat, on the big map: P (D-pad left) starts, and the trail follows the truck. P again: finish it, or say what should be built here.
## R (D-pad down) goes back a bit and rubs that part out. What comes out is a line in the drawing (road_plan.gd) like any other, so the drawing screen and Share have it too.
const STEP := 3.0                # metres between two points while driving
const BACK := 25.0               # how far R goes back
const NEAR := 14.0               # an end this close to a road or trail joins it
const LEAST := 25.0              # shorter ones are thrown away
## What can be built at a spot. tools for building trails know these words, so keep them as they are.
const WISHES := ["Rock garden here", "Big rocks to climb here", "Deep mud here", "Logs across here", "Tire pit here", "Water crossing here", "Keep this part easy"]
var main
var ed: RoadEditor
var line := {}                   # the one being driven, {} when none
var _at := Vector2.ZERO
var _kept := 0
var _notes := 0                  # how many notes belong to this one

func begin(m) -> void:
	main = m; ed = main.roads; mouse_filter = MOUSE_FILTER_IGNORE; set_anchors_and_offsets_preset(PRESET_FULL_RECT)
func on() -> bool: return not line.is_empty()
func _here() -> Vector2: var p: Vector3 = main.truck.global_position; return Vector2(p.x, p.z)
func _raw(p: Vector2) -> Array: return [ed.plan.inside(p.x), ed.plan.inside(p.y)]
static func _v(q: Array) -> Vector2: return Vector2(q[0], q[1])

## P: start, or the small page.
func press() -> void:
	if not on(): start()
	else: page()
func start() -> void:
	if on(): return
	_at = _here(); ed.push(); line = {"id": RoadPlan.fresh_id(), "kind": "trail", "name": "", "points": [_raw(_at)]}; _notes = 0; _kept = 0
	var j = _join(_at)
	if j != null: line.points.push_front(_raw(j))
	ed.plan.lines.append(line); main.snd.chime.play()
	main.hud.toast("Drawing a trail", "Just drive it. %s when you are done, %s to go back a bit" % [main.say("P", "D-pad left"), main.say("R", "D-pad down")], 6.0)
## The nearest spot of another road or trail, or null.
func _join(p: Vector2):
	var best := NEAR; var out = null
	for l in ed.plan.lines:
		if is_same(l, line) or l.points.size() < 2: continue
		var c := RoadPlan.curve(l.points)
		for i in c.size() - 1: var q := RoadPlan.near(p, c[i], c[i + 1]); var d := q.distance_to(p); if d < best: best = d; out = q
	return out
func _physics_process(_dt: float) -> void:
	if not on() or main.state != "play" or main.menu.is_open() or main.look.flying: return
	var p := _here(); var d := p.distance_to(_at)
	if d < STEP: return
	if d > 30.0: finish(); return      # towed, or put somewhere else
	_at = p; var a: Array = line.points; var gone := 0.0      # came back to where we were a moment ago: a second try, so the first one goes
	for i in range(a.size() - 1, 0, -1):
		gone += _v(a[i]).distance_to(_v(a[i - 1]))
		if gone > 60.0: break
		if gone > 9.0 and _v(a[i - 1]).distance_to(p) < STEP: a.resize(i); break
	if _v(a[-1]).distance_to(p) > 0.5: a.append(_raw(p))
	ed._changed(line)
	if a.size() - _kept > 15: _kept = a.size(); save_bit()      # a crash loses only the last bit
## Only the trail being driven, in a small file of its own: writing the whole drawing takes long enough to feel while driving.
const BIT := "user://roads_pen.json"
var _writing := -1              # it is written beside the game: some PCs look through every new file first
func save_bit() -> void:
	if _writing >= 0 and not WorkerThreadPool.is_task_completed(_writing): return
	_written(); var s := JSON.stringify({"format": "hollow_ridge_roads", "lines": [line]}); _writing = WorkerThreadPool.add_task(func(): RoadPlan.write(BIT, s))
func _written() -> void: if _writing >= 0: WorkerThreadPool.wait_for_task_completion(_writing); _writing = -1
func _exit_tree() -> void: _written()
static func forget_bit() -> void: if FileAccess.file_exists(BIT): DirAccess.remove_absolute(BIT)
## The game stopped in the middle of a trail: what was driven of it comes back. True when there was one.
static func bring_back(plan: RoadPlan) -> bool:
	if not FileAccess.file_exists(BIT): return false
	var p := RoadPlan.new(plan.world); if not p.take(FileAccess.get_file_as_string(BIT)) or p.lines.is_empty(): forget_bit(); return false
	var l: Dictionary = p.lines[0]; plan.lines = plan.lines.filter(func(o): return o.id != l.id); plan.lines.append(l); return true
## Back along the line, and that part is rubbed out.
func back_up() -> void:
	var a: Array = line.points; var gone := 0.0
	while a.size() > 1 and gone < BACK: gone += _v(a[-1]).distance_to(_v(a[-2])); a.pop_back()
	var p := _v(a[-1]); var d := p - _v(a[-2]) if a.size() > 1 else Vector2.from_angle(-main.truck.global_rotation.y - PI * 0.5); if d.length() < 0.1: d = Vector2(0, -1)
	_at = p; _kept = a.size(); var y: float = main.world.height(p.x, p.y); main.truck.place(Vector3(p.x, y + 1.2, p.y), atan2(-d.x, -d.y), main.world.normal(p.x, p.y)); main.cam_pos = Vector3(p.x, y + 4.0, p.y) + main.truck.global_basis.z * 8.0; ed._changed(line); ed.keep(); main.hud.toast("Back a bit", "That part of the trail is gone. Try another way", 3.0)
func finish() -> void:
	if not on(): return
	var l := line; var p := PackedVector2Array(); var long := 0.0
	for q in l.points: p.append(_v(q))
	for i in range(1, p.size()): long += p[i].distance_to(p[i - 1])
	if long < LEAST: throw(); main.hud.toast("That was too short", "Nothing was kept", 3.0); return
	var j = _join(p[-1]); line = {}
	if j != null and long > 60.0: p.append(j)
	l.points = ed.plan.tidy(p, 0.6); var f: Dictionary = ed.plan.facts(l); var hard := 0      # mostly steeper than a trail should be: then it is a hill climb
	for g in f.g: hard += int(g > RoadPlan.KIND.trail.ok)
	if f.g.size() > 0 and hard > f.g.size() * 0.35: l.kind = "climb"
	ed._changed(l); ed.keep(); _written(); forget_bit(); main.snd.chime.play(); var n := SharePlan.count(ed.plan)
	main.hud.toast("%s kept: %s" % [RoadPlan.KIND[l.kind].long, RoadPlan.metres(f.long)], "Steepest %d°. You have %d now. %s starts the next one" % [roundi(rad_to_deg(atan(f.top))), n, main.say("P", "D-pad left")], 6.0)
func throw() -> void:
	if not on(): return
	var id: String = line.id; line = {}; ed._back_to(ed._took(ed.undo_, 0) if not ed.undo_.is_empty() else ed.plan.state()); ed._drop_node(id); ed.redo_.clear(); _written(); forget_bit()
func wish(s: String) -> void:
	if s.strip_edges() == "": return
	var p := _here(); ed.plan.notes.append({"text": s.strip_edges().left(60), "x": ed.plan.inside(p.x), "z": ed.plan.inside(p.y)}); _notes += 1; ed.keep(); main.hud.toast("Noted", s.strip_edges().left(60), 2.5)

func page() -> void:
	var m: Menu = main.menu; var a := PausePage._strip(m, "pen", "Your trail", "%s so far" % RoadPlan.metres(_long())); a[0].add_theme_constant_override("separation", 3)
	var shut := func(f: Callable) -> Callable: return func(): m.back(); f.call()
	PausePage._add(m, a, "Finish the trail", "Keeps it. It joins a road or trail when one is close.", shut.call(finish)).grab_focus(); PausePage._add(m, a, "Keep drawing", "Back to the wheel.", m.back); PausePage._gap(a[0], 6)
	m._label(a[0], "What should be built where you are?", 18, PausePage.AMB)
	for w in WISHES: PausePage._add(m, a, w.trim_suffix(" here"), "Leaves a note at this spot for when the trail is built.", shut.call(wish.bind(w))).add_theme_font_size_override("font_size", 18)
	var e := LineEdit.new(); e.placeholder_text = "Or write it yourself, then Enter"; e.max_length = 60; e.custom_minimum_size.y = 42; a[0].add_child(e); e.text_submitted.connect(func(s): m.back(); wish(s)); PausePage._gap(a[0], 6)
	PausePage._add(m, a, "Throw this trail away", "Rubs out the whole trail and its notes.", shut.call(throw))
func _long() -> float:
	var s := 0.0
	for i in range(1, line.points.size()): s += _v(line.points[i]).distance_to(_v(line.points[i - 1]))
	return s

# ---------- on the screen
func _process(_dt: float) -> void:
	visible = main.state == "play" and not main.menu.is_open() and not main.look.flying; queue_redraw()
func _draw() -> void:
	var f := ThemeDB.fallback_font; var w := size.x
	if not on():
		if not main.world.bare: return      # while playing the screen has enough on it; the pause menu says how
		var s: String = "%s: draw a trail by driving it" % main.say("P", "D-pad left"); draw_string_outline(f, Vector2(w * 0.5 - 300, 84), s, HORIZONTAL_ALIGNMENT_CENTER, 600, 18, 6, Color(0, 0, 0, 0.6)); draw_string(f, Vector2(w * 0.5 - 300, 84), s, HORIZONTAL_ALIGNMENT_CENTER, 600, 18, Hud.INK); return
	var r := Rect2(w * 0.5 - 200, 62 if main.world.bare else 100, 400, 62); draw_rect(r, Color(0.05, 0.065, 0.055, 0.8)); draw_circle(r.position + Vector2(24, 24), 8, Color(0.92, 0.2, 0.15, 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.005)))
	var up := rad_to_deg(asin(clampf(-main.truck.global_basis.z.y, -1.0, 1.0))); draw_string(f, r.position + Vector2(44, 31), "Drawing: %s" % RoadPlan.metres(_long()), HORIZONTAL_ALIGNMENT_LEFT, 220, 21, Hud.INK)
	draw_string(f, r.position + Vector2(250, 31), "Slope %d°" % roundi(absf(up)), HORIZONTAL_ALIGNMENT_RIGHT, 134, 21, RoadPlan.tint(tan(deg_to_rad(absf(up))), RoadPlan.KIND.trail)); draw_string(f, r.position + Vector2(44, 53), "%s: finish or note     %s: go back a bit" % [main.say("P", "D-pad left"), main.say("R", "D-pad down")], HORIZONTAL_ALIGNMENT_LEFT, 350, 15, Color(Hud.INK, 0.8))
