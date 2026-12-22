class_name JobType
extends RefCounted
## What every kind of objective can do. A kind overrides what it needs. `j` is always the shared dictionary of one objective.
## offer, act, step and left run on the host only; everything else runs on every PC.

var jobs: Jobs
var main
var def: Dictionary             # from data/jobs/types

## Read this logic's own fields from the type's file into o.
static func read(_r: TruckLibrary.Reader, _d: Dictionary, _o: Dictionary) -> void: pass
## Check and tidy j.data, from the network or a save.
static func clean(_data: Dictionary, _j: Dictionary) -> bool: return true
func offer(_rng: RandomNumberGenerator, _from: Vector3, _lo: float, _hi: float) -> Dictionary: return {}
func fits(_j: Dictionary) -> bool: return true      # does it still make sense after loading a save
func title(_j: Dictionary) -> String: return def.name
func goal(j: Dictionary) -> String: return title(j)      # the line at the top of the screen
func about(_j: Dictionary) -> String: return ""          # one more line on the map
func spot(j: Dictionary) -> Vector3: return Jobs.vec(j.at)
func circle(_j: Dictionary) -> float: return 0.0         # radius to search, 0 when the place is known
func grade(j: Dictionary) -> int: return 2 - mini(j.helps, 2)
func words(j: Dictionary) -> Dictionary: return {"near": jobs.where(spot(j))}
func calls(_j: Dictionary) -> Array: return def.radio
func thanks(_r: Dictionary) -> String: return "Job done"
func build(_j: Dictionary) -> Node3D: return null
func changed(_j: Dictionary) -> void: pass
func gone(_id: int) -> void: pass
func frame(_j: Dictionary, _dt: float) -> void: pass
func ready_here(_j: Dictionary) -> bool: return false
func hint(_j: Dictionary) -> String: return ""
func advice(_j: Dictionary, _v: Victim) -> String: return ""
func press(_j: Dictionary) -> bool: return false
func act(_j: Dictionary, _pid: int, _what: String, _arg: Array) -> bool: return false
func step(_j: Dictionary, _dt: float) -> void: pass
func busy(_j: Dictionary) -> bool: return false          # in use, so not to be tidied away
func hit(_j: Dictionary, _strength: float) -> void: pass
func mine(_j: Dictionary, _what: String) -> void: pass
func left(_j: Dictionary, _pid: int) -> void: pass
func renumber(_j: Dictionary, _old: int, _new: int) -> void: pass

func pays(j: Dictionary) -> int: return jobs.quote(j)
func key() -> String: return main.say("E", "B")
func still() -> bool: return main.truck.linear_velocity.length() < 1.2
func here(p: Vector3, r := Jobs.NEAR) -> bool: return Jobs.flat(main.truck.global_position, p) < r
func there(pid: int, p: Vector3, r := Jobs.NEAR + 7.0) -> bool: return Jobs.flat(jobs.truck_of(pid).global_position, p) < r
## Minutes to drive from one place to another, by the way a truck would really go.
func leg(a: Vector3, b: Vector3) -> float:
	var way := jobs.ground.route(a, b); return Pay.trip(Ground.length(way) if way.size() > 1 else a.distance_to(b) * 1.8)
## Minutes to get there from where a player is, or -1 when the only way is a long detour: a place across a ravine is not close by.
func way_out(from: Vector3, p: Vector3, hi: float) -> float:
	var way := jobs.ground.route(from, p)
	if way.size() < 2: return Pay.trip(from.distance_to(p) * 1.8)      # the player is somewhere the map has no opinion about
	var m := Ground.length(way); return -1.0 if m > hi * 2.2 + 150.0 else Pay.trip(m)
func metres(a: Vector3, b: Vector3) -> float: var way := jobs.ground.route(a, b); return Ground.length(way) if way.size() > 1 else 0.0
## One entry of a list by its "weight", leaving out `not_this` when there is another.
static func draw(rng: RandomNumberGenerator, list: Array, not_this := "") -> Dictionary:
	var l := list.filter(func(x): return x.id != not_this)
	if l.is_empty(): l = list
	var sum := 0.0
	for x in l: sum += x.get("weight", 1.0)
	var at := rng.randf() * sum
	for x in l:
		at -= x.get("weight", 1.0)
		if at <= 0.0: return x
	return l[-1] if l.size() > 0 else {}
static func upper(s: String) -> String: return s.left(1).to_upper() + s.substr(1)
