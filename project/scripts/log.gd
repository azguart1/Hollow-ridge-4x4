class_name DownedLog
extends RigidBody3D
## One loose log. It lies perfectly still (and costs nothing) until a truck or a rope moves it, then it is a real rolling, sliding body.
## Online, the PC of whoever is moving it works it out (`owner_id`) and tells the rest; obstacles.gd does the talking.

static var changes := 0         # goes up when any log starts or stops moving
const CALM := 0.8              # seconds without moving before it lies still again
var id := 0
var type := ""
var spec: Dictionary
var owner_id := 0              # who is moving it now, 0 when it lies still
var serial := 0                # goes up each time somebody starts or stops moving it, so late news is ignored
var ours := false              # we are the ones moving it
var half := 2.0                # half its length
var radius := 0.2
var home := Transform3D.IDENTITY
var extra := false             # put here by an objective or a test, not part of the map's own set
var by := 1                    # extra logs: the player who put it here
var trail := -1                # the trail it blocks, if any
var clear := false             # it is out of that trail's way
var clear_for := 0.0
var told := Vector3.ZERO       # friends moving it: its speed and turn, as told
var turn := Vector3.ZERO
var feed := {}                 # friends moving it: the last message
var still := 0.0
var away := 0.0                # seconds since anything last touched it

## A loose tire is one of these too: short, wide and hollow, with its axle along z.
const TIRE := "tire_"
static func known(o: Obstacles, type_: String) -> bool: return o.types.logs.has(type_) or type_.begins_with(TIRE) and o.types.get("tires", {}).has(type_.trim_prefix(TIRE))
static func _tire(o: Obstacles, type_: String, id_: int) -> DownedLog:
	var l := DownedLog.new(); var k: Dictionary = o.types.tires[type_.trim_prefix(TIRE)]; l.id = id_; l.type = type_; l.spec = {"radius": k.radius, "length": k.width, "tire": k}; l.radius = k.radius; l.half = k.width * 0.5; l.name = "Tire%d" % id_
	if not o._parts.has(type_): var turn := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO); o._parts[type_] = {"mesh": SoftTires._mesh(k), "mat": SoftTires._mat(k), "turn": turn, "shapes": SoftTires._pieces(k, 0.97, 0.92)}
	var b: Dictionary = o._parts[type_]; var i := MeshInstance3D.new(); i.mesh = b.mesh; i.material_override = b.mat; i.transform = b.turn; i.visibility_range_end = 200.0; l.add_child(i)
	for s in b.shapes: World.solid(l, s, b.turn)
	l.collision_layer = 1; l.collision_mask = 1 | 2 | 8; l.set_meta("kind", "tire"); l.set_meta("loose", true)
	var pm := PhysicsMaterial.new(); pm.friction = 0.95; pm.bounce = 0.12; l.physics_material_override = pm
	var r2: float = k.radius * k.radius; l.mass = k.mass; l.center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM; l.center_of_mass = Vector3.ZERO; var across: float = l.mass * (0.4 * r2 + k.width * k.width / 12.0); l.inertia = Vector3(across, across, l.mass * r2 * 0.75)
	l.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; l.freeze = true; l.continuous_cd = true; l.can_sleep = false; return l
static func make(o: Obstacles, type_: String, id_: int) -> DownedLog:
	if type_.begins_with(TIRE): return _tire(o, type_, id_)
	var l := DownedLog.new(); l.id = id_; l.type = type_; l.spec = o.types.logs[type_]; l.radius = l.spec.radius; l.half = l.spec.length * 0.5; l.name = "Log%d" % id_
	var b: Dictionary = o.log_parts(type_, absi(id_) % 3); var i := MeshInstance3D.new(); i.mesh = b.mesh; i.material_override = LogModel.mat(l.spec.looks); i.visibility_range_end = 420.0; l.add_child(i)
	for s in b.shapes: World.solid(l, s)
	l.collision_layer = 1; l.collision_mask = 1 | 2 | 8; l.set_meta("kind", "log"); l.set_meta("loose", true)
	var pm := PhysicsMaterial.new(); pm.friction = 0.8; pm.bounce = 0.0; l.physics_material_override = pm
	var r2 := l.radius * l.radius; l.mass = PI * r2 * l.spec.length * l.spec.density; l.center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM; l.center_of_mass = Vector3.ZERO
	var across: float = l.mass * (3.0 * r2 + l.spec.length * l.spec.length) / 12.0; l.inertia = Vector3(across, across, l.mass * r2)      # rolls a bit lazier than a real one
	l.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; l.freeze = true; l.continuous_cd = true; l.can_sleep = false
	return l
func speed_at(p: Vector3) -> Vector3:
	if ours: return linear_velocity + angular_velocity.cross(p - global_position)
	return told + turn.cross(p - global_position)
## How much of it a tire has to move, for a push at its surface.
func give() -> float: return mass / 3.0
func ends() -> Array: return [global_transform * Vector3(0, 0, -half), global_transform * Vector3(0, 0, half)]
func nearest(p: Vector3) -> Vector3: return global_transform * Vector3(0, 0, clampf((global_transform.affine_inverse() * p).z, -half, half))
## Lie still, right here.
func rest(at: Transform3D) -> void:
	changes += 1; ours = false; owner_id = 0; told = Vector3.ZERO; turn = Vector3.ZERO; feed = {}; still = 0.0
	linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO; freeze_mode = RigidBody3D.FREEZE_MODE_STATIC; freeze = true; global_transform = at; reset_physics_interpolation()
## We start moving it.
func wake(me: int) -> void:
	changes += 1; ours = true; owner_id = me; feed = {}; still = 0.0; away = 0.0; freeze = false; sleeping = false; linear_velocity = told; angular_velocity = turn; told = Vector3.ZERO; turn = Vector3.ZERO
## A friend moves it: we only follow.
func follow(who: int) -> void:
	changes += 1; ours = false; owner_id = who; still = 0.0; freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC; freeze = true
func pose() -> Array: var q := global_basis.get_rotation_quaternion(); var p := global_position; return [p.x, p.y, p.z, q.x, q.y, q.z, q.w]
