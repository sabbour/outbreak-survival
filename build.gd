extends Node3D

# Base building for the mission campaign: walls, turrets, traps, lights, decoys and mines.
const World = preload("res://world.gd")
const Fx = preload("res://fx.gd")

const ITEMS := ["barricade", "metal", "turret", "tesla", "flood", "decoy", "mine"]
const INFO := {
	"barricade": {"name": "BARRICADE", "cost": {"boards": 2}, "hp": 60.0, "limit": 4, "size": Vector3(2.0, 1.3, 0.45), "blocks": true},
	"metal": {"name": "METAL WALL", "cost": {"scrap": 5}, "hp": 150.0, "limit": 3, "size": Vector3(2.0, 1.7, 0.3), "blocks": true},
	"turret": {"name": "AUTO TURRET", "cost": {"cells": 30, "batteries": 1}, "hp": 60.0, "limit": 1, "size": Vector3(0.9, 1.0, 0.9), "blocks": true},
	"tesla": {"name": "TESLA TRAP", "cost": {"batteries": 1}, "hp": 40.0, "limit": 2, "size": Vector3(1.2, 0.3, 1.2), "blocks": false},
	"flood": {"name": "FLOODLIGHT", "cost": {"scrap": 3}, "hp": 50.0, "limit": 2, "size": Vector3(0.7, 3.2, 0.7), "blocks": true},
	"decoy": {"name": "DECOY", "cost": {"scrap": 3}, "hp": 30.0, "limit": 2, "size": Vector3(0.6, 1.1, 0.6), "blocks": true},
	"mine": {"name": "MINE", "cost": {"scrap": 2}, "hp": 10.0, "limit": 4, "size": Vector3(0.6, 0.15, 0.6), "blocks": false},
}
const RES_NAMES := {"boards": "BOARDS", "scrap": "SCRAP", "cells": "CELLS", "batteries": "BATTERY"}
const REACH := 7.0
const TURRET_RANGE := 18.0
const TURRET_CONE := 70.0
const TURRET_AMMO := 40
const FLOOD_RANGE := 14.0
const DECOY_RANGE := 18.0

var game
var active := false
var sel := 0
var rot := 0
var pieces := {}
var next_id := 1
var ghost: Node3D
var ghost_mats := {}
var ghost_ok := false
var ghost_pos := Vector3.ZERO
var ghost_why := ""
var debris: Array[Node3D] = []
var test_place := Vector3.INF


func _ready() -> void:
	for ok in [true, false]:
		var m := Fx.unlit(Color(0.35, 1.0, 0.5, 0.38) if ok else Color(1.0, 0.3, 0.25, 0.38), true)
		m.disable_fog = true
		m.no_depth_test = false
		ghost_mats[ok] = m


func limit(kind: String) -> int:
	var base: int = INFO[kind].limit
	var s: int = game.campaign.survived if game.campaign != null else 0
	match kind:
		"barricade", "mine":
			return base + s
		"metal", "flood":
			return base + s / 2
	return base + s / 3


func count(kind: String) -> int:
	var n := 0
	for pc in pieces.values():
		if pc.type == kind:
			n += 1
	return n


func can_afford(kind: String) -> bool:
	var cost: Dictionary = INFO[kind].cost
	for r in cost:
		if have(r) < int(cost[r]):
			return false
	return true


func have(r: String) -> int:
	match r:
		"boards":
			return game.boards
		"scrap":
			return game.scrap
		"cells":
			return game.rounds
		"batteries":
			return game.batteries
	return 0


func pay(kind: String) -> void:
	var cost: Dictionary = INFO[kind].cost
	for r in cost:
		var n := int(cost[r])
		match r:
			"boards":
				game.boards -= n
			"scrap":
				game.scrap -= n
			"cells":
				game.rounds -= n
			"batteries":
				game.batteries -= n


