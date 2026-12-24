class_name PacksPage
## The "Map editor" page of the title screen and the pause menu: every map pack on this PC, new ones, switching them on and off, and sharing.

const TITLE := Color(1, 0.86, 0.6); const AMB := Color(1, 0.7, 0.35); const SOFT := Color(0.75, 0.85, 0.65); const RED := Color(1, 0.6, 0.45)
static var said := ""           # what the last button did
static var from := 0            # first pack shown
const SHOW := 5

## True when Back was meant for one of our pages.
static func back(m: Menu) -> bool:
	if not m.page in ["maps", "map_in"]: return false
	said = ""
	if m.page == "map_in": show(m)
	else: PausePage.tools(m)
	return true
static func _small(b: Button, w: int) -> Button: b.custom_minimum_size.x = w; b.add_theme_font_size_override("font_size", 18); b.alignment = HORIZONTAL_ALIGNMENT_CENTER; return b
static func show(m: Menu) -> void:
	var was := m._open("maps"); m._shade(0.86); var v := m._col(90, 46, 1000); m._label(v, "Map editor", 44, TITLE); var alone: bool = not m.main.net.on
	m._label(v, "Build your own rocks, trails, mud and hills. What you build is a map pack: switch it on to play with it, or share it.", 20)
	var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 10); v.add_child(top); var list := MapPacks.list()
	var first := m._btn(top, "New map pack", func(): said = ""; edit(m, MapPacks.fresh("My map pack %d" % (list.size() + 1))), alone); m._btn(top, "Import", func(): said = ""; show_import(m), alone); m._btn(top, "Combine packs", func(): said = ""; CombinePage.show(m)); m._btn(top, "Open folder", func(): DirAccess.make_dir_recursive_absolute(MapPacks.OWN); OS.shell_open(ProjectSettings.globalize_path(MapPacks.OWN))); m._btn(top, "Back", m.back)
	var note := m._label(v, said if said != "" else ("Opening the editor saves your game and puts your truck back at camp." if m.main.state == "play" else "") if alone else "You are playing with friends. Leave that game first to change map packs.", 19, AMB); note.custom_minimum_size.y = 26; note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for p in MapPacks.unsaved():      # the game stopped before these were ever saved
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); v.add_child(row); var l := m._label(row, "%s   was never saved" % p.name, 21, AMB); l.custom_minimum_size.x = 640; _small(m._btn(row, "Go on with it", func(): edit(m, MapPacks.read("%s/%s" % [MapPacks.AUTO, p.id]).pack, true), alone), 150); _small(m._btn(row, "Throw away", func(): MapPacks.erase(p.id, MapPacks.AUTO); show(m)), 150)
	if BigWorld.exists(BigWorld.MAP):      # not a pack: it has its own drawing screen
		var big := HBoxContainer.new(); big.add_theme_constant_override("separation", 8); v.add_child(big); var bt := VBoxContainer.new(); bt.add_theme_constant_override("separation", 0); bt.custom_minimum_size.x = 640; big.add_child(bt); m._label(bt, "Big map", 23, Color(0.96, 0.93, 0.85)); m._label(bt, "Six kilometers across. The roads are in, the trails are yours to draw.", 17, SOFT)
		_small(m._btn(big, "Draw trails", func(): m.main.store(); m.main.change_map(BigWorld.MAP, true), alone), 248)
	from = clampi(from, 0, maxi(0, (list.size() - 1) / SHOW * SHOW))
	for p in list.slice(from, from + SHOW):
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); v.add_child(row); var txt := VBoxContainer.new(); txt.add_theme_constant_override("separation", 0); txt.custom_minimum_size.x = 640; row.add_child(txt)
		m._label(txt, p.name, 23, Color(0.6, 0.95, 1) if p.on else Color(0.96, 0.93, 0.85)); var small := m._label(txt, "Cannot be used: " + p.wrong if p.wrong != "" else ("By %s.  " % p.author if p.author != "" else "") + (p.about if p.about != "" else "Comes with the game" if not p.own else ""), 17, RED if p.wrong != "" else SOFT); small.clip_text = true; small.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; small.custom_minimum_size.x = 640
		_small(m._btn(row, "On" if p.on else "Off", func(): flip(m, p.id, not p.on), alone and p.wrong == ""), 90); _small(m._btn(row, "Edit" if p.own else "Edit a copy", func(): open(m, p.id), alone and p.wrong == ""), 150)
		_small(m._btn(row, "Export", func():
			var got := MapPacks.export_zip(p.id); said = "Could not export it: " + got[1] if got[1] != "" else "Exported to %s" % ProjectSettings.globalize_path(got[0]); if got[1] == "": OS.shell_open(ProjectSettings.globalize_path(MapPacks.OUT))
			show(m), p.wrong == ""), 110)
		if p.own:
			var b := _small(Button.new(), 230); b.text = "Delete"; b.disabled = not alone; row.add_child(b); b.focus_exited.connect(func(): b.text = "Delete")
			b.pressed.connect(func():
				m.main.snd.click.play()
				if b.text == "Delete": b.text = "Press again to delete"
				else: MapPacks.erase(p.id); m.main.packs.play(); said = "%s is gone" % p.name; show(m))
	if list.size() > SHOW: var pages := HBoxContainer.new(); v.add_child(pages); m._btn(pages, "Earlier", func(): from -= SHOW; show(m), from > 0); m._btn(pages, "More packs", func(): from += SHOW; show(m), from + SHOW < list.size())
	first.grab_focus(); m._refocus(was); _drops(m)
