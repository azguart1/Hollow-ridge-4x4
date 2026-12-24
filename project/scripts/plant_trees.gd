class_name PlantTrees
extends RefCounted
## The shapes of the 25 tree designs, one function each, made with PlantShape. Names, places and trunk sizes are in data/plants.json.
## Metres, the foot at 0, built for size 1 (the map makes them 0.75 to 1.5 times as big).

static func h(s: String) -> Color: return PlantShape.hue(s)
static func V(x: float, y: float, z: float, w: float) -> Vector4: return Vector4(x, y, z, w)

# ---------- needles
static func spire_fir(s: PlantShape) -> void:      # subalpine fir: a church spire with branches down to the ground
	var a := h("416150"); var b := h("8db08b"); s.trunk([V(0, -0.5, 0, 0.21), V(0, 13.0, 0, 0.0)], h("6b5b4c"), h("6b5b4c"), 5); var n := 10 if s.lod == 0 else 4
	for i in n: var t := float(i) / (n - 1); var y := 0.75 + t * 11.6; var w := (1.5 * pow(1.0 - t, 0.75) + 0.3) * (0.88 if i % 2 else 1.05); s.skirt(Vector3(s.near(-0.06, 0.06), 0, s.near(-0.06, 0.06)), y + (2.3 if s.lod == 0 else 4.4) * (1.0 - t * 0.25), y, w, 7, a, b, 0.4, 0.34)
static func blue_spruce(s: PlantShape) -> void:      # wide, full and silvery
	var a := h("3b5f62"); var b := h("a3c0ba"); s.trunk([V(0, -0.5, 0, 0.27), V(0, 10.2, 0, 0.0)], h("6a5648"), h("6a5648"), 5); var n := 7 if s.lod == 0 else 3
	for i in n: var t := float(i) / (n - 1); var y := 0.55 + pow(t, 0.92) * 8.9; var w := 3.05 * (1.0 - t) + 0.42; s.skirt(Vector3.ZERO, y + 2.6 - t * 0.9 + (1.6 if s.lod else 0.0), y, w, 10 - i / 2, a, b, 0.22, 0.24)
static func old_ponderosa(s: PlantShape) -> void:      # orange bark, no low branches, flat clumps of needles high up
	var bark := h("c08f66"); var dark := h("9c7252"); var g := h("86a05f"); s.trunk([V(0, -0.5, 0, 0.52), V(0.02, 0.8, 0, 0.42), V(0.12, 6.0, 0.05, 0.35), V(-0.05, 11.5, 0.1, 0.24), V(0.1, 16.0, 0, 0.06)], bark, dark, 7)
	var k := 0
	for q in [[7.9, 2.1, 0.2, 1.6], [9.0, 1.9, 2.6, 1.75], [9.9, 1.8, 4.6, 1.75], [11.0, 1.7, 1.2, 1.9], [12.1, 1.5, 3.4, 1.9], [13.1, 1.3, 5.5, 1.8], [14.3, 0.9, 1.0, 1.75], [15.4, 0.5, 3.8, 1.6], [16.7, 0.05, 0.0, 1.25]]:
		var e := PlantShape.at(q[2], q[1], q[0]); if k < 6: s.limb(Vector3(0.05, q[0] - 0.75, 0.05), e, 0.11, 0.05, dark, 3, true)
		if s.lod == 0 or k % 2 == 0: s.puff(e + Vector3.UP * 0.25, Vector3(q[3], 1.0 if k < 7 else 1.1, q[3]) * (1.45 if s.lod else 1.0), s.about(g.darkened(0.12 if k < 3 else 0.0), 0.12), 8)
		k += 1
	for q in [[5.2, 1.0, 1.0], [6.3, 0.8, 4.0], [6.9, 1.1, 2.6]]: s.limb(Vector3(0.1, q[0], 0), PlantShape.at(q[2], q[1], q[0] - 0.15), 0.06, 0.02, h("9d9184"), 3, true)
static func lodgepole(s: PlantShape) -> void:      # a bare pole with a small tuft on top
	var a := h("4d6946"); var b := h("a0b56f"); s.trunk([V(0, -0.5, 0, 0.21), V(0.08, 6.0, 0.05, 0.16), V(0, 15.0, 0, 0.0)], h("a08973"), h("8a7059"), 5)
	for i in 5 if s.lod == 0 else 2: var t := i / 4.0 if s.lod == 0 else i * 0.6; var y := 9.7 + t * 4.7; s.skirt(Vector3(s.near(-0.12, 0.12), 0, s.near(-0.12, 0.12)), y + 1.75 + s.lod * 0.9, y, 1.12 - t * 0.6 + (0.22 if i == 1 else 0.0), 6, a, b, 0.2, 0.36)
	for i in 9: var y := 3.6 + i * 0.68; s.limb(Vector3(0.05, y, 0.03), PlantShape.at(i * 2.4, 0.45 + i * 0.07, y + 0.12), 0.035, 0.012, h("80756a"), 3, true)
