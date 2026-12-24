class_name PlantBushes
extends RefCounted
## The shapes of the 25 bushes and low plants, one function each, made with PlantShape. Names and places are in data/plants.json. Nothing here is solid.

static func h(s: String) -> Color: return PlantShape.hue(s)
static func V(x: float, y: float, z: float, w: float) -> Vector4: return Vector4(x, y, z, w)
static func P(turn: float, far: float, y: float) -> Vector3: return PlantShape.at(turn, far, y)

# ---------- dry country
static func big_sage(s: PlantShape) -> void:      # silver green, twiggy, every little leaf points up
	var g := h("8a9b86"); var tip := h("cfdac2"); var bark := h("9b8f82")
	for k in 5: var o := P(k * 1.26 + 0.3, 1.0, 0); s.limb(o * 0.06 - Vector3.UP * 0.05, o * 0.42 + Vector3.UP * 0.42, 0.045, 0.03, bark, 3, true)
	for q in [[0.4, 0.4, 0.42, 0.42, 32], [2.5, 0.42, 0.48, 0.44, 32], [4.5, 0.4, 0.38, 0.4, 30], [0.0, 0.0, 0.7, 0.4, 30]]: s.shag(P(q[0], q[1], q[2]), Vector3(q[3], q[3] * 0.85, q[3]), q[4], 0.25, 0.085, 0.9, g, tip)
static func rabbitbrush(s: PlantShape) -> void:      # a dome of thin stems with a yellow roof
	var low := h("7d8d5c"); s.blades(Vector3.ZERO, 14, 0.18, 0.7, 0.95, 0.045, low, h("a3ad6d"), false)
	s.shag(Vector3(0, 0.5, 0), Vector3(0.52, 0.4, 0.52), 40, 0.26, 0.06, 0.7, h("70805a"), h("a8b57c"))
	for k in 12: var f := sqrt((k + 0.4) / 12.0); s.puff(P(k * 2.4, f * 0.7, 0.98 - f * f * 0.46), Vector3(0.21, 0.14, 0.21), s.about(h("eac23a"), 0.12), 4, k % 2 == 1)
static func tumbleweed(s: PlantShape) -> void:      # a ball of dry hoops, with air inside
	var a := h("a98a5c"); var b := h("d6bb84"); var n := 22 if s.lod == 0 else 9
	for k in n:
		var ax := Vector3(s.near(-1, 1), s.near(-1, 1), s.near(-1, 1)).normalized(); var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized(); var w := ax.cross(u); var big := s.near(0.36, 0.52); var t0 := s.near(0, TAU); var last := Vector3.ZERO; var c := s.about(a.lerp(b, s.near(0.1, 1.0)))
		for i in 5:
			var t := t0 + i * 0.95; var p := Vector3(0, 0.5, 0) + (u * cos(t) + w * sin(t)) * big * s.near(0.9, 1.08)
			if i > 0: var out := (p - Vector3(0, 0.5, 0)).normalized(); s.tri(last - ax * 0.016, last + ax * 0.016, p + ax * 0.012, out, out, out, c, c, c); s.tri(p - ax * 0.018, p + ax * 0.018, p + (out * 0.7 + ax * s.near(-1.0, 1.0)) * 0.15, out, out, out, c, c, c)
			last = p
static func prickly_pear(s: PlantShape) -> void:      # flat pads on pads, red fruit on the rims
	var g := h("7a9a5c"); var red := h("cf3f5a")
	for q in [[-0.4, 0.05, 0.1, 0.3, 0.2, -0.5], [-0.78, 0.36, 0.2, 0.25, 0.9, -0.5], [-0.3, 0.55, 0.12, 0.26, 0.1, 0.15], [0.2, 0.03, -0.1, 0.33, -0.4, 0.15], [0.12, 0.6, -0.2, 0.27, 0.3, -0.25], [0.55, 0.5, 0.02, 0.27, -0.9, 0.45], [0.75, 0.0, 0.42, 0.26, -1.2, 0.3], [0.2, 1.05, -0.18, 0.2, 0.2, 0.1], [-0.1, 0.03, 0.6, 0.24, 0.7, 0.0], [-0.22, 0.42, 0.7, 0.19, 1.2, -0.3]]: _pad(s, Vector3(q[0], q[1], q[2]), q[3], q[4], q[5], s.about(g), red)
