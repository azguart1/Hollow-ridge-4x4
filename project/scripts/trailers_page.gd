class_name TrailersPage
## All the trailers: buy one, or choose which one stands outside. How they work is a section of its own.
const PARTS := [["All trailers", "Buy one, or choose which one stands outside."], ["How they work", "What each kind is good for."]]
static var part := 0

static func _go(m: Menu, i: int) -> void: if m.page == "trailers": part = i; m.show_trailers()
static func show(m: Menu) -> void:
	if m.page != "trailers": part = 0
	var main: Node = m.main; var haul: Haul = main.net.haul; var money := int(main.save.money); var a := PausePage._strip(m, "trailers", "Trailers", "%d of %d are yours" % [haul.owned().size(), Trailer.TRAILERS.size()]); m._label(a[0], "$%d" % money, 30, MenuKit.GREEN); PausePage._gap(a[0], 6); var was: int = a[2]
	MenuKit.tabs(m, a, PARTS, part, func(i): _go(m, i)); PausePage._gap(a[0], 14); PausePage._add(m, a, "Back", "To the garage.", m.show_garage)
	var v := MenuKit.card(m, 720.0); m._label(v, PARTS[part][0], 30, MenuKit.TITLE)
	if part == 0:
		if not haul.may_change(): MenuKit.para(m, v, "Unload yours first, then you can bring out another.", 18, MenuKit.AMB)
		for id in Trailer.TRAILERS:
			var t: Dictionary = Trailer.TRAILERS[id]; var own: bool = id in haul.owned(); var out: bool = haul.mine != null and haul.mine.id == id; var can: bool = own or money >= t.price
			MenuKit.row(m, v, t.name, t.about, "Outside. Put it away" if out else "Yours. Bring it out" if own else "Free" if t.price == 0 else "$%d" % t.price, MenuKit.AMB if out else MenuKit.INK if own else MenuKit.GREEN if can else MenuKit.RED, func():
				if own: haul.bring_out(id)
				else: haul.buy(id)
				main.store(); m.show_trailers(), haul.may_change() and can)
	else:
		for l in [["One at a time", "What you buy stays yours. One stands outside."], ["Loads", "With a trailer that can take it, a load goes there instead of in your truck. On soft springs, eggs and glass survive a lot more."], ["Better pay", "25% more for timber, pipes and saw logs on the log trailer, and for the boiler, the generator and the mill engine on the lowboy."],
			["The Tiller", "Press %s next to it to sit down. By itself it is a little crawler with four wheel steering. Behind a friend's truck you steer the tail and help push. With nobody on it, it follows by itself, and pushes in 4L." % main.say("E", "B")], ["Service trailer", "Park next to it. Hold %s to repair or %s to fill up, for everybody. It restocks at camp." % [main.say("V", "the right stick"), main.say("B", "the left stick")]]]:
			m._label(v, l[0], 21, MenuKit.AMB); MenuKit.para(m, v, l[1], 19, MenuKit.INK); PausePage._gap(v, 4)
	MenuKit.relight(m, was, part)
	MenuKit.link(m)
