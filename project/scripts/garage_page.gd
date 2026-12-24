class_name GaragePage
## The garage: sections on the left, the truck in the middle, one card on the right. The trailers have a page of their own.
const WIDE := 600.0
const PARTS := [["Upgrades", "Parts for the truck you drive now."], ["Trucks", "Drive another one, or buy it."], ["Paint", "Free, as often as you like."], ["Repair and supplies", "Fix it, fill it up, and pack for the trail."]]
static var part := 0           # the section that shows
static var tips := 0           # the same on the page with the trailers

static func _go(m: Menu, i: int) -> void: if m.page == "garage": part = i; m.show_garage()
static func _again(m: Menu) -> void: m.main.store(); m.show_garage()
static func show(m: Menu) -> void:
	if not m.page in ["garage", "trailers", "own_trucks"]: part = 0
	var main: Node = m.main; var id: String = main.save.truck
	var a := PausePage._strip(m, "garage", "Garage", Truck.TRUCKS[id].name); m._label(a[0], "$%d" % int(main.save.money), 30, MenuKit.GREEN); PausePage._gap(a[0], 6); var was: int = a[2]
	MenuKit.tabs(m, a, PARTS, part, func(i): _go(m, i))
	var haul: Haul = main.net.haul; PausePage._add(m, a, "Trailers", "%d of %d are yours.%s" % [haul.owned().size(), Trailer.TRAILERS.size(), " %s is outside." % haul.mine.spec.name if haul.mine else ""], m.show_trailers); PausePage._gap(a[0], 14)
	if not main.net.on or main.net.hosting: PausePage._add(m, a, "Rest until morning", "Skips to half past seven in the morning, and goes back to driving.", func(): main.net.set_hour(7.5); main.store(); m.back())
	PausePage._add(m, a, "Back to driving", "Closes the garage.", m.back)
	var v := MenuKit.card(m, WIDE); m._label(v, PARTS[part][0], 30, MenuKit.TITLE)
	match part:
		0: _upgrades(m, v, id)
		1: _trucks(m, v, id)
		2: _paint(m, v, id)
		3: _supplies(m, v)
	MenuKit.relight(m, was, part)
	MenuKit.link(m)

# ---------- upgrades
static func _upgrades(m: Menu, v: Node, id: String) -> void:
	var main: Node = m.main; var money := int(main.save.money); var list := VBoxContainer.new(); list.add_theme_constant_override("separation", 10); v.add_child(list); var foot := MenuKit.foot(m, v, m._shop_said if m._shop_said != "" else "What you buy stays yours. Taking a part off and putting it back is free.", 3); m._shop_said = ""
	for k in Truck.UPGRADES:
		var u: Dictionary = Truck.UPGRADES[k]; var lv := Shop.on(main.save, id, k); var q := Shop.next(main.save, id, k); var one: bool = u.costs.size() == 1; var about: String = "%s. %s. " % [u.name, m._about(u.about)]
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); list.add_child(h); var nm := m._label(h, u.name, 20, MenuKit.INK if lv > 0 else Color(0.8, 0.78, 0.7)); nm.custom_minimum_size.x = 188
		var low: bool = lv <= Shop.comes(id, k)
		var less := _step(m, h, k, "−", not low, func(): m._shop_said = Shop.down(main.save, id, k); main.respawn_truck(true); _again(m)); MenuKit.tell(less, foot, about + ("Takes it off, for free. You can put it back." if not low else "It comes with this truck." if lv > 0 else "Not on the truck."))
		MenuKit.pips(h, lv, u.costs.size()); var can: bool = q.state in ["free", "buy"] and money >= q.cost
		var more := _step(m, h, k, "+", can, func(): Shop.up(main.save, id, k); main.respawn_truck(true); _again(m))
		MenuKit.tell(more, foot, about + {"full": "It is on the truck." if one else "This is the best one.", "locked": "The next one needs %s first." % str(q.get("need", "")).to_lower(), "free": "It is yours already, putting it on is free.", "buy": "$%d for %s." % [q.cost, "it" if one else "the next one"] if can else "You need $%d more." % (q.cost - money)}[q.state])
		var s := m._label(h, {"full": "On" if one else "Full", "locked": "Needs lift %s" % str(q.get("need", "")).get_slice(" ", 2), "free": "Yours, free", "buy": "$%d" % q.cost}[q.state], 19, {"full": MenuKit.AMB, "locked": MenuKit.DIM, "free": MenuKit.GREEN, "buy": MenuKit.GREEN if can else MenuKit.RED}[q.state]); s.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
static func _step(m: Menu, p: Node, k: String, s: String, on: bool, f: Callable) -> Button:
	var b := m._btn(p, s, f, on); b.custom_minimum_size = Vector2(54, 50); b.alignment = HORIZONTAL_ALIGNMENT_CENTER; b.add_theme_font_size_override("font_size", 24); b.set_meta("part", k); return b