static func wind_pine(s: PlantShape) -> void:      # everything has grown away from the wind
	var g := h("749468"); var bark := h("b09c88"); s.trunk([V(0, -0.5, 0, 0.36), V(0.15, 1.2, 0.05, 0.27), V(0.75, 2.8, -0.08, 0.21), V(1.7, 4.2, 0.02, 0.15), V(3.3, 5.35, 0, 0.05)], bark, h("7d6a59"), 6)
	for q in [[2.0, 2.65, 0.55, 1.25, 0.42], [2.75, 3.45, -0.5, 1.45, 0.45], [3.1, 4.25, 0.5, 1.6, 0.46], [3.6, 5.05, -0.15, 1.7, 0.5], [2.7, 5.55, 0.1, 1.3, 0.45], [4.7, 5.6, 0.1, 1.15, 0.36]]:
		s.limb(Vector3(q[0] * 0.42, q[1] - 0.55, 0), Vector3(q[0], q[1] - 0.1, q[2]), 0.08, 0.04, bark, 3, true); s.puff(Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[3] * 0.72), s.about(g), 7)
	for q in [[0.35, 1.9, -0.75, 0.3], [0.8, 2.9, -0.6, -0.35], [1.3, 3.7, -0.35, 0.2]]: s.limb(Vector3(q[0], q[1], 0), Vector3(q[0] + q[2], q[1] + 0.32, q[3]), 0.06, 0.015, h("b3a999"), 3, true)
static func twin_fir(s: PlantShape) -> void:      # one foot, two tops, like a tuning fork
	var a := h("405e3e"); var b := h("8fb06a"); var bark := h("7a6250"); s.trunk([V(0, -0.5, 0, 0.4), V(0, 1.4, 0, 0.32), V(0, 2.3, 0, 0.3)], bark, bark, 6)
	for d in [-1.0, 1.0]:
		var big := 1.0 if d > 0 else 0.84; s.trunk([V(d * 0.08, 1.9, 0, 0.24), V(d * 1.15, 3.4, 0, 0.2), V(d * 1.55, 5.2, 0, 0.16), V(d * 1.6, 12.6 * big, 0, 0.0)], bark, bark, 5); var n := 6 if s.lod == 0 else 3
		for i in n: var t := float(i) / (n - 1); var y := (4.0 + t * 7.4) * big; s.skirt(Vector3(d * 1.58, 0, 0), y + 2.1 + s.lod * 1.0, y, (1.75 * (1.0 - t) + 0.34) * (1.0 if big == 1.0 else 0.92), 7, a, b, 0.32, 0.3)
static func golden_larch(s: PlantShape) -> void:      # open layers of gold in autumn
	var a := h("a8741f"); var b := h("f0bd45"); s.trunk([V(0, -0.5, 0, 0.27), V(0.05, 6, 0, 0.17), V(0, 13.2, 0, 0.0)], h("7c5f49"), h("7c5f49"), 5); var n := 9 if s.lod == 0 else 5
	for i in n:
		var t := float(i) / (n - 1); var y := 2.1 + t * 9.6; var w := 2.7 * pow(1.0 - t, 0.8) + 0.45; var m := 7 if i < 4 else 6 if i < 7 else 5
		if s.lod: s.skirt(Vector3.ZERO, y + 1.5, y, w, 5, a, b, 0.2, 0.3); continue
		for k in m: s.bough(Vector3(0, y + 0.45, 0), TAU * k / m + i * 0.7 + s.near(-0.15, 0.15), w * s.near(0.85, 1.12), w * 0.52 + 0.16, 0.42 + 0.1 * w, a, b)
	s.skirt(Vector3.ZERO, 13.6, 12.1, 0.42, 5, a, b, 0.1, 0.3)
