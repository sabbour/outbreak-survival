extends Node

# Generative mission campaign. Each mission is a seeded district with a day objective,
# a night defense at a site, and random events. The run ends on death.
const World = preload("res://world.gd")
const Zombies = preload("res://zombies.gd")

const HALF := 66.0
const GRID_N := 136
const GRID_O := 68.0
const DAY_LEN := 150.0
const FORTIFY_TIME := 70.0
const BUILD_WINDOW := 20.0
const TEMPLATES := ["power", "rescue", "cache", "beacon", "radio", "nest", "boss"]
const TEMPLATE_NAMES := {"power": "RESTORE POWER", "rescue": "RESCUE A SURVIVOR", "cache": "RETRIEVE A SUPPLY CACHE",
	"beacon": "REPAIR AND DEFEND THE BEACON", "radio": "CALL THE EVACUATION", "nest": "DESTROY THE SCREAMER NEST", "boss": "BOSS HUNT"}
const LOCATIONS := ["MILLBROOK", "ASHFORD YARDS", "NORTH DOCKS", "CEDAR HEIGHTS", "IRONGATE", "RIVERSIDE", "OLD TOWN",
	"KESTREL PARK", "FOUNDRY ROW", "HARBOR LINE", "GREYWATER", "SALT FLATS", "PINE HOLLOW", "CANAL STREET"]
const TYPE_INFO := {
	"clinic": {"title": "CLINIC", "tint": Color("#647e77"), "style": 0, "loot": ["medkit", "medkit", "stamina"]},
	"hospital": {"title": "HOSPITAL", "tint": Color("#6f8580"), "style": 3, "loot": ["medkit", "medkit", "power"]},
	"garage": {"title": "GARAGE", "tint": Color("#8a6d50"), "style": 0, "loot": ["boards", "battery", "scrap"]},
	"warehouse": {"title": "WAREHOUSE", "tint": Color("#6b5645"), "style": 1, "loot": ["boards", "scrap", "boards"]},
	"outpost": {"title": "OUTPOST", "tint": Color("#5d6880"), "style": 4, "loot": ["cells", "grenade", "cells"]},
	"checkpoint": {"title": "CHECKPOINT", "tint": Color("#4d5650"), "style": 0, "loot": ["cells", "grenade"]},
	"substation": {"title": "SUBSTATION", "tint": Color("#57607a"), "style": 0, "loot": ["battery", "cells"]},
	"radio": {"title": "RADIO TOWER", "tint": Color("#5e5a4a"), "style": 4, "loot": ["cells", "battery"]},
	"apartments": {"title": "APARTMENTS", "tint": Color("#57484d"), "style": 3, "loot": ["medkit", "cells", "scrap", "boards"]},
	"safehouse": {"title": "SAFE HOUSE", "tint": Color("#4e6355"), "style": 0, "loot": ["medkit"]},
}
# Interior spots in the local frame of a generated building. The door is on +z.
const SPOTS := [Vector3(-3.1, 0.03, -3.45), Vector3(3.1, 0.03, -3.45), Vector3(2.1, 0.03, 3.4),
	Vector3(-2.1, 0.03, 3.4), Vector3(-3.1, 0.03, 0.3), Vector3(3.1, 0.03, 0.9)]
const KEY_TYPES := ["clinic", "garage", "outpost"]
const FILL_TYPES := ["warehouse", "apartments", "clinic", "garage", "outpost", "hospital", "checkpoint", "apartments", "warehouse", "garage"]

var game
var layout: Dictionary = {}
var next_layout: Dictionary = {}
var mission := 0
var survived := 0
var run_seed := 0
var stage := 0
var obj_done := false
var obj_failed := false
var hold_on := false
var hold_t := 0.0
var hold_need := 14.0
var defend_t := 0.0
var attackers := 0
var attack_cd := 0.0
var carrying := false
var companion: Dictionary = {}
var nest: Dictionary = {}
var boss: Dictionary = {}
var fired: Array[String] = []
var side: Dictionary = {}
var drop: Dictionary = {}
var day_t := 0.0
var night_t := 0.0
var night_left := 0
var night_total := 0
var spawn_cd := 0.0
var spawn_i := 0
var boss_due := false
var boss_spawned := false
var blackout_t := 0.0
var storm_t := 0.0
var storm_cd := 0.0
var patrol_cd := 4.0
var loot_nodes: Array[Dictionary] = []
var labels: Array[Label3D] = []
var obj_label: Label3D
var site_label: Label3D
var refs: Dictionary = {}
var grid := PackedByteArray()
var flow := PackedInt32Array()
var flow_dirty := true
var flow_cd := 0.0
var debrief: Dictionary = {}
var time_k := 1.0
var label_cd := 0.0
var floods_on := false


# ---------------------------------------------------------------- Layout generation (pure, seeded)

static func pick_template(seed_v: int, n: int) -> String:
	# A seeded order of the templates. Each mission in a row is different. No boss hunt before mission 4.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 31 + 7
	var order: Array = TEMPLATES.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp: String = order[i]
		order[i] = order[j]
		order[j] = tmp
	var t: String = order[(n - 1) % order.size()]
	if n < 4 and t == "boss":
		t = order[n % order.size()]
	return t


static func shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func lot_xf(b: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(b.yaw)), b.pos)


