class_name SavesPage
## Five saves. A new game only ever goes in an empty one.
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
static func show(m: Menu) -> void:
	var main: Node = m.main; var a := PausePage._strip(m, "saves", "Saves", "Pick one to drive it"); PausePage._add(m, a, "Back", "One page back.", m.back); var v := MenuKit.card(m, 940.0); v.add_theme_constant_override("separation", 12); var first: Button = null
	for n in range(1, main.SLOTS + 1):
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); v.add_child(h); var now: bool = main.state == "play" and n == main.slot; var b: Button
		if main.used(n):
			var s: Dictionary = main.peek(n); var W: Dictionary = main.world.data; var day := Time.get_datetime_dict_from_unix_time(FileAccess.get_modified_time(main.path(n)) + int(Time.get_time_zone_from_system().bias) * 60)
			b = MenuKit.row(m, h, "Save %d   %s" % [n, Truck.TRUCKS[Truck.known(s.truck)].name], "$%d     %sPlaces %d of %d" % [int(s.money), "Trails %d of %d     " % [s.trails.size(), W.trails.size()] if W.trails.size() > 0 else "", s.found.size(), W.landmarks.size()], "Driving now" if now else "%s %d" % [MONTHS[day.month - 1], day.day], MenuKit.AMB if now else MenuKit.SOFT, m.back if now else m._play_slot.bind(n)); MenuKit.tell(b, a[1], "Back to driving." if now else "Goes on with Save %d." % n)
			if not now: _delete(m, h, n, a[1])
		else: b = MenuKit.row(m, h, "Save %d" % n, "Start a new game here", "Empty", MenuKit.DIM, m._play_slot.bind(n)); MenuKit.tell(b, a[1], "A new game. The other saves stay as they are.")
		if first == null or n == main.slot: first = b
	first.grab_focus(); MenuKit.link(m)
## Takes two presses. Moving off the button calls it off.
static func _delete(m: Menu, p: Node, n: int, say: Label) -> void:
	var b := Button.new(); b.text = "Delete"; b.custom_minimum_size.x = 250; p.add_child(b); MenuKit.tell(b, say, "Throws Save %d away for good. It takes two presses." % n)
	b.focus_exited.connect(func(): b.text = "Delete")
	b.pressed.connect(func():
		m.main.snd.click.play()
		if b.text == "Delete": b.text = "Press again to delete"
		else: m.main.delete_slot(n); m.show_saves())