func cost_text(kind: String) -> String:
	var cost: Dictionary = INFO[kind].cost
	var parts: Array[String] = []
	for r in cost:
		parts.append("%d %s" % [int(cost[r]), RES_NAMES[r]])
	return " + ".join(PackedStringArray(parts))


# ---------------------------------------------------------------- Build mode

func toggle() -> void:
	if active:
		exit()
		return
	if game.mode != "campaign":
		game.say("Build mode is for the campaign.")
		return
	if not game.campaign.build_allowed():
		game.say("You can build by day and in the first 20 seconds of the night.")
		game.play("dull")
		return
	active = true
	if game.scoped:
		game.toggle_scope()
	make_ghost()
	game.play("click")


func exit() -> void:
	active = false
	if is_instance_valid(ghost):
		ghost.queue_free()
	ghost = null
	game.play("click")


func select(i: int) -> void:
	sel = clampi(i, 0, ITEMS.size() - 1)
	make_ghost()
	game.play("tick")


func rotate_step(d := 1) -> void:
	rot = posmod(rot + d, 4)
	game.play("tick")


func make_ghost() -> void:
	if is_instance_valid(ghost):
		ghost.queue_free()
	ghost = Node3D.new()
	game.add_child(ghost)
	make_model(ITEMS[sel], ghost, {})
	set_ghost_mat(true)


func set_ghost_mat(ok: bool) -> void:
	var stack: Array[Node] = [ghost]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D:
			(n as GeometryInstance3D).material_override = ghost_mats[ok]
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif n is Light3D:
			(n as Light3D).visible = false
		stack.append_array(n.get_children())


func place_point() -> Vector3:
	# The ground point under the crosshair, at 1.5 to 6 m, snapped to the 1 m grid.
	if test_place != Vector3.INF:
		return test_place
	var cam: Camera3D = game.camera
	var origin := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var d := 4.0
	if fwd.y < -0.05:
		d = clampf(origin.y / -fwd.y, 1.5, 6.0)
	var p := origin + fwd * d
	var flat := Vector3(fwd.x, 0, fwd.z).normalized()
	if fwd.y >= -0.05:
		p = game.player.position + flat * 4.0
	return Vector3(roundf(p.x), 0.0, roundf(p.z))


func check(kind: String, p: Vector3, yaw: float) -> String:
	# Empty string: the spot is valid. Otherwise the reason, in plain words.
	if not game.campaign.build_allowed():
		return "BUILD TIME IS OVER"
	if count(kind) >= limit(kind):
		return "LIMIT REACHED"
	if not can_afford(kind):
		return "NEED " + cost_text(kind)
	var pp: Vector3 = game.player.position
	var d: float = game.flat_distance(pp, p)
	if d > REACH:
		return "TOO FAR"
	if d < 1.0:
		return "TOO CLOSE"
	if absf(p.x) > 62.0 or absf(p.z) > 62.0:
		return "OUTSIDE THE DISTRICT"
	for zone in game.campaign.protected_zones():
		if game.flat_distance(p, zone[0]) < float(zone[1]):
			return "KEEP THIS PATH CLEAR"
	var size: Vector3 = INFO[kind].size
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x * 0.92, maxf(0.3, size.y - 0.1), size.z * 0.92)
	q.shape = box
	q.transform = Transform3D(Basis(Vector3.UP, yaw), p + Vector3.UP * (maxf(0.3, size.y) * 0.5 + 0.06))
	q.collision_mask = 1 | 2 | 4 | 16
	if not game.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return "BLOCKED"
	for pc in pieces.values():
		if not bool(pc.blocks) and (pc.pos as Vector3).distance_to(p) < 0.9:
			return "BLOCKED"
	if p.y < -0.2:
		return "BLOCKED"
	return ""