static func generate(seed_v: int, n: int, force_template := "") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 7919 + n * 104729 + 17
	var template: String = force_template if force_template != "" else pick_template(seed_v, n)
	var xs: Array[float] = []
	var zs: Array[float] = []
	for i in range(4):
		xs.append(snappedf(-48.0 + i * 32.0 + rng.randf_range(-3.0, 3.0), 0.5))
		zs.append(snappedf(-48.0 + i * 32.0 + rng.randf_range(-3.0, 3.0), 0.5))
	# One or two blocks are open plazas. The rest hold two or three buildings each.
	var plaza_ids := {}
	var n_plaza := 1 + rng.randi() % 2
	while plaza_ids.size() < n_plaza:
		plaza_ids[rng.randi() % 9] = true
	var buildings: Array[Dictionary] = []
	var plazas: Array[Dictionary] = []
	for b in range(9):
		var bi := b % 3
		var bj := b / 3
		var x0: float = xs[bi] + 4.0
		var x1: float = xs[bi + 1] - 4.0
		var z0: float = zs[bj] + 4.0
		var z1: float = zs[bj + 1] - 4.0
		var cx := (x0 + x1) * 0.5
		var cz := (z0 + z1) * 0.5
		if plaza_ids.has(b):
			plazas.append({"center": Vector3(cx, 0, cz), "x0": x0, "x1": x1, "z0": z0, "z1": z1, "block": b})
			continue
		var want := 2 if rng.randf() < 0.7 else 3
		var cands: Array = []
		for s in ["n", "s", "w", "e"]:
			for t in [-6.0, 0.0, 6.0]:
				cands.append([s, t])
		shuffle(cands, rng)
		var rects: Array[Rect2] = []
		for c in cands:
			if rects.size() >= want:
				break
			var s: String = c[0]
			var t: float = c[1]
			var pos := Vector3.ZERO
			var yaw := 0.0
			var hx := 4.3
			var hz := 4.8
			match s:
				"n":
					pos = Vector3(cx + t, 0, z0 + 5.1)
					yaw = PI
				"s":
					pos = Vector3(cx + t, 0, z1 - 5.1)
				"w":
					pos = Vector3(x0 + 5.1, 0, cz + t)
					yaw = -PI / 2.0
					hx = 4.8
					hz = 4.3
				"e":
					pos = Vector3(x1 - 5.1, 0, cz + t)
					yaw = PI / 2.0
					hx = 4.8
					hz = 4.3
			var r := Rect2(pos.x - hx, pos.z - hz, hx * 2.0, hz * 2.0)
			if r.position.x < x0 - 0.2 or r.end.x > x1 + 0.2 or r.position.y < z0 - 0.2 or r.end.y > z1 + 0.2:
				continue
			var ok := true
			for other in rects:
				if other.grow(1.0).intersects(r):
					ok = false
			if not ok:
				continue
			rects.append(r)
			var fwd := Vector3(sin(yaw), 0, cos(yaw))
			buildings.append({"pos": pos, "yaw": yaw, "fwd": fwd, "door": pos + fwd * 6.0, "block": b, "type": "",
				"seed": rng.randi(), "rect": r, "style": 0})
	# Player insertion: an outer intersection.
	var outer: Array[Vector3] = []
	for i in range(4):
		for j in range(4):
			if i == 0 or i == 3 or j == 0 or j == 3:
				outer.append(Vector3(xs[i], 0, zs[j]))
	var spawn: Vector3 = outer[rng.randi() % outer.size()]
	var order: Array = range(buildings.size())
	shuffle(order, rng)
	var far: Array = order.filter(func(k): return (buildings[k].pos as Vector3).distance_to(spawn) > 42.0)
	if far.is_empty():
		far = order.duplicate()
	var used := {}
	var obj := {"kind": template, "building": -1, "pos": Vector3.ZERO, "pos2": Vector3.ZERO}
	var site := {"building": -1, "core": Vector3.ZERO, "door": Vector3.ZERO, "fwd": Vector3.FORWARD, "kind": "building", "yaw": 0.0}
	var pick_far := func() -> int:
		for k in far:
			if not used.has(k):
				used[k] = true
				return int(k)
		for k in order:
			if not used.has(k):
				used[k] = true
				return int(k)
		return 0
	var pick_near := func(to: Vector3, min_d: float) -> int:
		var best := -1
		var best_d := INF
		for k in order:
			if used.has(k):
				continue
			var d := (buildings[k].pos as Vector3).distance_to(to)
			if d >= min_d and d < best_d:
				best_d = d
				best = int(k)
		if best < 0:
			for k in order:
				if not used.has(k):
					best = int(k)
					break
		used[best] = true
		return best
	var far_plaza: Dictionary = plazas[0]
	for pz in plazas:
		if (pz.center as Vector3).distance_to(spawn) > (far_plaza.center as Vector3).distance_to(spawn):
			far_plaza = pz
	var set_site := func(k: int) -> void:
		var bd: Dictionary = buildings[k]
		site.building = k
		site.door = bd.door
		site.core = (bd.pos as Vector3) + (bd.fwd as Vector3) * 5.3
		site.fwd = bd.fwd
		site.yaw = bd.yaw
	match template:
		"power", "radio":
			var k: int = pick_far.call()
			buildings[k].type = "substation" if template == "power" else "radio"
			var bd: Dictionary = buildings[k]
			var right := Vector3(cos(float(bd.yaw)), 0, -sin(float(bd.yaw)))
			obj.building = k
			obj.pos = (bd.pos as Vector3) + (bd.fwd as Vector3) * 5.6 + right * 3.2
			set_site.call(k)
		"rescue":
			var k: int = pick_far.call()
			buildings[k].type = ["apartments", "clinic", "warehouse"][rng.randi() % 3]
			obj.building = k
			obj.pos = lot_xf(buildings[k]) * (SPOTS[rng.randi() % 2] as Vector3)
			var s: int = pick_near.call(spawn, 0.0)
			buildings[s].type = "safehouse"
			set_site.call(s)
			obj.pos2 = site.core
		"cache":
			var k: int = pick_far.call()
			buildings[k].type = "warehouse"
			obj.building = k
			obj.pos = lot_xf(buildings[k]) * (SPOTS[rng.randi() % 2] as Vector3)
			var s: int = pick_near.call(buildings[k].pos, 28.0)
			buildings[s].type = "outpost"
			set_site.call(s)
			obj.pos2 = site.core
		"beacon":
			obj.pos = (far_plaza.center as Vector3) + Vector3(0, 0, 0)
			site.kind = "beacon"
			site.core = obj.pos
			site.door = obj.pos + Vector3(0, 0, 3.0)
			site.fwd = Vector3.BACK
			site.yaw = 0.0
		"nest", "boss":
			obj.pos = (far_plaza.center as Vector3) + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
			var s: int = pick_near.call(obj.pos, 30.0)
			buildings[s].type = "outpost"
			set_site.call(s)
	# The other buildings: at least one clinic, garage and outpost, then a mix.
	var fill: Array = KEY_TYPES.duplicate()
	var extra: Array = FILL_TYPES.duplicate()
	shuffle(extra, rng)
	fill.append_array(extra)
	fill.append_array(extra)
	var fi := 0
	for k in order:
		if buildings[k].type == "":
			buildings[k].type = fill[fi % fill.size()]
			fi += 1
	for bd in buildings:
		var info: Dictionary = TYPE_INFO[bd.type]
		bd.title = info.title
		bd.style = info.style
		bd.tint = info.tint
	# Loot inside the buildings. The loot type matches the building type.
	var loot: Array[Dictionary] = []
	var lurkers: Array[Dictionary] = []
	var taken := {}
	for k in range(buildings.size()):
		var bd: Dictionary = buildings[k]
		var info: Dictionary = TYPE_INFO[bd.type]
		var kinds: Array = info.loot
		var count := 1 + (1 if rng.randf() < 0.5 else 0)
		var spot_ids: Array = range(SPOTS.size()) if k != int(site.building) else [0, 1, 2, 3]
		shuffle(spot_ids, rng)
		for c in range(count):
			var sid: int = spot_ids[c]
			var p: Vector3 = lot_xf(bd) * (SPOTS[sid] as Vector3)
			if obj.building == k and p.distance_to(obj.pos) < 1.0:
				continue
			loot.append({"pos": p, "kind": kinds[c % kinds.size()], "building": k})
			taken["%d:%d" % [k, sid]] = true
	# One building holds a power-up hologram.
	var hk: int = order[rng.randi() % order.size()]
	loot.append({"pos": lot_xf(buildings[hk]) * Vector3(0, 0.03, 0), "kind": "power", "building": hk})
	# Lurkers wait in the dark rooms. Never in the defense site or the survivor building.
	var n_lurk := clampi(1 + n / 2, 1, 4)
	var tries := 0
	while lurkers.size() < n_lurk and tries < 40:
		tries += 1
		var k: int = order[rng.randi() % order.size()]
		if k == site.building or k == obj.building:
			continue
		var sid := rng.randi() % SPOTS.size()
		if taken.has("%d:%d" % [k, sid]):
			continue
		taken["%d:%d" % [k, sid]] = true
		var roll := rng.randf()
		var kind := "walker"
		if n >= 2 and roll < 0.35:
			kind = "stalker"
		elif n >= 3 and roll < 0.55:
			kind = "crawler"
		var local: Vector3 = SPOTS[sid]
		lurkers.append({"pos": lot_xf(buildings[k]) * local, "yaw": float(buildings[k].yaw) + (PI if local.z > 0 else 0.0), "kind": kind})
	# Street cover: jersey barriers, sandbags, wrecked cars and crates. The center lane stays clear.
	var cover: Array[Dictionary] = []
	var lines: Array = []
	for i in range(4):
		for j in range(3):
			lines.append({"vertical": true, "c": xs[i], "a": zs[j] + 5.0, "b": zs[j + 1] - 5.0})
			lines.append({"vertical": false, "c": zs[i], "a": xs[j] + 5.0, "b": xs[j + 1] - 5.0})
	var kinds_c := ["jersey", "sandbags", "car", "crates", "jersey", "car"]
	for ln in lines:
		if rng.randf() > 0.55:
			continue
		var t := rng.randf_range(float(ln.a), float(ln.b))
		var lane := (-1.0 if rng.randf() < 0.5 else 1.0) * rng.randf_range(2.4, 2.9)
		var pos := Vector3(float(ln.c) + lane, 0, t) if ln.vertical else Vector3(t, 0, float(ln.c) + lane)
		var yaw := (0.0 if ln.vertical else PI / 2.0) + rng.randf_range(-0.3, 0.3)
		cover.append({"kind": kinds_c[rng.randi() % kinds_c.size()], "pos": pos, "yaw": yaw})
	for pz in plazas:
		for c in range(2):
			var p := (pz.center as Vector3) + Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8))
			if p.distance_to(obj.pos) < 6.0 or p.distance_to(site.core) < 6.0:
				continue
			cover.append({"kind": "car", "pos": p, "yaw": rng.randf() * TAU})
	# Cover never blocks a door, the objective or the defense site.
	var keep_clear: Array[Vector3] = [obj.pos, site.core, spawn]
	for bd in buildings:
		keep_clear.append((bd.pos as Vector3) + (bd.fwd as Vector3) * 5.2)
	cover.assign(cover.filter(func(cv):
		for kp in keep_clear:
			if (cv.pos as Vector3).distance_to(kp) < 4.2:
				return false
		return true))
	# A shallow drainage channel across one inner street, with a plank crossing.
	var channel := {}
	if n >= 2 and rng.randf() < 0.6:
		var ci := 1 + rng.randi() % 2
		var cj := rng.randi() % 3
		var zc := (zs[cj] + zs[cj + 1]) * 0.5
		var cxv: float = xs[ci]
		channel = {"x0": cxv - 4.4, "x1": cxv + 4.4, "z": zc, "crossing": cxv + (2.2 if rng.randf() < 0.5 else -2.2)}
		cover.assign(cover.filter(func(cv): return absf((cv.pos as Vector3).z - zc) > 3.0 or absf((cv.pos as Vector3).x - cxv) > 6.0))
	var drums: Array[Vector3] = []
	for i in range(3):
		var ln: Dictionary = lines[rng.randi() % lines.size()]
		var t := rng.randf_range(float(ln.a), float(ln.b))
		var lane := (-1.0 if rng.randf() < 0.5 else 1.0) * 3.4
		drums.append(Vector3(float(ln.c) + lane, 0, t) if ln.vertical else Vector3(t, 0, float(ln.c) + lane))
	var lamps: Array[Vector3] = []
	for i in range(5):
		lamps.append(Vector3(xs[rng.randi() % 4] + 4.6, 0, zs[rng.randi() % 4] + 4.6))
	# Night: robots come from two to four street ends, spread around the site.
	var ends: Array[Vector3] = []
	for i in range(4):
		ends.append(Vector3(xs[i], 0, -HALF + 3.0))
		ends.append(Vector3(xs[i], 0, HALF - 3.0))
		ends.append(Vector3(-HALF + 3.0, 0, zs[i]))
		ends.append(Vector3(HALF - 3.0, 0, zs[i]))
	shuffle(ends, rng)
	var want_dirs := clampi(2 + n / 3, 2, 4)
	var approaches: Array[Vector3] = []
	var sc: Vector3 = site.core
	for e in ends:
		if approaches.size() >= want_dirs:
			break
		var ang := atan2(e.x - sc.x, e.z - sc.z)
		var ok := e.distance_to(sc) > 30.0
		for a in approaches:
			if absf(angle_difference(ang, atan2(a.x - sc.x, a.z - sc.z))) < 1.0:
				ok = false
		if ok:
			approaches.append(e)
	if approaches.size() < 2:
		approaches.append(ends[0])
		approaches.append(ends[1])
	# Random events on a seeded schedule.
	var events: Array[Dictionary] = []
	var day_kinds := ["drop", "radio", "siren", "storm", "drop"]
	if n >= 4 and template != "boss":
		day_kinds.append("boss")
	var n_day := 1 if n == 1 else 2
	var t0 := rng.randf_range(28.0, 45.0)
	for e in range(n_day):
		events.append({"kind": "drop" if (n == 1 and e == 0) else day_kinds[rng.randi() % day_kinds.size()], "t": t0 + e * rng.randf_range(38.0, 50.0), "phase": "day"})
	if n >= 2:
		var night_kinds := ["blackout", "siren", "storm"]
		events.append({"kind": night_kinds[rng.randi() % night_kinds.size()], "t": rng.randf_range(18.0, 34.0), "phase": "night"})
	var mix: Array = ["walker", "walker"]
	if n >= 1:
		mix.append("brute")
	if n >= 2:
		mix.append("stalker")
		mix.append("screamer")
	if n >= 3:
		mix.append("crawler")
		mix.append("stalker")
	var loc_name := "%s // SECTOR %02d" % [LOCATIONS[rng.randi() % LOCATIONS.size()], 1 + rng.randi() % 40]
	return {"seed": seed_v, "mission": n, "template": template, "name": loc_name, "xs": xs, "zs": zs, "spawn": spawn,
		"buildings": buildings, "plazas": plazas, "objective": obj, "site": site, "loot": loot, "lurkers": lurkers,
		"cover": cover, "channel": channel, "drums": drums, "lamps": lamps, "approaches": approaches, "events": events,
		"mix": mix, "boss_night": n % 3 == 0}


