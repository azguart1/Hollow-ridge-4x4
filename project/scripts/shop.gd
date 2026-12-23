class_name Shop
## Truck parts in the garage. What is bought stays bought (save.have); what is on the truck now is save.up, and changing that is free.
## Bigger tires need room: tires 1 fit any truck, tires 2 need lift 1, tires 3 need lift 2. Everything else goes on in any order.
const NEEDS := {"tires": ["lift", 1]}      # this part may be so many levels above that one

static func most(k: String) -> int: return Truck.UPGRADES[k].costs.size()
static func comes(id: String, k: String) -> int: return int(Truck.TRUCKS[id].get("comes", {}).get(k, 0))
static func on(save: Dictionary, id: String, k: String) -> int: return clampi(maxi(int(save.up.get(id, {}).get(k, 0)), comes(id, k)), 0, most(k))
static func owned(save: Dictionary, id: String, k: String) -> int: return clampi(maxi(int(save.have.get(id, {}).get(k, 0)), on(save, id, k)), 0, most(k))
## The highest level that fits with what else is on the truck.
static func fits(save: Dictionary, id: String, k: String) -> int: return most(k) if not NEEDS.has(k) else maxi(comes(id, k), mini(most(k), on(save, id, NEEDS[k][0]) + NEEDS[k][1]))
## What one step up would be: {"state": "full", "locked", "free" or "buy", "cost", "need"}.
static func next(save: Dictionary, id: String, k: String) -> Dictionary:
	var n := on(save, id, k)
	if n >= most(k): return {"state": "full", "cost": 0}
	if n + 1 > fits(save, id, k): return {"state": "locked", "cost": 0, "need": "%s %d" % [Truck.UPGRADES[NEEDS[k][0]].name, n + 1 - NEEDS[k][1]]}
	return {"state": "free", "cost": 0} if n < owned(save, id, k) else {"state": "buy", "cost": int(Truck.UPGRADES[k].costs[n])}
static func put(save: Dictionary, id: String, k: String, n: int) -> void:
	if not save.up.has(id): save.up[id] = {}
	if not save.have.has(id): save.have[id] = {}
	save.have[id][k] = maxi(owned(save, id, k), n); save.up[id][k] = n
## One step up. False when it does not fit or there is not enough money.
static func up(save: Dictionary, id: String, k: String) -> bool:
	var q := next(save, id, k)
	if q.state in ["full", "locked"] or int(save.money) < q.cost: return false
	save.money -= q.cost; put(save, id, k, on(save, id, k) + 1); return true
## One step down, free. Tires that no longer fit come off with it; what came off is said in the answer.
static func down(save: Dictionary, id: String, k: String) -> String:
	var n := on(save, id, k)
	if n <= comes(id, k): return ""
	put(save, id, k, n - 1); return _trim(save, id)
static func _trim(save: Dictionary, id: String) -> String:
	var said := ""
	for k in NEEDS:
		var n := fits(save, id, k)
		if on(save, id, k) > n: put(save, id, k, n); said = "%s went down to %d too: bigger ones need more lift" % [Truck.UPGRADES[k].name, n]
	return said
## A save from before: nothing bought is lost, but tires that do not fit without lift come off.
static func tidy(save: Dictionary) -> void:
	for id in save.up:
		if Truck.TRUCKS.has(id) and save.up[id] is Dictionary:
			if not save.have.get(id) is Dictionary: save.have[id] = {}
			for k in Truck.UPGRADES: if save.up[id].has(k): save.have[id][k] = owned(save, id, k)
			_trim(save, id)