static func old_cedar(s: PlantShape) -> void:      # a fat red foot, long boughs that hang and turn up again
	var a := h("43643b"); var b := h("9ab968"); var bark := h("935c43"); s.trunk([V(0, -0.5, 0, 0.95), V(0, 0.7, 0, 0.62), V(0, 2.6, 0, 0.45), V(0, 9.0, 0, 0.27), V(0, 14.6, 0, 0.03)], bark, h("7c5140"), 5); var n := 7 if s.lod == 0 else 4
	for i in n:
		var t := float(i) / (n - 1); var y := 2.9 + t * 9.6; var w := 3.7 * pow(1.0 - t, 0.72) + 0.55; var m := 7 - int(t * 2.6)
		if s.lod: s.skirt(Vector3.ZERO, y + 2.0, y - 0.3, w * 0.95, 5, a, b, 0.2, 0.2); continue
		for k in m:
			var turn := TAU * k / m + i * 0.55; var d := PlantShape.at(turn, 1.0, 0.0); var root := Vector3(0, y + 0.9, 0); var low := root + d * w * 0.62 - Vector3.UP * (0.75 + w * 0.2); s.bough(root, turn, w * 0.68, w * 0.5 + 0.3, 0.75 + w * 0.2, a, a.lerp(b, 0.7)); s.bough(low + Vector3.UP * 0.12 - d * 0.25, turn, w * 0.5, w * 0.4 + 0.25, -0.16 * w, a.lerp(b, 0.4), b, true)
	s.skirt(Vector3.ZERO, 15.2, 13.2, 0.5, 5, a, b, 0.15, 0.3)
static func snow_spruce(s: PlantShape) -> void:      # bent under heavy snow
	var a := h("24403a"); var b := h("4f7563"); var n := 6 if s.lod == 0 else 3; s.trunk([V(0, -0.5, 0, 0.25), V(0, 11, 0, 0.0)], h("5c4c42"), h("5c4c42"), 5)
	for i in n:
		var t := float(i) / (n - 1); var y := 1.35 + t * 8.2; var w := 2.15 * pow(1.0 - t, 0.85) + 0.5; s.skirt(Vector3.ZERO, y + 1.9, y - 0.15, w, 8, a, b, 0.75, 0.32)
		s.skirt(Vector3(0.03, 0, 0.02), y + 2.25 + s.lod * 0.6, y + 0.32, w * 0.93, 8, h("ffffff"), h("d3e2ee"), 0.5, 0.22)
	s.skirt(Vector3.ZERO, 12.0, 10.3, 0.36, 5, h("ffffff"), h("dbe7f1"), 0.2, 0.2)
	if s.lod == 0: s.hat(Vector3(0, -0.02, 0), 1.35, 0.3, 8, h("ffffff"), h("dfe9f2"))
static func young_spruces(s: PlantShape) -> void:      # three small ones, still light green
	var a := h("416a36"); var b := h("a6c767")
	for q in [[0.0, 0.0, 3.3, 1.05], [1.15, 0.55, 2.1, 0.75], [-0.75, 0.95, 1.45, 0.58]]:
		var m := Vector3(q[0], 0, q[1]); s.limb(m - Vector3.UP * 0.3, m + Vector3.UP * q[2] * 0.7, 0.06, 0.02, h("7a6250"), 4, true); var n := 5 if q[2] > 3.0 else 4
		if s.lod: n = 2 if q[2] > 2.0 else 1
		for i in n: var t := float(i) / maxi(n, 1); var y: float = q[2] * (0.1 + t * 0.72); s.skirt(m, y + q[2] * (0.38 if s.lod == 0 else 0.62), y, q[3] * (1.0 - t * 0.88), 7, a, b, 0.1, 0.32)
static func giant_redwood(s: PlantShape) -> void:      # a landmark: twice as tall as the rest
	var bark := h("ad6d50"); var a := h("4b6b40"); var b := h("97b36b"); s.trunk([V(0, -0.6, 0, 1.75), V(0, 0.8, 0, 1.25), V(0, 3.0, 0, 1.02), V(0, 12.0, 0, 0.72), V(0, 25.5, 0, 0.08)], bark, h("8a5540"), 8, 0.13); var n := 13 if s.lod == 0 else 5
	if s.lod == 0: s.tri(Vector3(0.62, 0.0, 1.36), Vector3(-0.52, 0.0, 1.42), Vector3(0.03, 3.3, 1.07), Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1), h("1f1815"), h("1f1815"), h("3a261d"))
	for i in n:
		var t := float(i) / (n - 1); var y := 10.2 + t * 14.4; var e := PlantShape.at(i * 2.39996, (1.95 * (1.0 - t) + 0.05), y); var w := 2.5 - t * 1.2
		if s.lod: s.puff(Vector3(0, y, 0), Vector3(3.2 - t * 1.9, 3.3 - t, 3.2 - t * 1.9), a.lerp(b, 0.45), 5); continue
		if i < 3: s.limb(Vector3(0, y + 0.1, 0), e, 0.16, 0.06, bark, 3, true)
		s.puff(e, Vector3(w, 1.35, w), s.about(a.lerp(b, 0.35 + t * 0.35), 0.1), 6)