# ---------------------------------------------------------------- Navigation grid and flow field

static func cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(int(floor(p.x + GRID_O)), 0, GRID_N - 1), clampi(int(floor(p.z + GRID_O)), 0, GRID_N - 1))


static func cell_center(c: Vector2i) -> Vector3:
	return Vector3(c.x - GRID_O + 0.5, 0, c.y - GRID_O + 0.5)


static func mark_box(g: PackedByteArray, center: Vector3, half: Vector2, yaw: float, value: int, inflate := 0.35) -> PackedByteArray:
	# Marks every cell whose center is inside the rotated box, grown by the robot radius.
	var hx := half.x + inflate
	var hz := half.y + inflate
	var c := cos(yaw)
	var s := sin(yaw)
	var ex := absf(c) * hx + absf(s) * hz
	var ez := absf(s) * hx + absf(c) * hz
	var a := cell(center - Vector3(ex, 0, ez))
	var b := cell(center + Vector3(ex, 0, ez))
	for iz in range(a.y, b.y + 1):
		for ix in range(a.x, b.x + 1):
			var p := cell_center(Vector2i(ix, iz)) - center
			var lx := p.x * c - p.z * s
			var lz := p.x * s + p.z * c
			if absf(lx) <= hx and absf(lz) <= hz:
				var i := ix + iz * GRID_N
				if g[i] == 0 or value == 1:
					g[i] = value
	return g


static func make_grid(lay: Dictionary) -> PackedByteArray:
	var g := PackedByteArray()
	g.resize(GRID_N * GRID_N)
	for iz in range(GRID_N):
		for ix in range(GRID_N):
			var p := cell_center(Vector2i(ix, iz))
			if absf(p.x) > HALF - 1.0 or absf(p.z) > HALF - 1.0:
				g[ix + iz * GRID_N] = 1
	# Building walls, from the wall boxes of the generated building. The door gap stays open.
	var walls := [[Vector3(0, 0, -4.2), Vector2(4.0, 0.16)], [Vector3(-3.85, 0, 0), Vector2(0.16, 4.2)], [Vector3(3.85, 0, 0), Vector2(0.16, 4.2)],
		[Vector3(-2.7, 0, 4.2), Vector2(1.25, 0.16)], [Vector3(2.7, 0, 4.2), Vector2(1.25, 0.16)]]
	for bd in lay.buildings:
		var xf := lot_xf(bd)
		for w in walls:
			g = mark_box(g, xf * (w[0] as Vector3), w[1], float(bd.yaw), 1)
	for cv in lay.cover:
		var half := Vector2(1.3, 0.35)
		match String(cv.kind):
			"car":
				half = Vector2(0.9, 1.8)
			"crates":
				half = Vector2(0.55, 0.9)
			"sandbags":
				half = Vector2(1.2, 0.35)
		g = mark_box(g, cv.pos, half, float(cv.yaw), 1)
	return g


static func reachable(g: PackedByteArray, from: Vector3, to: Vector3) -> bool:
	var a := cell(from)
	var b := cell(to)
	var seen := PackedByteArray()
	seen.resize(GRID_N * GRID_N)
	var queue := PackedInt32Array([a.x + a.y * GRID_N])
	seen[queue[0]] = 1
	var head := 0
	var goal := b.x + b.y * GRID_N
	# The goal counts as reached at any free cell within 1.3 m: the grid is coarser than the player.
	var goals := {}
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var cc := Vector2i(b.x + dx, b.y + dz)
			if cc.x >= 0 and cc.y >= 0 and cc.x < GRID_N and cc.y < GRID_N and cell_center(cc).distance_to(Vector3(to.x, 0, to.z)) < 1.3:
				goals[cc.x + cc.y * GRID_N] = true
	while head < queue.size():
		var i: int = queue[head]
		head += 1
		if i == goal or goals.has(i):
			return true
		var x := i % GRID_N
		var z := i / GRID_N
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = x + d.x
			var nz: int = z + d.y
			if nx < 0 or nz < 0 or nx >= GRID_N or nz >= GRID_N:
				continue
			var j := nx + nz * GRID_N
			if seen[j] == 0 and (g[j] != 1 or j == goal):
				seen[j] = 1
				queue.append(j)
	return false


func compute_flow() -> void:
	# Dial's algorithm on the 1 m grid toward the site core. Buildables are passable at a high cost,
	# so robots walk around them when they can and attack them when they must.
	flow_dirty = false
	var g := grid.duplicate()
	if game.build != null:
		for pc in game.build.pieces.values():
			if bool(pc.get("blocks", false)):
				var sz: Vector3 = pc.size
				g = mark_box(g, pc.pos, Vector2(sz.x * 0.5, sz.z * 0.5), float(pc.yaw), 2, 0.25)
	var total := GRID_N * GRID_N
	flow = PackedInt32Array()
	flow.resize(total)
	flow.fill(1 << 29)
	var goal := cell(site_core())
	var gi := goal.x + goal.y * GRID_N
	flow[gi] = 0
	var buckets: Array = [[gi]]
	var cur := 0
	var dirs := [[1, 0, 2], [-1, 0, 2], [0, 1, 2], [0, -1, 2], [1, 1, 3], [1, -1, 3], [-1, 1, 3], [-1, -1, 3]]
	while cur < buckets.size():
		var bucket: Array = buckets[cur]
		var k := 0
		while k < bucket.size():
			var i: int = bucket[k]
			k += 1
			if flow[i] != cur:
				continue
			var x := i % GRID_N
			var z := i / GRID_N
			for d in dirs:
				var nx: int = x + int(d[0])
				var nz: int = z + int(d[1])
				if nx < 0 or nz < 0 or nx >= GRID_N or nz >= GRID_N:
					continue
				var j := nx + nz * GRID_N
				var gv := g[j]
				if gv == 1:
					continue
				if int(d[2]) == 3 and (g[x + nz * GRID_N] == 1 or g[nx + z * GRID_N] == 1):
					continue
				var nd := cur + int(d[2]) + (40 if gv == 2 else 0)
				if nd < flow[j]:
					flow[j] = nd
					while buckets.size() <= nd:
						buckets.append([])
					(buckets[nd] as Array).append(j)
		buckets[cur] = []
		cur += 1


func flow_goal(pos: Vector3) -> Vector3:
	# The next waypoint downhill on the flow field. Two cells ahead keeps the path smooth.
	if flow.is_empty():
		return site_core()
	var c := cell(pos)
	for step in range(2):
		var best := c
		var best_v: int = flow[c.x + c.y * GRID_N]
		for dz in [-1, 0, 1]:
			for dx in [-1, 0, 1]:
				var nx: int = c.x + dx
				var nz: int = c.y + dz
				if nx < 0 or nz < 0 or nx >= GRID_N or nz >= GRID_N:
					continue
				var v: int = flow[nx + nz * GRID_N]
				if v < best_v:
					best_v = v
					best = Vector2i(nx, nz)
		c = best
	var p := cell_center(c)
	if p.distance_to(Vector3(pos.x, 0, pos.z)) < 0.3:
		return site_core()
	return p


# ---------------------------------------------------------------- Run flow

func begin_run(seed_v := 0) -> void:
	run_seed = seed_v if seed_v != 0 else randi() % 900000 + 1000
	mission = 1
	survived = 0
	debrief = {}
	next_layout = generate(run_seed, mission)


func protected_zones() -> Array:
	# Places that buildables must keep clear: the insertion point, every door, the stations and the site controls.
	var out: Array = [[layout.spawn, 3.0]]
	for bd in layout.buildings:
		out.append([(bd.pos as Vector3) + (bd.fwd as Vector3) * 4.3, 1.7])
	if String(layout.site.kind) == "beacon":
		out.append([layout.site.core, 2.0])
	for st in game.stations:
		out.append([st.pos, 1.3])
	if refs.has("generator"):
		out.append([refs.generator, 1.3])
	if String(layout.objective.kind) in ["power", "radio"]:
		out.append([layout.objective.pos, 1.6])
	return out


func site_core() -> Vector3:
	if layout.is_empty():
		return Vector3.ZERO
	return layout.site.core


func site_name() -> String:
	if layout.is_empty():
		return "SITE"
	if String(layout.site.kind) == "beacon":
		return "BEACON"
	return String(layout.buildings[int(layout.site.building)].title)


func obj_building_name() -> String:
	var k: int = layout.objective.building
	return String(layout.buildings[k].title) if k >= 0 else "PLAZA"


func key_name() -> String:
	return "USE" if game.touch else "E"


func clear_mission() -> void:
	for ln in loot_nodes:
		if is_instance_valid(ln.node):
			ln.node.queue_free()
	loot_nodes.clear()
	for l in labels:
		if is_instance_valid(l):
			l.queue_free()
	labels.clear()
	if not companion.is_empty() and is_instance_valid(companion.body):
		companion.body.queue_free()
	companion = {}
	if not nest.is_empty() and is_instance_valid(nest.node):
		nest.node.queue_free()
	nest = {}
	if not drop.is_empty() and is_instance_valid(drop.node):
		drop.node.queue_free()
	drop = {}
	side = {}
	boss = {}
	obj_label = null
	site_label = null


