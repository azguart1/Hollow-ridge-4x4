class_name VehicleGarage
## The garage page with the trucks players made, and those from the Workshop.

static func own() -> Array: return Truck.TRUCKS.keys().filter(func(k): return Truck.TRUCKS[k].has("own"))
## One line in the garage that leads there. Not shown while there are none.
static func row(m: Menu, p: Node) -> void:
	var l := own()
	if l.is_empty(): return
	var id: String = m.main.save.truck; MenuKit.row(m, p, "Your own and Workshop trucks", "Driving the %s now" % Truck.TRUCKS[id].name if id in l else "Made in the vehicle editor", "%d" % l.size(), MenuKit.INK, func(): show(m))
static func show(m: Menu) -> void:
	var money := int(m.main.save.money); var a := PausePage._strip(m, "own_trucks", "Your own trucks", "From the vehicle editor or the Steam Workshop"); m._label(a[0], "$%d" % money, 30, MenuKit.GREEN); PausePage._gap(a[0], 6); var was: int = a[2]
	var back := PausePage._add(m, a, "Back", "To the garage.", m.show_garage); var v := MenuKit.card(m, 720.0); m._label(v, "Trucks", 30, MenuKit.TITLE); var l := own(); var list := MenuKit.scroll(v, l.size(), 60.0, 700.0)
	for k in l: GaragePage.truck_row(m, list, k, money, m.main.save.truck, show.bind(m), "[Workshop] " if Truck.TRUCKS[k].got else "[Own build] ")
	if was >= 0: m._refocus(was)
	else: back.grab_focus(); MenuKit.enter(m)
	MenuKit.link(m)