# ---------- dead ones
static func grey_snag(s: PlantShape) -> void:      # died standing, silver, the top broken off
	var a := h("a59b8e"); var b := h("c9c1b4"); s.trunk([V(0, -0.5, 0, 0.46), V(0, 0.7, 0, 0.34), V(0.1, 4.5, 0.05, 0.27), V(0.0, 8.6, 0.0, 0.2)], a, b, 7, 0.0, true)
	for q in [[0.1, 0.12, 1.5], [-0.13, 0.02, 0.8], [0.05, -0.14, 1.05]]: s.limb(Vector3(q[0], 8.3, q[1]), Vector3(q[0] * 1.6, 8.7 + q[2], q[1] * 1.3), 0.1, 0.0, b, 3)
	for q in [[2.6, 1.3, 0.4, -0.35], [3.9, 1.9, 2.7, -0.2], [4.8, 1.0, 4.6, 0.25], [5.6, 2.2, 0.9, 0.35], [6.3, 1.5, 3.5, 0.1], [6.9, 1.7, 5.4, 0.55], [7.6, 1.2, 2.1, 0.5]]:
		var from := Vector3(0.05, q[0], 0.02); var e := PlantShape.at(q[2], q[1], q[0] + q[3]); s.limb(from, e, 0.09, 0.025, b, 3, q[1] < 1.6); s.limb(from.lerp(e, 0.6), e + PlantShape.at(q[2] + 0.9, 0.35, 0.42), 0.035, 0.0, b, 3, true)
static func burnt_trunk(s: PlantShape) -> void:      # fire hollowed it: a black spear and a black shard that leans away
	var a := h("5a524e"); var b := h("83776f"); s.trunk([V(0.05, -0.5, 0, 0.5), V(0.08, 0.9, 0, 0.36), V(0.0, 3.6, 0.05, 0.25), V(-0.12, 6.4, 0, 0.13), V(-0.1, 8.4, 0.05, 0.0)], a, b, 6); s.trunk([V(-0.35, -0.5, 0.1, 0.3), V(-0.62, 1.2, 0.15, 0.24), V(-1.05, 3.0, 0.2, 0.13), V(-1.5, 4.3, 0.28, 0.0)], a, b, 5)
	for q in [[2.7, 0.9, 0.6, 0.35], [3.9, 1.15, 5.2, 0.55], [4.9, 0.7, 2.2, 0.35], [5.7, 0.6, 0.2, 0.3]]: s.limb(Vector3(0, q[0], 0.03), PlantShape.at(q[2], q[1], q[0] + q[3]), 0.07, 0.0, b, 3, true)
	if s.lod: return
	for q in [[0.0, 0.2, 1.9, 0.38], [0.6, 1.9, 3.4, 0.31]]: var o := PlantShape.at(1.1 + q[0], 1.0, 0); var m: Vector3 = o * q[3] + Vector3(0.06, 0, 0); var d := Vector3(-o.z, 0, o.x) * 0.13; s.tri(m - d + Vector3.UP * q[1], m + d + Vector3.UP * (q[1] + 0.25), m * 0.93 + Vector3.UP * q[2], o, o, o, h("d0793a"), h("b4602e"), h("7a4529"))      # wood that shows under the char
	for k in 5: var p := PlantShape.at(k * 1.35, 0.72 + 0.12 * (k % 2), 0.0); s.spike(p - Vector3.UP * 0.1, p * 1.12 + Vector3.UP * s.near(0.3, 0.6), 0.13, a, b)
static func moss_ghost(s: PlantShape) -> void:      # a drowned tree: bare crooked arms full of hanging moss
	var a := h("83776a"); var b := h("a09484"); var m1 := h("b6bf96"); var m2 := h("828d69"); s.trunk([V(0, -0.6, 0, 0.62), V(0.05, 0.6, 0, 0.36), V(0.2, 2.6, 0.1, 0.28), V(0.05, 4.2, 0.0, 0.22)], a, b, 7, 0.12)
	for q in [[4.0, 0.3, 2.9, 7.0], [3.2, 2.3, 3.1, 5.7], [4.1, 3.7, 2.3, 7.9], [3.0, 5.2, 2.7, 5.1], [4.2, 1.5, 1.2, 8.6]]:
		var root := Vector3(0.1, q[0], 0.03); var mid := PlantShape.at(q[1], q[2] * 0.52, lerpf(q[0], q[3], 0.75)); var e := PlantShape.at(q[1] + 0.3, q[2], q[3]); s.trunk([V(root.x, root.y, root.z, 0.17), V(mid.x, mid.y, mid.z, 0.1), V(e.x, e.y, e.z, 0.0)], a, b, 4)
		var twig := mid + PlantShape.at(q[1] - 0.8, 1.05, 0.55); s.limb(mid, twig, 0.06, 0.0, b, 3, true)
		for k in 3: var p := mid.lerp(e, 0.12 + k * 0.3); s.hang(p, q[1] + 1.5 + k, s.near(1.2, 2.6), 0.34, m1, m2, 0.0, k == 2)
		s.hang(mid.lerp(twig, 0.7), q[1], 1.3, 0.4, m1, m2, 0.0, true); s.hang(root.lerp(mid, 0.6), q[1] + 1.0, 0.95, 0.34, m1, m2, 0.0, true)