func tick_ghost() -> void:
	if not active:
		return
	if not game.campaign.build_allowed():
		exit()
		game.say("Build time is over.")
		return
	if not is_instance_valid(ghost):
		make_ghost()
	var kind: String = ITEMS[sel]
	var yaw := rot * PI / 2.0
	ghost_pos = place_point()
	ghost_why = check(kind, ghost_pos, yaw)
	var ok := ghost_why == ""
	if ok != ghost_ok:
		ghost_ok = ok
		set_ghost_mat(ok)
	ghost.position = ghost_pos
	ghost.rotation.y = yaw


func confirm() -> bool:
	if not active:
		return false
	tick_ghost()
	if ghost_why != "":
		game.say("Cannot build here: %s." % ghost_why.to_lower())
		game.play("dull")
		return false
	place(ITEMS[sel], ghost_pos, rot * PI / 2.0)
	return true


func place(kind: String, p: Vector3, yaw: float) -> Dictionary:
	pay(kind)
	var node := Node3D.new()
	node.position = p
	node.rotation.y = yaw
	game.add_child(node)
	var id := next_id
	next_id += 1
	var pc := {"id": id, "type": kind, "node": node, "pos": p, "yaw": yaw, "hp": float(INFO[kind].hp), "max": float(INFO[kind].hp),
		"size": INFO[kind].size, "blocks": bool(INFO[kind].blocks), "cd": 0.0, "active_t": 0.0, "ammo": TURRET_AMMO if kind == "turret" else 0,
		"head": null, "audio": null, "light": null, "mat": null, "hurt_t": 0.0}
	make_model(kind, node, pc)
	if bool(pc.blocks):
		var body := StaticBody3D.new()
		body.set_meta("piece", id)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var sz: Vector3 = INFO[kind].size
		box.size = sz
		cs.shape = box
		cs.position.y = sz.y * 0.5
		body.add_child(cs)
		node.add_child(body)
		pc.body = body
	pieces[id] = pc
	game.play("buy")
	game.fx.burst(p + Vector3.UP * 0.3, Vector3.UP, "dust", 6)
	game.campaign.flow_dirty = true
	game.map_dirty = true
	return pc


# ---------------------------------------------------------------- Models