func start_mission() -> void:
	# Builds the next district, places the player, and starts the day.
	var g = game
	layout = next_layout
	clear_mission()
	g.clear_level()
	g.night = mission
	refs = g.world.build_district(layout)
	g.stations.assign(refs.stations)
	grid = make_grid(layout)
	flow = PackedInt32Array()
	flow_dirty = true
	stage = 0
	obj_done = false
	obj_failed = false
	hold_on = false
	hold_t = 0.0
	hold_need = 14.0
	defend_t = 0.0
	attackers = 0
	attack_cd = 0.0
	carrying = false
	fired.clear()
	day_t = 0.0
	night_t = 0.0
	night_left = 0
	spawn_i = 0
	boss_spawned = false
	blackout_t = 0.0
	storm_t = 0.0
	patrol_cd = 6.0
	floods_on = false
	g.floodlights_powered = false
	g.blackout = false
	g.shelter = 100.0
	g.clock = DAY_LEN * g.dv("clock")
	g.phase = "day"
	var sp: Vector3 = layout.spawn
	g.player.position = sp + Vector3(0, 0.04, 0)
	var to: Vector3 = (layout.objective.pos as Vector3) - sp
	g.player.rotation.y = atan2(-to.x, -to.z)
	g.camera.rotation.x = -0.05
	for p in layout.drums:
		var node := Node3D.new()
		node.position = p
		g.add_child(node)
		World.power_cell(node)
		g.drums.append({"node": node, "position": p, "exploded": false})
	for l in layout.loot:
		spawn_loot(l)
	for lk in layout.lurkers:
		var z: Dictionary = g.spawn_zombie(lk.kind, lk.pos, true, extra_hp(), 0.0)
		(z.body as Node3D).rotation.y = float(lk.yaw)
	setup_objective()
	site_label = world_label(site_core() + Vector3(0, 3.4, 0), "DEFENSE SITE", World.GREEN)
	g.build.reset_for_mission()
	compute_flow()
	g.say(brief_line())
	g.play("radio")
	g.map_dirty = true


func extra_hp() -> int:
	return mini(4, (mission - 1) / 3)


func world_label(at: Vector3, text: String, color: Color) -> Label3D:
	# A guidance label that stays readable at any distance and shows through walls.
	var l := Label3D.new()
	l.text = text
	l.font_size = 30
	l.pixel_size = 0.0016
	l.fixed_size = true
	l.no_depth_test = true
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = color
	l.outline_size = 8
	l.outline_modulate = Color("#071012")
	l.render_priority = 3
	l.position = at
	game.add_child(l)
	labels.append(l)
	return l


func spawn_loot(l: Dictionary) -> void:
	var g = game
	var kind: String = l.kind
	if kind == "power":
		if g.power_spawns:
			g.spawn_power_pickup(l.pos, g.random_power(randf()))
		return
	var tint := Color("#f0ba72")
	var label := "ENERGY CELLS"
	match kind:
		"medkit":
			tint = Color("#ff7b6b")
			label = "MED KIT"
		"stamina":
			tint = Color("#6de39b")
			label = "MEDICAL SUPPLIES"
		"boards":
			tint = Color("#c99a5b")
			label = "BOARDS"
		"battery":
			tint = Color("#e8b85b")
			label = "BATTERY"
		"scrap":
			tint = Color("#aeb6ba")
			label = "SCRAP"
		"grenade":
			tint = Color("#70b6a4")
			label = "GRENADES"
	var node := Node3D.new()
	node.position = l.pos
	g.add_child(node)
	World.supply_case(node, Vector3(0.6, 0.36, 0.44), tint.darkened(0.55), World._glow(tint, 1.6))
	var lbl := Label3D.new()
	lbl.text = label
	lbl.font_size = 26
	lbl.pixel_size = 0.0065
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position.y = 0.8
	lbl.modulate = tint
	lbl.outline_size = 5
	lbl.outline_modulate = Color("#0b1012")
	lbl.visibility_range_end = 16.0
	node.add_child(lbl)
	loot_nodes.append({"node": node, "kind": kind, "pos": l.pos})


func take_loot(ln: Dictionary) -> void:
	var g = game
	match String(ln.kind):
		"medkit":
			g.kits += maxi(1, int(round(1.5 * g.dv("loot"))))
			g.say("You found med kits. Press %s to heal." % ("Heal" if g.touch else "C"))
		"stamina":
			g.kits += 1
			g.stamina = 100.0
			g.tired = false
			g.say("You found a med kit and you feel rested.")
		"boards":
			var nb := maxi(2, int(round(3 * g.dv("loot"))))
			g.boards += nb
			g.say("You found %d boards. Use them to build and repair." % nb)
		"battery":
			g.batteries += 1
			g.say("You found a battery. Use it for turrets, traps or floodlights.")
		"scrap":
			var ns := maxi(2, int(round(4 * g.dv("loot"))))
			g.scrap += ns
			g.say("You found %d scrap. Use it to build." % ns)
		"grenade":
			g.add_grenades(2)
			g.say("You found grenades. Press %s to throw." % ("Grenade" if g.touch else "G"))
		_:
			g.say("You found %d energy cells." % g.add_cells(40))
	g.add_score(40)
	g.play("pick")
	if is_instance_valid(ln.node):
		ln.node.queue_free()
	loot_nodes.erase(ln)


func nearby_loot() -> Dictionary:
	for ln in loot_nodes:
		if game.flat_distance(game.player.position, ln.pos) < 1.7 and absf(game.player.position.y - (ln.pos as Vector3).y) < 1.5:
			return ln
	return {}


# ---------------------------------------------------------------- Objectives

func setup_objective() -> void:
	var o: Dictionary = layout.objective
	var t: String = o.kind
	var p: Vector3 = o.pos
	match t:
		"power":
			hold_need = 14.0
			obj_label = world_label(p + Vector3(0, 2.4, 0), "SUBSTATION PANEL", World.AMBER)
		"radio":
			hold_need = 12.0
			obj_label = world_label(p + Vector3(0, 2.4, 0), "RADIO CONSOLE", World.AMBER)
		"beacon":
			hold_need = 10.0
			obj_label = world_label(p + Vector3(0, 4.4, 0), "BEACON", World.AMBER)
		"rescue":
			spawn_survivor(p)
			obj_label = world_label((layout.buildings[int(o.building)].pos as Vector3) + Vector3(0, 6.0, 0), "SURVIVOR: SEARCH HERE", World.AMBER)
		"cache":
			var node := Node3D.new()
			node.position = p
			game.add_child(node)
			World.supply_case(node, Vector3(0.9, 0.55, 0.6), Color("#3c4a3a"), World._glow(Color("#ffd15c"), 2.0))
			loot_nodes.append({"node": node, "kind": "cache", "pos": p})
			obj_label = world_label(p + Vector3(0, 1.8, 0), "SUPPLY CACHE", World.AMBER)
		"nest":
			spawn_nest(p)
			obj_label = world_label(p + Vector3(0, 3.6, 0), "SCREAMER NEST", World.RED)
		"boss":
			spawn_boss(p, false)
			obj_label = world_label(p + Vector3(0, 5.0, 0), "BOSS", World.RED)


func obj_target() -> Vector3:
	# Where the player must go now. Vector3.INF when the objective is done.
	if obj_done or obj_failed:
		return Vector3.INF
	var o: Dictionary = layout.objective
	match String(o.kind):
		"rescue":
			if stage == 0:
				return o.pos
			if not companion.is_empty() and companion.state == "down":
				return (companion.body as Node3D).position
			return site_core()
		"cache":
			return o.pos if stage == 0 else site_core()
		"boss":
			if not boss.is_empty() and is_instance_valid(boss.body):
				return (boss.body as Node3D).position
			return o.pos
	return o.pos


func complete_objective() -> void:
	if obj_done:
		return
	obj_done = true
	hold_on = false
	var g = game
	g.add_score(400 + mission * 100)
	g.clock = minf(g.clock, FORTIFY_TIME * g.dv("clock") * time_k)
	if is_instance_valid(obj_label):
		obj_label.visible = false
	var msg := "Objective complete. Go to the %s. Build and repair before dark." % site_name().to_lower()
	match String(layout.objective.kind):
		"radio":
			msg = "Evacuation window confirmed. Supplies wait at the radio tower. Fortify it for the night."
			g.add_cells(30)
		"power":
			msg = "Power is on. The substation is the defense site. Fortify it before dark."
			floods_on = true
	g.say(msg)
	g.play("round_sting")


func fail_objective(why: String) -> void:
	if obj_done or obj_failed:
		return
	obj_failed = true
	hold_on = false
	if is_instance_valid(obj_label):
		obj_label.visible = false
	game.say("Objective failed: %s Go to the %s and get ready for the night." % [why, site_name().to_lower()])
	game.play("hit")


func tick_objective(dt: float) -> void:
	if obj_done or obj_failed:
		return
	var g = game
	var o: Dictionary = layout.objective
	var pp: Vector3 = g.player.position
	match String(o.kind):
		"power", "radio", "beacon":
			if stage == 0 and hold_on:
				if g.flat_distance(pp, o.pos) < 3.6:
					hold_t += dt / time_k
				attack_cd -= dt
				if attack_cd <= 0.0 and attackers < 3 + mission / 2:
					attack_cd = maxf(2.5, 4.5 - mission * 0.15) * g.dv("interval")
					attackers += 1
					spawn_attacker(o.pos, o.kind == "beacon")
				if hold_t >= hold_need:
					if o.kind == "beacon":
						stage = 1
						hold_on = false
						defend_t = 35.0
						g.say("The beacon is repaired. Defend it for 35 seconds.")
						g.play("radio")
					else:
						complete_objective()
			elif o.kind == "beacon" and stage == 1:
				defend_t -= dt / time_k
				attack_cd -= dt
				if attack_cd <= 0.0:
					attack_cd = maxf(2.0, 4.0 - mission * 0.15) * g.dv("interval")
					spawn_attacker(o.pos, true)
				if defend_t <= 0.0:
					complete_objective()
		"rescue":
			if stage == 1 and not companion.is_empty():
				if companion.state == "dead":
					fail_objective("The survivor is dead.")
				elif companion.state == "follow" and (companion.body as Node3D).position.distance_to(site_core()) < 4.5:
					companion.state = "safe"
					stage = 2
					var bd: Dictionary = layout.buildings[int(layout.site.building)]
					companion.safe_pos = lot_xf(bd) * Vector3(0, 0.04, -2.0)
					g.add_score(300)
					complete_objective()
					g.say("The survivor is safe in the safe house. Fortify it for the night.")
		"cache":
			if stage == 1 and g.flat_distance(pp, site_core()) < 3.5:
				carrying = false
				g.add_cells(40)
				g.scrap += 6
				g.boards += 2
				complete_objective()
				g.say("Cache delivered: cells, scrap and boards. Fortify the %s." % site_name().to_lower())
		"nest":
			tick_nest(dt)
		"boss":
			if not boss.is_empty() and not g.enemies.has(boss):
				boss = {}
				complete_objective()