# ---------- leaves
static func birch_group(s: PlantShape) -> void:      # four white stems from one root, thin airy leaves
	var white := h("ece7dc"); var g := h("a9b858"); var i := 0
	for q in [[0.1, 1.5, 9.4, 0.13], [1.75, 1.2, 8.0, 0.11], [3.3, 1.7, 8.8, 0.12], [4.8, 1.35, 7.2, 0.1]]:
		var o := PlantShape.at(q[0], 1.0, 0); var a := o * 0.3; var b: Vector3 = o * (0.3 + q[1] * 0.42) + Vector3.UP * q[2] * 0.5; var c: Vector3 = o * q[1] + Vector3.UP * q[2]
		s.trunk([V(a.x, -0.4, a.z, q[3] * 1.25), V(b.x, b.y, b.z, q[3]), V(c.x, c.y, c.z, 0.02)], white, h("d8cfc0"), 5); if s.lod == 0: _marks(s, a, b, q[3] * 1.12, 4)
		s.puff(c - Vector3.UP * 0.35, Vector3(1.2, 1.5, 1.2) * (1.15 if s.lod else 1.0), s.about(g, 0.12), 6); s.puff(b.lerp(c, 0.52) + PlantShape.at(q[0] + 0.5, 0.35, 0.1), Vector3(1.2, 1.1, 1.2), s.about(g.darkened(0.08), 0.12), 6, true); i += 1
	s.puff(Vector3(0, 6.4, 0), Vector3(1.45, 1.6, 1.45), g.darkened(0.15), 6)
static func _marks(s: PlantShape, a: Vector3, b: Vector3, w: float, many: int) -> void:      # the black bits on white bark
	for k in many: var p := a.lerp(b, (k + 0.6) / many); var o := PlantShape.at(k * 2.1 + s.near(-0.4, 0.4), 1.0, 0); var d := Vector3(-o.z, 0, o.x) * w * 0.8; var m := p + o * w * 1.02; s.tri(m - d, m + d, m + d * 0.2 + Vector3.UP * 0.13, o, o, o, h("2d2926"), h("2d2926"), h("2d2926"))
static func golden_aspen(s: PlantShape) -> void:      # one straight pale stem, a tall slim crown
	var g := h("e8b437"); s.trunk([V(0, -0.5, 0, 0.21), V(0.05, 4.5, 0, 0.16), V(0, 11.0, 0, 0.03)], h("dcdcc6"), h("c9c8ae"), 6); if s.lod == 0: _marks(s, Vector3.ZERO, Vector3(0.05, 5.0, 0), 0.185, 6)
	var i := 0
	for q in [[5.0, 0.45, 1.25, 1.2], [6.1, 0.55, 1.6, 1.5], [7.3, 0.45, 1.75, 1.6], [8.5, 0.4, 1.7, 1.6], [9.7, 0.35, 1.5, 1.5], [10.9, 0.15, 1.2, 1.45], [12.0, 0.0, 0.75, 1.3]]:
		if s.lod == 0 or i % 2 == 0: s.puff(PlantShape.at(i * 2.4, q[1], q[0]), Vector3(q[2], q[3], q[2]) * (Vector3(1.05, 1.4, 1.05) if s.lod else Vector3.ONE), s.about(g.lerp(h("c9c24a"), 0.35 if i % 3 == 0 else 0.0), 0.1), 7)
		i += 1
