class_name Secrets
## Button codes, for fun. Put one in on the pause screen. Each opens something in this save.
## To add one: a line in CODES. A truck with "secret": true in its truck.json stays out of the garage until its code is found.
const CODES := [
	{"keys": ["up", "down", "left", "right", "up", "down", "left", "right", "select", "start"], "trucks": ["k10_no_roll", "yj_no_roll"], "say": "The No-Roll trucks", "more": "They are in the garage, free. Good luck rolling one"}]
const PAD := {JOY_BUTTON_DPAD_UP: "up", JOY_BUTTON_DPAD_DOWN: "down", JOY_BUTTON_DPAD_LEFT: "left", JOY_BUTTON_DPAD_RIGHT: "right", JOY_BUTTON_BACK: "select", JOY_BUTTON_START: "start", JOY_BUTTON_A: "a", JOY_BUTTON_B: "b", JOY_BUTTON_X: "x", JOY_BUTTON_Y: "y", JOY_BUTTON_LEFT_SHOULDER: "l1", JOY_BUTTON_RIGHT_SHOULDER: "r1"}
const KEYS := {KEY_UP: "up", KEY_DOWN: "down", KEY_LEFT: "left", KEY_RIGHT: "right", KEY_BACKSPACE: "select", KEY_ENTER: "start"}
static var _last := []

static func hidden(save: Dictionary, id: String) -> bool:
	return Truck.TRUCKS.has(id) and Truck.TRUCKS[id].get("secret", false) and not save.owned.has(id) and not id in found(save)
static func found(save: Dictionary) -> Array: var f = save.get("secrets", []); return f if f is Array else []
## Every key and button on the pause screen comes past here. True when it finished a code.
static func heard(main: Node, e: InputEvent) -> bool:
	if main.menu.page != "pause" or not main.menu.is_open() or main.state != "play": _last.clear(); return false
	var k := ""
	if e is InputEventJoypadButton and e.pressed: k = PAD.get(e.button_index, "?")
	elif e is InputEventKey and e.pressed and not e.echo: k = KEYS.get(e.physical_keycode, "?")
	if k == "": return false
	_last.append(k); if _last.size() > 24: _last.pop_front()
	for c in CODES:
		if _last.size() < c.keys.size() or _last.slice(-c.keys.size()) != c.keys: continue
		_last.clear(); var f := found(main.save).duplicate()
		for id in c.trucks: if not id in f: f.append(id)
		main.save.secrets = f; main.store(); main.snd.fanfare.play(); main.hud.toast(c.say, c.more, 6.0); return true
	return false