func make_model(kind: String, node: Node3D, pc: Dictionary) -> void:
	var steel := Color("#3a4448")
	match kind:
		"barricade":
			for i in range(4):
				var plank := World.mesh_box(node, Vector3(0, 0.2 + i * 0.32, 0), Vector3(2.0, 0.26, 0.12), Color("#9d774d").darkened(i * 0.06), "wood")
				plank.rotation.z = (0.04 if i % 2 == 0 else -0.05)
			for s in [-0.8, 0.8]:
				World.mesh_box(node, Vector3(s, 0.65, -0.14), Vector3(0.14, 1.3, 0.14), Color("#5e4630"), "wood")
				var brace := World.mesh_box(node, Vector3(s * 0.8, 0.5, -0.3), Vector3(0.1, 1.1, 0.1), Color("#5e4630"), "wood")
				brace.rotation.x = 0.5
		"metal":
			World.mesh_box(node, Vector3(0, 0.85, 0), Vector3(2.0, 1.7, 0.12), Color("#5a6266"), "concrete")
			for s in [-0.95, 0.0, 0.95]:
				World.mesh_box(node, Vector3(s, 0.85, 0.08), Vector3(0.1, 1.7, 0.06), Color("#3a4246"))
			World.mesh_box(node, Vector3(0, 1.2, 0.07), Vector3(1.9, 0.12, 0.04), World.AMBER).material_override = World._glow(World.AMBER, 0.4)
			for s in [-0.9, 0.9]:
				World.mesh_box(node, Vector3(s, 0.1, -0.25), Vector3(0.2, 0.2, 0.5), steel)
		"turret":
			for a in range(3):
				var leg := World.mesh_cyl(node, Vector3(cos(a * TAU / 3.0) * 0.28, 0.3, sin(a * TAU / 3.0) * 0.28), 0.03, 0.04, 0.7, steel)
				leg.rotation = Vector3(sin(a * TAU / 3.0) * 0.4, 0, -cos(a * TAU / 3.0) * 0.4)
			World.mesh_cyl(node, Vector3(0, 0.75, 0), 0.22, 0.26, 0.3, steel)
			var cell := World.mesh_cyl(node, Vector3(0.22, 0.6, 0), 0.08, 0.08, 0.3, Color("#7fe8ff"))
			cell.material_override = World._glow(Color("#7fe8ff"), 1.6)
			var head := Node3D.new()
			head.position.y = 1.0
			node.add_child(head)
			World.mesh_box(head, Vector3(0, 0.08, 0), Vector3(0.36, 0.26, 0.42), Color("#4a5458"), "concrete")
			var barrel := World.mesh_cyl(head, Vector3(0, 0.12, -0.38), 0.05, 0.06, 0.5, Color("#22292c"))
			barrel.rotation.x = PI / 2.0
			var tip := World.mesh_cyl(head, Vector3(0, 0.12, -0.64), 0.06, 0.06, 0.06, Color("#7fd8ff"))
			tip.rotation.x = PI / 2.0
			var tm := World._emissive(Color("#7fd8ff"), 1.5)
			tip.material_override = tm
			World.mesh_sphere(head, Vector3(0, 0.24, 0.08), 0.05, World.GREEN).material_override = World._glow(World.GREEN, 2.0)
			pc.head = head
			pc.mat = tm
		"tesla":
			World.mesh_cyl(node, Vector3(0, 0.06, 0), 0.6, 0.62, 0.12, steel, "concrete", 14)
			for a in range(4):
				var coil := World.mesh_cyl(node, Vector3(cos(a * PI / 2.0) * 0.4, 0.2, sin(a * PI / 2.0) * 0.4), 0.06, 0.08, 0.28, Color("#b98a4a"))
				coil.rotation.y = a
			var tm := World._emissive(Color("#9fe8ff"), 1.2)
			World.mesh_sphere(node, Vector3(0, 0.26, 0), 0.14, Color("#9fe8ff")).material_override = tm
			pc.mat = tm
		"flood":
			World.mesh_cyl(node, Vector3(0, 1.5, 0), 0.06, 0.09, 3.0, steel)
			World.mesh_box(node, Vector3(0, 0.08, 0), Vector3(0.7, 0.16, 0.7), steel)
			var lamp := World.mesh_box(node, Vector3(0, 3.05, -0.1), Vector3(0.5, 0.3, 0.2), Color("#fff1c9"))
			lamp.material_override = World._glow(Color("#fff1c9"), 2.4)
			if not pc.is_empty():
				var light := OmniLight3D.new()
				light.position = Vector3(0, 2.9, -0.4)
				light.light_color = Color("#fff1c9")
				light.light_energy = 1.5
				light.omni_range = FLOOD_RANGE
				light.omni_attenuation = 1.2
				light.shadow_enabled = false
				node.add_child(light)
				pc.light = light
		"decoy":
			World.mesh_cyl(node, Vector3(0, 0.45, 0), 0.18, 0.24, 0.9, Color("#5a5f3a"), "concrete")
			var dm := World._emissive(Color("#ff4a3a"), 1.0)
			World.mesh_sphere(node, Vector3(0, 1.0, 0), 0.12, Color("#ff4a3a")).material_override = dm
			World.mesh_cyl(node, Vector3(0.1, 1.15, 0), 0.01, 0.01, 0.4, steel)
			pc.mat = dm
		"mine":
			World.mesh_cyl(node, Vector3(0, 0.05, 0), 0.26, 0.3, 0.1, Color("#3f4a38"), "", 12)
			var mm := World._emissive(World.RED, 1.5)
			World.mesh_sphere(node, Vector3(0, 0.12, 0), 0.05, World.RED).material_override = mm
			pc.mat = mm
	if not pc.is_empty() and kind in ["turret", "tesla", "decoy"]:
		var ap := AudioStreamPlayer3D.new()
		ap.unit_size = 3.0
		ap.max_distance = 50.0
		ap.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		ap.position.y = 1.0
		node.add_child(ap)
		pc.audio = ap


