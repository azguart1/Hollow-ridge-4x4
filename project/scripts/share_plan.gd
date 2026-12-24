class_name SharePlan
## Trails as one piece of text that fits in a message: a friend adds them to his own drawing, and tools/trails_in.py reads them too.
## Only what was drawn or moved goes along, never the main roads as they came with the game. It is data: nothing in it is ever run.
const HEAD := "HRT1:"
const TAIL := ":END"
const MOST := 2000000
# what one message may hold. Far more than anybody draws; without it a small text could keep the game busy for hours
const MOST_LINES := 2000
const MOST_POINTS := 50000
const MOST_LONG := 1000000.0      # metres of all lines together
const MOST_MARKS := 1000        # of each kind
const LINK_MOST := 6000          # a longer web address is refused by some browsers and by GitHub
const PAGE_MOST := 65000         # GitHub takes no longer report than 65,536 letters
const ME := "user://roads_me.txt"
const REPO := "https://github.com/azguart1/Hollow-ridge-4x4/issues/new"

## A short random name for this computer, so that sending twice replaces instead of doubling.
static func me() -> String:
	var s := FileAccess.get_file_as_string(ME) if FileAccess.file_exists(ME) else ""
	if s.length() == 10 and s.is_valid_hex_number(): return s
	s = Crypto.new().generate_random_bytes(5).hex_encode(); var f := FileAccess.open(ME, FileAccess.WRITE)
	if f: f.store_string(s); f.close()
	return s
static func is_main(l: Dictionary) -> bool: return str(l.id).begins_with("main")
static func _same(a: Dictionary, b: Dictionary) -> bool: return a.kind == b.kind and a.name == b.name and JSON.stringify(a.points) == JSON.stringify(b.points)
static func _find(a: Array, id: String): 
	for l in a: if str(l.id) == id: return l
	return null
## The main roads as they came with the map.
static func base(w: BigWorld) -> Array:
	var p := RoadPlan.new(w); p.take(FileAccess.get_file_as_string(w.folder + "/main_roads.json")); return p.lines

static func pack(plan: RoadPlan, who: String, by: String) -> String:
	var b := base(plan.world); var L := []; var gone := []; var kinds := RoadPlan.KIND.keys()
	for l in plan.lines:
		if is_main(l): var o = _find(b, l.id); if o != null and _same(l, o): continue
		var d := []; var x := 0; var z := 0
		for q in l.points: var a := roundi(q[0] * 10.0); var c := roundi(q[1] * 10.0); d.append(a - x); d.append(c - z); x = a; z = c
		L.append([l.id, kinds.find(l.kind), l.name, l.get("who", who), l.get("by", by), d])
	for o in b: if _find(plan.lines, o.id) == null: gone.append(o.id)
	var tag := func(o): var e: Dictionary = o.duplicate(); e.who = o.get("who", who); e.by = o.get("by", by); return e
	var raw := JSON.stringify({"v": 1, "map": plan.world.info.id, "who": who, "by": by, "lines": L, "crossings": plan.crossings.map(tag), "places": plan.places.map(tag), "notes": plan.notes.map(tag), "gone": gone}, "", false).to_utf8_buffer()
	return "%s%d:%s:%s%s" % [HEAD, raw.size(), _sum(raw), Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE)).replace("+", "-").replace("/", "_").replace("=", ""), TAIL]