static func _pad(s: PlantShape, foot: Vector3, big: float, turn: float, lean: float, c: Color, red: Color) -> void:
	var side := P(turn, 1.0, 0); var up := (Vector3.UP + side * lean).normalized(); var f := side.cross(up).normalized(); var mid := foot + up * big; var rim := []; var n := 7 if s.lod == 0 else 4
	for k in n: var t := TAU * (k + 0.5) / n; rim.append(mid + side * sin(t) * big * 0.82 - up * cos(t) * big * 1.02)
	for k in n:
		var a: Vector3 = rim[k]; var b: Vector3 = rim[(k + 1) % n]
		for d in [1.0, -1.0]: s.tri(mid + f * d * big * 0.2, a, b, f * d, f * d + (a - mid), f * d + (b - mid), c.lightened(0.12), c.darkened(0.12), c.darkened(0.12))
	if s.lod == 0: for k in [2, 3, 4]: var a: Vector3 = rim[k]; var o := (a - mid).normalized(); s.spike(a - o * 0.02, a + o * 0.13, 0.1, red, red.lightened(0.15)); s.spike(a - o * 0.02 + f * 0.02, a + o * 0.12, 0.1, red.darkened(0.2), red)
static func yucca(s: PlantShape) -> void:      # a ball of swords, one tall stalk of cream bells
	s.burst(Vector3(0, 0.12, 0), 0.72, 46, 0.075, h("4f6a47"), h("b2bf80"), 0.02); s.limb(Vector3(0, 0.1, 0), Vector3(0.04, 1.95, 0.02), 0.032, 0.018, h("8c8a55"), 4)
	for k in 16: var t := k / 15.0; s.bloom(Vector3(0.02, 1.02 + t * 0.92, 0) + P(k * 2.4, 0.15 * (1.0 - t * 0.72), -0.03), 0.095 - t * 0.035, h("f4ecd0"), k % 2 == 0)
static func ocotillo(s: PlantShape) -> void:      # a bundle of tall wands with red tips
	var bark := h("7f7a55")
	for k in 11:
		var t := k * 2.4; var o := P(t, 1.0, 0); var f := 0.35 + 0.65 * fmod(k * 0.618, 1.0); var tall := s.near(2.3, 3.1); var a := o * 0.08; var b := o * 0.45 * f + Vector3.UP * tall * 0.55; var c := o * 1.15 * f + Vector3.UP * tall; s.trunk([V(a.x, -0.1, a.z, 0.045), V(b.x, b.y, b.z, 0.034), V(c.x, c.y, c.z, 0.012)], bark, h("8c9a58"), 3)
		s.spike(c - Vector3.UP * 0.05, c + o * 0.1 + Vector3.UP * 0.3, 0.13, h("d9472c"), h("f07a35")); s.spike(c - Vector3.UP * 0.05, c + o * 0.14 + Vector3.UP * 0.2, 0.12, h("b93422"), h("e2562f"))
		if s.lod == 0: for i in 4: var p := b.lerp(c, i * 0.22); s.spike(p, p + P(i * 2.0 + k, 0.11, 0.05), 0.075, h("5f7f3f"), h("93ad58"))
static func barrel_cactus(s: PlantShape) -> void:      # fat ribbed barrels with a ring of flowers
	for q in [[0.0, 0.0, 0.95, 0.36], [0.62, 0.18, 0.62, 0.29], [0.12, 0.62, 0.42, 0.24]]:
		var w: float = q[3]; var y: float = q[2]; s.trunk([V(q[0], -0.1, q[1], w * 0.75), V(q[0], y * 0.35, q[1], w), V(q[0], y * 0.8, q[1], w * 0.88), V(q[0], y, q[1], w * 0.42), V(q[0], y * 0.97, q[1], 0.0)], h("6d8c54"), h("9db56d"), 12 if s.lod == 0 else 6, 0.17)
		for k in 6: var o := P(k * 1.05, 1.0, 0); var p: Vector3 = Vector3(q[0], y * 0.96, q[1]) + o * w * 0.5; s.spike(p, p + o * 0.05 + Vector3.UP * 0.13, 0.11, h("d5592b"), h("f7b13c"))
	for q in [[0.42, -0.5, 0.16], [-0.42, 0.42, 0.12]]: s.puff(Vector3(q[0], 0.02, q[1]), Vector3(q[2] * 1.3, q[2], q[2]), h("a28f7b"), 5, true)
