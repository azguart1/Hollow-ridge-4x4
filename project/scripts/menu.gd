class_name Menu
extends Control
## Title, pause, garage and map screens.
var main
var page := ""
var holder: Control
var map_rect: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
	var th := Theme.new(); th.default_font_size = 20
	for s in [["normal", Color(0.13, 0.16, 0.14, 0.94)], ["hover", Color(0.55, 0.33, 0.1)], ["pressed", Color(0.4, 0.24, 0.08)], ["focus", Color(0.55, 0.33, 0.1)], ["disabled", Color(0.1, 0.12, 0.11, 0.7)]]:
		var b := StyleBoxFlat.new(); b.bg_color = s[1]; b.set_corner_radius_all(5); b.set_content_margin_all(11); b.content_margin_left = 18; b.content_margin_right = 18; th.set_stylebox(s[0], "Button", b)
	th.set_color("font_color", "Button", Color(0.96, 0.93, 0.85)); th.set_color("font_disabled_color", "Button", Color(0.6, 0.6, 0.55)); th.set_color("font_color", "Label", Color(0.96, 0.93, 0.85))
	theme = th
	var a := InputEventJoypadButton.new(); a.button_index = JOY_BUTTON_A; a.device = -1; InputMap.action_add_event("ui_accept", a)      # Godot leaves this out
	pad_mode()
func is_open() -> bool: return page != ""
## On a controller the mouse pointer hides, and only the focused button lights up.
func pad_mode() -> void:
	theme.set_stylebox("hover", "Button", theme.get_stylebox("normal" if main.using_pad else "focus", "Button"))
	if is_open(): Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if main.using_pad else Input.MOUSE_MODE_VISIBLE
	if main.using_pad and holder and get_viewport().gui_get_focus_owner() == null and _buttons().size() > 0: _buttons()[-1].grab_focus()
func pad_button(b: JoyButton) -> void:
	if page == "vehicles" and b != JOY_BUTTON_B: main.vehedit.pad(b); return      # vehicle editor
	if b == JOY_BUTTON_B or b == JOY_BUTTON_START or (b == JOY_BUTTON_BACK and page == "map"): back()
	elif page == "map" and b == JOY_BUTTON_A: map_rect.mark(map_rect.aim)
	elif page == "map" and b == JOY_BUTTON_X: map_rect.clear()
func _buttons() -> Array: return holder.find_children("*", "Button", true, false)
## Buying something redraws the page: stay on the same button.
func _refocus(i: int) -> void:
	if i >= 0 and i < _buttons().size(): _buttons()[i].grab_focus()
func _open(p: String) -> int:
	var was := _buttons().find(get_viewport().gui_get_focus_owner()) if p == page and holder else -1
	page = p
	if holder: holder.queue_free()
	holder = Control.new(); holder.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(holder); get_tree().paused = p != "title" and not main.net.on; pad_mode()
	Input.stop_joy_vibration(main.pad)
	return was
func back() -> void:
	if page == "title": return
	if PacksPage.back(self): return      # map packs
	if page == "credits": show_sound(); return
	if page == "vehicles": main.vehedit.back(); return      # vehicle editor
	if page == "own_trucks": show_garage(); return
	if page in ["help", "options", "sound", "triggers"]: PausePage.settings(self); return
	if page in ["settings", "tools"] and main.state == "title": show_title(); return
	if page in ["log", "settings", "tools"]: show_pause(); return
	if page == "trailers": show_garage(); return
	if page == "dev" and _dev_from == "tools": PausePage.tools(self); return
	if page == "map" and map_rect.jumping: DevTools.show(self); return
	if page == "saves" or page == "together" or page == "big":
		if page == "together": _keep_fields()
		if main.state == "title": show_title()
		else: show_pause()
		return
	shut()
## Straight back to driving, from any page.
func shut() -> void: page = ""; holder.queue_free(); holder = null; get_tree().paused = false; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _shade(a: float) -> void:
	var c := ColorRect.new(); c.color = Color(0.03, 0.045, 0.04, a); c.set_anchors_and_offsets_preset(PRESET_FULL_RECT); holder.add_child(c)
func _label(p: Node, s: String, sz := 20, c := Color(0.96, 0.93, 0.85)) -> Label:
	var l := Label.new(); l.text = s; l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", c); p.add_child(l); return l
func _btn(p: Node, s: String, f: Callable, on := true) -> Button:
	var b := Button.new(); b.text = s; b.disabled = not on; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.pressed.connect(func(): main.snd.click.play(); f.call()); p.add_child(b); return b
func _col(x: float, y: float, w: float) -> VBoxContainer:
	var v := VBoxContainer.new(); v.position = Vector2(x, y); v.custom_minimum_size.x = w; v.add_theme_constant_override("separation", 9); holder.add_child(v); return v

