class_name MudDepth
## The colour map of mud depth in the map editor: where each colour starts, what it is called, and what the depth means for a truck.
## Light to dark, so it also reads without telling red from green. The shaders get the same numbers (mud_look.gdshaderinc).
## What the words promise was measured with the plain K10: -- --mapedit --only=sink. The kinds of mud go by depth too (soil() in mud.gd). Run that again when the mud rules in data/wet.json change.

const STEPS := [0.10, 0.25, 0.45]      # metres
const COLORS := [Color("fff2a1"), Color("f59a23"), Color("cf2f5b"), Color("541a8b")]
const WORDS := ["slick: just slippery", "clay: tires sink a little", "deep: use 4L, keep moving", "bog, up to the axle: a plain truck gets stuck"]

static func paint(m: ShaderMaterial, yes: bool) -> void:
	m.set_shader_parameter("depth_view", float(yes))
	if yes: m.set_shader_parameter("depth_steps", Vector3(STEPS[0], STEPS[1], STEPS[2])); m.set_shader_parameter("depth_tint", PackedColorArray(COLORS))
static func step_of(m: float) -> int:
	for i in STEPS.size(): if m <= STEPS[i]: return i
	return STEPS.size()
static func word(m: float) -> String: return WORDS[step_of(m)] if m >= 0.005 else ""
static func cm(m: float) -> String: return "%d cm" % roundi(m * 100.0)
static func inches(m: float) -> String: var i := m * 39.37; return "%d in" % roundi(i) if i >= 3.0 else "%.1f in" % i
## The range a colour stands for.
static func span(i: int) -> String: return "up to %s" % cm(STEPS[0]) if i == 0 else "over %s" % cm(STEPS[-1]) if i == STEPS.size() else "%d to %s" % [roundi(STEPS[i - 1] * 100.0), cm(STEPS[i])]
## What standing water does to an engine, from the rules in data/wet.json.
static func water_word(d: float, rules: Dictionary) -> String:
	if d < float(rules.intake) * 0.6: return "any truck gets through"
	if d < float(rules.intake): return "close to the air intake, go slow"
	if d < float(rules.intake_snorkel): return "floods an engine without a snorkel"
	return "too deep, even with a snorkel"