# ---------------------------------------------------------------- Runtime

func tick(dt: float) -> void:
	tick_ghost()
	if pieces.is_empty():
		return
	var g = game
	for pc in pieces.values().duplicate():
		pc.cd = maxf(0.0, float(pc.cd) - dt)
		pc.hurt_t = maxf(0.0, float(pc.hurt_t) - dt)
		match String(pc.type):
			"turret":
				tick_turret(pc, dt)
			"tesla":
				if float(pc.cd) <= 0.0:
					var hit := false
					for z in g.enemies.duplicate():
						if z.dormant or not g.enemies.has(z):
							continue
						if g.flat_distance((z.body as Node3D).position, pc.pos) < 2.1:
							hit = true
							z.stun = maxf(float(z.stun), 2.5)
							z.stun_kind = "emp"
							z.power = 0.05
							g.fx.burst(g.zombie_center(z), Vector3.UP, "spark", 10)
							g.fx.beam((pc.pos as Vector3) + Vector3.UP * 0.3, g.zombie_center(z), Color("#9fe8ff"), 0.12)
							g.hit_zombie(z, 1, Vector3.ZERO, g.zombie_center(z))
					if hit:
						pc.cd = 7.0
						play(pc, "zap_arc")
				(pc.mat as StandardMaterial3D).emission_energy_multiplier = 0.3 if float(pc.cd) > 0.0 else 1.2 + sin(g.elapsed * 9.0) * 0.6
			"decoy":
				if float(pc.active_t) > 0.0:
					pc.active_t = float(pc.active_t) - dt
					(pc.mat as StandardMaterial3D).emission_energy_multiplier = 4.0 if fmod(g.elapsed, 0.4) < 0.2 else 0.3
					if float(pc.active_t) <= 0.0:
						pc.cd = 20.0
				elif float(pc.cd) <= 0.0:
					(pc.mat as StandardMaterial3D).emission_energy_multiplier = 1.0
					for z in g.enemies:
						if not z.dormant and g.flat_distance((z.body as Node3D).position, pc.pos) < DECOY_RANGE:
							pc.active_t = 6.0
							play(pc, "beep")
							break
				else:
					(pc.mat as StandardMaterial3D).emission_energy_multiplier = 0.2
			"mine":
				(pc.mat as StandardMaterial3D).emission_energy_multiplier = 2.0 if fmod(g.elapsed, 1.0) < 0.15 else 0.4
				for z in g.enemies:
					if not z.dormant and g.flat_distance((z.body as Node3D).position, pc.pos) < 1.4:
						var at: Vector3 = pc.pos
						remove(pc, false)
						g.detonate_grenade(at + Vector3.UP * 0.2, 3.6, 4, Color("#7fe8ff"))
						break


