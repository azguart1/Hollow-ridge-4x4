class_name CombinePage
## "Combine packs" on the Map editor page. First choose the packs, then see where they meet and whose work stays there. It makes a new pack; the old ones are not touched.

const COLORS := [Color(1.0, 0.72, 0.25), Color(0.35, 0.75, 1.0), Color(0.75, 0.6, 1.0), Color(0.6, 0.95, 0.6)]
const MOST := 4
const SHOW := 7
static var ids: Array = []
static var packs: Array = []
static var spots: Array = []
static var keep: Array = []
static var from := 0
static var said := ""

static func show(m: Menu) -> void:
	var was := m._open("map_in"); m._shade(0.86); var v := m._col(120, 60, 900); m._label(v, "Combine packs", 44, PacksPage.TITLE); m._label(v, "Choose 2 to %d packs. You get one new pack with everything in it. The old ones stay as they are." % MOST, 21)
	var list := MapPacks.list().filter(func(p): return p.wrong == ""); ids = ids.filter(func(i): return list.any(func(p): return p.id == i))
	for p in list.slice(0, 11):
		var on: bool = ids.has(p.id); var b := m._btn(v, "%s   %s%s" % ["✔" if on else "    ", p.name, "   by " + p.author if p.author != "" else ""], func():
			if ids.has(p.id): ids.erase(p.id)
			elif ids.size() < MOST: ids.append(p.id)
			show(m)); b.custom_minimum_size.x = 700
		if on: b.add_theme_color_override("font_color", PacksPage.AMB)
	if list.size() < 2: m._label(v, "You need two packs for this. Import the one your friend made first.", 20, PacksPage.SOFT)
	var low := HBoxContainer.new(); low.add_theme_constant_override("separation", 10); v.add_child(low); var next := m._btn(low, "Next", func(): look(m), ids.size() >= 2); var back := m._btn(low, "Back", m.back)
	m._label(v, said, 20, PacksPage.RED); said = ""; (next if ids.size() >= 2 else back).grab_focus(); m._refocus(was)
static func look(m: Menu) -> void:
	m._open("map_in"); m._shade(0.86); var l := m._label(m.holder, "Looking for spots you both changed...", 28, PacksPage.TITLE); l.position = Vector2(120, 90); await m.get_tree().process_frame; await m.get_tree().process_frame
	packs = []
	for id in ids: var got := MapPacks.read(MapPacks.dir_of(id)); if got.wrong == "": packs.append(got.pack)
	packs = PackCombine.in_order(packs); spots = PackCombine.look(packs); keep = []; keep.resize(spots.size()); keep.fill(PackCombine.BOTH); from = 0; var img := PackCombine.picture(packs, spots, COLORS); _map = ImageTexture.create_from_image(img)
	var u := img.get_used_rect(); var big := clampf(maxf(u.size.x, u.size.y) + 10.0, 40.0, 256.0); var mid := Vector2(u.position) + Vector2(u.size) * 0.5; _view = Rect2((mid - Vector2.ONE * big * 0.5).clamp(Vector2.ZERO, Vector2.ONE * (256.0 - big)), Vector2.ONE * big); meet(m)      # only the part of the map where they built
static var _map: ImageTexture
static var _view := Rect2(0, 0, 256, 256)      # in dots of 8 m
static func who(k: int) -> String: return "Both" if k == PackCombine.BOTH else "Keep " + str(packs[k].name)
static func turn(i: int, by: int) -> void: var o: Array = [PackCombine.BOTH] + spots[i].who; keep[i] = o[posmod(o.find(keep[i]) + by, o.size())]
static func all_to(m: Menu, k: int) -> void:
	for i in spots.size(): if k == PackCombine.BOTH or spots[i].who.has(k): keep[i] = k
	meet(m)