func spawn_attacker(at: Vector3, siege: bool) -> void:
	var p := street_point_near(at, 22.0, 32.0)
	var z: Dictionary = game.spawn_zombie(pick_kind(), p, false, extra_hp(), minf(0.6, mission * 0.06))
	z.stealth = false
	z.aggro = true
	z.state = "hunt"
	z.hunter = not siege
	z.siege = siege
	z.revealed = true


func street_point_near(at: Vector3, rmin: float, rmax: float) -> Vector3:
	# A point on a street between rmin and rmax from the target, away from the player when possible.
	var xs: Array = layout.xs
	var zs: Array = layout.zs
	var best := Vector3.INF
	var best_score := -INF
	for k in range(14):
		var p := Vector3.ZERO
		if randf() < 0.5:
			p = Vector3(float(xs[randi() % 4]) + randf_range(-2.5, 2.5), 0.03, clampf(at.z + randf_range(-rmax, rmax), -HALF + 3, HALF - 3))
		else:
			p = Vector3(clampf(at.x + randf_range(-rmax, rmax), -HALF + 3, HALF - 3), 0.03, float(zs[randi() % 4]) + randf_range(-2.5, 2.5))
		var d: float = game.flat_distance(p, at)
		if d < rmin or d > rmax * 1.3:
			continue
		var score: float = game.flat_distance(p, game.player.position)
		if score > best_score and game.point_clear(p):
			best_score = score
			best = p
	if best == Vector3.INF:
		var a: Array = layout.approaches
		best = a[randi() % a.size()]
	return Vector3(best.x, 0.03, best.z)


func pick_kind() -> String:
	var mix: Array = layout.mix
	return mix[randi() % mix.size()]


# ---------------------------------------------------------------- Survivor companion

func spawn_survivor(at: Vector3) -> void:
	var body := CharacterBody3D.new()
	body.collision_layer = 16
	body.collision_mask = 1
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.6
	var cs := CollisionShape3D.new()
	cs.shape = cap
	cs.position.y = 0.8
	body.add_child(cs)
	game.add_child(body)
	body.position = at
	var model := Node3D.new()
	body.add_child(model)
	var jacket := Color("#c46a2a")
	World.mesh_cap(model, Vector3(0, 1.05, 0), 0.22, 0.75, jacket, "wall")
	World.mesh_sphere(model, Vector3(0, 1.58, 0), 0.13, Color("#c9a98c"))
	World.mesh_box(model, Vector3(0, 1.1, -0.2), Vector3(0.32, 0.4, 0.16), Color("#3a4a3a"), "wood")
	for s in [-0.1, 0.1]:
		World.mesh_cyl(model, Vector3(s, 0.4, 0), 0.07, 0.07, 0.8, Color("#2d3438"))
		World.mesh_cyl(model, Vector3(s * 2.6, 1.0, 0.02), 0.05, 0.05, 0.6, jacket)
	World.shadow_blob(body, Vector3(0, 0.02, 0), 0.9, 0.9)
	var label := Label3D.new()
	label.text = "SURVIVOR\n[%s] FREE" % key_name()
	label.font_size = 28
	label.pixel_size = 0.0055
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 2.05
	label.modulate = World.GREEN
	label.outline_size = 6
	label.outline_modulate = Color("#071012")
	body.add_child(label)
	companion = {"body": body, "model": model, "label": label, "hp": 60.0, "max": 60.0, "state": "wait", "down_t": 0.0,
		"revive_t": 0.0, "reviving": false, "avoid_t": 0.0, "avoid_dir": Vector3.ZERO, "probe_t": 0.0, "probe_dir": Vector3.ZERO,
		"kind": "walker", "side": 1.0, "vy": 0.0, "bob": 0.0, "safe_pos": Vector3.ZERO, "hurt_t": 0.0}


func free_survivor() -> void:
	companion.state = "follow"
	stage = 1
	(companion.label as Label3D).text = "SURVIVOR"
	if is_instance_valid(obj_label):
		obj_label.visible = false
	game.add_score(150)
	game.say("Survivor: 'Thank you. Get me to the safe house.' Stay close. Protect them.")
	game.play("radio")


func hurt_companion(dmg: float) -> void:
	if companion.is_empty() or companion.state != "follow" or game.invincible:
		return
	companion.hp = float(companion.hp) - dmg
	companion.hurt_t = 0.3
	if float(companion.hp) <= 0.0:
		companion.hp = 0.0
		companion.state = "down"
		companion.down_t = 60.0
		companion.revive_t = 0.0
		companion.reviving = false
		game.say("The survivor is down. Go to them and press %s to revive." % key_name())
		game.play("sting")


func companion_target() -> Vector3:
	# Robots attack the survivor when it is closer than the player.
	if companion.is_empty() or companion.state != "follow":
		return Vector3.INF
	return (companion.body as Node3D).position


func tick_companion(dt: float) -> void:
	if companion.is_empty() or not is_instance_valid(companion.body):
		return
	var g = game
	var body := companion.body as CharacterBody3D
	var model := companion.model as Node3D
	var label := companion.label as Label3D
	companion.hurt_t = maxf(0.0, float(companion.hurt_t) - dt)
	var vy: float = companion.vy
	vy = -1.0 if body.is_on_floor() else vy - 23.0 * dt
	companion.vy = vy
	var move := Vector3.ZERO
	match String(companion.state):
		"follow":
			var to: Vector3 = g.player.position - body.position
			to.y = 0
			var d := to.length()
			if d > 26.0:
				# Too far behind: it catches up out of sight.
				body.position = g.player.position - to.normalized() * 3.0 + Vector3(0, 0.05, 0)
			elif d > 2.4:
				var dir: Vector3 = g.steer(companion, body, to.normalized(), dt)
				move = dir * (5.4 if d < 10.0 else 7.4)
			label.text = "SURVIVOR  %d%%" % int(ceil(100.0 * float(companion.hp) / float(companion.max)))
			label.modulate = World.RED if float(companion.hurt_t) > 0.0 else World.GREEN
		"down":
			companion.down_t = float(companion.down_t) - dt
			model.rotation.x = lerpf(model.rotation.x, -1.45, minf(1.0, dt * 6.0))
			model.position.y = lerpf(model.position.y, 0.25, minf(1.0, dt * 6.0))
			var near: bool = g.flat_distance(g.player.position, body.position) < 2.3
			if bool(companion.reviving) and near:
				companion.revive_t = float(companion.revive_t) + dt / time_k
			if float(companion.revive_t) >= 2.5:
				companion.state = "follow"
				companion.hp = 30.0
				model.rotation.x = 0.0
				model.position.y = 0.0
				g.say("The survivor is up. Keep moving.")
				g.play("pick")
			elif float(companion.down_t) <= 0.0:
				companion.state = "dead"
				label.text = "SURVIVOR LOST"
				label.modulate = World.RED
			else:
				label.text = "SURVIVOR DOWN\n[%s] REVIVE  %d S" % [key_name(), int(ceil(float(companion.down_t)))] if not bool(companion.reviving) else "REVIVING  %d%%" % int(100.0 * float(companion.revive_t) / 2.5)
				label.modulate = World.RED
		"safe":
			var sp: Vector3 = companion.safe_pos
			var to2 := sp - body.position
			to2.y = 0
			if to2.length() > 0.5:
				move = to2.normalized() * 3.0
			label.text = "SURVIVOR: SAFE"
			label.visible = g.flat_distance(g.player.position, body.position) < 10.0
	body.velocity = move + Vector3.UP * vy
	body.move_and_slide()
	if move.length() > 0.1:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(move.x, move.z), minf(1.0, dt * 8.0))
		companion.bob = float(companion.bob) + dt * 9.0
		model.position.y = absf(sin(float(companion.bob))) * 0.05


# ---------------------------------------------------------------- Screamer nest

func spawn_nest(at: Vector3) -> void:
	var node := StaticBody3D.new()
	node.position = at
	node.set_meta("nest", true)
	game.add_child(node)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 1.1
	sh.height = 2.2
	cs.shape = sh
	cs.position.y = 1.1
	node.add_child(cs)
	for i in range(7):
		var a := i * TAU / 7.0
		var cable := World.mesh_cyl(node, Vector3(cos(a) * 0.9, 0.9, sin(a) * 0.9), 0.06, 0.12, 2.0, Color("#1b1f22"))
		cable.rotation = Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5)
	World.mesh_sphere(node, Vector3(0, 0.4, 0), 0.9, Color("#2a2d2a"), "concrete").scale = Vector3(1.4, 0.5, 1.4)
	var core := World.mesh_sphere(node, Vector3(0, 1.4, 0), 0.42, Color("#4dff7a"))
	var mat := World._emissive(Color("#4dff7a"), 2.5)
	core.material_override = mat
	var light := OmniLight3D.new()
	light.light_color = Color("#4dff7a")
	light.light_energy = 1.4
	light.omni_range = 8.0
	light.shadow_enabled = false
	light.position.y = 1.6
	node.add_child(light)
	var hp: float = (22.0 + mission * 2.0) * game.dv("hp")
	nest = {"node": node, "hp": hp, "max": hp, "mat": mat, "cd": 3.0, "pos": at}


func damage_nest(dmg: float, at: Vector3) -> void:
	if nest.is_empty():
		return
	nest.hp = float(nest.hp) - dmg
	game.fx.burst(at, Vector3.UP, "spark", 10)
	game.impact_sound(at, "ping")
	game.hud.hit_mark = 0.17
	if float(nest.hp) <= 0.0:
		var p: Vector3 = nest.pos
		if is_instance_valid(nest.node):
			nest.node.queue_free()
		nest = {}
		game.detonate_grenade(p + Vector3.UP, 5.0, 3, Color("#4dff7a"))
		game.add_score(500)
		complete_objective()
		game.say("Nest destroyed. The screamers stop. Fortify the %s." % site_name().to_lower())


