class_name SettingsPages
## The pages behind Settings: controls, options, sound with its credits, and trigger feel.
## Keys in three sections: [what, keyboard, controller].
const KEYS := [
	["Driving", "The wheel, the pedals and the gears.", [["Gas", "W", "Right trigger"], ["Brake, then reverse", "S", "Left trigger"], ["Steer", "A / D", "Left stick"], ["Gentle pedal", "Hold Shift", "Half trigger"], ["Handbrake", "Space", "A"], ["2H / 4H / 4L", "T", "Right bumper"], ["Lockers", "L", "Left bumper"], ["Gear up, with a manual gearbox", "Q", "Tap right bumper"], ["Gear down", "Z", "Tap left bumper"]]],
	["On the trail", "Winch, repairs, the map and the rest.", [["Winch: hook, then hold to pull", "F", "X"], ["Let go of the winch", "X", "B"], ["Load, unload, start a trail", "E", "B"], ["Garage, at camp", "Tab", "D-pad left"], ["Map", "M", "Back"], ["Repair", "Hold V", "Hold right stick"], ["Pour fuel", "Hold B", "Hold left stick"], ["Lights", "H", "D-pad up"], ["Flip over, or get towed", "R", "D-pad down"], ["Camera", "C", "Y"], ["Look around", "Mouse", "Right stick"], ["Full screen", "F11", ""], ["Pause", "Esc", "Start"]]],
	["Trailer and second truck", "Hitching, loading and switching trucks.", [["Hitch", "G", "D-pad right"], ["Unhitch", "G", "Hold D-pad right"], ["Ramps", "J", "D-pad right"], ["Straps", "K", "D-pad right"], ["Switch trucks", "N", "Hold D-pad right"]]]]
const TIPS := ["Climbing: use 4L and feather the gas. Spinning wheels grip less.", "Stuck? Stop spinning, hook the winch and pull.", "To load a truck: lower the ramps, drive on slowly in 4L, stop with all four wheels on the deck, strap down.\nFor a second truck: in the garage, leave this one outside and pick another."]
static var part := 0

static func _go(m: Menu, i: int) -> void: if m.page == "help": part = i; m.show_help()
static func controls(m: Menu) -> void:
	if m.page != "help": part = 0
	var a := PausePage._strip(m, "help", "Controls", "The keys and the buttons"); MenuKit.tabs(m, a, KEYS.map(func(k): return [k[0], k[1]]), part, func(i): _go(m, i)); PausePage._gap(a[0], 14); PausePage._add(m, a, "Back", "One page back.", m.back)
	var v := MenuKit.card(m, 860.0); m._label(v, KEYS[part][0], 30, MenuKit.TITLE); var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 30); g.add_theme_constant_override("v_separation", 11); v.add_child(g); var pad: bool = m.main.using_pad
	for r in [["", "Keyboard", "Controller"]] + KEYS[part][2]:
		for i in 3: var l := m._label(g, r[i], 20, MenuKit.AMB if r[0] == "" else MenuKit.SOFT if i == 0 else MenuKit.INK if (i == 2) == pad else MenuKit.DIM); l.custom_minimum_size.x = [360, 170, 220][i]      # what you hold in your hands is the bright one
	PausePage._gap(v, 8); MenuKit.para(m, v, TIPS[part], 18)
	MenuKit.relight(m, a[2], part)
	MenuKit.link(m)
static func options(m: Menu) -> void:
	var main: Node = m.main; var S: Dictionary = main.settings; var a := PausePage._strip(m, "options", "Options", "They count for every save"); var guest: bool = main.net.on and not main.net.hosting
	var fuel := _flip(m, a, "Fuel: %s" % ("on" if main.upkeep.fuel_on() else "off"), "The host of the game chooses this one." if guest else "The tank runs empty, and you fill it at the pump or from a can.", func(): S.fuel = not S.fuel; main.keep_settings(); main.net.set_hour(main.hour)); fuel.disabled = guest
	_flip(m, a, "Gearbox: %s" % ("manual" if S.get("manual") == true else "automatic"), "With manual you change every gear yourself.", func(): S.manual = not S.get("manual") == true)
	_flip(m, a, "Radio calls: %s" % ["off", "on, without the beep", "on"][int(S.radio)], "The radio tells about new objectives.", func(): S.radio = (int(S.radio) + 2) % 3)
	_flip(m, a, "Trail guide: %s" % ("on" if main.signs.guide.on() else "off"), "Shows the way and what comes next on a trail.", func(): S.guide = not main.signs.guide.on())
	_flip(m, a, "Controller rumble: %s" % ("on" if S.rumble else "off"), "Shakes on hits, spinning wheels and rough ground.", func():
		S.rumble = not S.rumble
		if S.rumble and main.using_pad: Input.start_joy_vibration(main.pad, 0.4, 0.4, 0.3))
	PausePage._gap(a[0], 14); PausePage._add(m, a, "Back", "One page back.", m.back); fuel.grab_focus(); m._refocus(a[2]); MenuKit.link(m)
