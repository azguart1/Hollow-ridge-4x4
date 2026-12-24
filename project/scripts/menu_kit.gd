class_name MenuKit
## What the menu pages share, in the style of pause_page.gd: sections in the strip on the left, cards on the right, and lines with a name, a few words and a price.
const TITLE := PausePage.TITLE
const AMB := PausePage.AMB
const SOFT := PausePage.SOFT
const INK := Color(0.96, 0.93, 0.85)
const GREEN := Color(0.75, 0.9, 0.6)
const RED := Color(1, 0.6, 0.45)
const DIM := Color(0.62, 0.62, 0.57)
const LEFT := 556.0        # where a wide card starts
const WIDEST := 1012.0     # so that it ends inside a screen of 1600

## A dark card. A small one sits at the right side of the screen, however wide that is, with the truck in the middle; a wide one next to the strip. Gives back the column in it.
static func card(m: Menu, wide: float, y := 48.0, x := -1.0) -> VBoxContainer:
	if (wide > 700.0 or x >= 0.0) and not m.holder.has_node("Dim"):      # pages to read: the world steps back
		var d := ColorRect.new(); d.name = "Dim"; d.color = Color(0.03, 0.045, 0.04, 0.45); d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); d.offset_left = 523; d.mouse_filter = Control.MOUSE_FILTER_IGNORE; m.holder.add_child(d)
	var p := PanelContainer.new(); var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.045, 0.06, 0.05, 0.9); sb.set_corner_radius_all(8); sb.set_content_margin_all(22); p.add_theme_stylebox_override("panel", sb); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; m.holder.add_child(p)
	p.custom_minimum_size.x = wide; if wide > 700.0 and x < 0.0: x = LEFT
	if x >= 0.0: p.position = Vector2(x, y)
	else: p.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); p.offset_left = -32.0 - wide; p.offset_right = -32.0; p.offset_top = y
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); p.add_child(v); return v
static func para(m: Menu, p: Node, s: String, sz := 18, c := SOFT) -> Label:
	var l := m._label(p, s, sz, c); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 100; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; return l
## The line at the bottom of a card. It keeps its height, so the card does not jump.
static func foot(m: Menu, v: Node, s := "", lines := 2) -> Label:
	PausePage._gap(v, 2); var l := para(m, v, s, 18); l.custom_minimum_size.y = 26.0 * lines; return l
## Says what the lit control does.
static func tell(c: Control, to: Label, what: String) -> void: c.focus_entered.connect(func(): to.text = what); c.mouse_entered.connect(func(): to.text = what)

## The sections of a page, in the strip. The lit one shows at once; pressing it goes into it.
static func tabs(m: Menu, a: Array, names: Array, cur: int, go: Callable) -> void:
	for i in names.size():
		var b := PausePage._add(m, a, names[i][0], names[i][1], func(): enter(m)); b.set_meta("tab", i)
		b.focus_entered.connect(func(): if i != cur: go.call_deferred(i))
		b.pressed.connect(func(): if i != cur: go.call_deferred(i))
		if i == cur:
			var s: StyleBoxFlat = m.theme.get_stylebox("normal", "Button").duplicate(); s.border_width_left = 5; s.border_color = Color(0.93, 0.55, 0.16); b.add_theme_stylebox_override("normal", s); b.add_theme_color_override("font_color", AMB)
			if m.main.using_pad: b.add_theme_stylebox_override("hover", s)
## After a redraw: the same button again, or the section that shows.
static func relight(m: Menu, was: int, cur: int) -> void:
	var l := m._buttons()
	if was < 0 or was >= l.size() or l[was].has_meta("tab"): l[cur].grab_focus()
	else: l[was].grab_focus()
static func in_strip(m: Menu) -> Array: return _stops(m).filter(func(c): return c.global_position.x < 520.0)
static func in_cards(m: Menu) -> Array: return _stops(m).filter(func(c): return c.global_position.x >= 520.0)
static func _stops(m: Menu) -> Array: return m.holder.find_children("*", "Control", true, false).filter(func(c): return c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not c is ScrollContainer)
static func enter(m: Menu) -> void:
	for c in in_cards(m): if not (c is BaseButton and c.disabled): c.grab_focus(); return
## Ways for the D-pad between the strip and the cards. Left from a card comes back to its own section, and up and down stay on their side.
static func link(m: Menu) -> void:
	var h := m.holder; await m.get_tree().process_frame
	if not is_instance_valid(h) or h != m.holder: return
	var side := in_strip(m); var cards := in_cards(m)
	if side.is_empty(): return
	var home: Control = side[0]; for b in side: if b.has_meta("tab") and b.has_theme_color_override("font_color"): home = b
	side[0].focus_neighbor_top = side[-1].get_path(); side[-1].focus_neighbor_bottom = side[0].get_path()
	if cards.is_empty(): return
	var first: Control = cards[0]; for c in cards: if not (c is BaseButton and c.disabled): first = c; break
	for b in side: b.focus_neighbor_right = first.get_path()
	for c in cards:
		if c is Slider: continue
		for k in 4: var o: Control = c.find_valid_focus_neighbor(k); if o == null or o in side: c.set_focus_neighbor(k, home.get_path() if k == SIDE_LEFT else c.get_path())
	if first is Slider:      # left and right move a slider, so its way out is up and down
		first.focus_neighbor_top = side[-1].get_path(); cards[-1].focus_neighbor_bottom = side[0].get_path()