func tick_nest(dt: float) -> void:
	if nest.is_empty():
		return
	var g = game
	(nest.mat as StandardMaterial3D).emission_energy_multiplier = 2.0 + sin(g.elapsed * 5.0) * 1.2
	if g.flat_distance(g.player.position, nest.pos) > 40.0:
		return
	nest.cd = float(nest.cd) - dt
	if float(nest.cd) <= 0.0:
		nest.cd = maxf(7.0, 13.0 - mission * 0.5)
		var alive: int = g.enemies.filter(func(z): return z.kind == "screamer").size()
		if alive < 3:
			var p: Vector3 = (nest.pos as Vector3) + Vector3(randf_range(-2.5, 2.5), 0.03, randf_range(-2.5, 2.5))
			var z: Dictionary = g.spawn_zombie("screamer", p, false, extra_hp(), 0.0)
			g.alert_zombie(z, g.player.position)


# ---------------------------------------------------------------- Boss

func spawn_boss(at: Vector3, hunting: bool) -> Dictionary:
	var g = game
	var hp_bonus := 6 + mission * 3
	var z: Dictionary = g.spawn_zombie("boss", Vector3(at.x, 0.03, at.z), false, hp_bonus, 0.0)
	z.stealth = not hunting
	z.aggro = hunting
	z.state = "hunt" if hunting else "idle"
	z.hunter = true
	z.siege = false
	z.revealed = true
	z["charge_cd"] = 4.0
	z["stomp_cd"] = 3.0
	z["tele"] = ""
	z["tele_left"] = 0.0
	z["charge_left"] = 0.0
	z["charge_dir"] = Vector3.ZERO
	boss = z
	return z


func tick_boss(z: Dictionary, dt: float) -> bool:
	# Special attacks: a telegraphed charge and a stomp shockwave. Returns true when it moved the boss.
	var g = game
	var body := z.body as CharacterBody3D
	if float(z.stun) > 0.0:
		return false
	z.charge_cd = float(z.charge_cd) - dt
	z.stomp_cd = float(z.stomp_cd) - dt
	var to: Vector3 = g.player.position - body.position
	to.y = 0
	var d := to.length()
	var tele: String = z.tele
	if tele != "":
		z.tele_left = float(z.tele_left) - dt
		z.glow = 3.5
		z.flinch = 0.3
		body.rotation.y = lerp_angle(body.rotation.y, atan2(to.x, to.z), minf(1.0, dt * 4.0))
		if float(z.tele_left) <= 0.0:
			z.tele = ""
			if tele == "stomp":
				stomp(z)
			else:
				z.charge_left = 1.1
				z.charge_dir = to.normalized()
				g.play_voice(z, "shriek", 0.7)
		Zombies.animate(z, dt, 0.0, true, g.camera.global_position, g.elapsed)
		return true
	if float(z.charge_left) > 0.0:
		z.charge_left = float(z.charge_left) - dt
		var dir: Vector3 = z.charge_dir
		body.velocity = dir * 9.0 + Vector3.UP * -1.0
		body.move_and_slide()
		body.rotation.y = atan2(dir.x, dir.z)
		if g.flat_distance(body.position, g.player.position) < 2.0 and g.invuln <= 0.0:
			g.damage_player(22.0, body.position)
			g.shake = maxf(g.shake, 0.9)
			z.charge_left = 0.0
		if g.build != null:
			g.build.damage_near(body.position, 2.2, 70.0)
		if body.is_on_wall():
			z.charge_left = 0.0
			g.fx.burst(body.position + Vector3.UP, Vector3.UP, "debris", 10)
			g.shake = maxf(g.shake, 0.4)
		Zombies.animate(z, dt, 2.0, true, g.camera.global_position, g.elapsed)
		return true
	if not z.aggro or float(z.hit) > 0.5:
		return false
	if d < 4.6 and float(z.stomp_cd) <= 0.0:
		z.tele = "stomp"
		z.tele_left = 0.75
		z.stomp_cd = randf_range(5.0, 7.0)
		g.play_voice(z, "boot", 0.6)
		return true
	if d > 7.0 and d < 22.0 and float(z.charge_cd) <= 0.0 and g.has_los(z):
		z.tele = "charge"
		z.tele_left = 0.9
		z.charge_cd = randf_range(7.0, 10.0)
		g.play_voice(z, "screech", 0.6)
		return true
	return false


func stomp(z: Dictionary) -> void:
	var g = game
	var at: Vector3 = (z.body as Node3D).position
	g.fx.shockwave(at + Vector3.UP * 0.2, Color("#ff6a3a"), 6.5)
	g.fx.burst(at, Vector3.UP, "dust", 14)
	g.play("blast")
	var d: float = g.flat_distance(at, g.player.position)
	g.shake = maxf(g.shake, clampf(1.2 - d / 10.0, 0.2, 1.2))
	if d < 6.5:
		g.damage_player(18.0 * (1.0 - d / 8.0), at)
	if g.build != null:
		g.build.damage_near(at, 5.0, 40.0)


func boss_info() -> Dictionary:
	if boss.is_empty() or not game.enemies.has(boss):
		return {}
	return {"name": (boss.tag as Label3D).text, "hp": float(boss.hp), "max": float(boss.max_hp)}


# ---------------------------------------------------------------- Day, night and events

func tick(dt: float) -> void:
	var g = game
	label_cd -= dt
	if g.phase == "day":
		tick_day(dt)
	elif g.phase == "night":
		tick_night(dt)
	tick_companion(dt)
	tick_drop(dt)
	tick_side(dt)
	tick_weather(dt)
	if label_cd <= 0.0:
		label_cd = 0.25
		update_labels()
	for zombie in g.enemies.duplicate():
		if g.enemies.has(zombie):
			g.move_zombie(zombie, dt)
	if g.phase in ["day", "night"] and (g.hp <= 0 or g.shelter <= 0):
		g.finish("lost")


func tick_day(dt: float) -> void:
	var g = game
	g.clock = maxf(0.0, g.clock - dt)
	day_t += dt
	tick_objective(dt)
	run_events("day", day_t)
	# A few patrols walk the streets by day.
	patrol_cd -= dt
	if patrol_cd <= 0.0:
		patrol_cd = 9.0 * g.dv("interval")
		var awake: int = g.enemies.filter(func(z): return not z.dormant).size()
		if awake < int(round((2 + mission / 2) * g.dv("count"))):
			var p := street_point_near(g.player.position, 32.0, 50.0)
			g.spawn_zombie(pick_kind() if randf() < 0.6 else "walker", p, false, extra_hp(), 0.0)
	if g.clock <= 0.0:
		start_night()


func start_night() -> void:
	var g = game
	if not obj_done:
		fail_objective("The day ran out.")
	g.phase = "night"
	night_t = 0.0
	night_total = maxi(4, int(round((5.0 + mission * 1.6) * g.dv("count"))))
	night_left = night_total
	g.unspawned = night_left
	spawn_cd = 2.0
	boss_due = bool(layout.boss_night)
	g.blackout = false
	g.lightning_cd = 8.0
	for z in g.enemies:
		if not z.dormant:
			z.stealth = false
			z.aggro = true
			z.state = "hunt"
			z.siege = true
	if not companion.is_empty() and companion.state == "follow":
		companion.state = "safe"
		var bd: Dictionary = layout.buildings[int(layout.site.building)] if int(layout.site.building) >= 0 else {}
		companion.safe_pos = lot_xf(bd) * Vector3(0, 0.04, -2.0) if not bd.is_empty() else site_core()
	flow_dirty = true
	compute_flow()
	var dirs: int = (layout.approaches as Array).size()
	g.say("Night. Robots come from %d directions. Defend the %s.%s" % [dirs, site_name().to_lower(), " A boss comes tonight." if boss_due else ""])
	g.play("round_sting")
	if boss_due:
		g.play("siren")


func tick_night(dt: float) -> void:
	var g = game
	night_t += dt
	run_events("night", night_t)
	flow_cd -= dt
	if flow_dirty and flow_cd <= 0.0:
		flow_cd = 2.0
		compute_flow()
	spawn_cd -= dt
	var awake: int = g.enemies.filter(func(z): return not z.dormant).size()
	if night_left > 0 and spawn_cd <= 0.0 and awake < g.enemy_cap():
		spawn_cd = maxf(1.1, 2.8 - mission * 0.12) * g.dv("interval")
		var a: Array = layout.approaches
		var at: Vector3 = a[spawn_i % a.size()]
		spawn_i += 1
		var z: Dictionary = g.spawn_zombie(pick_kind(), at + Vector3(randf_range(-2.0, 2.0), 0.03, randf_range(-2.0, 2.0)), false, extra_hp(), minf(0.6, mission * 0.06))
		z.stealth = false
		z.aggro = true
		z.state = "hunt"
		z.siege = true
		z.hunter = z.kind in ["stalker", "crawler", "screamer"] or spawn_i % 3 == 0
		night_left -= 1
	g.unspawned = night_left
	if boss_due and not boss_spawned and night_left <= night_total / 2:
		boss_spawned = true
		var a2: Array = layout.approaches
		var bz := spawn_boss(a2[0], true)
		bz.siege = true
		g.say("Boss robot: %s. Shoot the glowing weak points on its back." % String((bz.tag as Label3D).text))
		g.play("sting")
	var alive: int = g.enemies.filter(func(z): return not z.dormant).size()
	if night_left == 0 and alive == 0 and (not boss_due or boss_spawned):
		mission_complete()


func build_allowed() -> bool:
	return game.phase == "day" or (game.phase == "night" and night_t < BUILD_WINDOW)


func mission_complete() -> void:
	var g = game
	survived += 1
	var reward := {"score": int(round((600 + mission * 250) * g.dv("score"))), "cells": 40, "scrap": 4 + mission, "boards": 3}
	if obj_done:
		reward.cells += 30
		reward.batteries = 1
		reward.score += int(round(400 * g.dv("score")))
	g.score += int(reward.score)
	g.add_cells(int(reward.cells))
	g.scrap += int(reward.scrap)
	g.boards += int(reward.boards)
	g.batteries += int(reward.get("batteries", 0))
	g.hp = minf(100.0, g.hp + 35.0)
	debrief = {"mission": mission, "objective": obj_done, "reward": reward, "name": String(layout.name)}
	mission += 1
	next_layout = generate(run_seed, mission)
	g.phase = "brief"
	g.save_best()
	g.set_fx_paused(true)
	g.reset_touch()
	g.was_captured = false
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	g.play("radio")