static func cholla(s: PlantShape) -> void:      # a small tree of furry sausages that glows at the edges
	var a := h("8d8a4e"); var b := h("dccf8a"); s.trunk([V(0, -0.1, 0, 0.1), V(0.03, 0.75, 0, 0.085)], h("6b5a40"), h("8a7a4c"), 5)
	for q in [[0.3, 0.45, 1.15, 0.6], [1.9, 0.5, 1.0, 0.75], [3.4, 0.42, 1.25, 0.65], [4.9, 0.52, 0.95, 0.6], [0.0, 0.02, 1.35, 0.55]]:
		var m := P(q[0], q[1], q[2]); _sausage(s, Vector3(0.03, 0.66, 0), m, 0.095, a, b)
		for d in ([-0.6, 0.7] if s.lod == 0 else [0.2]): _sausage(s, m, m + P(q[0] + d, 0.3 * q[3], 0.34), 0.085, a, b)
static func _sausage(s: PlantShape, p: Vector3, q: Vector3, w: float, a: Color, b: Color) -> void:
	var d := (q - p).normalized(); var m := p.lerp(q, 0.5); var e := q + d * w * 0.5; s.trunk([V(p.x, p.y, p.z, w * 0.6), V(m.x, m.y, m.z, w * 1.1), V(e.x, e.y, e.z, 0.0)], a, b, 5)
	if s.lod == 0: for k in 5: var o := P(k * 1.3, 1.0, 0.1); o = (o - d * o.dot(d)).normalized(); var c := p.lerp(q, 0.25 + 0.15 * k); s.spike(c + o * w * 0.7, c + o * w * 1.75 + d * 0.04, 0.07, a, b.lightened(0.3))
static func dune_grass(s: PlantShape) -> void:      # pale grass that bows to one side on its own small heap of sand
	s.hat(Vector3(0, -0.04, 0), 1.0, 0.24, 9, h("dcc492"), h("cfb582")); var a := h("8b8e58"); var b := h("e2d6a4"); var n := 40 if s.lod == 0 else 16
	for k in n:
		var o := P(k * 2.4, 0.42 * sqrt(float(k) / n), 0.14); var d := P(k * 2.4, 0.42, 0) + Vector3(0.55, 0, 0.15); d *= s.near(0.7, 1.15); var tall := s.near(0.75, 1.2); var m := o + d * 0.55 + Vector3.UP * tall * 0.8; var e := o + d * 1.25 + Vector3.UP * tall * 0.58; var w := P(k * 1.7, 0.032 * (1.0 + s.lod), 0); var c := s.about(b); var u := Vector3.UP + d * 0.3
		s.tri(o - w, o + w, m + w, u, u, u, a, a, c); s.tri(o - w, m + w, m - w, u, u, u, a, c, c); s.tri(m - w, m + w, e, u, u, u, c, c, c)
static func dead_bush(s: PlantShape) -> void:      # bare grey twigs that fork
	var a := h("85766a"); var b := h("b9aa98")
	for k in 8:
		var o := P(k * 0.83 + s.near(-0.2, 0.2), 1.0, 0); var far := s.near(0.32, 0.6); var tall := s.near(0.55, 1.0); var m := o * far * 0.5 + Vector3.UP * tall * 0.5; var e := o * far * 1.1 + Vector3.UP * tall; s.trunk([V(o.x * 0.04, -0.1, o.z * 0.04, 0.045), V(m.x, m.y, m.z, 0.03), V(e.x, e.y, e.z, 0.0)], a, b, 3)
		for d in [-0.9, 0.8]: var q := m + P(k * 0.83 + d, 0.32, tall * 0.42); s.limb(m, q, 0.02, 0.0, b, 3); if s.lod == 0: s.spike(m.lerp(q, 0.55), m.lerp(q, 0.55) + P(k * 0.83 + d * 2.0, 0.15, 0.2), 0.022, b, b)

