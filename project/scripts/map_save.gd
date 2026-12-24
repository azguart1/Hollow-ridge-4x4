class_name MapSave
## One save, several maps. Money, trucks, parts, kits and objectives done are shared. What belongs to one map is kept apart for each: see KEYS.
## On the disk the normal map's things stay where they always were, at the top of the file, and the others are under "maps", by the name of their folder:
## an old save needs no change, and an older game that opens a new save still finds its own things.
## While playing, the things of the map we are on are at the top, so the rest of the game never has to know about this. The normal map's wait under HOME meanwhile, which is never written to the disk.

const KEYS := ["found", "crates", "trails", "sides", "ways", "flags", "board", "trailer", "parked"]
const HOME := "_home"
const MOST := 32                # maps one save remembers
static func id() -> String: return World.map_folder.get_file()
## From how it is on the disk to how it is while playing on this map.
static func enter(save: Dictionary, map: String, plain: Dictionary) -> void:
	if not save.get("maps") is Dictionary: save.maps = {}
	for m in save.maps.keys(): if not save.maps[m] is Dictionary or not m is String or m == "" or m.length() > 64: save.maps.erase(m)
	save.erase(HOME)
	if map == "": return
	var here: Dictionary = save.maps.get(map, {}); var home := {}
	for k in KEYS: home[k] = save.get(k, plain[k]); var v = here.get(k); save[k] = v if typeof(v) == typeof(plain[k]) else plain[k].duplicate(true)
	save[HOME] = home
## And back: a copy to write to the disk. The save itself stays as it is.
static func disk(save: Dictionary, map: String) -> Dictionary:
	var out := save.duplicate(); out.maps = save.get("maps", {}).duplicate()
	if map == "" or not save.get(HOME) is Dictionary: out.erase(HOME); return out
	var here := {}
	for k in KEYS: here[k] = save[k]; out[k] = save[HOME][k]
	out.maps[map] = here; out.erase(HOME)
	while out.maps.size() > MOST: out.maps.erase(out.maps.keys().filter(func(m): return m != map)[0])
	return out