func run_events(phase: String, t: float) -> void:
	var evs: Array = layout.events
	for i in range(evs.size()):
		var e: Dictionary = evs[i]
		var key := "%s:%d" % [phase, i]
		if String(e.phase) == phase and t >= float(e.t) and not fired.has(key):
			fired.append(key)
			fire_event(String(e.kind))


func fire_event(kind: String) -> void:
	var g = game
	fired.append(kind)
	match kind:
		"drop":
			var p := street_point_near(g.player.position, 22.0, 40.0)
			start_drop(p)
		"radio":
			var best: Dictionary = {}
			for bd in layout.buildings:
				var d: float = g.flat_distance(bd.door, g.player.position)
				if d > 25.0 and d < 55.0:
					best = bd
					break
			if best.is_empty():
				best = layout.buildings[0]
			side = {"pos": best.door, "t": 70.0, "name": String(best.title)}
			side.label = world_label((best.door as Vector3) + Vector3(0, 2.6, 0), "RADIO CALL: SUPPLIES", Color("#7fe8ff"))
			g.say("Radio: 'We left supplies at the %s. Get them in 70 seconds.'" % String(best.title).to_lower())
			g.play("radio")
		"boss":
			var a: Array = layout.approaches
			var p: Vector3 = a[randi() % a.size()]
			var z := spawn_boss(p, true)
			g.say("A roaming boss robot comes: %s. Hit the glowing weak points." % String((z.tag as Label3D).text))
			g.play("sting")
		"blackout":
			blackout_t = 30.0
			g.blackout = true
			g.say("Power surge. The lights are out for 30 seconds.")
			g.play("blackout")
		"siren":
			g.play("siren")
			var a: Array = layout.approaches
			var from: Vector3 = a[randi() % a.size()]
			var count := int(round((3 + mission / 2) * g.dv("count")))
			for i in range(count):
				var z: Dictionary = g.spawn_zombie(pick_kind(), from + Vector3(randf_range(-3, 3), 0.03, randf_range(-3, 3)), false, extra_hp(), 0.0)
				z.stealth = false
				z.aggro = true
				z.state = "hunt"
				z.hunter = true
				z.siege = g.phase == "night"
			g.say("Horde siren. A horde comes from the %s." % compass(from))
		"storm":
			storm_t = 45.0
			storm_cd = 2.0
			g.world.set_rain(true)
			g.world.set_rain_heavy(true)
			g.say("A storm comes. Heavy rain and lightning. The robots hear less.")
			g.play("thunder")


func compass(p: Vector3) -> String:
	var d: Vector3 = p - game.player.position
	var ang := atan2(d.x, -d.z)
	var names := ["north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest"]
	return names[posmod(int(round(ang / (TAU / 8.0))), 8)]


func start_drop(p: Vector3) -> void:
	var g = game
	var node := Node3D.new()
	node.position = p
	g.add_child(node)
	World.supply_case(node, Vector3(0.9, 0.5, 0.7), Color("#3e4b52"), World._glow(Color("#ff5a3a"), 2.0))
	var flare: Sprite3D = g.fx.flash_sprite(Color("#ff5a3a"))
	flare.pixel_size = 0.02
	flare.position.y = 1.0
	node.add_child(flare)
	var light := OmniLight3D.new()
	light.light_color = Color("#ff5a3a")
	light.light_energy = 2.2
	light.omni_range = 10.0
	light.shadow_enabled = false
	light.position.y = 1.2
	node.add_child(light)
	var label := world_label(p + Vector3(0, 2.2, 0), "SUPPLY DROP", Color("#ff8a5a"))
	drop = {"node": node, "pos": p, "t": 60.0, "label": label, "light": light, "smoke": 0.0, "claim": 0.0}
	for i in range(2 + mission / 3):
		var sp := street_point_near(p, 16.0, 26.0)
		var z: Dictionary = g.spawn_zombie(pick_kind(), sp, false, extra_hp(), 0.0)
		z.stealth = false
		z.aggro = true
		z.state = "hunt"
		z.hunter = false
		z.siege = false
		z["lure"] = p
	g.say("A supply drop flare is down to the %s. Get to it before the robots do." % compass(p))
	g.play("radio")


func tick_drop(dt: float) -> void:
	if drop.is_empty():
		return
	var g = game
	drop.t = float(drop.t) - dt
	(drop.light as OmniLight3D).light_energy = 2.0 + sin(g.elapsed * 23.0) * 0.6 + randf() * 0.3
	drop.smoke = float(drop.smoke) - dt
	if float(drop.smoke) <= 0.0:
		drop.smoke = 0.6
		g.fx.burst((drop.pos as Vector3) + Vector3.UP * 0.8, Vector3.UP, "smoke", 2)
	var p: Vector3 = drop.pos
	if g.flat_distance(g.player.position, p) < 2.2:
		g.add_cells(30)
		g.add_grenades(1)
		g.scrap += 4
		g.batteries += 1 if randf() < 0.5 else 0
		g.add_score(200)
		g.say("Supply drop: cells, a grenade, scrap and parts.")
		g.play("pick")
		end_drop()
		return
	var claimed := false
	for z in g.enemies:
		if not z.dormant and g.flat_distance((z.body as Node3D).position, p) < 1.6:
			claimed = true
	drop.claim = float(drop.claim) + dt if claimed else 0.0
	if float(drop.claim) > 2.0 or float(drop.t) <= 0.0:
		g.say("The robots wrecked the supply drop." if claimed else "The supply drop flare burned out.")
		g.fx.burst(p + Vector3.UP * 0.5, Vector3.UP, "debris", 10)
		end_drop()


func end_drop() -> void:
	if is_instance_valid(drop.node):
		drop.node.queue_free()
	if is_instance_valid(drop.label):
		(drop.label as Label3D).queue_free()
	for z in game.enemies:
		z.erase("lure")
	drop = {}


func tick_side(dt: float) -> void:
	if side.is_empty():
		return
	var g = game
	side.t = float(side.t) - dt
	if g.flat_distance(g.player.position, side.pos) < 3.0:
		g.kits += 1
		g.scrap += 3
		g.boards += 2
		g.add_score(250)
		g.say("Side objective done: a med kit, scrap and boards.")
		g.play("pick")
		end_side()
	elif float(side.t) <= 0.0:
		g.say("The radio call is over. The supplies are gone.")
		end_side()


func end_side() -> void:
	if is_instance_valid(side.get("label")):
		(side.label as Label3D).queue_free()
	side = {}


func tick_weather(dt: float) -> void:
	var g = game
	if blackout_t > 0.0:
		blackout_t -= dt
		if blackout_t <= 0.0:
			g.blackout = false
			g.say("The power is back.")
	if storm_t > 0.0:
		storm_t -= dt
		storm_cd -= dt
		if storm_cd <= 0.0:
			storm_cd = randf_range(4.0, 8.0)
			g.lightning_flash = 0.24
			g.play("thunder")
		if storm_t <= 0.0:
			g.world.set_rain_heavy(false)
			g.say("The storm passes.")


func update_labels() -> void:
	var g = game
	var pp: Vector3 = g.player.position
	if is_instance_valid(obj_label) and obj_label.visible:
		var tgt := obj_target()
		var base := String(obj_label.get_meta("base", obj_label.text))
		obj_label.set_meta("base", base)
		if tgt != Vector3.INF:
			obj_label.position = tgt + Vector3(0, 2.4 if String(layout.objective.kind) != "boss" else 5.0, 0)
			if String(layout.objective.kind) == "rescue" and stage == 0:
				obj_label.position = (layout.buildings[int(layout.objective.building)].pos as Vector3) + Vector3(0, 6.0, 0)
			var hold := ""
			if hold_on:
				hold = "  %d%%" % int(100.0 * hold_t / hold_need)
			g.set_text(obj_label, "%s%s\n%d M" % [base, hold, int(g.flat_distance(pp, tgt))])
	if is_instance_valid(site_label):
		var show: bool = obj_done or obj_failed or g.phase == "night"
		site_label.visible = show
		g.set_text(site_label, "DEFENSE SITE: %s\n%d M" % [site_name(), int(g.flat_distance(pp, site_core()))])


# ---------------------------------------------------------------- Interaction and guidance

func interact() -> bool:
	var g = game
	var pp: Vector3 = g.player.position
	var ln := nearby_loot()
	if not ln.is_empty():
		if String(ln.kind) == "cache":
			carrying = true
			stage = 1
			if is_instance_valid(ln.node):
				ln.node.queue_free()
			loot_nodes.erase(ln)
			g.say("You have the cache. Carry it to the %s." % site_name().to_lower())
			g.play("pick")
		else:
			take_loot(ln)
		return true
	var o: Dictionary = layout.objective
	if not obj_done and not obj_failed:
		match String(o.kind):
			"power", "radio", "beacon":
				if stage == 0 and not hold_on and g.flat_distance(pp, o.pos) < 3.0:
					hold_on = true
					attack_cd = 1.5
					var what := "Restoring power" if o.kind == "power" else ("Calling the evacuation" if o.kind == "radio" else "Repairing the beacon")
					g.say("%s. Stay in the zone. Robots come." % what)
					g.play("click")
					return true
			"rescue":
				if stage == 0 and g.flat_distance(pp, companion_pos()) < 2.2:
					free_survivor()
					return true
	if not companion.is_empty() and companion.state == "down" and g.flat_distance(pp, companion_pos()) < 2.3:
		companion.reviving = true
		g.say("Reviving the survivor. Stay next to them.")
		return true
	if g.flat_distance(pp, site_core()) < 2.6:
		if g.shelter < 100.0 and g.boards > 0:
			g.boards -= 1
			g.shelter = minf(100.0, g.shelter + 26.0)
			g.add_score(50)
			g.say("Site barricade repaired.")
			g.play("pick")
			return true
	if refs.has("generator") and g.flat_distance(pp, refs.generator) < 2.0:
		if not floods_on and g.batteries > 0:
			g.batteries -= 1
			floods_on = true
			g.say("Site floodlights are on. They show robots near the site on the minimap.")
			g.play("pick")
			return true
	return false