# ---------- woods and hills
static func manzanita(s: PlantShape) -> void:      # smooth dark red arms under small round clouds
	var bark := h("a8523c"); var g := h("89a273")
	for q in [[0.3, 0.95, 1.15, 0.5], [1.6, 0.8, 1.5, 0.52], [2.7, 1.05, 1.05, 0.48], [4.0, 0.85, 1.45, 0.5], [5.2, 0.95, 1.2, 0.48]]:
		var e := P(q[0], q[1], q[2]); var m := P(q[0] + 0.55, q[1] * 0.62, q[2] * 0.42); s.trunk([V(m.x * 0.1, -0.1, m.z * 0.1, 0.1), V(m.x, m.y, m.z, 0.07), V(e.x, e.y, e.z, 0.035)], bark, h("b5543a"), 4)
		var t := m + P(q[0] - 0.7, 0.3, 0.5); s.limb(m, t, 0.045, 0.02, bark, 3, true); s.puff(e, Vector3(q[3], q[3] * 0.55, q[3]), s.about(g), 6); s.puff(t, Vector3(0.29, 0.18, 0.29), s.about(g), 4, true)
static func blackberry(s: PlantShape) -> void:      # a tangled mound of leaves, a few canes that arch out, berries black and red
	var g := h("4f7340"); var tip := h("9dbb68"); s.shag(Vector3(0, 0.34, 0), Vector3(0.8, 0.5, 0.75), 52, 0.32, 0.23, 0.1, g, tip); s.shag(Vector3(0.75, 0.2, 0.4), Vector3(0.48, 0.32, 0.45), 28, 0.28, 0.2, 0.1, g, tip); s.shag(Vector3(-0.72, 0.22, -0.3), Vector3(0.5, 0.35, 0.45), 28, 0.28, 0.2, 0.1, g, tip)
	for k in 4: var t := k * 1.57 + 0.4; var o := P(t, 1.0, 0); s.trunk([V(o.x * 0.4, 0.6, o.z * 0.4, 0.024), V(o.x * 0.95, 1.05, o.z * 0.95, 0.02), V(o.x * 1.5, 0.5, o.z * 1.5, 0.0)], h("9a5a5c"), h("b07068"), 3); s.bough(o * 0.95 + Vector3.UP * 1.05, t + 1.2, 0.28, 0.22, 0.06, g, tip, true)
	for k in 9: var f := sqrt((k + 0.5) / 9.0); var p := P(k * 2.4 + 0.5, f * 0.85, 0); p.y = 0.96 - f * f * 0.5; s.bloom(p, 0.065, h("4a3050") if k % 3 else h("c8384a"), k % 2 == 0)
static func fern_group(s: PlantShape) -> void:      # three shuttlecocks of arching, toothed fronds
	var a := h("5a7d40"); var b := h("abc777")
	for q in [[0.0, 0.0, 1.3, 11], [1.15, 0.5, 0.95, 8], [-0.5, 1.15, 0.85, 8]]:
		var n: int = q[3] if s.lod == 0 else 6
		for k in n: var z: float = q[2] * s.near(0.9, 1.1); s.frond(Vector3(q[0], 0.0, q[1]), k * TAU / n + q[0], 0.95 * z, 0.3 * z, 2.3 * z, 1.95 * z, a, b, 5, false, 0.45)
static func huckleberry(s: PlantShape) -> void:      # a low round bush, red in autumn, blue berries
	var i := 0
	for q in [[0.0, 0.0, 0.42, 0.5, 40], [0.7, 0.55, 0.28, 0.37, 28], [2.7, 0.55, 0.3, 0.38, 28], [4.6, 0.52, 0.27, 0.36, 28]]:
		var c := h(["b5473a", "cc6a40", "a5404c", "c98344"][i]); s.shag(P(q[0], q[1], q[2]), Vector3(q[3], q[3] * 0.8, q[3]), q[4], 0.2, 0.15, 0.2, c.darkened(0.25), c.lightened(0.15)); i += 1
	for k in 9: var f := sqrt((k + 0.4) / 9.0); var p := P(k * 2.4 + 0.4, f * 0.7, 0); p.y = 0.86 - f * f * 0.4; s.bloom(p, 0.045, h("4a5fa8"), k % 2 == 0)