static func big_cottonwood(s: PlantShape) -> void:      # huge, leaning over the river, three heavy limbs
	var bark := h("aa9c88"); var g := h("98ae55"); s.trunk([V(-0.1, -0.6, 0, 1.0), V(0.1, 0.8, 0, 0.72), V(1.35, 3.5, 0, 0.58)], bark, bark, 8, 0.1)
	for q in [[1.15, 2.8, 0.3, 6.2, 9.0, 1.5, 0.36], [1.35, 3.2, 0, 2.2, 11.2, -1.2, 0.36], [1.0, 2.8, 0, -2.0, 8.6, 0.6, 0.3]]: s.trunk([V(q[0], q[1], q[2] * 0.3, q[6]), V(lerpf(q[0], q[3], 0.42), lerpf(q[1], q[4], 0.5), q[5] * 0.35, q[6] * 0.68), V(q[3], q[4], q[5], 0.08)], bark, bark, 5)
	var i := 0
	for q in [[4.9, 9.3, 1.6, 2.3], [3.2, 11.0, 0.2, 2.3], [5.6, 7.4, 0.2, 1.7], [0.9, 12.6, -1.1, 2.4], [1.6, 10.6, 2.3, 2.0], [1.8, 10.0, -2.9, 2.1], [-2.6, 10.0, 0.7, 2.3], [-1.0, 11.4, 1.4, 1.9], [-3.6, 7.9, -0.3, 1.7], [-1.0, 9.0, -2.1, 1.7]]:
		s.puff(Vector3(q[0] + 1.2 + (q[1] - 10.0) * -0.12, q[1], q[2]), Vector3(q[3], q[3] * 0.82, q[3]) * 1.12, s.about(g.lerp(h("d4b440"), 0.25 if i in [3, 6] else 0.0), 0.1), 7, i in [2, 7, 9]); i += 1
static func creek_willow(s: PlantShape) -> void:      # curtains of leaves down to the water
	var bark := h("8a7862"); var top := h("b7c071"); var low := h("7f934f"); s.trunk([V(0, -0.5, 0, 0.62), V(0.05, 1.2, 0, 0.42), V(0.2, 2.8, 0.1, 0.34)], bark, bark, 6)
	for q in [[0.3, 2.0, 5.6], [2.3, 1.7, 6.2], [4.4, 1.8, 5.4]]: var e := PlantShape.at(q[0], q[1], q[2]); s.limb(Vector3(0.15, 2.4, 0.08), e, 0.24, 0.07, bark, 4)
	for q in [[0.3, 1.75, 6.3, 1.9], [2.4, 1.7, 6.6, 1.95], [4.4, 1.75, 6.2, 1.9], [0.0, 0.0, 7.3, 2.0]]: s.puff(PlantShape.at(q[0], q[1], q[2]), Vector3(q[3], q[3] * 0.72, q[3]), s.about(top.lerp(low, 0.45), 0.08), 8)
	var n := 54 if s.lod == 0 else 11
	for k in n: var t := k * TAU / n + s.near(-0.06, 0.06); var f: float = [3.1, 2.3, 2.75][k % 3]; s.hang(PlantShape.at(t, f * s.near(0.92, 1.03), 6.5 if k % 3 else 6.1), t, ([4.6, 5.4, 5.1][k % 3]) * s.near(0.72, 1.0), 0.44 if s.lod == 0 else 1.7, top.lerp(low, 0.35 * (k % 3)), low, 0.5)
static func red_maple(s: PlantShape) -> void:      # a round ball of red and orange
	var bark := h("94796a"); s.trunk([V(0, -0.5, 0, 0.36), V(0, 0.8, 0, 0.26), V(0.08, 3.6, 0, 0.2)], bark, bark, 6); var hues := ["c8402b", "dd6a2a", "b5302c", "e58a33", "cf4d2c"]; var i := 0
	for q in [[0.2, 1.6, 7.2], [1.5, 1.75, 6.2], [2.9, 1.5, 7.0]]: s.limb(Vector3(0.05, 3.0 - q[0] * 0.2, 0), PlantShape.at(q[0] * 1.5, q[1] * 0.8, q[2] - 2.2), 0.12, 0.05, bark, 3, true)
	for q in [[0.3, 1.6, 4.2, 1.65], [1.6, 1.65, 4.5, 1.7], [2.9, 1.6, 4.1, 1.65], [4.2, 1.65, 4.6, 1.7], [5.4, 1.5, 4.2, 1.6], [0.9, 1.25, 6.1, 1.8], [2.9, 1.2, 6.3, 1.75], [5.0, 1.25, 6.0, 1.8], [0.0, 0.0, 7.5, 1.7]]:
		s.puff(PlantShape.at(q[0], q[1], q[2]), Vector3(q[3], q[3] * 0.92, q[3]) * (1.12 if s.lod else 1.0), s.about(h(hues[i % 5]), 0.07), 7, i in [2, 4]); i += 1