## One line in a card to press: its name, a few words under it, and on the right what it costs or how it stands.
static func row(m: Menu, p: Node, name_: String, about: String, state: String, c: Color, f: Callable, on := true) -> Button:
	var b := m._btn(p, name_, f, on); b.custom_minimum_size.y = 60 if about != "" else 48; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if about != "":
		for s in ["normal", "hover", "pressed", "focus", "disabled"]: var sb: StyleBoxFlat = m.theme.get_stylebox(s, "Button").duplicate(); sb.content_margin_top = 5; sb.content_margin_bottom = 29; b.add_theme_stylebox_override(s, sb)
		var l := m._label(b, about, 16, SOFT); l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); l.offset_left = 18; l.offset_right = -14; l.offset_top = -30; l.offset_bottom = -6; l.clip_text = true; l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var r := m._label(b, state, 19, c); r.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE if about != "" else Control.PRESET_FULL_RECT); r.offset_left = 300; r.offset_right = -18; r.offset_top = 5 if about != "" else 0; r.offset_bottom = 33 if about != "" else 0; r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var small := b.get_children().filter(func(q): return q is Label).map(func(q): return [q, q.get_theme_color("font_color")]); var bright := func(yes: bool) -> void: for q in small: q[0].add_theme_color_override("font_color", INK if yes else q[1])      # on the lit color only white reads well
	b.focus_entered.connect(bright.bind(true)); b.focus_exited.connect(bright.bind(false)); b.mouse_entered.connect(func(): if not m.main.using_pad and on: bright.call(true)); b.mouse_exited.connect(func(): bright.call(b.has_focus())); return b
## The one you have now: it cannot be pressed, but it is not gray.
static func now(m: Menu, b: Button) -> void:
	var s: StyleBoxFlat = b.get_theme_stylebox("disabled").duplicate(); s.bg_color = Color(0.13, 0.16, 0.14, 0.94); s.border_width_left = 5; s.border_color = Color(0.93, 0.55, 0.16); s.content_margin_left = 18; b.add_theme_stylebox_override("disabled", s); b.add_theme_color_override("font_disabled_color", INK)
## Everything a line says, the small words and the price too.
static func words(b: Button) -> String: return "  ".join([b.text] + b.get_children().filter(func(c): return c is Label).map(func(c): return c.text))
## A field to type in, with an edge so that it looks like one.
static func box(e: LineEdit) -> void:
	for s in [["normal", Color(1, 1, 1, 0.22)], ["focus", Color(0.93, 0.55, 0.16)]]: var b := StyleBoxFlat.new(); b.bg_color = Color(0, 0, 0, 0.45 if s[0] == "normal" else 0.0); b.set_corner_radius_all(5); b.set_border_width_all(2); b.border_color = s[1]; b.content_margin_left = 16; b.content_margin_right = 16; e.add_theme_stylebox_override(s[0], b)
## A list that scrolls when it is too long for its card.
static func scroll(p: Node, items: int, each: float, most: float) -> VBoxContainer:
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 6)
	if items * (each + 6.0) <= most: p.add_child(v); return v
	var s := ScrollContainer.new(); s.custom_minimum_size.y = most; s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; s.follow_focus = true; p.add_child(s); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; s.add_child(v); return v
## Small blocks: how many levels are on, and how many there are.
static func pips(p: Node, n: int, most: int) -> void:
	var h := HBoxContainer.new(); h.custom_minimum_size.x = 84; h.alignment = BoxContainer.ALIGNMENT_CENTER; h.add_theme_constant_override("separation", 5); p.add_child(h)
	for i in most: var r := ColorRect.new(); r.color = AMB if i < n else Color(1, 1, 1, 0.16); r.custom_minimum_size = Vector2(22, 12); r.size_flags_vertical = Control.SIZE_SHRINK_CENTER; h.add_child(r)
## A slider with its name and value over it. `words` turns the value into text, `moved` is told about every change.
static func slider(m: Menu, p: Node, name_: String, lo: float, hi: float, step: float, at: float, words: Callable, moved: Callable) -> HSlider:
	var top := HBoxContainer.new(); p.add_child(top); var l := m._label(top, name_, 21); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; var n := m._label(top, words.call(at), 21)
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = step; s.value = at; s.custom_minimum_size.y = 26; s.focus_mode = Control.FOCUS_ALL; p.add_child(s)
	s.value_changed.connect(func(x): n.text = words.call(x); moved.call(x))
	s.focus_entered.connect(func(): l.add_theme_color_override("font_color", Color(1, 0.6, 0.22))); s.focus_exited.connect(func(): l.add_theme_color_override("font_color", INK)); return s