static func red_dogwood(s: PlantShape) -> void:      # a fan of bright red stems, few leaves
	var red := h("c23a34")
	for k in 17:
		var t := k * 2.4; var f := sqrt((k + 0.5) / 17.0); var o := P(t, 1.0, 0); var tall := s.near(1.35, 1.95) * (1.0 - 0.2 * f); var a := o * 0.14 * f; var e := o * 0.95 * f + Vector3.UP * tall; var m := a.lerp(e, 0.5) + Vector3.UP * 0.1; s.trunk([V(a.x, -0.05, a.z, 0.026), V(m.x, m.y, m.z, 0.02), V(e.x, e.y, e.z, 0.0)], red.darkened(0.25), red, 3)
		if s.lod == 0: s.spike(m, m + P(t + 1.1, 0.2, 0.42), 0.03, red, red.lightened(0.1)); if k % 2 == 0: s.bough(m.lerp(e, 0.6), t + 1.8, 0.24, 0.14, 0.05, h("7d8c46"), h("c9b14c"))
static func cow_parsnip(s: PlantShape) -> void:      # tall stalks with flat white umbrellas, big leaves at the foot
	var g := h("6d9146")
	for k in 6 if s.lod == 0 else 4: s.frond(Vector3(0, 0.05, 0), k * 1.05, 0.85, 0.55, 0.95, 0.75, h("4d7436"), h("93b45a"), 3)
	for q in [[0.2, 0.28, 1.85, 0.36], [1.8, 0.4, 1.5, 0.3], [3.3, 0.35, 1.7, 0.33], [4.8, 0.5, 1.28, 0.27], [5.6, 0.12, 1.15, 0.22]]:
		var e := P(q[0], q[1], q[2]); s.limb(P(q[0], 0.05, -0.05), e, 0.03, 0.018, g, 4); s.hat(e + Vector3.UP * 0.02, q[3], 0.11, 9, h("fdfbf0"), h("e6e8cf"), Vector3(s.near(-0.2, 0.2), 0, s.near(-0.2, 0.2)))
		if s.lod == 0: for k in 7: s.bloom(e + P(k * 0.9, q[3] * 0.88, 0.03), 0.075, h("ffffff"))
static func mushroom_stump(s: PlantShape) -> void:      # a cut stump with moss and three sizes of caps
	var bark := h("7a6049"); s.trunk([V(0, -0.15, 0, 0.62), V(0, 0.18, 0, 0.42), V(0.02, 0.62, 0, 0.37)], h("93785e"), h("a3866a"), 9, 0.1); var ring := []
	var n := 9 if s.lod == 0 else 4
	for k in n: ring.append(P(TAU * k / n, 0.37, 0.62) + Vector3(0.02, 0, 0))
	s.lid(ring, Vector3(0.02, 0.625, 0), h("dcb988")); s.puff(Vector3(-0.3, 0.5, 0.16), Vector3(0.24, 0.16, 0.24), h("7f9c45"), 6); s.puff(Vector3(0.42, 0.06, -0.25), Vector3(0.3, 0.15, 0.26), h("6f8f3f"), 6)
	for q in [[0.42, 0.42, 0.34, 0.2], [0.68, 0.24, 0.24, 0.15], [0.52, 0.68, 0.2, 0.13], [0.12, 0.62, 0.42, 0.13], [-0.45, 0.5, 0.18, 0.12], [0.1, 0.05, 0.8, 0.11], [0.2, -0.08, 0.74, 0.08]]:
		var p := Vector3(q[0], q[2], q[1]); s.limb(Vector3(q[0], q[2] - (0.2 if q[2] > 0.7 else q[2] + 0.02), q[1]), p + Vector3.UP * 0.02, q[3] * 0.28, q[3] * 0.24, h("efe3cb"), 4); s.hat(p, q[3], q[3] * 0.62, 8, h("d9502d"), h("b03a24"))
		if s.lod == 0: for k in 3: s.bloom(p + P(k * 2.1 + 0.4, q[3] * 0.5, q[3] * 0.34), q[3] * 0.13, h("fff4de"))
	for k in 5: s.blades(P(k * 1.3 + 0.2, 0.62, 0), 3, 0.08, 0.34, 0.6, 0.04, h("5d7a35"), h("a3b45a"), false)

