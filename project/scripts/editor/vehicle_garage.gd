class_name VehicleGarage
## The garage page with the trucks players made, and those from the Workshop.

static func own() -> Array: return Truck.TRUCKS.keys().filter(func(k): return Truck.TRUCKS[k].has("own"))
## One line in the garage that leads there. Not shown while there are none.
static func row(m: Menu, p: Node) -> void:
	var l := own()
	if l.is_empty(): return
	var id: String = m.main.save.truck; var on := id in l; m._btn(p, "Your own and Workshop trucks   %d\n%s" % [l.size(), "Driving the %s now" % Truck.TRUCKS[id].name if on else "Made in the vehicle editor"], func(): show(m)).add_theme_font_size_override("font_size", 16)
static func show(m: Menu) -> void:
	var was := m._open("own_trucks"); m._shade(0.78); var main = m.main; var money := int(main.save.money); var v := m._col(90, 50, 700); m._label(v, "Your own trucks", 44, Color(1, 0.86, 0.6)); m._label(v, "$%d" % money, 28, Color(0.75, 0.9, 0.6)); m._label(v, "Made in the vehicle editor, or from the Steam Workshop.", 18, Color(0.75, 0.85, 0.65))
	var s := ScrollContainer.new(); s.custom_minimum_size = Vector2(700, 560); s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; s.follow_focus = true; v.add_child(s); var l := VBoxContainer.new(); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.add_theme_constant_override("separation", 9); s.add_child(l)
	for k in own():
		var t: Dictionary = Truck.TRUCKS[k]; var mine: bool = main.save.owned.has(k); var now: bool = k == main.save.truck
		m._btn(l, "%s   %s\n%s   %s" % [t.name, "Driving now" if now else "Parked outside" if main.net.haul.parked and main.net.haul.parked.id == k else "Yours" if mine else "$%d" % t.price, "[Workshop]" if t.got else "[Own build]", t.about], func():
			if not mine: main.save.money -= t.price; main.save.owned.append(k)
			main.net.haul.pick(k); main.save.truck = k; main.respawn_truck(true); main.store(); show(m), not now and (mine or money >= t.price)).add_theme_font_size_override("font_size", 18)
	m._btn(v, "Back", m.show_garage).grab_focus(); m._refocus(was)