static func _flip(m: Menu, a: Array, text: String, what: String, f: Callable) -> Button: return PausePage._add(m, a, text, what, func(): f.call(); m.main.keep_settings(); m.show_options())

## One slider for each kind of sound. Up and down picks one, left and right moves it.
static func sound(m: Menu) -> void:
	var main: Node = m.main; var a := PausePage._strip(m, "sound", "Sound", "Changes are heard right away"); PausePage._add(m, a, "Reset all", "Every slider back to full.", func(): main.settings.sound = {}; Volume.apply(main.settings); m.show_sound()); PausePage._add(m, a, "Credits", "Who made the sounds.", m.show_credits); PausePage._gap(a[0], 14); PausePage._add(m, a, "Back", "One page back.", m.back)
	var v := MenuKit.card(m, 640.0); var first: HSlider
	for k in Volume.KINDS:
		var s := MenuKit.slider(m, v, k, 0, 100, 5, Volume.of(main.settings, k) * 100.0, func(x): return "%d%%" % x, func(x): Volume.put(main.settings, k, x / 100.0)); s.set_meta("kind", k); MenuKit.tell(s, a[1], "Left and right moves it."); first = first if first else s
	first.grab_focus(); m.holder.tree_exiting.connect(main.keep_settings); MenuKit.link(m)
## Who made the sounds. The engine-sim notice in it must stay with the game.
static func credits(m: Menu) -> void:
	var a := PausePage._strip(m, "credits", "Credits", "Who made the sounds"); var back := PausePage._add(m, a, "Back", "To the sound sliders.", m.back); var v := MenuKit.card(m, MenuKit.WIDEST); var box := ScrollContainer.new(); box.custom_minimum_size.y = 740; box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; box.focus_mode = Control.FOCUS_NONE; v.add_child(box)
	MenuKit.para(m, box, FileAccess.get_file_as_string("res://sfx/CREDITS.md").replace("# ", "").replace("#", ""), 17, MenuKit.INK); back.grab_focus(); MenuKit.link(m)

## How the triggers give gas, with a live picture. Left and right moves the slider that is lit.
static func triggers(m: Menu) -> void:
	var main: Node = m.main; var a := PausePage._strip(m, "triggers", "Trigger feel", "Gas and brake on a controller"); var S: Dictionary = main.settings
	for k in Pedals.READY:
		var on: bool = Pedals.KNOBS.all(func(n): return absf(Pedals.of(S, n[0]) - Pedals.READY[k].get(n[0], n[5])) < 0.01); var b := PausePage._add(m, a, k, {"Straight": "The gas follows the trigger exactly.", "Gentle": "Softer at the start. This is how it comes.", "Very gentle": "Much softer at the start.", "On/off triggers": "For triggers that only click. The gas builds up."}.get(k, ""), func(): S.pedals = Pedals.READY[k].duplicate(); m.show_triggers())
		if on: b.add_theme_color_override("font_color", MenuKit.AMB)
	PausePage._gap(a[0], 14); PausePage._add(m, a, "Back", "One page back.", m.back)
	var v := MenuKit.card(m, 430.0, 48.0, MenuKit.LEFT); m._label(v, "Fine tuning", 30, MenuKit.TITLE)
	for k in Pedals.KNOBS: var s := MenuKit.slider(m, v, k[1], k[3], k[4], 0.05, Pedals.of(S, k[0]), func(x): return Pedals.words(k[0], x), func(x): Pedals.put(S, k[0], x)); MenuKit.tell(s, a[1], k[2] + "."); PausePage._gap(v, 6)
	var dial := Pedals.Dial.new(); dial.main = main; MenuKit.card(m, 566.0, 48.0, 1002.0).add_child(dial); m._buttons()[0].grab_focus(); m._refocus(a[2]); m.holder.tree_exiting.connect(main.keep_settings); MenuKit.link(m)
