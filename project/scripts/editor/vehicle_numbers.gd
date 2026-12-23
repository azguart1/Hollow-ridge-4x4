class_name VehicleNumbers
## What a truck will be like, worked out from its numbers with the same rules truck.gd drives by, and what is wrong with it, in plain words.

const G := 9.81
## Everything the editor shows. `s` is a truck as TruckLibrary reads it.
static func of(s: Dictionary) -> Dictionary:
	var o := {}; var comes: Dictionary = s.get("comes", {}); var m: float = s.mass; var ride: float = s.get("ride", 0.0); var travel: float = s.get("travel", 0.5) + 0.07 * comes.get("lift", 0); var r: float = s.radius + 0.035 * comes.get("tires", 0); var lift: float = s.lift * comes.get("lift", 0); var gearing: float = s.get("gearing", 1.0)
	var ground: float = 0.03 - ride - lift - r - 0.0406 * comes.get("lift", 0)      # how far below the frame the tires touch, standing still
	o.ground = ground; o.top = 0.0; o.belly = 9.0; o.f = 0.0; o.r = 0.0
	var hull: Array = s.get("hull", [])
	if hull.is_empty() and s.kind in ["wagon", "army"]: for c in TruckModel.hull(s): hull.append({"size": c.shape.size, "at": c.position}); c.free()
	o.wide = 0.0
	for h in hull:
		var y: float = h.at.y - h.size.y * 0.5; o.belly = minf(o.belly, y - ground); o.top = maxf(o.top, h.at.y + h.size.y * 0.5 - ground); o.f = minf(o.f, h.at.z - h.size.z * 0.5); o.r = maxf(o.r, h.at.z + h.size.z * 0.5); o.wide = maxf(o.wide, h.size.x)
	o.long = o.r - o.f; o.axle = maxf(r - 0.16, 0.05)
	# side to side: the weight must stay above the tires. Soft springs let it lean out further
	var com: float = s.weight_height - ground - s.get("planted", 0.5) * (Truck.SETTLE * ((s.lift + 0.07) * comes.get("lift", 0) + 0.05 * comes.get("tires", 0)) + 0.03 * comes.get("armor", 0));      # see Truck.weight_y
	o.com = com; var half: float = s.track * 0.5; var soft := 0.35 * com * 0.42 * travel / (half * half * 1.44); var a := atan(half / com); for i in 20: a = atan(maxf(half - com * soft * sin(a), 0.05) / com)
	o.tip = rad_to_deg(a); o.tip_back = rad_to_deg(atan(maxf(s.base * 0.5 - s.get("weight_back", 0.05), 0.1) / com)); o.tip_front = rad_to_deg(atan(maxf(s.base * 0.5 + s.get("weight_back", 0.05), 0.1) / com))
	# up a hill in low range: strong enough, grippy enough, and not over backward
	var push: float = s.torque * (1.0 + 0.22 * comes.get("engine", 0)) * Truck.LOW_SET[0] * Truck.FINAL * 2.6 * gearing / 0.45; o.pull = push / (m * G); var strong := rad_to_deg(asin(clampf(o.pull * 0.72 - 0.05, 0.0, 1.0))); var grip: float = 39.0 + 2.0 * comes.get("tires", 0); o.climb = minf(minf(strong, grip), o.tip_back - 12.0); o.climb_why = "power" if strong < grip and strong < o.tip_back - 12.0 else "balance" if o.tip_back - 12.0 < grip else "grip"
	# corners of the body against the ground
	var fz: float = -s.base * 0.5; var low := 9.0; var lowr := 9.0
	for h in hull:
		var y: float = h.at.y - h.size.y * 0.5 - ground
		if h.at.z - h.size.z * 0.5 < o.f + 0.15: low = minf(low, y)
		if h.at.z + h.size.z * 0.5 > o.r - 0.15: lowr = minf(lowr, y)
	o.approach = rad_to_deg(atan2(low, maxf(fz - r * 0.6 - o.f, 0.02))); o.leave = rad_to_deg(atan2(lowr, maxf(o.r + fz - r * 0.6, 0.02)))
	# top speed: where the engine's push equals the wind, the tires and the dirt
	var top := 0.0
	for g in Truck.GEARS:
		var v := 1.0
		while v < 90.0:
			var rt: float = g * Truck.FINAL * gearing; var rpm := v / r * rt * 9.549; var x := (maxf(rpm, 1500.0) - 2500.0) / 3400.0
			if rpm > Truck.REDLINE - 60.0 or s.torque * Truck.HIGH_PULL * (1.0 - x * x * 0.7) * rt / r < 0.95 * v * v + m * G * 0.022: break
			v += 0.5
		top = maxf(top, v)
	o.speed = top * 2.237; o.quick = s.torque / m
	o.bars = {"climb": clampf((o.climb - 15.0) / 27.0 * 0.75 + (minf(o.pull, 3.2) - 0.8) * 0.1, 0.03, 1.0), "stability": clampf((o.tip - 24.0) / 40.0, 0.03, 1.0), "speed": clampf((o.speed - 35.0) / 110.0 * 0.6 + (o.quick - 0.1) * 1.6, 0.03, 1.0), "clearance": clampf((minf(o.belly, o.axle + 0.3) - 0.15) / 0.6 * 0.6 + clampf((minf(o.approach, 90.0) - 20.0) / 60.0, 0.0, 1.0) * 0.2 + (travel - 0.3) * 0.33, 0.03, 1.0)}
	var worth := 0.0
	for k in comes: for i in int(comes[k]): worth += Truck.UPGRADES[k].costs[i] * 0.8
	o.worth = clampf(roundf((-5400.0 + 6000.0 * o.bars.climb + 3000.0 * o.bars.stability + 7000.0 * o.bars.speed - 1500.0 + 4000.0 * o.bars.clearance + maxf(m - 1500.0, 0.0) * 0.9 + worth) / 100.0) * 100.0, 500.0, 60000.0)
	return o
