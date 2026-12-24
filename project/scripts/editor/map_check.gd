class_name MapCheck
## Looks a map pack over and says in plain words what is wrong with it. Each answer: {bad: true for a mistake and false for a tip, text, at: where to look or null}.

static func look(ed: MapEditor) -> Array:
	var out := []; var L := ed.layer; var w: World = ed.main.world; var c: Array = w.data.camp; var camp := Vector2(c[0], c[2]); var names := {}
	var say := func(bad: bool, text: String, at = null) -> void: if out.size() < 40: out.append({"bad": bad, "text": text, "at": at})
	if L.things.is_empty() and L.trails.is_empty() and ed.brush.ground_count.is_empty() and L.water.is_empty() and L.gone.is_empty() and L.bare.is_empty() and ed.brush.mud_count.is_empty(): say.call(true, "There is nothing in this pack yet. Pick a tool on the left and click on the ground")
	for k in L.trails:
		var t: Dictionary = L.trails[k]; var pts: Array = L.lines[k].pts if L.lines.has(k) else []; var nm: String = t.name
		if pts.size() < 2: continue
		var v := func(i: int) -> Vector3: return Vector3(pts[i][0], pts[i][1], pts[i][2])
		if pts.size() <= 12: say.call(true, "%s is only %d m long. It needs 24 m to count as a trail" % [nm, (pts.size() - 1) * 2], v.call(0))
		if names.has(nm): say.call(true, "Two trails are called %s. Give one another name" % nm, v.call(0))
		names[nm] = true
		for s in ed.main.side.list.slice(0, L._side_n): if s.name == nm: say.call(true, "The map already has a trail called %s" % nm, v.call(0))
		for e in [[0, "start"], [pts.size() - 1, "end"]]:
			var p: Vector3 = v.call(e[0])
			if w.water_depth(p) > 0.25: say.call(true, "The %s of %s is in water" % [e[1], nm], p)
			if Vector2(p.x, p.z).distance_to(camp) < 26.0: say.call(true, "The %s of %s is inside camp" % [e[1], nm], p)
		var worst := 0.0; var where := 0
		for i in range(4, pts.size()): var s := absf(pts[i][1] - pts[i - 4][1]) / 8.0; if s > worst: worst = s; where = i - 2
		var deg := roundi(rad_to_deg(atan(worst))); var easy: int = [0, 22, 30, 37, 45][int(t.stars)]
		if deg > 46: say.call(true, "%s is too steep: %d degrees. No truck climbs more than about 45. Go around, or lower the hill" % [nm, deg], v.call(where))
		elif deg > easy + 2: say.call(false, "%s climbs %d degrees, which is a lot for %s. Give it more stars, or make it less steep" % [nm, deg, SideTrails.GRADE[int(t.stars)].to_lower()], v.call(where))
		var deep := 0.0; var tilt := 0.0; var twhere := 0
		for i in range(1, pts.size() - 1):
			var p: Vector3 = v.call(i); var d := w.water_depth(p); var a: Vector3 = v.call(i + 1) - v.call(i - 1); var sd := Vector3(-a.z, 0, a.x).normalized() * 1.6; var q := absf(w.height(p.x + sd.x, p.z + sd.z) - w.height(p.x - sd.x, p.z - sd.z)) / 3.2
			if d > deep: deep = d; where = i
			if q > tilt: tilt = q; twhere = i
		if deep > 1.1: say.call(true, "%s goes through water %.1f m deep. Engines flood at about 0.75" % [nm, deep], v.call(where))
		if tilt > 0.62: say.call(false, "%s leans %d degrees to one side. Trucks may roll over. \"Level the ground\" in the Trail panel fixes it" % [nm, roundi(rad_to_deg(atan(tilt)))], v.call(twhere))
		for i in range(2, pts.size() - 2):
			var p: Vector3 = v.call(i)
			for l in w.data.landmarks: if Vector2(p.x - l.pos[0], p.z - l.pos[2]).length() < 5.0: say.call(true, "%s runs into a building: %s" % [nm, l.name], p); break
		for q in L.things:
			var o: Dictionary = L.things[q]
			if o.k != "rock" or minf(o.s[0], o.s[2]) < 0.9: continue
			var rise: float = o.at[1] + o.s[1] * 0.75
			if rise > 1.1 and range(2, pts.size() - 2).any(func(i): return Vector2(pts[i][0] - o.at[0], pts[i][2] - o.at[2]).length() < 0.9): say.call(false, "A rock %.1f m high stands in the middle of %s" % [rise, nm], L.place_of(o).origin)
		for q in L.things:
			var o: Dictionary = L.things[q]
			if not o.k in ["tree", "prop"]: continue
			var room := 0.3 * float(o.s[0]) + 1.0; var b: Array = ed.box(o); var inv := L.place_of(o).affine_inverse()
			for i in range(2, pts.size() - 2):
				var p: Vector3 = v.call(i)
				if Vector2(p.x - o.at[0], p.z - o.at[2]).length() > b[0].length() + 1.0: continue
				var l: Vector3 = inv * p - b[1]
				if o.k == "tree" and Vector2(p.x - o.at[0], p.z - o.at[2]).length() < room or o.k == "prop" and absf(l.x) < b[0].x + 0.7 and absf(l.z) < b[0].z + 0.7: say.call(false, "%s stands on %s" % ["A tree you put down" if o.k == "tree" else MapProps.named(o.t), nm], p); break
	var float_ := []; var under := []; var home := []
	for k in L.things:
		var o: Dictionary = L.things[k]; var g := ed.pose.gaps(o); var at := L.place_of(o).origin
		if g.x > 0.5 and not _rests(ed, k, o, at, g.x): float_.append(at)
		if g.y < (g.y - g.x) * 0.1: under.append(at)
		if Vector2(o.at[0], o.at[2]).distance_to(camp) < 14.0 and not o.k in ["sign", "tree"]: home.append(at)
	if float_.size() > 0: say.call(false, "%d things hang in the air" % float_.size() if float_.size() > 1 else "One thing hangs in the air", float_[0])
	if under.size() > 0: say.call(false, "%d things hardly show: less than a tenth of them is above the ground" % under.size() if under.size() > 1 else "One thing hardly shows: less than a tenth of it is above the ground", under[0])
	if home.size() > 0: say.call(true, "%d things are where trucks start at camp. Move them away" % home.size() if home.size() > 1 else "Something is where trucks start at camp. Move it away", home[0])
	for k in MapPacks.LIMITS:
		var n := ed.used(k)
		if n > MapPacks.LIMITS[k]: say.call(true, "Too many: %d %s, and %d is the most" % [n, MapPacks.WORDS[k], MapPacks.LIMITS[k]])
		elif n > MapPacks.LIMITS[k] * 0.85: say.call(false, "Almost full: %d of %d for %s" % [n, MapPacks.LIMITS[k], MapPacks.WORDS[k]])
	var away: Array = L.own.lost.filter(func(g): return L.gone.has(MapOwn.key(g)))
	if away.size() > 0: say.call(false, "%d things this pack deletes are not on the map any more, so there is nothing to delete. First: %s" % [away.size(), MapOwn.words(away[0])])
	if ed.info.about == "": say.call(false, "Tell players what is in the pack: Menu, then Name and about")
	return out
## Something else is right under it.
static func _rests(ed: MapEditor, k: int, o: Dictionary, at: Vector3, low: float) -> bool:
	var r: float = ed.box(o)[0].length()
	for q in ed.layer.things:
		if q == k: continue
		var p: Dictionary = ed.layer.things[q]
		if absf(p.at[0] - o.at[0]) > r + 6.0 or absf(p.at[2] - o.at[2]) > r + 6.0: continue
		var b: Array = ed.box(p)
		if Vector2(p.at[0] - at.x, p.at[2] - at.z).length() < r + b[0].length() and p.at[1] + b[0].length() > low - 0.3: return true
	return false
static func note(list: Array) -> String:
	var bad := list.filter(func(a): return a.bad).size()
	return "%d to fix" % bad if bad > 0 else "%d tips" % list.size() if list.size() > 1 else "1 tip" if list.size() == 1 else "All good"