func companion_pos() -> Vector3:
	if companion.is_empty() or not is_instance_valid(companion.body):
		return Vector3.INF
	return (companion.body as Node3D).position


func context_hint() -> String:
	var g = game
	var pp: Vector3 = g.player.position
	var ln := nearby_loot()
	if not ln.is_empty():
		return "Take the supply cache" if String(ln.kind) == "cache" else "Take the supplies"
	var o: Dictionary = layout.objective
	if not obj_done and not obj_failed:
		match String(o.kind):
			"power", "radio", "beacon":
				if stage == 0 and g.flat_distance(pp, o.pos) < 3.0 and not hold_on:
					return "Restore power" if o.kind == "power" else ("Call the evacuation" if o.kind == "radio" else "Repair the beacon")
			"rescue":
				if stage == 0 and g.flat_distance(pp, companion_pos()) < 2.2:
					return "Free the survivor"
	if not companion.is_empty() and companion.state == "down" and g.flat_distance(pp, companion_pos()) < 2.3 and not bool(companion.reviving):
		return "Revive the survivor"
	if g.flat_distance(pp, site_core()) < 2.6:
		if g.shelter < 100.0:
			return "Repair the site barricade (1 board)" if g.boards > 0 else "Need 1 board to repair"
	if refs.has("generator") and g.flat_distance(pp, refs.generator) < 2.0:
		if floods_on:
			return "Site floodlights are on"
		return "Power the floodlights (1 battery)" if g.batteries > 0 else "Need 1 battery for the floodlights"
	return ""


func touch_action() -> String:
	var hint := context_hint()
	if hint == "" or hint.begins_with("Need") or hint.ends_with("are on"):
		return ""
	if hint.begins_with("Take"):
		return "TAKE"
	if hint.begins_with("Repair the site"):
		return "REPAIR"
	if hint.begins_with("Power"):
		return "POWER"
	if hint.begins_with("Revive"):
		return "REVIVE"
	if hint.begins_with("Free"):
		return "FREE"
	return "START"


func objective_line() -> String:
	var g = game
	var k := key_name()
	if g.phase == "night":
		var bi := boss_info()
		if not bi.is_empty():
			return "BOSS: Shoot the glowing weak points on its back and shoulders"
		if night_t < BUILD_WINDOW:
			return "NIGHT %02d: Build now (%s) for %d s. Then defend the %s" % [mission, "Build" if g.touch else "B", int(ceil(BUILD_WINDOW - night_t)), site_name()]
		return "NIGHT %02d: Defend the %s. Watch the red arrows on the map" % [mission, site_name()]
	var o: Dictionary = layout.objective
	if obj_done or obj_failed:
		var far: bool = g.flat_distance(g.player.position, site_core()) > 8.0
		if far:
			return "FORTIFY: Go to the %s (green marker). Night in %d s" % [site_name(), int(ceil(g.clock))]
		return "FORTIFY: Build (%s), repair (%s) and restock. Night in %d s" % ["Build" if g.touch else "B", k, int(ceil(g.clock))]
	match String(o.kind):
		"power":
			if hold_on:
				return "RESTORE POWER: Stay at the panel  %d%%" % int(100.0 * hold_t / hold_need)
			return "OBJECTIVE: Go to the SUBSTATION. Press %s at the panel" % k
		"radio":
			if hold_on:
				return "CALL EVACUATION: Stay at the console  %d%%" % int(100.0 * hold_t / hold_need)
			return "OBJECTIVE: Go to the RADIO TOWER. Press %s at the console" % k
		"beacon":
			if stage == 1:
				return "DEFEND THE BEACON: %d s" % int(ceil(defend_t))
			if hold_on:
				return "REPAIR THE BEACON: Stay next to it  %d%%" % int(100.0 * hold_t / hold_need)
			return "OBJECTIVE: Go to the BEACON in the plaza. Press %s to repair it" % k
		"rescue":
			if stage == 0:
				return "OBJECTIVE: Find the survivor in the %s. Press %s to free them" % [obj_building_name(), k]
			if not companion.is_empty() and companion.state == "down":
				return "SURVIVOR DOWN: Go to them. Press %s to revive" % k
			return "ESCORT: Lead the survivor to the SAFE HOUSE. Keep robots off them"
		"cache":
			if stage == 0:
				return "OBJECTIVE: Take the supply cache in the %s" % obj_building_name()
			return "DELIVER: Carry the cache to the %s" % site_name()
		"nest":
			return "OBJECTIVE: Destroy the screamer nest. Shoot the green core"
		"boss":
			return "OBJECTIVE: Find and destroy the boss robot. Hit its weak points"
	return ""


func side_line() -> String:
	if not drop.is_empty():
		return "EVENT: Supply drop %d M. Get there before the robots  %d S" % [int(game.flat_distance(game.player.position, drop.pos)), int(ceil(float(drop.t)))]
	if not side.is_empty():
		return "SIDE: Radio call at the %s  %d M  %d S" % [String(side.name), int(game.flat_distance(game.player.position, side.pos)), int(ceil(float(side.t)))]
	if storm_t > 0.0:
		return "EVENT: Storm. Heavy rain and lightning"
	if blackout_t > 0.0:
		return "EVENT: Blackout. The lights come back in %d s" % int(ceil(blackout_t))
	return ""


func brief_line() -> String:
	return "Mission %d: %s. %s" % [mission, String(TEMPLATE_NAMES[layout.template]).capitalize(), objective_line().get_slice(": ", 1)]


func briefing(lay: Dictionary) -> Dictionary:
	# Briefing card text for the next mission.
	var t: String = lay.template
	var obj := ""
	match t:
		"power":
			obj = "Reach the substation. Hold the panel until the power comes back."
		"rescue":
			obj = "Find the survivor. Escort them to the safe house."
		"cache":
			obj = "Take the supply cache from the warehouse. Carry it to the outpost."
		"beacon":
			obj = "Repair the beacon in the plaza. Defend it for 35 seconds."
		"radio":
			obj = "Reach the radio tower. Hold the console to call the evacuation."
		"nest":
			obj = "Find the screamer nest. Destroy its glowing core."
		"boss":
			obj = "A boss robot holds the plaza. Destroy it."
	var site_s := "the beacon" if String(lay.site.kind) == "beacon" else "the " + String(lay.buildings[int(lay.site.building)].title).to_lower()
	var kinds: Array = []
	for k in lay.mix:
		var nm: String = String(k).capitalize() + "s"
		if not kinds.has(nm):
			kinds.append(nm)
	var threat := ", ".join(PackedStringArray(kinds)) + ". Night: %d directions." % (lay.approaches as Array).size()
	if bool(lay.boss_night):
		threat += " A BOSS comes tonight."
	return {"title": "MISSION %02d  //  %s" % [int(lay.mission), TEMPLATE_NAMES[t]], "location": String(lay.name),
		"objective": obj, "night": "Then defend %s through the night." % site_s, "threat": threat}


func minimap_items(items: Array[Dictionary]) -> void:
	var g = game
	var tgt := obj_target()
	if tgt != Vector3.INF:
		var p := Vector2(tgt.x, tgt.z)
		if String(layout.objective.kind) == "rescue" and stage == 0:
			var bp: Vector3 = layout.buildings[int(layout.objective.building)].pos
			p = Vector2(bp.x, bp.z)
		items.append({"k": "obj", "p": p, "obj": true, "dim": false})
	var site_obj: bool = obj_done or obj_failed or g.phase == "night"
	var sc := site_core()
	items.append({"k": "site", "p": Vector2(sc.x, sc.z), "obj": site_obj, "dim": false})
	if not drop.is_empty():
		items.append({"k": "event", "p": Vector2(drop.pos.x, drop.pos.z), "obj": true, "dim": false})
	if not side.is_empty():
		items.append({"k": "side", "p": Vector2(side.pos.x, side.pos.z), "obj": true, "dim": false})
	if not companion.is_empty() and stage >= 1:
		var cp := companion_pos()
		items.append({"k": "ally", "p": Vector2(cp.x, cp.z), "obj": companion.state == "down", "dim": false, "tint": World.GREEN})
	for ln in loot_nodes:
		items.append({"k": "loot", "p": Vector2(ln.pos.x, ln.pos.z), "obj": false, "dim": false})
	for st in g.stations:
		items.append({"k": "station", "p": Vector2(st.pos.x, st.pos.z), "obj": false, "dim": false})


func approach_points() -> Array:
	if game.phase != "night" or layout.is_empty():
		return []
	var out: Array = []
	for a in layout.approaches:
		out.append(Vector2(a.x, a.z))
	return out


func map_static() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for x in layout.xs:
		out.append({"k": "road", "pts": PackedVector2Array([Vector2(float(x), -HALF), Vector2(float(x), HALF)]), "w": 8.0})
	for z in layout.zs:
		out.append({"k": "road", "pts": PackedVector2Array([Vector2(-HALF, float(z)), Vector2(HALF, float(z))]), "w": 8.0})
	for k in range(layout.buildings.size()):
		var bd: Dictionary = layout.buildings[k]
		var c := "building"
		if k == int(layout.site.building):
			c = "safehouse"
		out.append({"k": "rect", "c": c, "p": Vector2(bd.pos.x, bd.pos.z), "s": Vector2(8.0, 8.4), "yaw": float(bd.yaw)})
	for cv in layout.cover:
		out.append({"k": "rect", "c": "cover", "p": Vector2(cv.pos.x, cv.pos.z), "s": Vector2(1.9, 3.6) if cv.kind == "car" else Vector2(2.2, 0.8), "yaw": float(cv.yaw)})
	var ch: Dictionary = layout.channel
	if not ch.is_empty():
		out.append({"k": "rect", "c": "ditch", "p": Vector2((float(ch.x0) + float(ch.x1)) * 0.5, float(ch.z)), "s": Vector2(float(ch.x1) - float(ch.x0), World.DITCH_HALF * 2.0), "yaw": 0.0})
		out.append({"k": "rect", "c": "bridge", "p": Vector2(float(ch.crossing), float(ch.z)), "s": Vector2(2.4, World.DITCH_HALF * 2.0 + 0.6), "yaw": 0.0})
	out.append({"k": "border", "half": HALF})
	return out
