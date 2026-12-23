class_name Volume
## The sound sliders. Every kind of sound plays on an audio bus of its own, and settings.sound holds how loud each one is, 0 to 1. 1 is how it was mixed.
const KINDS := ["Everything", "Engine", "Tires", "Mud and water", "Logs and hits", "Winch and trailer", "Outside", "Menu"]

static func of(settings: Dictionary, k: String) -> float:
	var d = settings.get("sound"); var v = d.get(k, 1.0) if d is Dictionary else 1.0
	return clampf(float(v), 0.0, 1.0) if v is float or v is int else 1.0
static func put(settings: Dictionary, k: String, v: float) -> void:
	if not settings.get("sound") is Dictionary: settings.sound = {}
	settings.sound[k] = clampf(v, 0.0, 1.0); apply(settings)
static func apply(settings: Dictionary) -> void:
	for k in KINDS:
		var i := AudioServer.get_bus_index(bus(k)); var v := of(settings, k)
		AudioServer.set_bus_mute(i, v <= 0.001); AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v * v, 0.0001)))      # squared, because that is how ears count
## The name of the bus for this kind of sound. It is made when it is not there yet.
static func bus(k: String) -> StringName:
	if k == "Everything": return &"Master"
	if AudioServer.get_bus_index(k) < 0: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, k); AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	return k
