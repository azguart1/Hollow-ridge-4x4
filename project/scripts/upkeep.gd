class_name Upkeep
extends RefCounted
## Keeping trucks alive on the trail: repair kits, fuel, jerry cans, and lending a hand to a friend parked next to you.

const KIT_COST := 150
const CAN_COST := 50
const MOST := 3                 # kits and cans one truck can carry, of each
const FULL_TANK_COST := 40
const PATCH := 0.5              # how much damage a kit takes off
const PATCHED := 0.25           # and the best it can do; the garage does the rest
const CAN := 0.4                # a jerry can is this much of a tank
const TANK_SECS := 700.0        # seconds of full power in a tank
const REACH := 7.0
var main
var job := ""                   # "repair", "pour" or "pump" while the button is held
var done := 0.0                 # 0 to 1
var _for := 0                   # who it is for: 0 is our own truck
var _locked := false            # wait for the button to come up before starting another

func fuel_on() -> bool: return main.net.fuel_on if main.net.on and not main.net.hosting else main.settings.fuel
func pump() -> Vector3:
	var c: Array = main.world.data.camp; return Vector3(c[0] + 8.6, c[1], c[2] - 6.5)
func at_pump() -> bool: return Vector2(main.truck.global_position.x - pump().x, main.truck.global_position.z - pump().z).length() < REACH
## Burn fuel. Called by the truck on every physics step.
func burn(t: Truck, gas: float, dt: float) -> void:
	if fuel_on(): t.fuel = maxf(0.0, t.fuel - dt * (0.08 + gas * t.rpm / 2500.0) / TANK_SECS)
## The friend next to us who needs it most: 0 when it is ourselves, -1 when nobody does.
func who_needs(kind: String) -> int:
	var t: Truck = main.truck; var need := func(x: Truck) -> float: return x.damage - PATCHED if kind == "repair" else 0.75 - x.fuel
	var best := -1; var worst := 0.02
	if need.call(t) > worst: best = 0; worst = need.call(t)
	var all: Dictionary = main.net.others()      # friends and stranded trucks
	for id in all:
		var g: Truck = all[id]
		if g.visible and g.global_position.distance_to(t.global_position) < REACH and need.call(g) > worst: best = id; worst = need.call(g)
	return best
func can_do(kind: String) -> bool:
	var t: Truck = main.truck
	if t.linear_velocity.length() > 0.8 or main.net.held(): return false
	if kind == "repair": return (main.save.kits > 0 or main.net.haul.depot("kits")) and who_needs(kind) != -1
	if kind == "pump": return fuel_on() and at_pump() and t.fuel < 0.98
	return fuel_on() and (main.save.cans > 0 or main.net.haul.depot("fuel")) and who_needs(kind) != -1
func step(dt: float, fix: bool, pour: bool) -> void:
	if not fix and not pour: job = ""; done = 0.0; _locked = false; return
	if _locked: return
	var want := "repair" if fix else "pump" if can_do("pump") else "pour"
	if not can_do(want):
		if job != "" or done == 0.0 and Time.get_ticks_msec() > _quiet: _explain(want)
		job = ""; done = 0.0; _locked = true; return
	if job != want: job = want; done = 0.0; _for = who_needs(want) if want != "pump" else 0; main.snd.click.play()
	done += dt / {"repair": 4.0, "pour": 3.0, "pump": 2.5}[want]
	if done >= 1.0: _finish()
var _quiet := 0
func _explain(kind: String) -> void:
	_quiet = Time.get_ticks_msec() + 1500
	if main.truck.linear_velocity.length() > 0.8: main.hud.toast("Stop first", "")
	elif kind == "repair": main.hud.toast("No repair kits", "Buy some at the garage before you head out") if main.save.kits < 1 else main.hud.toast("Nothing a kit can fix", "The garage does the rest")
	elif not fuel_on(): main.hud.toast("Fuel is switched off", "Turn it on under Controls")
	elif main.save.cans < 1: main.hud.toast("No jerry cans", "Buy some at the garage, or fill up at the camp pump")
	else: main.hud.toast("Nobody here needs fuel", "")
func _finish() -> void:
	var t: Truck = main.truck; var kind := job; job = ""; done = 0.0; _locked = true; main.snd.chime.play()
	match kind:
		"pump":
			var cost := mini(ceili((1.0 - t.fuel) * FULL_TANK_COST), int(main.save.money)); main.save.money -= cost; t.fuel = 1.0; main.hud.toast("Tank is full", "-$%d" % cost)
		"repair":
			var d: Trailer = main.net.haul.depot("kits")      # the service trailer first
			if d: main.net.haul.use(d, "kits")
			else: main.save.kits -= 1
			if _for == 0: patch(t); main.hud.toast("Patched up", "Good enough to limp out")
			else: main.jobs.lent.kits += int(d == null); main.net.lend(_for, "repair"); main.hud.toast("You patched up %s" % main.net.who(_for), "")
		"pour":
			var d: Trailer = main.net.haul.depot("fuel")
			if d: main.net.haul.use(d, "fuel")
			else: main.save.cans -= 1
			if _for == 0: t.fuel = minf(1.0, t.fuel + CAN); main.hud.toast("Fuel added", "")
			else: main.jobs.lent.cans += int(d == null); main.net.lend(_for, "pour"); main.hud.toast("You gave %s fuel" % main.net.who(_for), "")
	main.store()
static func patch(t: Truck) -> void: t.damage = maxf(minf(t.damage, PATCHED), t.damage - PATCH); TruckModel.dent(t.body_node, t.damage)
## A friend helped us.
func received(kind: String, from: String) -> void:
	var t: Truck = main.truck; main.snd.chime.play()
	if kind == "repair": patch(t); main.hud.toast("%s patched you up" % from, "")
	else: t.fuel = minf(1.0, t.fuel + CAN); main.hud.toast("%s gave you fuel" % from, "")
	main.store()

## The line at the bottom of the screen, when something needs doing.
func line() -> String:
	var t: Truck = main.truck; var v: String = main.say("V", "right stick"); var b: String = main.say("B", "left stick")
	if job != "": return {"repair": "Repairing", "pour": "Pouring fuel", "pump": "Filling up"}[job] + ("" if _for == 0 else " %s's truck" % main.net.who(_for)) + "..."
	if t.dead():
		if can_do("repair"): return "Your truck is dead. Hold %s to use a repair kit" % v
		return "Your truck is dead. " + ("A friend can patch it, or tow you" if main.net.crewed() else "The pause menu can tow you back to camp")
	if fuel_on() and t.fuel <= 0.0:
		if can_do("pump") or can_do("pour"): return "Out of fuel. Hold %s to fill up" % b
		return "Out of fuel. " + ("A friend can share a can, or tow you" if main.net.crewed() else "The pause menu can tow you back to camp")
	if t.linear_velocity.length() < 0.8:
		if can_do("pump"): return "Hold %s to fill up at the pump" % b
		for kind in ["repair", "pour"]:
			if not can_do(kind): continue
			var id := who_needs(kind); var g: Truck = main.net.other(id)
			if g and (g.dead() if kind == "repair" else g.fuel < 0.3): return ("Hold %s to patch up %s" % [v, main.net.who(id)]) if kind == "repair" else ("Hold %s to give %s fuel" % [b, main.net.who(id)])
	return ""
