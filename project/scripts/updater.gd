class_name Updater
extends Node
## Looks on GitHub for a newer version, and swaps the game file for it when the player says so.
## A release needs a tag like v0.9 and a file called HollowRidge4x4.zip with HollowRidge4x4.exe inside.

const LATEST := "https://api.github.com/repos/azguart1/Hollow-ridge-4x4/releases/latest"
const ZIP := "HollowRidge4x4.zip"
const EXE := "HollowRidge4x4.exe"
var main
var state := ""                 # "", "found", "loading", "ready" or "failed"
var version := ""
var note := ""
var _url := ""
var _sum := ""
var _size := 0
var _http: HTTPRequest
var _test := ""                 # tests point this at a pretend GitHub

func _ready() -> void:
	name = "Updater"; process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--update-test="): _test = a.get_slice("=", 1) + a.trim_prefix("--update-test=" + a.get_slice("=", 1))
	if BigLook.OWN: return      # that build must not be swapped for the normal game
	if _test == "" and (OS.has_feature("editor") or not OS.has_feature("windows") or OS.get_cmdline_user_args().size() > 0): return
	_tidy(); check()
func game_file() -> String: return OS.get_executable_path() if _test == "" else ProjectSettings.globalize_path("user://" + EXE)
## The file we replaced last time can go once the new one has started.
func _tidy() -> void:
	for k in 5:
		if not FileAccess.file_exists(game_file() + ".old") or DirAccess.remove_absolute(game_file() + ".old") == OK: return
		await get_tree().create_timer(2.0).timeout
static func newer(a: String, b: String) -> bool:
	var x := a.trim_prefix("v").split("."); var y := b.trim_prefix("v").split(".")
	for k in maxi(x.size(), y.size()):
		var p := int(x[k]) if k < x.size() else 0; var q := int(y[k]) if k < y.size() else 0
		if p != q: return p > q
	return false
func check() -> void:
	var h := HTTPRequest.new(); h.timeout = 12.0; h.body_size_limit = 4000000; add_child(h); h.request_completed.connect(_checked.bind(h))
	if h.request(_test if _test != "" else LATEST, ["Accept: application/vnd.github+json", "User-Agent: HollowRidge4x4"]) != OK: h.queue_free()
func _checked(result: int, code: int, _head: PackedStringArray, body: PackedByteArray, h: HTTPRequest) -> void:
	h.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200: return      # no internet is fine: just play
	var d = JSON.parse_string(body.get_string_from_utf8())
	if not d is Dictionary or not newer(str(d.get("tag_name", "")), main.net.version()): return
	for a in d.get("assets", []):
		if a is Dictionary and a.get("name") == ZIP:
			_url = str(a.get("browser_download_url", "")); _sum = str(a.get("digest", "")).trim_prefix("sha256:"); _size = int(a.get("size", 0))
	if _test == "" and not _url.begins_with("https://github.com/azguart1/") or _sum.length() != 64: _url = ""; return
	version = str(d.tag_name).trim_prefix("v").left(12); state = "found"; main.menu.net_changed()
func progress() -> float: return clampf(float(_http.get_downloaded_bytes()) / maxf(_size, 1), 0, 1) if state == "loading" and _http else 0.0
func start() -> void:
	if not state in ["found", "failed"] or _url == "": return
	state = "loading"; note = ""; _http = HTTPRequest.new(); _http.use_threads = true; _http.download_file = "user://update.zip"; if _size > 0: _http.body_size_limit = _size
	add_child(_http); _http.request_completed.connect(_loaded)
	if _http.request(_url, ["User-Agent: HollowRidge4x4"]) != OK: _fail("The download could not start."); return
	_watch(_http)
## A download that stands still never ends by itself. After a minute without a byte it is called off, and can be tried again.
var patience := 60.0            # tests are quicker
func _watch(h: HTTPRequest) -> void:
	var had := -1
	while is_instance_valid(h) and h == _http and state == "loading":
		if h.get_downloaded_bytes() == had: h.cancel_request(); _fail("The download stopped. Check the internet and try again."); return
		had = h.get_downloaded_bytes(); await get_tree().create_timer(patience, true, false, true).timeout
func _fail(why: String) -> void:
	state = "failed"; note = why
	if _http: _http.queue_free(); _http = null
	if FileAccess.file_exists("user://update.zip"): DirAccess.remove_absolute(ProjectSettings.globalize_path("user://update.zip"))
	main.menu.net_changed()
func _loaded(result: int, code: int, _head: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200: _fail("The download stopped. Check the internet and try again."); return
	if FileAccess.get_sha256("user://update.zip") != _sum: _fail("The download was damaged. Try again."); return
	var z := ZIPReader.new()
	if z.open("user://update.zip") != OK or not z.file_exists(EXE): _fail("The update file is not right. Tell whoever makes the game."); return
	var data := z.read_file(EXE); z.close()
	if data.size() < 1000 or data[0] != 0x4D or data[1] != 0x5A: _fail("The update file is not right. Tell whoever makes the game."); return      # every Windows program starts with MZ
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://update.zip"))
	var fresh := game_file() + ".new"; var f := FileAccess.open(fresh, FileAccess.WRITE)
	if f == null: _fail("Windows would not let the game write to its own folder. Move the game to the Desktop and try again."); return
	f.store_buffer(data); var good := f.get_error() == OK; f.close()
	f = FileAccess.open(fresh, FileAccess.READ); good = good and f != null and f.get_length() == data.size(); f = null      # the last piece is only written when the file closes
	if not good: DirAccess.remove_absolute(fresh); _fail("The disk may be full."); return
	_http.queue_free(); _http = null; state = "ready"; _swap(fresh)
## Put the new file where the old one was, then start it. The old one is kept until the new one has run.
func _swap(fresh: String) -> void:
	var exe := game_file(); main.net.leave()
	if FileAccess.file_exists(exe + ".old"): DirAccess.remove_absolute(exe + ".old")
	if DirAccess.rename_absolute(exe, exe + ".old") == OK:
		if DirAccess.rename_absolute(fresh, exe) != OK: DirAccess.rename_absolute(exe + ".old", exe); _fail("The new version could not be put in place. The old one still works."); return
		if _test == "": OS.create_process(exe, [])
	else:
		# Windows is still holding the file: let a tiny script swap it once we have closed
		var w := func(p: String) -> String: return p.replace("/", "\\")
		var bat := ProjectSettings.globalize_path("user://finish_update.bat"); var f := FileAccess.open(bat, FileAccess.WRITE)
		if f == null: _fail("The new version could not be put in place."); return
		f.store_string("@echo off\r\nfor /l %%i in (1,1,30) do (\r\n  move /y \"" + w.call(fresh) + "\" \"" + w.call(exe) + "\" >nul 2>nul && goto done\r\n  ping -n 2 127.0.0.1 >nul\r\n)\r\n:done\r\nstart \"\" \"" + w.call(exe) + "\"\r\n"); f.close()
		if _test == "": OS.create_process("cmd.exe", ["/c", w.call(bat)])
	if _test == "": get_tree().quit()