static func spreading_oak(s: PlantShape) -> void:      # low and wide, crooked arms, open below
	var bark := h("a89682"); var g := h("8f9d5a"); s.trunk([V(0, -0.6, 0, 0.85), V(0, 0.7, 0, 0.55), V(0.1, 2.3, 0, 0.5)], bark, bark, 8, 0.1); var i := 0
	for q in [[0.1, 5.0, 4.6], [1.35, 3.6, 5.4], [2.5, 4.9, 4.4], [3.7, 3.9, 5.6], [4.9, 4.6, 4.7]]:
		var m := PlantShape.at(q[0] + 0.22, q[1] * 0.45, 3.1 + 0.25 * (i % 2)); var e := PlantShape.at(q[0], q[1], q[2]); s.trunk([V(0.08, 1.9, 0, 0.27), V(m.x, m.y, m.z, 0.2), V(e.x, e.y, e.z, 0.05)], bark, bark, 5)
		s.puff(e + Vector3.UP * 0.3, Vector3(2.2, 1.2, 2.2) * 1.08, s.about(g), 7); if i % 2 == 0: s.puff(m + Vector3(0, 1.9, 0) + PlantShape.at(q[0] + 0.8, 1.0, 0), Vector3(1.5, 0.85, 1.5), s.about(g), 6, true)
		i += 1
	s.puff(Vector3(0.2, 6.5, 0.2), Vector3(2.7, 1.3, 2.7), s.about(g), 8)

# ---------- water, desert
static func swamp_cypress(s: PlantShape) -> void:      # a foot as wide as a truck, knees in the water, moss under flat branches
	var bark := h("9c8774"); var g := h("9aab5c"); var m1 := h("a6ae86"); var m2 := h("727d5c"); s.trunk([V(0, -0.8, 0, 1.55), V(0, 0.5, 0, 1.05), V(0, 1.7, 0, 0.6), V(0.05, 3.6, 0, 0.4), V(0, 12.6, 0, 0.12)], bark, h("a08c7a"), 10, 0.24); var i := 0
	for k in 6: var p := PlantShape.at(k * 1.07 + 0.3, 1.75 + 0.45 * (k % 3), -0.3); s.limb(p, p + Vector3(0, 0.75 + 0.35 * (k % 2), 0), 0.2, 0.0, bark, 4, true)
	for q in [[0.2, 2.9, 7.4, 1.6], [2.2, 3.1, 8.3, 1.7], [4.3, 2.8, 7.8, 1.6], [1.2, 2.4, 10.0, 1.7], [3.3, 2.5, 10.6, 1.7], [5.4, 2.3, 10.2, 1.6], [0.0, 0.1, 12.6, 2.1]]:
		var e := PlantShape.at(q[0], q[1], q[2]); if i < 6: s.limb(Vector3(0, q[2] - 0.6, 0), e, 0.13, 0.05, bark, 3)
		s.puff(e + Vector3.UP * 0.2, Vector3(q[3] * 1.12, 0.75, q[3] * 1.12) * (1.1 if s.lod else 1.0), s.about(g), 7)
		if i < 6: for k in 3: s.hang(e.lerp(Vector3(0, q[2] - 0.6, 0), 0.08 + k * 0.24) + PlantShape.at(q[0] + 1.57, s.near(-0.5, 0.5), 0), q[0] + k, s.near(1.3, 2.5), 0.34, m1, m2, 0.0, k > 0)
		i += 1
static func twisted_juniper(s: PlantShape) -> void:      # half of it is dead wood, wrung like a rag
	var a := h("a08672"); var dead := h("cabfae"); var g := h("76957a"); s.trunk([V(-0.1, -0.5, 0, 0.55), V(0.12, 0.6, 0.12, 0.4), V(-0.12, 1.4, 0.2, 0.33), V(0.25, 2.2, -0.05, 0.27), V(0.75, 3.0, 0.1, 0.18), V(0.9, 3.9, 0.1, 0.05)], a, a.lightened(0.1), 7, 0.22)
	s.trunk([V(-0.05, 1.2, 0.15, 0.24), V(-0.85, 2.3, 0.05, 0.15), V(-0.95, 3.4, -0.25, 0.1), V(-1.6, 4.7, -0.2, 0.0)], dead, dead, 5); s.limb(Vector3(-0.9, 2.9, -0.1), Vector3(-0.25, 4.3, -0.5), 0.08, 0.0, dead, 3, true); s.limb(Vector3(-0.8, 2.25, 0.05), Vector3(-1.9, 2.75, 0.45), 0.08, 0.0, dead, 3, true)
	for q in [[1.75, 2.65, 0.5, 0.95], [0.75, 4.35, 0.15, 1.15], [1.6, 3.6, -0.55, 1.0], [0.35, 3.35, 0.9, 0.8], [-0.1, 2.15, -0.75, 0.62]]:
		s.limb(Vector3(0.45, q[1] - 0.7, 0.05), Vector3(q[0], q[1], q[2]), 0.09, 0.05, a, 3, true); s.puff(Vector3(q[0], q[1], q[2]), Vector3(q[3], q[3] * 0.78, q[3]), s.about(g, 0.12), 7)