func tick_turret(pc: Dictionary, dt: float) -> void:
	var g = game
	var head := pc.head as Node3D
	var muzzle: Vector3 = (pc.pos as Vector3) + Vector3.UP * 1.12
	var base_fwd: Vector3 = Basis(Vector3.UP, float(pc.yaw)) * Vector3.FORWARD
	var best: Dictionary = {}
	var best_d := TURRET_RANGE
	if int(pc.ammo) > 0:
		for z in g.enemies:
			if z.dormant:
				continue
			var c: Vector3 = g.zombie_center(z)
			var to := c - muzzle
			var d := to.length()
			if d > best_d:
				continue
			var flat := Vector3(to.x, 0, to.z).normalized()
			if rad_to_deg(flat.angle_to(base_fwd)) > TURRET_CONE:
				continue
			var ray := PhysicsRayQueryParameters3D.create(muzzle, c, 1)
			if pc.has("body"):
				ray.exclude = [(pc.body as StaticBody3D).get_rid()]
			if not g.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				continue
			best = z
			best_d = d
	var want := float(pc.yaw)
	if not best.is_empty():
		var to2: Vector3 = g.zombie_center(best) - muzzle
		want = atan2(-to2.x, -to2.z)
	var local_target := want - float(pc.yaw)
	head.rotation.y = lerp_angle(head.rotation.y, local_target, minf(1.0, dt * 8.0))
	(pc.mat as StandardMaterial3D).emission_energy_multiplier = 0.2 if int(pc.ammo) <= 0 else 1.5
	if best.is_empty() or float(pc.cd) > 0.0:
		return
	if absf(angle_difference(head.rotation.y, local_target)) > 0.25:
		return
	pc.cd = 0.5
	pc.ammo = int(pc.ammo) - 1
	var aim: Vector3 = g.zombie_center(best)
	var dir := (aim - muzzle).normalized()
	g.fire_bolt(muzzle + dir * 0.6, dir, 0, 1, {"turret": true}, 1, muzzle + dir * 0.6)
	play(pc, "zap_ion")
	(pc.mat as StandardMaterial3D).emission_energy_multiplier = 4.0
	if int(pc.ammo) == 0:
		g.say("A turret is out of cells. Press %s next to it to refill." % ("USE" if g.touch else "E"))


func play(pc: Dictionary, sound: String) -> void:
	var ap = pc.get("audio")
	if ap == null or not is_instance_valid(ap):
		return
	var src = game.audio.get(sound)
	if src == null:
		return
	(ap as AudioStreamPlayer3D).stream = (src as AudioStreamPlayer).stream
	(ap as AudioStreamPlayer3D).pitch_scale = randf_range(0.95, 1.08)
	(ap as AudioStreamPlayer3D).play()


func piece_at(body: Object) -> Dictionary:
	if body == null or not body.has_meta("piece"):
		return {}
	return pieces.get(int(body.get_meta("piece")), {})


func damage(pc: Dictionary, dmg: float) -> void:
	if pc.is_empty() or not pieces.has(pc.id):
		return
	pc.hurt_t = 0.2
	game.fx.burst((pc.pos as Vector3) + Vector3.UP * 0.7, Vector3.UP, "debris" if pc.type == "barricade" else "spark", 5)
	game.impact_sound((pc.pos as Vector3) + Vector3.UP * 0.7, "crack")
	if game.invincible:
		return
	pc.hp = float(pc.hp) - dmg
	if float(pc.hp) <= 0.0:
		game.say("Your %s was destroyed." % String(INFO[pc.type].name).to_lower())
		remove(pc, true)


func damage_near(at: Vector3, radius: float, dmg: float) -> void:
	for pc in pieces.values().duplicate():
		if game.flat_distance(pc.pos, at) < radius:
			damage(pc, dmg)


func remove(pc: Dictionary, wreck: bool) -> void:
	pieces.erase(pc.id)
	var p: Vector3 = pc.pos
	if is_instance_valid(pc.node):
		pc.node.queue_free()
	if wreck:
		# Debris stays on the ground. It does not block.
		game.fx.burst(p + Vector3.UP * 0.6, Vector3.UP, "debris", 14)
		game.fx.burst(p + Vector3.UP * 0.6, Vector3.UP, "smoke", 4)
		var d := Node3D.new()
		d.position = p
		game.add_child(d)
		for i in range(4):
			var bit := World.mesh_box(d, Vector3(randf_range(-0.8, 0.8), 0.06, randf_range(-0.5, 0.5)), Vector3(0.7, 0.1, 0.18), Color("#6a5138") if pc.type == "barricade" else Color("#4a5256"), "wood" if pc.type == "barricade" else "")
			bit.rotation.y = randf() * TAU
			bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		debris.append(d)
		if debris.size() > 16:
			var old: Node3D = debris.pop_front()
			if is_instance_valid(old):
				old.queue_free()
	game.campaign.flow_dirty = true
	game.map_dirty = true