# ---------- trucks
static func _trucks(m: Menu, v: Node, id: String) -> void:
	var main: Node = m.main; var money := int(main.save.money); var haul: Haul = main.net.haul; var game: Array = VehicleFiles.game.keys().filter(func(k): return not Secrets.hidden(main.save, k)); var list := MenuKit.scroll(v, game.size(), 60.0, 530.0)
	for k in game:      # players' trucks have a page of their own
		truck_row(m, list, k, money, id, m.show_garage)
	PausePage._gap(v, 4); VehicleGarage.row(m, v)
	if haul.parked: MenuKit.row(m, v, "Put the %s away" % haul.parked.spec.name, "It is parked outside", "", MenuKit.INK, func(): haul.put_away(); _again(m))
	else: MenuKit.row(m, v, "Leave this truck outside", "Then pick another one, and you have two out there", "Yes" if haul.leave_it else "No", MenuKit.AMB if haul.leave_it else MenuKit.DIM, func(): haul.leave_it = not haul.leave_it; m.show_garage())
static func truck_row(m: Menu, p: Node, k: String, money: int, id: String, again: Callable, mark := "") -> void:
	var main: Node = m.main; var t: Dictionary = Truck.TRUCKS[k]; var own: bool = main.save.owned.has(k); var can: bool = own or money >= t.price; var out: bool = main.net.haul.parked and main.net.haul.parked.id == k
	var b := MenuKit.row(m, p, t.name, mark + t.about, "Driving now" if k == id else "Parked outside" if out else "Yours" if own else "Free" if t.price == 0 else "$%d" % t.price, MenuKit.AMB if k == id else MenuKit.INK if own else MenuKit.GREEN if can else MenuKit.RED, func():
		if not own: main.save.money -= t.price; main.save.owned.append(k)
		main.net.haul.pick(k); main.save.truck = k; main.respawn_truck(true); main.store(); again.call(), k != id and can)
	if k == id: MenuKit.now(m, b)

# ---------- paint
static func _paint(m: Menu, v: Node, id: String) -> void:
	var main: Node = m.main; var earned := Logbook.paints_for(main.save, id); var plain: int = main.PAINTS.size() - JobLibrary.paints().size(); var g := GridContainer.new(); g.columns = 6; g.add_theme_constant_override("h_separation", 12); g.add_theme_constant_override("v_separation", 12); v.add_child(g); var now: int = main.paint_of(id)
	for i in plain + earned:      # the last ones have to be earned with this truck
		var b := Button.new(); b.custom_minimum_size = Vector2(82, 70); var sb := StyleBoxFlat.new(); sb.bg_color = main.PAINTS[i]; sb.set_corner_radius_all(6); sb.set_border_width_all(2); sb.border_color = Color(0.9, 0.85, 0.7, 0.4)
		for s in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(s, sb)
		var ring: StyleBoxFlat = sb.duplicate(); ring.set_border_width_all(6); ring.border_color = Color(1, 0.6, 0.22); b.add_theme_stylebox_override("focus", ring)
		if i == now: var dot := m._label(b, "●", 26, Color(0.08, 0.08, 0.08) if main.PAINTS[i].get_luminance() > 0.35 else MenuKit.INK); dot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.set_meta("paint", i); b.pressed.connect(func(): main.snd.click.play(); main.save.paint[id] = i; main.respawn_truck(true); _again(m)); g.add_child(b)
	var left: int = JobLibrary.paints().size() - earned; MenuKit.foot(m, v, "The dot is what it has now." + (" %d more to earn: do jobs in this truck. See the Logbook, under Trucks." % left if left > 0 else ""))

# ---------- repair and supplies
static func _supplies(m: Menu, v: Node) -> void:
	var main: Node = m.main; var money := int(main.save.money); var t: Truck = main.truck; var hurt := int(t.damage * 100); var fix := mini(hurt * 4, money); var tank := mini(ceili((1.0 - t.fuel) * Upkeep.FULL_TANK_COST), money)
	PausePage._bar(m, v, "Damage", t.damage, MenuKit.RED if t.damage > 0.5 else MenuKit.AMB, WIDE - 44.0)
	MenuKit.row(m, v, "Repair the truck", "", "Good as new" if hurt == 0 else "$%d" % fix, MenuKit.DIM if hurt == 0 else MenuKit.GREEN, func(): main.save.money -= fix; t.damage = 0.0; main.respawn_truck(true); _again(m), hurt > 0); PausePage._gap(v, 8)
	if main.upkeep.fuel_on():
		PausePage._bar(m, v, "Fuel", t.fuel, MenuKit.RED if t.fuel < 0.2 else Color(0.45, 0.8, 0.45), WIDE - 44.0)
		MenuKit.row(m, v, "Fill the tank", "", "Full" if t.fuel > 0.98 else "$%d" % tank, MenuKit.DIM if t.fuel > 0.98 else MenuKit.GREEN, func(): main.save.money -= tank; t.fuel = 1.0; _again(m), t.fuel <= 0.98); PausePage._gap(v, 8)
	m._label(v, "To take along", 21, MenuKit.AMB)
	for p in [["kits", "Repair kit", Upkeep.KIT_COST, "Fixes the truck on the trail"], ["cans", "Jerry can", Upkeep.CAN_COST, "Fuel for when the tank runs dry"]]:
		if p[0] == "cans" and not main.upkeep.fuel_on(): continue
		var have := int(main.save[p[0]]); MenuKit.row(m, v, "%s   %d of %d" % [p[1], have, Upkeep.MOST], p[3], "Full" if have >= Upkeep.MOST else "$%d" % p[2], MenuKit.DIM if have >= Upkeep.MOST else MenuKit.GREEN if money >= p[2] else MenuKit.RED, func(): main.save.money -= p[2]; main.save[p[0]] = have + 1; _again(m), have < Upkeep.MOST and money >= p[2])
