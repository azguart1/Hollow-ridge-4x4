extends SceneTree
## Records one engine out of the game's own code, for demo.py: idle 0-5, medium 5-10, hard pull 10-16, a drive 16.5-29 seconds.
## godot --headless --path . --max-fps 60 -s tools/sound/record.gd -- v8 B OUT.raw
var e; var cap; var t := 0.0; var f: FileAccess; var from
const D := [[0,800,0],[5,800,0],[5.3,1700,.35],[10,1850,.35],[10.05,1500,1],[13,4300,1],[13.15,2900,.2],[13.4,3000,1],[15.6,4300,1],[16,4200,0],[16.5,800,0],[17.6,800,0],[17.8,1500,.6],[19.6,2900,.7],[19.8,1900,.15],[20.1,1950,.7],[22,2900,.75],[22.2,2000,.15],[22.5,2050,.45],[24.2,2300,.3],[24.4,2300,1],[26,3600,1],[26.1,3550,0],[28.3,1000,0],[29.2,800,0]]
func _initialize() -> void:
	from = Time.get_ticks_usec(); var a := OS.get_cmdline_user_args(); f = FileAccess.open(a[2], FileAccess.WRITE)
	cap = AudioEffectCapture.new(); cap.buffer_length = 3.0; AudioServer.add_bus_effect(0, cap); e = load("res://scripts/engine_sound.gd").new(a[0], a[1])
func _process(dt: float) -> bool:
	if e.voices.is_empty(): e.start(root)
	t = (Time.get_ticks_usec() - from) * 1e-6; var i := 0
	while i < D.size() - 2 and D[i + 1][0] <= t: i += 1
	var u := clampf((t - D[i][0]) / (D[i + 1][0] - D[i][0]), 0, 1); var r := lerpf(D[i][1], D[i + 1][1], u); var g := lerpf(D[i][2], D[i + 1][2], u)
	e.run(dt, r, g, true)
	f.store_buffer(cap.get_buffer(cap.get_frames_available()).to_byte_array()); return t > 29.6