const BARS := {"climb": ["Climb", "How steep a hill it gets up. Power, grip and balance."], "stability": ["Stability", "How far it leans before it falls over. Wide and low is steady."], "speed": ["Speed", "How fast it goes, and how quickly it gets there."], "clearance": ["Clearance", "How big a rock fits under it, and how steep a ledge its nose clears."]}

## What a careful friend would tell you about this truck: [[how bad (2 = will not work well, 1 = think about it, 0 = good), what, what to do], ...]
static func check(s: Dictionary, o := {}) -> Array:
	if o.is_empty(): o = of(s)
	var out := []; var say := func(bad: int, what: String, how := "") -> void: out.append([bad, what, how])
	var r: float = s.radius; var half: float = s.track * 0.5; var tw: float = (s.kit.tire_wide if s.has("kit") else 0.32) * 0.5; var bw: float = s.kit.width * 0.5 if s.has("kit") else o.wide * 0.5
	if s.base < r * 2.0 + 0.25: say.call(2, "The front and back tires touch each other", "Move the axles apart, or use smaller tires.")
	if half - tw < 0.46 and s.has("kit") or half - tw < 0.3: say.call(2, "The wheels stand inside the frame", "Move the wheels apart, or make the tires narrower.")
	elif half + tw < bw - 0.2: say.call(1, "The wheels sit deep under the body", "Wheels further apart also make it steadier.")
	elif half - tw > bw + 0.12: say.call(1, "The wheels stand out next to the body", "Make the body wider, or move the wheels in.")
	if s.has("kit") and s.kit.nose < r * 0.75: say.call(1, "The front tires stick out ahead of the body", "That climbs well, but looks odd. A longer nose hides them.")
	var gap: float = o.belly - r * 2.0
	if gap > 0.12: say.call(2 if gap > 0.35 else 1, "The body floats above its wheels", "Lower the ride height, or use bigger tires.")
	if o.belly < 0.22: say.call(2, "The belly nearly touches the ground", "Raise the ride height, or use bigger tires.")
	if s.has("kit"):
		var p := VehicleKit.plan(s); var hub: float = 0.37 - s.get("ride", 0.0) + 0.58 * (s.get("travel", 0.5) - 0.5); var into: float = hub - 0.12 + r - p.top
		if into > 0.24: say.call(1, "The tires rub in the fenders over big bumps", "Raise the ride height, or open the wheel openings more.")
	if o.tip < 28.0: say.call(2, "It falls over on a 25° side slope", "Lower the weight, or move the wheels apart. It goes at %d°." % roundi(o.tip))
	elif o.tip < 40.0: say.call(1, "It is tippy: it falls over at %d°, and in fast turns" % roundi(o.tip), "Lower the weight, or move the wheels apart.")
	if o.climb < 20.0: say.call(2, "It will not get up most hills", {"power": "Give it more power, shorter gears or less weight.", "balance": "It would fall over backward. Lower the weight, or move the axles apart.", "grip": "Lockers or better tires help."}[o.climb_why])
	elif o.climb_why == "balance" and o.climb < 33.0: say.call(1, "On steep hills it may fall over backward", "Lower the weight, or move the axles apart.")
	if o.approach < 22.0: say.call(1, "The nose scrapes on steep ground", "A shorter nose or more ride height helps.")
	if o.leave < 18.0: say.call(1, "The tail scrapes when you drive off a ledge", "A shorter tail or more ride height helps.")
	if o.long > 8.0 or o.wide > 2.5 or o.top > 3.7: say.call(2, "It is too big for the trails (%.1f long, %.1f wide, %.1f high)" % [o.long, o.wide, o.top], "The narrow trails fit about 2.2 m wide and 6 m long.")
	if s.torque / s.mass > 0.42: say.call(1, "It has more power than its tires can use", "It will mostly spin its wheels.")
	if s.has("own_model"):
		var c := VehicleGlb.check(VehicleGlb.how[s.model].file)
		if c.wrong != "": say.call(2, "The model cannot be used: " + c.wrong, "")
		elif c.tris > 120000: say.call(1, "The model is heavy: %d thousand triangles" % (c.tris / 1000), "Slower PCs may stutter. 60 thousand is plenty.")
		var have := TruckGlb._load(s.model)
		if not have.has("body"): say.call(2, "No piece is set as the body", "Choose Body for the main pieces on the Model page.")
		if not have.has("wheel_fl"): say.call(1, "No wheels picked, so it gets the game's own tires", "Set the wheels on the Model page.")
	var w: float = o.worth; var pr: float = s.price
	if pr < w * 0.6: say.call(1, "Too good for its price", "Trucks like this cost about $%d." % int(w))
	elif pr > w * 1.9: say.call(1, "Expensive for what it does", "Trucks like this cost about $%d." % int(w))
	if out.is_empty(): say.call(0, "Everything looks fine", "Take it for a test drive.")
	out.sort_custom(func(a, b): return a[0] > b[0]); return out