# ---------- meadows, water, snow
static func bunch_grass(s: PlantShape) -> void:      # tall straw fountain with seed heads
	s.blades(Vector3.ZERO, 40, 0.2, 1.05, 0.85, 0.05, h("7b8142"), h("d9c67c"))
	for k in 9: var t := k * 2.4; var a := P(t, 0.08, 0); var e := P(t, 0.42, s.near(1.25, 1.5)); s.spike(a, e, 0.022, h("b5a25a"), h("e2cf8c")); s.spike(e - Vector3.UP * 0.1, e + P(t, 0.12, 0.24), 0.07, h("d8b56a"), h("f0dca0"))
static func wildflowers(s: PlantShape) -> void:      # yellow, white, red and blue in one patch
	s.blades(Vector3.ZERO, 46, 0.95, 0.4, 0.6, 0.055, h("5f7a3a"), h("a6b965"), false); var c := ["f2c62f", "ffffff", "d8513a", "6f85d8", "e79bbd"]
	for k in 26:
		var f := sqrt((k + 0.5) / 26.0) * 0.95; var p := P(k * 2.4, f, s.near(0.36, 0.64)); var q := h(c[(k * 7 / 5) % 5]); s.spike(p * Vector3(0.95, 0, 0.95), p, 0.022, h("5f7a3a"), h("8aa34e"))
		if s.lod == 1 and k % 2: continue
		s.hat(p, 0.11, -0.035, 6, h("f6d14a") if (k * 7 / 5) % 5 else h("6b4a30"), q, P(s.near(0, TAU), 0.75, 0))
static func lupine(s: PlantShape) -> void:      # purple candles over star shaped leaves
	for k in 8: var p := P(k * 2.4, 0.12 + k * 0.06, s.near(0.2, 0.36)); s.hat(p, 0.24, -0.05, 6, h("66874e"), h("a3bb76"), P(k * 2.4, -0.3, 0))
	for k in 9:
		var p := P(k * 2.4 + 0.6, 0.08 + k * 0.06, 0); var tall := s.near(0.75, 1.1); s.limb(p, p + Vector3.UP * tall * 0.95, 0.013, 0.01, h("7d9658"), 3, true); var c := s.about(h(["7560bd", "8a74cb", "6a68b8"][k % 3]))
		var n := 4 if s.lod == 0 else 1
		for i in n: var t := i / 4.0; s.hat(p + Vector3.UP * tall * (0.42 + t * 0.56), 0.1 * (1.0 - t * 0.75), tall * (0.2 if s.lod == 0 else 0.6), 5, c.lerp(h("e6dcf4"), 0.25 + t * 0.6), c.darkened(0.1))
static func heather(s: PlantShape) -> void:      # a low mat with thousands of pink bells, almost a carpet
	var i := 0
	for q in [[0.0, 0.0, 0.66, 0.34], [0.78, 0.25, 0.5, 0.26], [-0.68, 0.4, 0.54, 0.28], [0.25, -0.72, 0.52, 0.27], [0.1, 0.8, 0.46, 0.24], [-0.6, -0.46, 0.44, 0.22]]:
		var c := h(["b57aa4", "c993ba", "a5709f", "bd80a8", "ab74a2", "d0a3c2"][i]); s.puff(Vector3(q[0], 0.04, q[1]), Vector3(q[2], q[3] * 0.9, q[2]), h("6e7f52"), 6, i > 3)
		var n := 26 if s.lod == 0 else 6
		for k in n: var f := sqrt((k + 0.3) / n); var o := P(k * 2.4, q[2] * f, 0); var p := Vector3(q[0], 0.02 + q[3] * 0.85 * (1.0 - f * f * 0.75), q[1]) + o; s.spike(p, p + o * 0.22 + Vector3.UP * s.near(0.14, 0.24), 0.085 * (1.0 + s.lod), c.darkened(0.12), s.about(c.lightened(0.25)))
		i += 1
