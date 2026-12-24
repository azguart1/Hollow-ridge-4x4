class_name FlyManyTest
extends RoadsTest
## A drawing with very many trails: --bigroads=many --file=DRAWING. Open it, move, delete, undo, and how long that takes.
func many() -> void:
	ed = main.roads; ed.fly.on = true; await ed.open(); var P := ed.plan; var before := P.state(); ok("the file opens", ed.open_drawing(arg("file"))); var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arg("file"))); ok("all of it is there", P.lines.size() == d.lines.size(), "%d lines" % P.lines.size())
	var C := P.lines.filter(func(l): return l.get("by", "") == "Claude"); var n := {}; var wrong := []; var tops := {}
	for l in C:
		var f := ed._facts_of(l); var g: String = l.name.get_slice("(", 1).trim_suffix(")"); n[g] = n.get(g, 0) + 1; var t: Array = {"easy": [0.0, 0.2], "medium": [0.17, 0.34], "difficult": [0.35, 0.51], "extreme": [0.53, 0.81]}[g]
		if f.top < t[0] or f.top > t[1]: wrong.append([l.name, snappedf(f.top, 0.01)])
		for w in f.water: if w.deep > 0.75: wrong.append([l.name, "water", w.deep])
	ok("the game sees the same steepness", wrong.is_empty(), str(wrong)); print(n)
	var l: Dictionary = C[10]; var id: String = l.id; var e: Array = l.points[l.points.size() / 2]; ed.fly.look_from(Vector3(e[0], main.world.height(e[0], e[1]) + 40.0, e[1] + 45.0), Vector3(e[0], main.world.height(e[0], e[1]), e[1])); ed.fly.place(); ed.pick("edit"); await frames(3)
	var t0 := Time.get_ticks_usec(); for k in 10: ed.move(at(e[0], e[1]) + Vector2(k, 0))
	print("pointer %.1f ms" % ((Time.get_ticks_usec() - t0) / 10000.0)); var x0: float = e[0]; await drag(at(e[0], e[1]), at(e[0], e[1]) + Vector2(80, 10)); var now: Dictionary = P.lines.filter(func(q): return q.id == id)[0]; ok("move a point of one of them", now.points.any(func(q): return absf(q[0] - x0) < 90.0) and JSON.stringify(now.points) != JSON.stringify(d.lines.filter(func(q): return q.id == id)[0].points))
	await key(KEY_Z, true); await frames(3); var k0 := P.lines.size(); ed._choose(P.lines.filter(func(q): return q.id == id)[0]); await frames(3); t0 = Time.get_ticks_usec(); await press("Delete road"); print("delete %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0)); ok("delete it", P.lines.size() == k0 - 1); t0 = Time.get_ticks_usec(); await press("Undo"); print("undo %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0)); ok("undo", P.lines.size() == k0)
	await press("Undo"); ok("Undo also goes back to the old drawing", JSON.stringify(JSON.parse_string(P.state())) == JSON.stringify(JSON.parse_string(before))); await press("Redo"); ok("and Redo", P.lines.size() == k0); print("MANY DONE %d bad" % bad); get_tree().quit()
