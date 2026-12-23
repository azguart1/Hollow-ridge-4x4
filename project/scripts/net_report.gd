class_name NetReport
extends Node
## Keeps a plain story of the last time we joined or hosted, so a failed try can be read, copied and sent to a friend. It holds the player names, the
## address that was typed and what happened, nothing else. Also in user://connection_report.txt.

const FILE := "user://connection_report.txt"
const STAGES := ["start", "found", "answer", "linked", "players", "jobs", "logs", "in"]
const SAID := {"start": "Asked to join", "found": "Address found", "answer": "First answer from the host", "linked": "Connection made", "players": "Version accepted, player list here", "jobs": "Objectives here", "logs": "Logs here", "in": "In the game"}
const HOST_SAID := {"linked": "reached this PC, but did not get further", "players": "got in, still loading", "in": "in the game"}
var net: Net
var hosting := false
var typed := ""
var reached := {}               # stage -> ms after the start
var notes: Array[String] = []   # everything worth telling, in order
var ending := ""
var guests := {}                # host: player number -> {name, stage, gone, ms}
var heard := 0                  # host: datagrams that came in from anybody
var own := 0                    # and how many of those we sent to ourselves, to test the port
var _t0 := 0
var _ping := -1
var _counts := ""
var _next := 0.0

func ms() -> int: return Time.get_ticks_msec() - _t0
func start(host_: bool, address := "") -> void:
	hosting = host_; typed = address; reached = {}; notes = []; ending = ""; guests = {}; heard = 0; own = 0; _ping = -1; _counts = ""; _t0 = Time.get_ticks_msec()
	if not host_: reach("start")
	else: add("Hosting on port %d" % Net.PORT)
func stage() -> String: return "" if reached.is_empty() else reached.keys()[-1]
func add(s: String) -> void:
	notes.append("%7d ms  %s" % [ms(), s])
	if notes.size() > 60: notes.remove_at(1)
	save()
func reach(what: String, more := "") -> void:
	if hosting or ending != "" or reached.has(what) or _t0 == 0: return
	reached[what] = ms(); add(SAID[what] + more)
	if what in ["jobs", "logs"] and reached.has("jobs") and reached.has("logs"):
		reach("in"); net.patience(1, false); _reached.rpc_id(1, "in")
func end(why: String) -> void:
	if _t0 == 0 or ending != "": return
	_count(); ending = why; add("End: " + why)
func save() -> void:
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f: f.store_string(text())
## The numbers, while the link is still there.
func _count() -> void:
	if net.trip.has(1): _ping = roundi(net.trip[1] * 2.0)
	var l := net.link
	if l: _counts = "Sent %d pieces, %d bytes. Received %d pieces, %d bytes. Largest piece %d bytes.%s" % [l.sent, l.sent_bytes, l.got, l.got_bytes, l.biggest, " Last heard from the host %.1f s before this." % ((Time.get_ticks_msec() - l.last) / 1000.0) if l.last > 0 else ""]
	var p = net.multiplayer.multiplayer_peer
	if hosting and p is ENetMultiplayerPeer and p.host: heard += int(p.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_PACKETS))
func count_heard() -> int: _count(); return heard
func _process(dt: float) -> void:
	_next -= dt
	if _next > 0.0 or ending != "" or _t0 == 0: return
	_next = 1.0; var was := heard - own; _count()
	if hosting and was <= 0 and heard - own > 0 and guests.is_empty(): add("Something from outside reached this PC"); changed()
func changed() -> void: if net.main.menu and net.main.menu.page == "together": net.main.menu.net_changed.call_deferred()
func text() -> String:
	var out := ["Hollow Ridge 4x4 connection report", "Version %s, %s, %s" % [net.version(), OS.get_name(), Time.get_datetime_string_from_system(false, true)], "Player: %s" % net.main.settings.name]
	if hosting: out.append("This PC was the host. Pieces received from outside: %d" % maxi(0, heard - own))
	else: out.append("Joining: %s" % typed)
	out.append_array(notes)
	if hosting: out.append("Who knocked:"); out.append_array(knocks())
	if _counts != "": out.append(_counts)
	if _ping >= 0: out.append("Ping: %d ms" % _ping)
	return "\n".join(out) + "\n"

# ---------- the host's side
func knock(id: int) -> void:
	if guests.size() > 40: guests.erase(guests.keys()[0])
	guests[id] = {"name": "", "stage": "linked", "gone": false}; add("Somebody reached this PC"); changed()
func guest(id: int, what: String, nm := "") -> void:
	if not guests.has(id) or guests[id].stage == what and nm == guests[id].name: return
	guests[id].stage = what
	if nm != "": guests[id].name = nm
	add("%s: %s" % [_who(id), HOST_SAID.get(what, what)]); changed()
func gone(id: int) -> void:
	if guests.has(id) and not guests[id].gone: guests[id].gone = true; add("%s is gone. Last seen: %s" % [_who(id), HOST_SAID.get(guests[id].stage, guests[id].stage)]); changed()
func _who(id: int) -> String: return guests[id].name if guests[id].name != "" else "Somebody"
@rpc("any_peer", "call_remote", "reliable")
func _reached(what: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if net.hosting and what == "in" and net.players.has(id): guest(id, "in"); net.patience(id, false)
## Lines for the page.
func knocks() -> Array:
	if guests.is_empty(): return ["Nobody has knocked yet." if heard <= own else "Something reached this PC, but our answer did not get back to them."]
	var out := ["%d knocked since you started hosting." % guests.size()]
	for id in guests.keys().slice(-6): out.append("%s: %s%s" % [_who(id), HOST_SAID.get(guests[id].stage, guests[id].stage), ". Gone now" if guests[id].gone else ""])
	return out