static func joshua_tree(s: PlantShape) -> void:      # crooked arms that end in balls of spikes
	var bark := h("a0876a"); var a := h("66804e"); var b := h("a9bf79"); var old := h("b59a6b"); s.trunk([V(0, -0.5, 0, 0.36), V(0.06, 1.0, 0, 0.25), V(0, 2.1, 0.05, 0.24)], bark, bark, 6)
	for q in [[0.2, 1.25, 3.6, 0.7], [2.2, 1.1, 4.3, 0.6], [4.1, 1.3, 3.3, 0.8]]:
		var m := PlantShape.at(q[0], q[1], q[2] - 0.35); s.trunk([V(0, 1.95, 0.03, 0.2), V(m.x * 0.75, lerpf(2.0, m.y, 0.42), m.z * 0.75, 0.17), V(m.x, m.y, m.z, 0.15)], bark, bark, 5)
		for d in [-1.0, 1.0]:
			var e: Vector3 = m + PlantShape.at(q[0] + d * 1.15, q[3], 0.95 + d * 0.22); s.limb(m - Vector3.UP * 0.1, e, 0.15, 0.13, bark, 4); s.burst(e + Vector3.UP * 0.1, 0.72, 22, 0.17, a, b, -0.25)
			if s.lod == 0: for k in 5: var o := PlantShape.at(k * 1.26, 0.16, 0); s.spike(e + o - Vector3.UP * 0.05, e + o * 2.6 - Vector3.UP * 0.6, 0.15, old, old.darkened(0.25))
static func mesquite(s: PlantShape) -> void:      # a flat umbrella on many thin stems, in dry washes
	var bark := h("9a836c"); var g := h("a8b566"); var i := 0
	for q in [[0.2, 2.6, 3.3], [1.5, 2.3, 3.6], [2.7, 2.8, 3.2], [4.0, 2.4, 3.55], [5.2, 2.7, 3.35]]:
		var m := PlantShape.at(q[0] + 0.35, q[1] * 0.34, 1.75); var e := PlantShape.at(q[0], q[1], q[2]); s.trunk([V(m.x * 0.12, -0.3, m.z * 0.12, 0.16), V(m.x, m.y, m.z, 0.11), V(e.x, e.y, e.z, 0.03)], bark, bark, 4)
		s.puff(e + Vector3.UP * 0.12, Vector3(1.65, 0.42, 1.65) * (1.15 if s.lod else 1.0), s.about(g), 8); i += 1
	s.puff(Vector3(0.2, 3.95, 0), Vector3(2.2, 0.45, 2.2), s.about(g), 8); s.limb(Vector3(0, 1.0, 0), Vector3(0.2, 3.8, 0), 0.09, 0.04, bark, 3, true)
static func giant_cactus(s: PlantShape) -> void:      # ribs, three arms, white flowers on top
	var a := h("618a60"); var b := h("93b67e"); s.trunk([V(0, -0.4, 0, 0.34), V(0, 1.2, 0, 0.4), V(0, 4.6, 0, 0.42), V(0, 6.4, 0, 0.36), V(0, 6.95, 0, 0.0)], a, b, 12, 0.2)
	for q in [[0.3, 2.7, 1.15, 2.7, 0.25], [2.9, 2.1, 1.05, 1.9, 0.23], [4.7, 3.5, 0.95, 1.6, 0.21]]:
		var o := PlantShape.at(q[0], 1.0, 0); var e: Vector3 = o * q[2]; var y: float = q[1]; s.trunk([V(o.x * 0.25, y, o.z * 0.25, q[4] * 0.85), V(e.x * 0.8, y + 0.12, e.z * 0.8, q[4]), V(e.x, y + 0.55, e.z, q[4]), V(e.x * 1.03, y + q[3], e.z * 1.03, q[4] * 0.92), V(e.x * 1.03, y + q[3] + 0.32, e.z * 1.03, 0.0)], a, b, 8, 0.2)
		for k in 3: s.hat(Vector3(e.x * 1.03, y + q[3] + 0.22, e.z * 1.03) + PlantShape.at(k * 2.1, 0.13, 0), 0.1, -0.07, 5, h("f1c84a"), h("fbf3dc"))
	for k in 5: s.hat(PlantShape.at(k * 1.26, 0.2, 6.78), 0.13, -0.09, 5, h("f1c84a"), h("fbf3dc"))