## Switch a pack on or off for playing. The map changes right away.
static func flip(m: Menu, id: String, yes: bool) -> void:
	if not MapPacks.set_on(id, yes): said = "You can play with %d packs at once" % MapPacks.MOST_ON; show(m); return
	said = "Changing the map..."; show(m); await m.get_tree().process_frame; await m.get_tree().process_frame
	m.main.packs.play(); said = "On. It is part of the map now" if yes else "Off. The map is as it was"; var lost: int = m.main.packs.own.lost.size() if m.main.packs.awake else 0
	if yes and lost > 0: said += ". %d things it deletes are not on this map any more" % lost
	if m.page == "maps": show(m)
static func open(m: Menu, id: String) -> void:
	var kept := MapPacks.read("%s/%s" % [MapPacks.AUTO, id]) if FileAccess.file_exists("%s/%s/pack.json" % [MapPacks.AUTO, id]) else {"wrong": "none"}
	if kept.wrong == "":      # the game stopped before this was saved
		m._open("map_in"); m._shade(0.86); var v := m._col(120, 110, 760); m._label(v, "There is newer work", 44, TITLE); m._label(v, "The editor kept a copy that was never saved.", 22)
		m._btn(v, "Go on with the newer work", func(): edit(m, kept.pack, true)).grab_focus(); m._btn(v, "Throw it away and open what I saved", func(): MapPacks.erase(id, MapPacks.AUTO); open(m, id)); m._btn(v, "Back", m.back); return
	var got := MapPacks.read(MapPacks.dir_of(id))
	if got.wrong != "": said = "Cannot be opened: " + got.wrong; show(m); return
	var p: Dictionary = got.pack
	if not MapPacks.own(id): p.id = MapPacks.new_id(p.name); p.name = ("My " + p.name).left(32)      # what came with the game stays as it is
	edit(m, p)
static func edit(m: Menu, p: Dictionary, unsaved := false) -> void:
	m._open("map_in"); m._shade(1.0); var l := m._label(m.holder, "Opening the map editor...", 30, TITLE); l.position = Vector2(620, 410); await m.get_tree().process_frame; await m.get_tree().process_frame
	var e := MapEditor.open(m.main, p)
	if e and unsaved: e.saved_at = -1; e.ui.fresh()

# ---------- bringing one in
static func show_import(m: Menu) -> void:
	m._open("map_in"); m._shade(0.86); var v := m._col(120, 80, 900); m._label(v, "Import a map pack", 44, TITLE); m._label(v, "1. Put the .zip in the import folder, or drop it on this window.\n2. Press its name below.", 22); var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 10); v.add_child(top)
	m._btn(top, "Open the import folder", func(): DirAccess.make_dir_recursive_absolute(MapPacks.IN); OS.shell_open(ProjectSettings.globalize_path(MapPacks.IN))); m._btn(top, "Look again", func(): show_import(m)); var b := m._btn(top, "Back", m.back); m._label(v, said, 20, AMB)
	var list := MapPacks.waiting(); var first: Button = null
	for f in list: var n: Button = m._btn(v, f.get_file().left(60), func(): bring(m, f)); if first == null: first = n
	if list.is_empty(): m._label(v, "Nothing in the import folder yet.", 20, SOFT)
	(first if first else b).grab_focus(); _drops(m)
static var _sure := ""
static func bring(m: Menu, path: String) -> void:
	if m.main.net.on: return      # a file dropped on the window: the map stays as it is while friends are on it
	var got := MapPacks.import(path, _sure == path); _sure = ""
	if got.wrong != "": said = "This cannot be used: " + got.wrong; show_import(m)
	elif got.have: _sure = path; said = "You already have another version of this pack. Press its name again to put this one in its place."; show_import(m)
	else: said = "It is here. Switch it on to play with it."; m.main.packs.play(); show(m)
## A file dropped on the window.
static func _drops(m: Menu) -> void:
	var w := m.get_window(); var f := func(files: PackedStringArray) -> void: if m.page in ["maps", "map_in"] and files.size() > 0: bring(m, files[0])
	w.files_dropped.connect(f); m.holder.tree_exiting.connect(func(): if w.files_dropped.is_connected(f): w.files_dropped.disconnect(f))
