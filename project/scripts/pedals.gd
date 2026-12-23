class_name Pedals
## How the controller's triggers become gas and brake. settings.pedals holds the choices, each 0 to 1, and the Trigger feel page in the menu changes them.
## name, what it is called, what it does, smallest, biggest, as it comes
const KNOBS := [
	["soft", "Gentle start", "Higher: the first part of the pull gives less gas", 0.0, 1.0, 0.4],
	["dead", "Ignore the first", "Higher: a light touch does nothing", 0.0, 0.4, 0.05],
	["full", "Full gas at", "Lower: full gas before the trigger is all the way in", 0.5, 1.0, 1.0],
	["most", "Most gas", "Lower: even a full pull gives only this much", 0.3, 1.0, 1.0],
	["build", "Builds up over", "The gas comes in slowly while you hold the trigger", 0.0, 1.0, 0.0]]
const READY := {"Straight": {"soft": 0.0}, "Gentle": {"soft": 0.4}, "Very gentle": {"soft": 0.8}, "On/off triggers": {"soft": 0.2, "build": 0.75}}
const SLOWEST := 2.0      # seconds from nothing to full gas with "build" at 1

static func of(settings: Dictionary, k: String) -> float:
	var d = settings.get("pedals")
	for n in KNOBS:
		if n[0] == k:
			var v = d.get(k, n[5]) if d is Dictionary else n[5]
			return clampf(float(v), n[3], n[4]) if v is float or v is int else n[5]
	return 0.0
static func put(settings: Dictionary, k: String, v: float) -> void:
	if not settings.get("pedals") is Dictionary: settings.pedals = {}
	settings.pedals[k] = v
## From how far the trigger is in, to how much gas is asked for. Both 0 to 1.
static func shape(settings: Dictionary, pull: float) -> float:
	var a := of(settings, "dead"); var x := clampf((pull - a) / maxf(of(settings, "full") - a, 0.05), 0.0, 1.0)
	return pow(x, 1.0 + 2.0 * of(settings, "soft"))
## Lets the gas grow at the chosen pace. Letting go works at once.
static func build(settings: Dictionary, was: float, want: float, dt: float) -> float:
	var t := of(settings, "build") * SLOWEST
	return want if t < 0.02 else minf(want, was + dt / t)
static func words(k: String, v: float) -> String: return ("at once" if v < 0.02 else "%.1f s" % (v * SLOWEST)) if k == "build" else "%d%%" % roundi(v * 100.0)

## The live picture on the Trigger feel page: the curve, and what goes in and what comes out right now.
class Dial extends Control:
	var main: Node; var gas := 0.0; var shots := 0; var smooth := false; var down := false
	func _init() -> void: custom_minimum_size = Vector2(520, 560)
	func _process(dt: float) -> void:
		var p := pull(); gas = Pedals.build(main.settings, gas, Pedals.shape(main.settings, p), dt)
		if p > 0.12 and p < 0.88: smooth = true
		if p > 0.95 and not down: shots += 1
		down = p > 0.95; queue_redraw()
	func pull() -> float: return clampf(Input.get_joy_axis(main.pad, JOY_AXIS_TRIGGER_RIGHT), 0.0, 1.0)
	func _draw() -> void:
		var f := get_theme_default_font(); var cream := Color(0.96, 0.93, 0.85); var gold := Color(1, 0.7, 0.35); var most := Pedals.of(main.settings, "most"); var p := pull()
		draw_string(f, Vector2(0, 22), "Pull the right trigger and watch", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, gold)
		for r in [[0, "Your trigger", p, Color(0.55, 0.75, 0.9)], [1, "Gas", gas * most, Color(0.45, 0.85, 0.4)]]:
			var y: float = 44.0 + r[0] * 52.0; draw_string(f, Vector2(0, y + 25), r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, cream)
			draw_rect(Rect2(135, y, 300, 34), Color(0, 0, 0, 0.55)); draw_rect(Rect2(135, y, 300.0 * r[2], 34), r[3]); draw_string(f, Vector2(448, y + 25), "%d%%" % roundi(r[2] * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, cream)
		var box := Rect2(135, 172, 300, 300); draw_rect(box, Color(0, 0, 0, 0.55))
		for k in [0.25, 0.5, 0.75]: draw_line(box.position + Vector2(300 * k, 0), box.position + Vector2(300 * k, 300), Color(1, 1, 1, 0.1)); draw_line(box.position + Vector2(0, 300 * k), box.position + Vector2(300, 300 * k), Color(1, 1, 1, 0.1))
		var line := PackedVector2Array()
		for k in 61: line.append(box.position + Vector2(300.0 * k / 60.0, 300.0 - 300.0 * most * Pedals.shape(main.settings, k / 60.0)))
		draw_polyline(line, gold, 4.0, true); draw_circle(box.position + Vector2(300.0 * p, 300.0 - 300.0 * gas * most), 9.0, Color(0.45, 0.85, 0.4))
		draw_string(f, Vector2(135, 498), "trigger pulled in  >", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, cream); draw_string(f, Vector2(60, 190), "gas ^", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, cream)
		var say := "No controller found. Plug it in to try." if not main.pad in Input.get_connected_joypads() else "These triggers only send on and off. Pick \"On/off triggers\"." if shots >= 3 and not smooth else ""
		draw_string(f, Vector2(0, 540), say, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.75, 0.85, 0.65))