func clear() -> void:
	for pc in pieces.values():
		if is_instance_valid(pc.node):
			pc.node.queue_free()
	pieces.clear()
	for d in debris:
		if is_instance_valid(d):
			d.queue_free()
	debris.clear()
	if active:
		active = false
		if is_instance_valid(ghost):
			ghost.queue_free()
		ghost = null


func reset_for_mission() -> void:
	clear()
	sel = 0
	rot = 0


func nearest(radius: float) -> Dictionary:
	var best: Dictionary = {}
	var bd := radius
	for pc in pieces.values():
		var d: float = game.flat_distance(game.player.position, pc.pos)
		if d < bd:
			bd = d
			best = pc
	return best


func interact() -> bool:
	# Refill a turret with cells, or repair a damaged piece with boards or scrap.
	var pc := nearest(2.2)
	if pc.is_empty():
		return false
	var g = game
	if pc.type == "turret" and int(pc.ammo) < TURRET_AMMO and g.rounds > 0:
		var n: int = mini(TURRET_AMMO - int(pc.ammo), g.rounds)
		g.rounds -= n
		pc.ammo = int(pc.ammo) + n
		g.say("Turret refilled with %d cells." % n)
		g.play("reload")
		return true
	if float(pc.hp) < float(pc.max):
		if pc.type == "barricade":
			if g.boards <= 0:
				g.say("You need 1 board to repair the barricade.")
				return true
			g.boards -= 1
		else:
			if g.scrap <= 0:
				g.say("You need 1 scrap to repair this.")
				return true
			g.scrap -= 1
		pc.hp = minf(float(pc.max), float(pc.hp) + 45.0)
		g.say("Repaired: %d / %d." % [int(pc.hp), int(pc.max)])
		g.play("pick")
		return true
	return false


func hint() -> String:
	var pc := nearest(2.2)
	if pc.is_empty():
		return ""
	var nm: String = String(INFO[pc.type].name).capitalize()
	if pc.type == "turret" and int(pc.ammo) < TURRET_AMMO:
		return "Refill the turret: %d / %d cells" % [int(pc.ammo), TURRET_AMMO] if game.rounds > 0 else "Turret: %d / %d cells. You have no cells" % [int(pc.ammo), TURRET_AMMO]
	if float(pc.hp) < float(pc.max):
		return "Repair the %s (1 %s)  %d%%" % [nm.to_lower(), "board" if pc.type == "barricade" else "scrap", int(100.0 * float(pc.hp) / float(pc.max))]
	return ""


func lure_for(pos: Vector3) -> Vector3:
	for pc in pieces.values():
		if pc.type == "decoy" and float(pc.active_t) > 0.0 and game.flat_distance(pos, pc.pos) < DECOY_RANGE:
			return pc.pos
	return Vector3.INF


func in_flood(pos: Vector3) -> bool:
	for pc in pieces.values():
		if pc.type == "flood" and game.flat_distance(pos, pc.pos) < FLOOD_RANGE:
			return true
	return false


func minimap_items(items: Array[Dictionary]) -> void:
	for pc in pieces.values():
		items.append({"k": "ally", "p": Vector2(pc.pos.x, pc.pos.z), "obj": false, "dim": false, "tint": Color("#5ff2ff") if pc.type != "barricade" else Color("#c99a5b"), "build": pc.type})


func blocking_piece_near(pos: Vector3, radius: float) -> Dictionary:
	for pc in pieces.values():
		if bool(pc.blocks) and game.flat_distance(pos, pc.pos) < radius + float((pc.size as Vector3).x) * 0.5:
			return pc
	return {}