func show_title() -> void: TitlePage.show(self)      # title_page.gd
func _go() -> void:
	page = ""
	if holder: holder.queue_free(); holder = null
	main.play()
	if main.world.flat: main.hud.toast("The proving ground", "F9: pick a truck or a row    1 2 3: truck    4: built or stock    5: see-through body    R: start the row again", 9.0)
	elif main.world.bare: main.hud.toast("The big map", "Your test truck: the K10 with every upgrade. %s: draw a trail by driving it    Tab: fly and draw" % main.say("P", "D-pad left"), 7.0)
	elif main.world.big and main.save.found.is_empty(): main.hud.toast("The big map", "Everything is further apart here. The map (%s) shows the roads and what is going on" % main.say("M", "Back"), 7.0)
	elif main.save.trails.is_empty() and not main.world.big: main.hud.toast("Welcome to Hollow Ridge", "Go anywhere. The map (%s) shows what is going on and what it pays" % main.say("M", "Back"), 7.0)
func _play_slot(n: int) -> void:
	main.open_slot(n); _go()
func show_saves() -> void: SavesPage.show(self)      # saves_page.gd
func show_help() -> void: SettingsPages.controls(self)      # settings_pages.gd
func show_options() -> void: SettingsPages.options(self)
func show_sound() -> void: SettingsPages.sound(self)
func show_triggers() -> void: SettingsPages.triggers(self)
func show_credits() -> void: SettingsPages.credits(self)
## Opens a page on GitHub with the facts filled in. The player writes the rest and sends it. Nothing about the computer or its owner goes along.
func report() -> void: OS.shell_open(report_link())
func report_link() -> String:
	var p: Vector3 = main.truck.global_position; var g: int = main.signs.guide.cur; var on: String = main.signs.trails[g].name if g >= 0 and main.state != "title" else "no trail"
	var facts := "What went wrong?\n\n\nWhat were you doing just before?\n\n\n---\nVersion %s\nTruck: %s, damage %d%%\nPlace: %d, %d on %s\nTogether: %s\nMap packs: %d" % [ProjectSettings.get_setting("application/config/version"), main.truck.spec.name if not main.truck.spec.has("own") else "own build", roundi(main.truck.damage * 100), roundi(p.x), roundi(p.z), on, "yes, %d players" % main.net.players.size() if main.net.on else "no", main.world.data.get("packs", []).size()]
	return "https://github.com/azguart1/Hollow-ridge-4x4/issues/new?title=%s&body=%s" % ["Problem: ".uri_encode(), facts.uri_encode()]
func show_pause() -> void: PausePage.show(self)      # pause_page.gd
var log_page := 0
var _dev_from := ""             # the page the dev tools were opened from, or "" while driving
func show_dev() -> void:
	if not page in ["dev", "map"]: _dev_from = page
	DevTools.show(self)
func show_big() -> void: TitlePage.big(self)
func show_maps() -> void: PacksPage.show(self)      # editor/packs_page.gd
func show_log() -> void: Logbook.show(self)
func _about(s: String) -> String:
	return s.replace("Press L", "Press " + main.say("L", "Left bumper")).replace("Hold F", "Hold " + main.say("F", "X")).replace("Press H", "Press " + main.say("H", "D-pad up"))
var _shop_said := ""
func show_garage() -> void: GaragePage.show(self)      # garage_page.gd
func show_trailers() -> void: TrailersPage.show(self)      # trailers_page.gd
## Hosting, joining and the list of players.
var name_box: LineEdit
var address_box: LineEdit
func _field(p: Node, title: String, value: String, hint: String, most: int) -> LineEdit:
	_label(p, title, 20, Color(1, 0.7, 0.35)); var e := LineEdit.new(); e.text = value; e.placeholder_text = hint; e.max_length = most; e.custom_minimum_size = Vector2(0, 46); p.add_child(e); MenuKit.box(e); return e
func _keep_fields() -> void:
	if is_instance_valid(name_box):
		var nm := name_box.text.strip_edges(); main.settings.name = nm if nm != "" else "Driver"; main.settings.address = address_box.text.strip_edges(); main.keep_settings()
func show_together() -> void: TogetherPage.show(self)      # together_page.gd
## Everything that happened, for a friend to read.
func _copy_btn(p: Node) -> void:
	var b := _btn(p, "Copy report", func(): DisplayServer.clipboard_set(main.net.report.text())); b.pressed.connect(func(): b.text = "Copied. Paste it in a message")
func _host() -> void:
	_keep_fields()
	if main.net.host(): joined()
	else: show_together()
func _home_address() -> String:
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10."): return a
	return "this PC's local address"
func net_changed() -> void:
	if page == "together":
		if not main.net.on: _keep_fields()
		show_together()
	elif page == "title" and main.state == "title": show_title()
	elif is_open() and page != "title": get_tree().paused = not main.net.on
## We are in: straight to driving.
func joined() -> void:
	name_box = null
	if is_open(): _go()
func show_map() -> void:
	_open("map"); _shade(0.86); map_rect = MapView.new(); map_rect.main = main; map_rect.set_anchors_and_offsets_preset(PRESET_FULL_RECT); holder.add_child(map_rect)