static func meet(m: Menu) -> void:
	var was := m._open("map_in"); m._shade(0.86); var big := 720.0; var pic := Marks.new(); pic.position = Vector2(860, 90); pic.size = Vector2(big, big); m.holder.add_child(pic); var v := m._col(60, 40, 760); m._label(v, "Combine packs", 40, PacksPage.TITLE)
	for i in packs.size(): m._label(v, "■  %s%s" % [packs[i].name, "   by " + packs[i].author if packs[i].author != "" else ""], 20, COLORS[i])
	m._label(v, "They never meet. Nothing to choose." if spots.is_empty() else "%d %s where they meet, red on the map. Choose whose work stays there:" % [spots.size(), "spot" if spots.size() == 1 else "spots"], 20)
	if spots.size() > 0:
		var all := HBoxContainer.new(); all.add_theme_constant_override("separation", 8); v.add_child(all); m._label(all, "All:", 20)
		for k in [PackCombine.BOTH] + range(packs.size()): var b := m._btn(all, who(k).left(26), all_to.bind(m, k)); b.add_theme_font_size_override("font_size", 17)
	from = clampi(from, 0, maxi(0, (spots.size() - 1) / SHOW * SHOW))
	for i in range(from, mini(from + SHOW, spots.size())):
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10); v.add_child(row); var n := m._label(row, "%d" % (i + 1), 22, PacksPage.RED); n.custom_minimum_size.x = 34; var t := m._label(row, PackCombine.words(spots[i]), 19); t.custom_minimum_size.x = 330; t.clip_text = true
		var b := m._btn(row, who(keep[i]), func(): turn(i, 1); meet(m)); b.custom_minimum_size.x = 360; b.clip_text = true; b.add_theme_font_size_override("font_size", 18); if keep[i] != PackCombine.BOTH: b.add_theme_color_override("font_color", COLORS[keep[i]])
		b.focus_entered.connect(func(): pic.hot = i; pic.queue_redraw()); b.mouse_entered.connect(func(): pic.hot = i; pic.queue_redraw())
	if spots.size() > SHOW: var pages := HBoxContainer.new(); pages.add_theme_constant_override("separation", 8); v.add_child(pages); m._btn(pages, "Earlier", func(): from -= SHOW; meet(m), from > 0); m._btn(pages, "More spots", func(): from += SHOW; meet(m), from + SHOW < spots.size())
	if spots.size() > 0: var h := m._label(v, "Both: ground and mud add up, all things stay. Keep: only that pack's ground, mud, water and things stay there. Trails always stay.", 17, PacksPage.SOFT); h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; h.custom_minimum_size.x = 760
	var low := HBoxContainer.new(); low.add_theme_constant_override("separation", 10); v.add_child(low); var go := m._btn(low, "Make the new pack", func(): make(m)); m._btn(low, "Back", func(): show(m)); var bad := m._label(v, said, 19, PacksPage.RED); bad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; bad.custom_minimum_size.x = 760; said = ""
	go.grab_focus(); m._refocus(was)
static func make(m: Menu) -> void:
	var got := PackCombine.make(packs, spots, keep)
	if got.wrong.size() > 0: said = "It does not fit in one pack. " + " ".join(got.wrong.slice(0, 3)); meet(m); return
	var bad := MapPacks.write(got.pack)
	if bad != "": said = "It could not be written: " + bad; meet(m); return
	PacksPage.said = "Made \"%s\". It is off: switch it on, and the packs it is made of off." % got.pack.name; PacksPage.show(m)

## The map, what everybody changed, and a number at each spot.
class Marks extends Control:
	var hot := -1
	var tex: Texture2D = load("res://data/map.png")
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size); var view := CombinePage._view; draw_texture_rect_region(tex, r, Rect2(view.position / 256.0 * tex.get_size(), view.size / 256.0 * tex.get_size()), Color(0.62, 0.62, 0.62)); draw_texture_rect_region(CombinePage._map, r, view, Color(1, 1, 1, 0.8)); draw_rect(r, Color(0.8, 0.7, 0.5), false, 3); var f := ThemeDB.fallback_font
		for i in CombinePage.spots.size():
			if i != hot and (i < CombinePage.from or i >= CombinePage.from + CombinePage.SHOW): continue
			var s: Dictionary = CombinePage.spots[i]; var dot := size.x / view.size.x; var p := ((Vector2(s.at[0], s.at[1]) + Vector2.ONE * World.HALF) / 8.0 - view.position) * dot; var big := maxf(s.wide / 8.0 * dot * 0.5 + 5.0, 11.0); var k: int = CombinePage.keep[i]
			draw_arc(p, big, 0, TAU, 32, Color.BLACK, 6.0, true); draw_arc(p, big, 0, TAU, 32, Color.WHITE if i == hot else Color(1, 0.35, 0.3) if k == PackCombine.BOTH else CombinePage.COLORS[k], 3.5 if i == hot else 2.5, true)
			var at := p + Vector2(-6, -big - 7) if i % 2 == 0 else p + Vector2(-6, big + 23); draw_string_outline(f, at, str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 7, Color.BLACK); draw_string(f, at, str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