static func _sum(b: PackedByteArray) -> String: var h := HashingContext.new(); h.start(HashingContext.HASH_MD5); h.update(b); return h.finish().hex_encode().left(8)
## Finds the text anywhere in a message and opens it. {} when there is none, or a part is missing.
static func unpack(s: String) -> Dictionary:
	var i := s.rfind(HEAD); var j := s.find(TAIL, i + 1)
	if i < 0 or j < 0 or j - i > MOST: return {}
	var t := s.substr(i + HEAD.length(), j - i - HEAD.length())
	for c in [" ", "\n", "\r", "\t", "`", ">"]: t = t.replace(c, "")
	var p := t.split(":")
	if p.size() != 3 or not p[0].is_valid_int() or int(p[0]) < 2 or int(p[0]) > MOST: return {}
	var e := p[2].replace("-", "+").replace("_", "/")
	for c in e: if not (c >= "a" and c <= "z" or c >= "A" and c <= "Z" or c >= "0" and c <= "9" or c == "+" or c == "/"): return {}
	if e.length() % 4 == 1: return {}
	while e.length() % 4: e += "="
	var z := Marshalls.base64_to_raw(e)
	if z.is_empty(): return {}
	var raw := z.decompress(int(p[0]), FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != int(p[0]) or _sum(raw) != p[1]: return {}
	var J := JSON.new()
	if J.parse(raw.get_string_from_utf8()) != OK or not J.data is Dictionary: return {}
	var d: Dictionary = J.data; var L := []; var kinds := RoadPlan.KIND.keys()
	if d.get("v") != 1.0 or not d.get("map") is String or not d.get("who") is String or not d.get("lines") is Array: return {}
	for l in d.lines:
		if not l is Array or l.size() != 6 or not l[0] is String or l[0] == "" or not RoadPlan._num(l[1]) or not l[5] is Array: continue
		var pts := []; var x := 0.0; var y := 0.0
		for k in range(0, l[5].size() - 1, 2):
			if not RoadPlan._num(l[5][k]) or not RoadPlan._num(l[5][k + 1]): break
			x = clampf(x + l[5][k], -1e5, 1e5); y = clampf(y + l[5][k + 1], -1e5, 1e5); pts.append([x / 10.0, y / 10.0])
		L.append({"id": l[0], "kind": kinds[clampi(int(l[1]), 0, kinds.size() - 1)], "name": str(l[2]), "who": str(l[3]), "by": str(l[4]), "points": pts})
	if too_much(L, [d.get("crossings"), d.get("places"), d.get("notes")]): return {}
	return {"map": d.map, "who": d.who.left(12), "by": RoadPlan._str(d.get("by"), 24), "drawing": JSON.stringify({"format": "hollow_ridge_roads", "lines": L, "crossings": d.get("crossings"), "places": d.get("places"), "notes": d.get("notes")})}
## More than the map screen can work with? Lines as in RoadPlan, and the lists of marks.
static func too_much(L: Array, marks: Array) -> bool:
	if L.size() > MOST_LINES or marks.any(func(m): return m is Array and m.size() > MOST_MARKS): return true
	var many := 0; var far := 0.0
	for l in L:
		many += l.points.size()
		if many > MOST_POINTS: return true
		for i in range(1, l.points.size()): far += Vector2(l.points[i][0] - l.points[i - 1][0], l.points[i][1] - l.points[i - 1][1]).length()
	return far > MOST_LONG
## Puts a friend's trails into this drawing. What he sent before is replaced, what we drew stays as it is.
static func add(plan: RoadPlan, d: Dictionary, who: String) -> Dictionary:
	var other := RoadPlan.new(plan.world)
	if not other.take(d.drawing): return {"new": 0, "changed": 0, "gone": 0, "marks": 0}      # not a drawing: his older trails stay
	var b := base(plan.world); var n := {"new": 0, "changed": 0, "gone": 0, "marks": 0}; var sent := {}
	for l in other.lines:
		sent[l.id] = true; var o = _find(plan.lines, l.id)
		if is_main(l):
			var was = _find(b, l.id)
			if o == null or was == null or not _same(o, was) or _same(l, o): continue      # ours was moved or taken out too: that stays
			l.erase("who"); l.erase("by"); plan.lines[plan.lines.find(o)] = l; n.changed += 1
		elif o == null:
			if l.get("who", "") != who: plan.lines.append(l); n.new += 1      # one of ours that we took out does not come back
		elif o.get("who", who) != who and not _same(l, o): plan.lines[plan.lines.find(o)] = l; n.changed += 1
	if d.who != who:
		var left := plan.lines.filter(func(l): return is_main(l) or l.get("who", who) != d.who or sent.has(l.id)); n.gone = plan.lines.size() - left.size(); plan.lines = left
	for k in ["crossings", "places", "notes"]:
		var a: Array = plan.get(k); var had := a.duplicate(); var near := func(l: Array, o: Dictionary) -> bool: return l.any(func(q): return absf(q.x - o.x) < 3.0 and absf(q.z - o.z) < 3.0 and q.get("text", q.get("name", "")) == o.get("text", o.get("name", "")))
		if d.who != who: a = a.filter(func(o): return o.get("who", who) != d.who)
		for o in other.get(k):
			if o.get("who", "") == who or near.call(a, o): continue
			a = a.filter(func(q): return q.get("id", "") != o.get("id", "-")); a.append(o); n.marks += int(not near.call(had, o))
		plan.set(k, a)
	return n
static func count(plan: RoadPlan) -> int: return plan.lines.filter(func(l): return not is_main(l)).size()
## The GitHub page with everything filled in; when the text is too long for an address, the page says to paste it.
static func link(code: String, by: String, n: int) -> String:
	var title := "Trails from %s (%d)" % [by, n]; var full := "Trails for the big map. Press the green button to send them.\n\n```\n%s\n```" % code
	var u := "%s?title=%s&body=%s" % [REPO, title.uri_encode(), full.uri_encode()]
	return u if u.length() <= LINK_MOST else "%s?title=%s&body=%s" % [REPO, title.uri_encode(), "The trails are on your clipboard: click under this line and press Ctrl+V. Then press the green button.\n\n".uri_encode()]
static func fits(code: String, by: String, n: int) -> bool: return link(code, by, n).contains(HEAD.uri_encode())
