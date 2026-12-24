class_name TogetherPage
## Hosting and joining in the strip. The card tells how it works, who is in, or what went wrong.
static func show(m: Menu) -> void:
	var net: Net = m.main.net; var a := PausePage._strip(m, "together", "Play together", "%d of %d players" % [net.players.size(), Net.MAX] if net.on else "Host a game, or join a friend"); var v: Node = a[0]
	if net.on: _in(m, a, net)
	else:
		m.name_box = m._field(v, "Your name", m.main.settings.name, "Driver", 16); var h := PausePage._add(m, a, "Host a game", "Starts a game that friends can join.", m._host); PausePage._gap(v, 14)
		m.address_box = m._field(v, "Your friend's address", m.main.settings.address, "name.ply.gg:12345", 80); PausePage._add(m, a, "Paste address", "Puts in what you copied.", func(): m.address_box.text = DisplayServer.clipboard_get().strip_edges().left(80))
		var j := PausePage._add(m, a, "Join", "Drives in your friend's game. Your own save stays yours.", func(): m._keep_fields(); net.join(m.main.settings.address); m.show_together()); j.disabled = net.joining > 0.0; PausePage._gap(v, 14); PausePage._add(m, a, "Back", "One page back.", m.back); h.grab_focus()
		var c := MenuKit.card(m, 640.0)
		if net.note == "":
			m._label(c, "How it works", 30, MenuKit.TITLE)
			for l in ["One of you hosts and sends the others an address.", "The others type that address and press Join.", "Everyone needs the same version of the game."]: MenuKit.para(m, c, l, 20, MenuKit.INK)
		else:
			MenuKit.para(m, c, net.note, 22, Color(1, 0.75, 0.5))
			if net.joining <= 0.0 and net.report.ending != "" and not net.report.hosting:
				PausePage._gap(c, 6); m._label(c, "What happened", 24, MenuKit.AMB)
				for l in net.report.notes.slice(-9, -1): MenuKit.para(m, c, l.strip_edges(), 17, MenuKit.INK)
				m._copy_btn(c)
	m._refocus(a[2]); MenuKit.link(m)
static func _in(m: Menu, a: Array, net: Net) -> void:
	m.name_box = null; PausePage._add(m, a, "Keep driving", "Back to the wheel.", m._go).grab_focus(); PausePage._gap(a[0], 14); PausePage._add(m, a, "Stop hosting" if net.hosting else "Leave this game", "Ends the game for everyone. You keep driving alone." if net.hosting else "You keep driving alone.", func(): net.leave(); m.show_together())
	var c := MenuKit.card(m, 640.0); m._label(c, "Who is here", 30, MenuKit.TITLE)
	for id in net.players: var h := HBoxContainer.new(); c.add_child(h); var l := m._label(h, "%s%s" % [net.players[id].name, "   host" if id == 1 else ""], 21, net.color(id)); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; m._label(h, Truck.TRUCKS[net.players[id].truck].name, 19, MenuKit.SOFT)
	if not net.hosting: return
	PausePage._gap(c, 10); m._label(c, "How friends join", 24, MenuKit.AMB); PausePage._pair(m, c, "In the same house they type", m._home_address(), MenuKit.INK)
	if net.deaf != "": MenuKit.para(m, c, net.deaf, 20, Color(1, 0.5, 0.4))
	MenuKit.para(m, c, "Over the internet: start playit, with a UDP tunnel to local port %d, and send them the playit address." % Net.PORT, 19, MenuKit.SOFT)
	PausePage._gap(c, 10); m._label(c, "Who knocked", 24, MenuKit.AMB)
	for l in net.report.knocks(): MenuKit.para(m, c, l, 18, MenuKit.INK)
	m._copy_btn(c)