static func cattails(s: PlantShape) -> void:      # brown sausages on sticks, sword leaves, at the edge of water
	s.blades(Vector3.ZERO, 21, 0.5, 1.75, 0.3, 0.08, h("4f7038"), h("a8b862"))
	for k in 8: var p := P(k * 2.4 + 0.5, 0.08 + 0.055 * k, 0); var y := s.near(1.4, 1.95); var o := P(k * 2.4, 0.06, 0); var a := p + o + Vector3.UP * y; s.limb(p, a, 0.016, 0.014, h("8f9a55"), 3); s.trunk([V(a.x, y - 0.02, a.z, 0.03), V(a.x, y + 0.02, a.z, 0.058), V(a.x, y + 0.3, a.z, 0.055), V(a.x, y + 0.34, a.z, 0.0)], h("6b3f24"), h("8a5530"), 5); s.spike(a + Vector3.UP * 0.3, a + Vector3.UP * 0.52, 0.02, h("b8a060"), h("d8c88a"))
static func swamp_lantern(s: PlantShape) -> void:      # skunk cabbage: huge shiny leaves around yellow hoods
	for k in 10 if s.lod == 0 else 5: var up := 0.95 if k % 2 else 0.8; s.frond(Vector3(0, 0, 0), k * 0.63 + 0.3, 0.42 if k % 2 else 0.95, 0.42, up, 0.1 if k % 2 else 0.55, h("4d8040"), h("a6cb6a"), 4)
	for q in [[1.1, 0.62, 0.62], [2.2, 0.5, 0.5], [0.1, 0.55, 0.52]]:
		var p := P(q[0], q[1], 0); var y: float = q[2]; var o := P(q[0], 1.0, 0); var d := Vector3(-o.z, 0, o.x); var c := h("efcd45"); s.limb(p - o * 0.02, p - o * 0.02 + Vector3.UP * y * 0.72, 0.04, 0.03, h("f3e7a0"), 5)
		for e in [-1.0, 1.0]: var edge: Vector3 = p + d * e * 0.17 + Vector3.UP * y * 0.55 + o * 0.03; var back := p - o * 0.13 + Vector3.UP * y * 0.5; var tip := p - o * 0.02 + Vector3.UP * y * 1.25; s.tri(p - o * 0.03, edge, back, o + d * e * -0.4, o + d * e * -0.4, o, c.darkened(0.25), c, c); s.tri(back, edge, tip, o, o + d * e * -0.4, o, c.darkened(0.1), c, c.lightened(0.25)); s.tri(p + o * 0.05, edge, p - o * 0.03, d * e, d * e, d * e, c.darkened(0.3), c, c.darkened(0.3))
static func snow_bush(s: PlantShape) -> void:      # dark twigs and green under a cap of snow
	var g := h("5a7a60"); var i := 0
	for q in [[0.0, 0.05, 0.44, 0.66], [0.7, 0.72, 0.26, 0.47], [2.6, 0.68, 0.28, 0.5], [4.5, 0.7, 0.25, 0.47]]:
		var p := P(q[0], q[1], q[2]); s.puff(p, Vector3(q[3], q[3] * 0.72, q[3]), g, 7); s.puff(p + Vector3.UP * q[3] * 0.42, Vector3(q[3] * 0.98, q[3] * 0.48, q[3] * 0.98), h("f3f8fd"), 7); i += 1
	for k in 7: var o := P(k * 0.95, 1.0, 0); s.limb(o * 0.45 + Vector3.UP * 0.35, o * 1.2 + Vector3.UP * s.near(0.55, 0.95), 0.022, 0.0, h("5c463a"), 3, true)
	s.hat(Vector3(0, -0.03, 0), 1.35, 0.14, 9, h("ffffff"), h("e6eef6"))
static func creeping_juniper(s: PlantShape) -> void:      # flat blue green fingers that crawl over rock
	var a := h("4f7565"); var b := h("a3c4a8"); s.shag(Vector3(0, 0.1, 0), Vector3(0.75, 0.24, 0.7), 46, 0.42, 0.13, 0.12, a, b)
	for q in [[0.5, 0.75, 0.42], [2.3, 0.7, 0.46], [3.7, 0.8, 0.4], [5.2, 0.72, 0.44]]: s.shag(P(q[0], q[1], 0.06), Vector3(q[2], 0.17, q[2]), 22, 0.38, 0.12, 0.05, a, b)
	for k in 7: s.bloom(P(k * 2.4, 0.2 + 0.09 * k, 0.36 - 0.02 * k), 0.045, h("6a7fb8"))