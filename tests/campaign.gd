extends SceneTree

var failed := false
var game

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failed = true

func walk_to(target: Vector3) -> void:
	for i in range(1100):
		if game.phase == "won":
			game.stick = Vector2.ZERO
			return
		if game.phase == "lost":
			game.stick = Vector2.ZERO
			check(false, "Died while walking to %s" % target)
			return
		var offset: Vector3 = target - game.player.position
		var direction := Vector2(offset.x, offset.z)
		if direction.length() < 0.6:
			game.stick = Vector2.ZERO
			return
		game.stick = direction.normalized() * 0.86
		await physics_frame
	check(false, "Could not walk to %s" % target)

func touch_event(index: int, at: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = at
	ev.pressed = pressed
	game._input(ev)

func drag_event(index: int, at: Vector2, relative: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = at
	ev.relative = relative
	game._input(ev)

func check_touch_look() -> void:
	var s: Vector2 = game.get_viewport().get_visible_rect().size
	var start := Vector2(s.x * 0.62, s.y * 0.35)
	touch_event(3, start, true)
	check(game.look_finger == 3, "A right-side touch did not start a look drag")
	var yaw0: float = game.player.rotation.y
	drag_event(3, start + Vector2(20, 0), Vector2(20, 0))
	var yaw1: float = game.player.rotation.y
	check(absf(yaw1 - yaw0) > 0.01, "A normal drag did not turn the view")
	drag_event(3, start + Vector2(540, 170), Vector2(520, 170))
	check(absf(game.player.rotation.y - yaw1) < 0.0001, "A drag spike turned the view")
	# A lost release: the same index presses again far away and reports a stale relative value.
	touch_event(3, Vector2(s.x * 0.8, s.y * 0.3), true)
	var yaw2: float = game.player.rotation.y
	drag_event(3, Vector2(s.x * 0.8 + 3, s.y * 0.3), Vector2(900, 0))
	check(absf(game.player.rotation.y - yaw2) < 0.03, "A reused finger index made the view jump")
	touch_event(3, Vector2(s.x * 0.8 + 3, s.y * 0.3), false)
	check(game.look_finger == -1, "Look finger stayed active after release")
	# A second thumb on the left side never becomes look.
	touch_event(4, Vector2(s.x * 0.2, s.y * 0.55), true)
	touch_event(5, Vector2(s.x * 0.3, s.y * 0.45), true)
	check(game.move_finger == 4 and game.look_finger == -1, "A left-side touch became look")
	touch_event(5, Vector2(s.x * 0.3, s.y * 0.45), false)
	touch_event(4, Vector2(s.x * 0.2, s.y * 0.55), false)
	check(game.move_finger == -1 and game.stick == Vector2.ZERO, "The stick stayed active after release")

func check_weapons() -> void:
	for z in game.enemies:
		z.body.queue_free()
	game.enemies.clear()
	game.unspawned = 2
	game.spawn_zombie()
	var zombie: Dictionary = game.enemies[0]
	var body: CharacterBody3D = zombie.body
	var origin: Vector3 = game.player.position
	body.position = origin + Vector3.FORWARD * 16
	# A still target that faces the player, so the check does not depend on its walk.
	zombie.speed = 0.0
	body.rotation.y = 0.0
	# Real bolts use the spread cone, so the player must stand still on the floor with no bloom.
	for i in range(60):
		if game.player.is_on_floor():
			break
		await physics_frame
	game.bloom_deg = 0.0
	game.camera.look_at(game.zombie_center(zombie))
	# Bolts have travel time: the hit lands frames after the shot.
	game.test_instant_shots = false
	game.attack(false)
	check(zombie.hp == 4 and game.bolts.size() == 1, "The Ion Pistol bolt did not fly")
	for i in range(30):
		if game.bolts.is_empty():
			break
		await physics_frame
	# A head hit is a critical hit, so any damage counts as an arrival.
	check(game.bolts.is_empty() and zombie.hp < 4, "The Ion Pistol bolt did not arrive and hit (hp %s, bolts %d, type %s)" % [zombie.hp, game.bolts.size(), zombie.get("kind", "?")])
	game.test_instant_shots = true
	zombie.hp = 4
	game.update_zombie_bar(zombie)
	body.position = origin + Vector3.FORWARD * 16
	game.camera.look_at(body.position + Vector3.UP * 1.22 * float(zombie.size))
	game.rounds = 16
	game.magazine = game.MAGAZINE_SIZE.duplicate()
	game.attack_delay = 0
	var head: Vector3 = game.zombie_head(zombie)
	game.camera.look_at(head)
	game.attack(false)
	check(zombie.hp == 4 - game.CRIT_MULT and game.hud.crit_mark > 0.0, "A shot at the optics did not land a critical hit")
	zombie.hp = 4
	game.update_zombie_bar(zombie)
	game.camera.look_at(body.position + Vector3.UP * 1.22 * float(zombie.size))
	var swap: Rect2 = game.hud.panel.controls()["Swap"]
	game.handle_pointer(swap.get_center(), 0)
	game.rounds = 1
	game.attack_delay = 0
	game.attack(false)
	check(game.weapon == game.Weapon.ARC and game.rounds == 1 and zombie.hp == 4, "Arc Blaster fired without two cells")
	game.rounds = 12
	game.attack_delay = 0
	game.attack(false)
	check(game.rounds == 10 and zombie.hp == 4, "Arc Blaster reached a distant zombie")
	body.position = origin + Vector3.FORWARD * 6
	game.camera.look_at(body.position + Vector3.UP * 1.22 * float(zombie.size))
	game.attack_delay = 0
	game.attack(false)
	check(game.rounds == 8 and zombie.hp == 2, "Arc Blaster did not land a two-point hit")
	game.handle_pointer(swap.get_center(), 0)
	game.attack(false)
	check(game.weapon == game.Weapon.PULSE and game.rounds == 8, "Switching bypassed the attack delay")
	game.attack_delay = 0
	game.attack(false)
	check(game.rounds == 7 and zombie.hp == 1 and game.attack_delay < 0.28, "Pulse Carbine did not deliver a quick hit")
	var bench: Dictionary = game.stations[1]
	game.player.position = Vector3(bench.pos.x, 0.04, bench.pos.z)
	game.select_weapon(game.Weapon.ION)
	game.score = 1600
	game.interact()
	check(game.weapon_level[game.Weapon.ION] == 1 and game.score == 1600 - game.UPGRADE_COST, "Upgrade bench did not deduct score or upgrade the weapon")
	game.score = 1600
	game.interact()
	check(game.score == 1600, "Upgrade bench charged twice for one weapon")

func key_state(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func check_desktop_look() -> void:
	game.touch = false
	var yaw0: float = game.player.rotation.y
	key_state(KEY_RIGHT, true)
	for i in range(30):
		await physics_frame
	key_state(KEY_RIGHT, false)
	for i in range(10):
		await physics_frame
	var turned: float = yaw0 - game.player.rotation.y
	check(turned > deg_to_rad(55.0) and turned < deg_to_rad(95.0), "Right arrow did not turn about 150 degrees per second (%.1f in 0.5 s)" % rad_to_deg(turned))
	var pitch0: float = game.camera.rotation.x
	key_state(KEY_UP, true)
	for i in range(20):
		await physics_frame
	key_state(KEY_UP, false)
	for i in range(10):
		await physics_frame
	check(game.camera.rotation.x > pitch0 + 0.2, "Up arrow did not pitch the view up")
	# Mouse look stays exact while a movement key is held and the mouse is not captured.
	key_state(KEY_W, true)
	var rb := InputEventMouseButton.new()
	rb.button_index = MOUSE_BUTTON_RIGHT
	rb.pressed = true
	Input.parse_input_event(rb)
	await physics_frame
	await physics_frame
	var yaw1: float = game.player.rotation.y
	var mm := InputEventMouseMotion.new()
	mm.screen_relative = Vector2(100, 0)
	mm.relative = Vector2(100, 0)
	game._input(mm)
	check(is_equal_approx(yaw1 - game.player.rotation.y, 100.0 * 0.0026), "Mouse look was skipped or damped while W was held")
	rb = rb.duplicate()
	rb.pressed = false
	Input.parse_input_event(rb)
	key_state(KEY_W, false)
	await physics_frame
	game.touch = true

func check_movement_and_reload() -> void:
	while not game.player.is_on_floor():
		await physics_frame
	var floor_y: float = game.player.position.y
	var jump: Rect2 = game.hud.panel.controls()["Jump"]
	game.handle_pointer(jump.get_center(), 0)
	for i in range(13):
		await physics_frame
	check(game.player.position.y > floor_y + 0.4, "Jump did not lift the player")
	game.handle_pointer(jump.get_center(), 0)
	for i in range(40):
		await physics_frame
	check(game.player.is_on_floor(), "Air jump prevented landing")
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	game._input(space)
	await physics_frame
	await physics_frame
	check(game.player.velocity.y > 0, "Space did not jump from the floor")
	for weapon in game.WEAPON_NAMES.size():
		game.select_weapon(weapon)
		game.rounds = 80
		var capacity: int = game.loaded_rounds()
		var cost: int = game.SHOT_COST[weapon]
		game.heat = [0.0, 0.0, 0.0, 0.0]
		for i in range(0, capacity, cost):
			game.attack_delay = 0
			game.attack(false)
			if weapon == game.Weapon.RAIL:
				# Rail Rifle: the shot leaves after its 0.35 s charge-up.
				for f in range(40):
					if game.charge_t <= 0.0:
						break
					await physics_frame
		var spent: int = 0 if weapon == game.Weapon.ION else capacity
		check(game.rounds == 80 - spent and game.reload_left[weapon] > 0, "An empty weapon did not start an automatic recharge")
		game.attack_delay = 0
		game.attack(false)
		check(game.rounds == 80 - spent, "A weapon fired during its recharge")
		game.select_weapon((weapon + 1) % game.WEAPON_NAMES.size())
		check(game.reload_left[weapon] == 0.0 and game.magazine[weapon] < capacity, "A weapon swap did not cancel the recharge")
		game.select_weapon(weapon)
		game.tick_reload(0.01)
		game.tick_reload(2.0)
		check(game.magazine[weapon] == capacity and game.rounds == 80 - spent, "The recharge did not refill the capacitor, or it changed the cell total")
	game.select_weapon(game.Weapon.RAIL)
	var scope: Rect2 = game.hud.panel.controls()["Scope"]
	game.handle_pointer(scope.get_center(), 0)
	for i in range(20):
		await physics_frame
	check(game.scoped and game.camera.fov < game.VIEW_FOV - 20.0 and game.loaded_rounds() == 2, "Rail Rifle scope or magazine failed")
	game.select_weapon(game.Weapon.ION)
	check(not game.scoped and game.camera.fov == game.VIEW_FOV and not game.hud.panel.controls().has("Scope"), "Scope remained active after switching weapons")

func check_grenade_and_choices() -> void:
	game.enemies.clear()
	game.unspawned = 2
	game.spawn_zombie("walker")
	var near_z: Dictionary = game.enemies[0]
	near_z.body.position = game.player.position + Vector3.FORWARD * 7.0
	game.unspawned = 1
	game.spawn_zombie("brute")
	var far_z: Dictionary = game.enemies[1]
	far_z.body.position = game.player.position + Vector3.FORWARD * 20.0
	var g_before: int = game.grenades
	game.detonate_grenade(near_z.body.position + Vector3(0.5, 0.2, 0))
	check(not game.enemies.has(near_z) and game.enemies.has(far_z) and far_z.hp == 4, "Grenade blast did not respect range")
	var frag: Rect2 = game.hud.panel.controls()["Grenade"]
	game.handle_pointer(frag.get_center(), 0)
	check(game.grenades == g_before - 1 and game.projectiles.size() >= 1, "Frag button did not throw a grenade")
	for z in game.enemies:
		z.body.queue_free()
	game.enemies.clear()
	game.projectiles.clear()
	# A shot power cell explodes and destroys a nearby robot.
	# A test power cell on the open street at the insertion point.
	var dp: Vector3 = game.campaign.layout.spawn + Vector3(0, 0, -6.0)
	var dnode := Node3D.new()
	dnode.position = dp
	game.add_child(dnode)
	WorldS.power_cell(dnode)
	game.drums.push_front({"node": dnode, "position": dp, "exploded": false})
	game.unspawned = 1
	game.spawn_zombie("walker", game.drums[0].position + Vector3(-2.0, 0.03, 0.0))
	var drum_z: Dictionary = game.enemies[0]
	game.player.position = game.drums[0].position + Vector3(0.0, 0.04, 5.0)
	game.camera.look_at(game.drums[0].position + Vector3.UP * 0.48)
	game.attack_delay = 0
	game.attack(false)
	check(game.drums[0].exploded and not game.enemies.has(drum_z), "Shooting a power cell did not destroy a nearby robot")

func prep() -> void:
	# Deterministic setup: bolts resolve in the firing frame and no random power-ups appear.
	game.touch = true
	game.test_instant_shots = true
	game.power_drop_chance = 0.0
	game.power_spawns = false
	game.set_difficulty(1)
	game.set_invincible(false)

func check_powers() -> void:
	for z in game.enemies.duplicate():
		z.body.queue_free()
		game.enemies.erase(z)
	var p: Vector3 = game.player.position
	# Pickup is automatic on contact.
	game.spawn_power_pickup(p, "overcharge")
	await physics_frame
	await physics_frame
	check(game.has_power("overcharge") and game.power_pickups.is_empty() and game.callout == "OVERCHARGE", "Walking into a hologram did not grant its power-up")
	# A timed power-up expires.
	game.powers["overcharge"] = 0.05
	for i in range(8):
		await physics_frame
	check(not game.has_power("overcharge"), "Overcharge did not expire")
	# One instance per effect: a second pickup refreshes the timer.
	game.grant_power("cloak")
	game.powers["cloak"] = 2.0
	game.grant_power("cloak")
	check(game.powers.size() == 1 and float(game.powers["cloak"]) == float(game.POWER_TIME["cloak"]), "A second cloak did not refresh the timer")
	game.expire_power("cloak")
	game.grant_power("shield")
	var hp0: float = game.hp
	game.invuln = 0.0
	game.damage_player(10.0, p + Vector3(0, 0, -2))
	check(game.hp == hp0 and game.shield_hp == game.SHIELD_MAX - 10.0, "The shield did not absorb damage")
	game.expire_power("shield")
	# EMP: stun in range, no effect out of range, weak robots in the core are destroyed.
	var near: Dictionary = game.spawn_zombie("brute", p + Vector3(6, 0, 0))
	var far: Dictionary = game.spawn_zombie("brute", p + Vector3(0, 0, -20))
	var core: Dictionary = game.spawn_zombie("walker", p + Vector3(2, 0, 0))
	game.grant_power("emp")
	check(float(near.stun) >= 4.0 and float(far.stun) == 0.0, "EMP did not stun robots in range only")
	check(not game.enemies.has(core) and game.enemies.has(near), "EMP did not destroy a weak robot in its core")
	var before: Vector3 = near.body.position
	for i in range(30):
		await physics_frame
	check(near.body.position.distance_to(before) < 0.3 and float(near.power) < 0.75, "A stunned robot moved or kept its optics on")
	check(game.minimap_data().robots.any(func(r): return r.stun), "Minimap does not show a stunned robot")
	# Lurker: optics stay dark until it wakes, then it boots and hunts.
	var lk: Dictionary = game.spawn_zombie("walker", p + Vector3(-3, 0, 3), true)
	check(lk.dormant and float(lk.power) == 0.0, "A lurker spawned with its optics on")
	game.alert_zombie(lk, p)
	check(lk.state == "boot" and not lk.dormant, "A woken lurker did not boot")
	for i in range(60):
		await physics_frame
	check(lk.state == "hunt" and float(lk.power) == 1.0, "A booted lurker did not hunt")
	for z in game.enemies.duplicate():
		z.body.queue_free()
		game.enemies.erase(z)

func clear_robots() -> void:
	for z in game.enemies.duplicate():
		z.body.queue_free()
		game.enemies.erase(z)

func check_fire_modes() -> void:
	clear_robots()
	game.rounds = 120
	game.magazine = game.full_magazines()
	game.heat = [0.0, 0.0, 0.0, 0.0]
	game.vent_t = 0.0
	# Semi-auto: one shot per pull, even while the trigger stays down.
	game.select_weapon(game.Weapon.ION)
	game.attack_delay = 0.0
	var before: int = game.shots_fired
	game.test_trigger = true
	for i in range(40):
		await physics_frame
	check(game.shots_fired == before + 1, "The semi-auto Ion Pistol fired more than once on one hold")
	game.test_trigger = false
	await physics_frame
	game.test_trigger = true
	await physics_frame
	await physics_frame
	check(game.shots_fired == before + 2, "The Ion Pistol did not fire again after a release")
	game.test_trigger = false
	# Full auto: the Pulse Carbine fires on hold at about 10 shots per second.
	game.select_weapon(game.Weapon.PULSE)
	game.attack_delay = 0.0
	game.heat = [0.0, 0.0, 0.0, 0.0]
	before = game.shots_fired
	game.test_trigger = true
	for i in range(30):
		await physics_frame
	game.test_trigger = false
	var fired: int = game.shots_fired - before
	check(fired >= 4 and fired <= 6, "The Pulse Carbine did not fire on hold at about 10 shots per second (%d in 0.5 s)" % fired)
	# Overheat forces a vent, and the weapon does not fire while it vents.
	game.heat[game.Weapon.PULSE] = 0.97
	game.attack_delay = 0.0
	game.attack(false)
	check(game.vent_t > 0.0, "Max heat did not force a vent")
	var r: int = game.rounds
	game.attack_delay = 0.0
	game.attack(false)
	check(game.rounds == r, "The weapon fired while it vented")
	for i in range(80):
		await physics_frame
	check(game.vent_t == 0.0 and float(game.heat[game.Weapon.PULSE]) < 0.5, "The vent did not finish and cool the weapon")
	# Rail Rifle: a 0.35 s charge-up before the shot.
	game.select_weapon(game.Weapon.RAIL)
	game.magazine = game.full_magazines()
	game.attack_delay = 0.0
	r = game.rounds
	game.attack(false)
	check(game.rounds == r and game.charge_t > 0.0, "The Rail Rifle did not start a charge-up")
	for i in range(12):
		await physics_frame
	check(game.rounds == r, "The Rail Rifle fired before its charge-up finished")
	for i in range(20):
		await physics_frame
	check(game.rounds == r - 1, "The Rail Rifle did not fire after its charge-up")
	# A tactical recharge with cells left is faster than an empty recharge.
	game.select_weapon(game.Weapon.ION)
	game.reload_left = [0.0, 0.0, 0.0, 0.0]
	game.magazine[game.Weapon.ION] = 4
	game.tactical_recharge()
	check(game.reload_left[game.Weapon.ION] > 0.0 and game.reload_left[game.Weapon.ION] < float(game.RELOAD_TIME[game.Weapon.ION]) * 0.7, "The tactical recharge was not faster")
	game.reload_left = [0.0, 0.0, 0.0, 0.0]
	game.magazine = game.full_magazines()

func check_title_layout() -> void:
	# Title screen: no two measured strings share a span, every string stays on screen, and the hit rects stay apart.
	var keep := [game.touch, game.difficulty, game.invincible, game.quality]
	for setup in [[false, Vector2(1100, 620)], [true, Vector2(1342, 620)]]:
		for d in [1, 3]:
			game.touch = setup[0]
			game.difficulty = d
			game.invincible = d == 3
			game.quality = 1
			var s: Vector2 = setup[1]
			var lay: Dictionary = game.hud.panel.title_layout(game, s)
			var texts: Array = lay.texts
			var rects: Array = lay.rects
			var screen := Rect2(Vector2.ZERO, s)
			for i in range(texts.size()):
				check(screen.encloses(texts[i]), "Title text %d leaves the %s screen" % [i, s])
				for j in range(i + 1, texts.size()):
					check(not (texts[i] as Rect2).intersects(texts[j]), "Title texts %d and %d overlap on %s (%s / %s)" % [i, j, s, texts[i], texts[j]])
			check(rects.size() == (7 if setup[0] else 6), "The title does not have the right number of hit areas")
			for i in range(rects.size()):
				for j in range(i + 1, rects.size()):
					check(not (rects[i] as Rect2).intersects(rects[j]), "Title hit areas %d and %d overlap on %s" % [i, j, s])
				if setup[0]:
					check((rects[i] as Rect2).size.y >= 48.0, "A touch title hit area is shorter than 48 px")
	game.touch = keep[0]
	game.difficulty = keep[1]
	game.invincible = keep[2]
	game.quality = keep[3]
func check_targeting() -> void:
	clear_robots()
	game.select_weapon(game.Weapon.ARC)
	var origin: Vector3 = game.camera.global_position
	var fwd := Vector3.FORWARD
	var bot: Dictionary = game.spawn_zombie("stalker", game.player.position + fwd * 7.0)
	bot.speed = 0.0
	game.camera.look_at(game.zombie_center(bot))
	game.update_target()
	check(is_same(game.target_robot(), bot), "The target query missed the robot under the crosshair")
	check(game.outline_state == "on", "The targeted robot has no amber outline")
	await physics_frame
	var tag: Label3D = bot.tag
	check(tag.visible and tag.text.begins_with("STALKER"), "The name tag does not show the robot type")
	bot.body.position = game.player.position + fwd * 20.0
	game.camera.look_at(game.zombie_center(bot))
	game.update_target()
	check(game.target_robot().is_empty() and game.outline_state == "far", "The target query returned a robot beyond the weapon range")
	var lurker: Dictionary = game.spawn_zombie("walker", game.player.position + Vector3(3, 0, 2), true)
	await physics_frame
	check(not (lurker.tag as Label3D).visible, "A dormant lurker shows a name tag")
	clear_robots()
	game.update_target()
	game.select_weapon(game.Weapon.ION)

func check_difficulty() -> void:
	clear_robots()
	var p: Vector3 = game.player.position
	# Story and Hard scale robot health and the damage you take.
	game.set_difficulty(0)
	var story_bot: Dictionary = game.spawn_zombie("brute", p + Vector3(30, 0, 0))
	game.hp = 100.0
	game.invuln = 0.0
	game.damage_player(10.0, p + Vector3(0, 0, -2))
	check(int(story_bot.max_hp) == 3 and is_equal_approx(game.hp, 95.0), "Story did not scale robot HP and damage (%d HP, %.1f health)" % [int(story_bot.max_hp), game.hp])
	game.rounds = 0
	game.add_cells(24)
	check(game.rounds == 36 and game.start_cells("campaign") == 135 and game.start_cells("endless") == 150, "Story did not scale the cells")
	check(game.mag_size(game.Weapon.ARC) == 8, "Story did not scale the magazine in whole two-cell shots")
	game.set_difficulty(2)
	var hard_bot: Dictionary = game.spawn_zombie("brute", p + Vector3(-30, 0, 0))
	game.hp = 100.0
	game.invuln = 0.0
	game.damage_player(10.0, p + Vector3(0, 0, -2))
	check(int(hard_bot.max_hp) == 5 and is_equal_approx(game.hp, 86.5), "Hard did not scale robot HP and damage (%d HP, %.1f health)" % [int(hard_bot.max_hp), game.hp])
	game.rounds = 0
	game.add_cells(24)
	check(game.rounds == 19 and game.start_cells("campaign") == 68 and game.start_cells("endless") == 75, "Hard did not scale the cells")
	game.grenades = 0
	game.grenade_credit = 0.0
	game.add_grenades(2)
	check(game.grenades == 1, "Hard did not scale the grenades")
	game.set_difficulty(1)
	game.hp = 100.0
	game.rounds = 100
	clear_robots()

func check_invincible() -> void:
	game.set_invincible(true)
	game.hp = 100.0
	game.invuln = 0.0
	game.damage_player(30.0, game.player.position + Vector3(0, 0, -2))
	check(game.hp == 100.0, "Invincible mode took damage")
	game.select_weapon(game.Weapon.ION)
	game.rounds = 20
	game.attack_delay = 0.0
	game.attack(false)
	check(game.rounds == 20, "Invincible mode used cells")
	game.set_invincible(false)

func check_pulse() -> void:
	clear_robots()
	var p: Vector3 = game.player.position
	var fwd: Vector3 = -game.camera.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var near: Dictionary = game.spawn_zombie("walker", p - fwd * 4.0)
	var far: Dictionary = game.spawn_zombie("walker", p - fwd * 11.0)
	await physics_frame
	var d0: float = game.flat_distance(near.body.position, game.player.position)
	game.pulse_cd = 0.0
	game.attack(true)
	check(float(near.stun) > 0.0 and float(far.stun) == 0.0, "The Repulse Pulse did not stun only the robot in range")
	for i in range(20):
		await physics_frame
	check(game.flat_distance(near.body.position, game.player.position) > d0 + 1.0, "The Repulse Pulse did not throw the robot away")
	var cd: float = game.pulse_cd
	game.attack(true)
	check(cd > 0.0 and game.pulse_shake > 0.0 and float(far.stun) == 0.0, "The Repulse Pulse fired again during its recharge")
	game.pulse_cd = 0.0
	game.attack(true)
	check(is_equal_approx(game.pulse_cd, game.pulse_recharge()), "The Repulse Pulse did not fire after its recharge")
	clear_robots()

const Missions = preload("res://missions.gd")
const WorldS = preload("res://world.gd")

func clear_all_robots() -> void:
	for z in game.enemies.duplicate():
		if is_instance_valid(z.body):
			z.body.queue_free()
		game.enemies.erase(z)

func frames(n: int) -> void:
	for i in range(n):
		await physics_frame

func start_mission(seed_v: int, n: int, template: String) -> void:
	# Starts a seeded mission directly, with short objective timers for the test.
	var c = game.campaign
	c.mission = n
	c.next_layout = Missions.generate(seed_v, n, template)
	if game.phase == "brief":
		game.menu_action()
	else:
		c.start_mission()
		game.phase = "day"
	c.time_k = 0.05
	await physics_frame

func check_layouts() -> void:
	# Determinism: the same seed gives the same district; another seed gives another district.
	var a := var_to_str(Missions.generate(777, 1))
	var b := var_to_str(Missions.generate(777, 1))
	var c := var_to_str(Missions.generate(778, 1))
	check(a == b, "Mission 1 with the same seed gave two different layouts")
	check(a != c, "Two seeds gave the same layout")
	check(var_to_str(Missions.generate(777, 2)) != a, "Mission 2 repeats the layout of mission 1")
	# Every district: a reachable objective and site, and loot inside buildings.
	for sd in [11, 222, 3333, 44444, 5150, 91]:
		for t in Missions.TEMPLATES:
			var lay: Dictionary = Missions.generate(sd, 2, t)
			var g: PackedByteArray = Missions.make_grid(lay)
			check(Missions.reachable(g, lay.spawn, lay.objective.pos), "Seed %d %s: the objective is not reachable" % [sd, t])
			check(Missions.reachable(g, lay.spawn, lay.site.core), "Seed %d %s: the defense site is not reachable" % [sd, t])
			var inside := 0
			for l in lay.loot:
				var bd: Dictionary = lay.buildings[int(l.building)]
				var local: Vector3 = Missions.lot_xf(bd).affine_inverse() * (l.pos as Vector3)
				if absf(local.x) < 3.8 and absf(local.z) < 4.1:
					inside += 1
					check(Missions.reachable(g, lay.spawn, l.pos), "Seed %d %s: loot at %s is walled in" % [sd, t, l.pos])
			check(inside >= 8, "Seed %d %s: only %d loot spots inside buildings" % [sd, t, inside])
			check((lay.approaches as Array).size() >= 2, "Seed %d %s: night has fewer than two directions" % [sd, t])
			var types := {}
			for bd in lay.buildings:
				types[bd.type] = true
			check(types.has("clinic") and types.has("garage") and types.has("outpost"), "Seed %d %s: key building types are missing" % [sd, t])

func check_mission_start() -> void:
	# The run starts with a briefing card. The day starts on the player's command.
	game.menu_action()
	check(game.phase == "brief" and game.mode == "campaign" and not game.campaign.next_layout.is_empty(), "The campaign did not open the briefing")
	var bf: Dictionary = game.campaign.briefing(game.campaign.next_layout)
	check(String(bf.title).begins_with("MISSION 01") and String(bf.objective) != "" and String(bf.threat) != "", "The briefing is incomplete")
	game.campaign.next_layout = Missions.generate(4242, 1, "power")
	game.menu_action()
	await physics_frame
	check(game.phase == "day" and game.rounds == 90 and game.world.district_root != null, "The first mission did not start the day")
	check(game.enemies.any(func(z): return z.lurker and z.dormant), "The district has no dormant lurker in a building")
	check(game.objective_hint().begins_with("OBJECTIVE"), "The objective line is missing")
	var md: Dictionary = game.minimap_data()
	var kinds: Array = md.items.map(func(i): return i.k)
	check("obj" in kinds and "site" in kinds and "loot" in kinds and "station" in kinds, "The minimap misses objective, site, loot or station markers")
	game.pause_game()
	var paused_at: float = game.clock
	await physics_frame
	await physics_frame
	check(game.clock == paused_at, "The clock advanced while paused")
	game.menu_action()

func check_templates() -> void:
	game.set_invincible(true)
	var c = game.campaign
	for t in Missions.TEMPLATES:
		await start_mission(900 + t.length(), 2, t)
		var o: Dictionary = c.layout.objective
		match t:
			"power", "radio", "beacon":
				game.player.position = (o.pos as Vector3) + Vector3(0.8, 0.04, 0.8)
				game.interact()
				check(c.hold_on, "%s: E at the objective did not start the hold" % t)
				for i in range(240):
					await physics_frame
					if c.obj_done:
						break
			"rescue":
				var sp: Vector3 = c.companion_pos()
				game.player.position = sp + Vector3(0.9, 0.04, 0)
				await physics_frame
				game.interact()
				check(c.stage == 1 and c.companion.state == "follow", "rescue: the survivor did not start to follow")
				# The survivor follows: walk away, and it closes in.
				var away: Vector3 = (c.layout.objective.pos2 as Vector3)
				game.player.position = sp.lerp(away, 0.0) + Vector3(0, 0.04, 0)
				var body: Node3D = c.companion.body
				body.position = game.player.position + Vector3(6.0, 0.05, 0)
				var d0: float = game.flat_distance(body.position, game.player.position)
				await frames(60)
				check(game.flat_distance(body.position, game.player.position) < d0 - 2.0, "rescue: the survivor did not follow the player")
				# Downed and revived with E.
				game.set_invincible(false)
				c.hurt_companion(999.0)
				game.set_invincible(true)
				check(c.companion.state == "down", "rescue: the survivor did not go down")
				game.player.position = body.position + Vector3(0.8, 0.04, 0)
				game.interact()
				await frames(70)
				check(c.companion.state == "follow", "rescue: the survivor was not revived")
				game.player.position = c.site_core() + Vector3(0, 0.04, 1.0)
				body.position = c.site_core() + Vector3(1.0, 0.05, 0)
				await frames(10)
			"cache":
				game.player.position = (o.pos as Vector3) + Vector3(0.4, 0.04, 0.4)
				await physics_frame
				game.interact()
				check(c.carrying and c.stage == 1, "cache: the cache was not taken")
				game.player.position = c.site_core() + Vector3(0, 0.04, 1.0)
				await frames(5)
			"nest":
				var hp0: float = c.nest.hp
				var np: Vector3 = c.nest.pos
				game.player.position = np + Vector3(0, 0.04, 7.0)
				game.camera.look_at(np + Vector3.UP * 1.4)
				game.select_weapon(game.Weapon.ION)
				game.attack_delay = 0.0
				game.magazine = game.full_magazines()
				game.attack(false)
				check(not c.nest.is_empty() and float(c.nest.hp) < hp0, "nest: a shot did not damage the nest")
				for k in range(12):
					if c.nest.is_empty():
						break
					game.detonate_grenade(np + Vector3.UP * 0.5)
				await physics_frame
			"boss":
				var bz: Dictionary = c.boss
				check(not bz.is_empty() and bz.kind == "boss", "boss: the hunt has no boss")
				for k in range(200):
					if not game.enemies.has(bz):
						break
					game.hit_zombie(bz, 3, Vector3.ZERO, game.zombie_center(bz))
				await frames(3)
		check(c.obj_done, "%s: the objective did not complete" % t)
	game.set_invincible(false)

func check_events() -> void:
	var c = game.campaign
	await start_mission(31, 3, "power")
	var evs: Array = c.layout.events
	check(evs.size() >= 2, "Mission 3 has no event schedule")
	var e: Dictionary = evs[0]
	c.day_t = float(e.t) - 0.05
	await frames(4)
	check(c.fired.has(String(e.kind)), "The %s event did not fire on its schedule" % e.kind)
	# Each event kind runs.
	game.set_invincible(true)
	for k in ["drop", "radio", "siren", "storm", "blackout", "boss"]:
		c.fire_event(k)
		await physics_frame
	check(not c.drop.is_empty() and not c.side.is_empty() and c.storm_t > 0.0 and c.blackout_t > 0.0 and not c.boss.is_empty(), "An event kind did not start")
	check(game.side_line() != "", "An active event has no guidance line")
	var kinds: Array = game.minimap_data().items.map(func(i): return i.k)
	check("event" in kinds and "side" in kinds, "Events are not on the minimap")
	# Reach the drop first.
	game.player.position = (c.drop.pos as Vector3) + Vector3(0.5, 0.04, 0)
	var sc: int = game.scrap
	await frames(3)
	check(c.drop.is_empty() and game.scrap > sc, "Reaching the supply drop did not give its supplies")
	game.set_invincible(false)
	clear_all_robots()

func check_night_and_boss() -> void:
	var c = game.campaign
	await start_mission(5150, 3, "cache")
	check(bool(c.layout.boss_night), "Night 3 is not a boss night")
	game.set_invincible(true)
	clear_all_robots()
	c.start_night()
	check(game.phase == "night" and not c.flow.is_empty(), "The night did not start with a flow field")
	var g2: PackedByteArray = c.grid
	var first: Vector3 = (c.layout.approaches as Array)[0]
	var wp: Vector3 = c.flow_goal(first)
	check(wp.distance_to(Vector3(first.x, 0, first.z)) < 3.5, "The flow field gives no next step from a street end")
	var dirs := {}
	var core: Vector3 = c.site_core()
	c.spawn_cd = 0.0
	for i in range(240):
		c.spawn_cd = minf(c.spawn_cd, 0.0)
		await physics_frame
		for z in game.enemies:
			if z.get("siege", false) and not z.has("seen_dir"):
				var p: Vector3 = (z.body as Node3D).position
				z["seen_dir"] = true
				dirs[int(round(atan2(p.x - core.x, p.z - core.z) / 0.8))] = true
		if c.boss_spawned:
			break
	check(dirs.size() >= 2, "Night robots came from fewer than two directions")
	c.night_left = 0
	await frames(3)
	check(c.boss_spawned and not c.boss.is_empty(), "The boss did not spawn on night 3")
	check(not c.boss_info().is_empty() and game.hud.panel != null, "The boss has no HUD health bar")
	# Weak points take extra damage.
	var bz: Dictionary = c.boss
	bz.speed = 0.0
	bz.charge_cd = 99.0
	bz.stomp_cd = 99.0
	var body: CharacterBody3D = bz.body
	game.select_weapon(game.Weapon.ION)
	body.position = Vector3(float(c.layout.xs[1]), 0.03, float(c.layout.zs[1]) - 10.0)
	game.player.position = body.position + Vector3(0, 0.04, 9.0)
	await frames(3)
	game.camera.look_at(game.zombie_center(bz) + Vector3(0, -0.6, 0))
	var hp0: int = bz.hp
	game.attack_delay = 0.0
	game.magazine = game.full_magazines()
	game.attack(false)
	var body_dmg: int = hp0 - int(bz.hp)
	var weak: Node3D = bz.rig.weak[2]
	game.camera.look_at(weak.global_position)
	hp0 = bz.hp
	game.attack_delay = 0.0
	game.attack(false)
	var weak_dmg: int = hp0 - int(bz.hp)
	check(body_dmg >= 1 and weak_dmg >= body_dmg * 2, "Boss weak points did not take extra damage (body %d, weak %d)" % [body_dmg, weak_dmg])
	# The night ends when every robot is down. The debrief and the next briefing follow.
	clear_all_robots()
	c.boss = {}
	await frames(3)
	check(game.phase == "brief" and c.survived == 1 and not c.debrief.is_empty(), "The night did not end the mission")
	check(c.mission == 4 and not c.next_layout.is_empty(), "No next mission after the debrief")
	game.set_invincible(false)

func check_build() -> void:
	var c = game.campaign
	var b = game.build
	await start_mission(808, 2, "power")
	clear_all_robots()
	game.boards = 4
	game.scrap = 20
	game.batteries = 2
	game.rounds = 120
	var pp: Vector3 = game.player.position
	b.toggle()
	check(b.active, "B did not open build mode")
	b.select(0)
	# Too close, too far, and in a protected zone.
	b.test_place = Vector3(roundf(pp.x), 0, roundf(pp.z))
	b.tick_ghost()
	check(b.ghost_why != "", "A piece on the player was valid")
	b.test_place = Vector3(roundf(pp.x + 20), 0, roundf(pp.z))
	b.tick_ghost()
	check(b.ghost_why == "TOO FAR", "A far piece was valid")
	# Find a clear street spot 3 m from the player.
	var spot := Vector3.INF
	for dx in [3.0, -3.0]:
		for dz in [3.0, -3.0, 0.0]:
			var p := Vector3(roundf(pp.x + dx), 0, roundf(pp.z + dz))
			b.test_place = p
			b.tick_ghost()
			if b.ghost_why == "" and spot == Vector3.INF:
				spot = p
	check(spot != Vector3.INF, "No valid build spot near the player")
	b.test_place = spot
	b.tick_ghost()
	check(b.ghost_ok, "The ghost is not green on a valid spot")
	b.confirm()
	check(game.boards == 2 and b.count("barricade") == 1, "Placing a barricade did not cost 2 boards")
	b.test_place = c.layout.spawn
	game.player.position = (c.layout.spawn as Vector3) + Vector3(2.0, 0.04, 2.0)
	b.tick_ghost()
	check(b.ghost_why == "KEEP THIS PATH CLEAR" or b.ghost_why == "TOO CLOSE", "A piece on the insertion point was valid (%s)" % b.ghost_why)
	b.exit()
	b.test_place = Vector3.INF
	# Turret: it fires at a robot in its cone, and E with cells refills it.
	for pc in b.pieces.values().duplicate():
		b.remove(pc, false)
	await physics_frame
	var tp: Vector3 = Vector3(roundf(c.layout.spawn.x), 0, roundf(c.layout.spawn.z))
	var dir := Vector3.ZERO
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for dcand in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var right: Vector3 = Vector3(-dcand.z, 0, dcand.x)
		var clear := true
		for off in [-2.5, 0.0, 2.5]:
			for hgt in [0.5, 1.1]:
				var a0: Vector3 = tp + right * off + Vector3.UP * hgt
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a0, a0 + dcand * 9.0, 1)).is_empty():
					clear = false
		if clear:
			dir = dcand
			break
	check(dir != Vector3.ZERO, "No open street direction for the build test")
	var yaw := atan2(-dir.x, -dir.z)
	var tur: Dictionary = b.place("turret", tp, yaw)
	await physics_frame
	var bot: Dictionary = game.spawn_zombie("walker", tp + dir * 8.0 + Vector3(0, 0.03, 0), false)
	bot.speed = 0.0
	var hp0: int = bot.hp
	var ammo0: int = tur.ammo
	for i in range(120):
		await physics_frame
		if not game.enemies.has(bot) or int(bot.hp) < hp0:
			break
	check(int(tur.ammo) < ammo0 and (not game.enemies.has(bot) or int(bot.hp) < hp0), "The turret did not fire at a robot in range")
	game.player.position = tp + Vector3(1.3, 0.04, 0)
	var r0: int = game.rounds
	game.interact()
	check(int(tur.ammo) == b.TURRET_AMMO and game.rounds < r0, "E with cells did not refill the turret")
	clear_all_robots()
	b.remove(tur, false)
	# Walls block robots and take damage. Repair restores health.
	game.hp = 999.0
	var walls: Array = []
	var side_v := Vector3(-dir.z, 0, dir.x)
	for k in [-2.0, 0.0, 2.0]:
		walls.append(b.place("metal", tp + dir * 2.0 + side_v * k, yaw))
	game.player.position = tp + Vector3(0, 0.04, 0) - dir * 0.2
	game.player.rotation.y = yaw
	var hunter: Dictionary = game.spawn_zombie("walker", tp + dir * 5.0 + Vector3(0, 0.03, 0), false)
	game.alert_zombie(hunter, game.player.position)
	var damaged := false
	for i in range(420):
		await physics_frame
		for wl in walls:
			if float(wl.hp) < float(wl.max):
				damaged = true
		if damaged:
			break
	check(damaged, "A robot did not attack a wall in its way")
	check(game.flat_distance((hunter.body as Node3D).position, game.player.position) > 1.6, "A robot passed through the wall")
	clear_all_robots()
	var wl0: Dictionary = walls[1]
	wl0.hp = 20.0
	game.scrap = 3
	game.player.position = (wl0.pos as Vector3) + Vector3(0, 0.04, 1.2)
	game.interact()
	check(float(wl0.hp) > 20.0 and game.scrap == 2, "Repair did not restore wall health")
	var kinds: Array = game.minimap_data().items.map(func(i): return i.k)
	check("ally" in kinds, "Buildables are not on the minimap")
	# Invincible mode makes buildables unbreakable.
	game.set_invincible(true)
	var hp_before: float = wl0.hp
	b.damage(wl0, 50.0)
	check(float(wl0.hp) == hp_before, "Invincible mode did not protect a buildable")
	game.set_invincible(false)
	b.clear()

func check_point_blank() -> void:
	clear_all_robots()
	game.select_weapon(game.Weapon.ION)
	game.test_instant_shots = false
	var fwd: Vector3 = -game.camera.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var bot: Dictionary = game.spawn_zombie("walker", game.camera.global_position - Vector3(0, game.camera.global_position.y - 0.03, 0) + fwd * 1.0, false)
	bot.speed = 0.0
	await physics_frame
	game.camera.look_at(game.zombie_center(bot))
	game.attack_delay = 0.0
	game.magazine = game.full_magazines()
	var hp0: int = bot.hp
	game.attack(false)
	check(not game.enemies.has(bot) or int(bot.hp) < hp0, "An Ion shot missed a robot 1 m in front of the camera")
	game.test_instant_shots = true
	clear_all_robots()

func check_ammo_economy() -> void:
	# The Ion Pistol charges itself and never uses shared cells.
	game.select_weapon(game.Weapon.ION)
	game.rounds = 0
	game.magazine = game.full_magazines()
	game.heat = [0.0, 0.0, 0.0, 0.0]
	game.attack_delay = 0.0
	var shots: int = game.shots_fired
	game.attack(false)
	check(game.shots_fired == shots + 1 and game.rounds == 0, "The Ion Pistol did not fire with zero cells")
	game.magazine[0] = 0
	game.tick_reload(0.01)
	check(game.reload_left[0] > 0.0, "The Ion Pistol did not recharge with zero cells")
	game.reload_left = [0.0, 0.0, 0.0, 0.0]
	game.magazine = game.full_magazines()
	# Kill drops: small cell orbs at about 45%, and every 4th kill gives a big drop.
	for d in game.drops:
		d.node.queue_free()
	game.drops.clear()
	game.kills = 0
	var orbs := 0
	var bigs := 0
	for i in range(40):
		var before: int = game.drops.size()
		game.on_zombie_killed(game.player.position + Vector3(30, 0, 0), false, "walker")
		for d in game.drops.slice(before):
			if d.kind == "cells":
				orbs += 1
			elif d.kind in ["ammo", "carpenter"]:
				bigs += 1
		while game.drops.size() > 10:
			game.drops.pop_front().node.queue_free()
	check(bigs == 10 and orbs >= 8 and orbs <= 24, "Kill drops are off: %d small orbs and %d big drops in 40 kills" % [orbs, bigs])
	game.rounds = 0
	game.spawn_drop(game.player.position, "cells", 0)
	await frames(2)
	check(game.rounds == 10 and game.radio == "Cell drop: +10 energy cells.", "A cell orb did not give 10 cells with the right message")

func check_aim_assist() -> void:
	# Touch aim assist: holding Fire turns the view onto a robot 8 degrees off-center and lands a hit.
	game.touch = true
	game.set_difficulty(1)
	for level in [2, 0]:
		clear_all_robots()
		game.assist_level = level
		game.player.rotation.y = 0.0
		game.camera.rotation = Vector3.ZERO
		await physics_frame
		var origin: Vector3 = game.camera.global_position
		var dir := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(8.0))
		var bot: Dictionary = game.spawn_zombie("brute", Vector3(origin.x, 0.03, origin.z) + dir * 8.0, false)
		bot.speed = 0.0
		(bot.body as Node3D).rotation.y = 0.0
		await physics_frame
		game.select_weapon(game.Weapon.ION)
		game.magazine = game.full_magazines()
		game.attack_delay = 0.0
		var hp0: int = bot.hp
		var fire: Rect2 = game.hud.panel.controls()["Fire"]
		game.handle_pointer(fire.get_center(), 7)
		await frames(30)
		game.release_finger(7)
		var to: Vector3 = game.zombie_center(bot) - game.camera.global_position
		var fwd: Vector3 = -game.camera.global_transform.basis.z
		var ang := rad_to_deg(Vector2(fwd.x, fwd.z).angle_to(Vector2(to.x, to.z)))
		if level == 2:
			check(absf(ang) < 2.0 and int(bot.hp) < hp0, "Aim assist did not turn onto the robot and hit it (%.1f deg, hp %d/%d)" % [ang, bot.hp, hp0])
		else:
			check(absf(ang) > 6.0 and int(bot.hp) == hp0, "Aim assist off still turned the view or hit (%.1f deg)" % ang)
	game.assist_level = 2
	clear_all_robots()

func check_death_end() -> void:
	var c = game.campaign
	await start_mission(66, 1, "radio")
	c.survived = 2
	game.hp = 0.0
	await frames(2)
	check(game.phase == "lost", "The run did not end on death")
	var ed: Dictionary = game.end_data()
	check(int(ed.missions) == 2 and ed.has("score") and String(ed.difficulty) == "Normal", "The end screen data does not list missions survived")

func check_channel() -> void:
	# Drainage channels: the player starts in one, holds forward for 2 s, and ends on road level outside it.
	var w = game.world
	var d: Dictionary = {}
	for idx in game.chunks:
		for dd in game.chunks[idx].ditches:
			d = dd
	if d.is_empty():
		game.player.position = w.road_point(-60.0, 0.0, 0.04)
		game.stream_chunks()
		for idx in game.chunks:
			for dd in game.chunks[idx].ditches:
				d = dd
	check(not d.is_empty(), "No drainage channel streamed in")
	if d.is_empty():
		return
	var cross: Array = d.crossings
	var x := (float(d.x0) + float(d.x1)) * 0.5 + 4.0
	for cx in cross:
		if absf(x - float(cx)) < 1.6:
			x += 3.0
	game.player.position = Vector3(x, -0.4, float(d.z))
	game.player.rotation.y = 0.0
	game.player.velocity = Vector3.ZERO
	await frames(10)
	check(game.player.position.y < -0.3, "The player did not start inside the channel")
	check(game.player_in_channel(), "The channel test is not in a channel")
	game.stick = Vector2(0, -1)
	await frames(120)
	game.stick = Vector2.ZERO
	await frames(5)
	check(game.player.position.y > -0.05 and absf(game.player.position.z - float(d.z)) > float(d.half), "The player could not walk out of the channel (y %.2f)" % game.player.position.y)
	# Safety net: a fall below the world returns the player to safe ground.
	game.player.position = Vector3(x, -3.0, float(d.z))
	await frames(2)
	check(game.player.position.y > -0.5, "A fall below the world did not return the player")

func check_endless_fixes() -> void:
	# Robots never spawn behind the player, and robots far behind give up.
	var pz: float = game.player.position.z
	for i in range(40):
		var p: Vector3 = game.endless_spawn_point(i % 2 == 0)
		check(p.z < pz - 8.0, "A robot spawn point was behind the player (%.1f vs %.1f)" % [p.z, pz])
	clear_all_robots()
	game.spawn_in = 99.0
	game.spike_cd = 99.0
	var w = game.world
	var behind: Dictionary = game.spawn_zombie("walker", w.road_point(pz + 20.0, 6.5, 0.03), false)
	behind.speed = 0.0
	game.alert_zombie(behind, game.player.position)
	game.beam.visible = false
	game.crouch_toggle = true
	game.player.rotation.y = 0.0
	var gave_up := false
	for i in range(260):
		behind.sees = false
		behind.sense_t = 1.0
		await physics_frame
		if not behind.aggro:
			gave_up = true
			break
	check(gave_up, "A robot 20 m behind with no line of sight did not give up")
	game.crouch_toggle = false
	var far: Dictionary = game.spawn_zombie("walker", w.road_point(pz + 28.0, 0.0, 0.03), false)
	await frames(2)
	check(not game.enemies.has(far), "A robot 28 m behind was not removed")
	# Wave 1 strength: walkers take 2 Ion hits, brutes 4. Hits do 25% less damage.
	var wk: Dictionary = game.spawn_zombie("walker", w.road_point(pz - 30.0, 0.0, 0.03), false, game.endless_extra_hp())
	var br: Dictionary = game.spawn_zombie("brute", w.road_point(pz - 32.0, 0.0, 0.03), false, game.endless_extra_hp())
	check(int(wk.max_hp) == 2 and int(br.max_hp) == 4, "Wave 1 robot health is off (%d, %d)" % [wk.max_hp, br.max_hp])
	game.endless_wave = 1
	check(is_equal_approx(game.robot_damage(wk), 7.5), "Endless robot damage is not 25% lower")
	game.endless_wave = 13
	check(game.endless_extra_hp() == 3, "Endless bonus health is not capped at 3")
	game.endless_wave = 1
	clear_all_robots()

func run() -> void:
	var t0 := Time.get_ticks_msec()
	seed(42)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game = current_scene
	prep()
	check_layouts()
	print("Layouts passed (%d s)" % ((Time.get_ticks_msec() - t0) / 1000))
	await check_mission_start()
	check_touch_look()
	await check_weapons()
	await check_point_blank()
	await check_ammo_economy()
	print("Mission start, weapons and ammo passed (%d s)" % ((Time.get_ticks_msec() - t0) / 1000))
	await check_templates()
	print("Templates passed (%d s)" % ((Time.get_ticks_msec() - t0) / 1000))
	await check_events()
	await check_build()
	print("Events and build passed (%d s)" % ((Time.get_ticks_msec() - t0) / 1000))
	await check_night_and_boss()
	await check_death_end()
	print("Night, boss and death passed (%d s)" % ((Time.get_ticks_msec() - t0) / 1000))
	reload_current_scene()
	await scene_changed
	game = current_scene
	prep()
	game.menu_action()
	game.campaign.next_layout = Missions.generate(4242, 1, "power")
	game.menu_action()
	await physics_frame
	await check_movement_and_reload()
	await check_desktop_look()
	check_grenade_and_choices()
	await check_powers()
	await check_fire_modes()
	await check_targeting()
	check_difficulty()
	check_invincible()
	check_title_layout()
	await check_pulse()
	await check_aim_assist()
	print("Weapons, powers, difficulty, title and aim assist passed (%d s)" % ((Time.get_ticks_msec() - t0) / 1000))
	reload_current_scene()
	await scene_changed
	game = current_scene
	prep()
	await check_endless()
	print("Campaign: seeded districts, mission templates, escort, events, night defense, boss weak points, build mode, turrets, walls, repair, Ion self-charge, kill drops, point-blank hits, touch aim assist, energy weapons, fire modes, power-ups, difficulty, invincible, minimap, touch and desktop look, Endless readability, outrun, channels and dawn")
	print("Test time: %d s" % ((Time.get_ticks_msec() - t0) / 1000))
	quit(1 if failed else 0)


func check_endless() -> void:
	game.start_endless(77)
	await physics_frame
	check(game.mode == "endless" and game.phase == "endless" and game.chunks.size() >= 3, "Endless mode did not stream initial chunks")
	check(game.unlocked_weapons[0] and not game.unlocked_weapons[1], "Endless mode did not restrict starting weapon")
	# Dark but readable: thinner fog with a lifted color, an ambient lift, and a wide soft beam.
	await physics_frame
	check(game.world.sky.fog_density >= 0.03 and game.world.sky.fog_density <= 0.05, "Endless fog is not in the readable range (%.3f)" % game.world.sky.fog_density)
	check(game.world.sky.fog_light_color.v > 0.15, "Endless fog is too dark or black (%.2f)" % game.world.sky.fog_light_color.v)
	check(game.world.sky.ambient_light_energy >= 0.45 and game.aura.light_energy >= 0.5, "Endless night has no ambient lift")
	check(game.beam.spot_angle >= 55.0 and game.beam.light_energy <= 1.3 and game.beam.spot_angle_attenuation >= 1.0, "The flashlight is a narrow, hard beam")
	var w = game.world
	var xs: Array[float] = []
	for z in [-40.0, -70.0, -100.0, -130.0, -160.0]:
		xs.append(w.road_x(z))
	check(xs.max() - xs.min() > 1.0 and absf(w.road_x(8.0)) < 0.01, "Endless road does not curve, or the start is not straight")
	var boundary: float = -game.World.CHUNK_LEN * 1.5
	check(absf(w.road_x(boundary - 0.01) - w.road_x(boundary + 0.01)) < 0.02, "Road curve jumps at a chunk boundary")
	check(absf(float(game.chunks[0].edge_north) - float(game.chunks[1].edge_south)) < 0.001
		and absf(float(game.chunks[1].edge_north) - float(game.chunks[2].edge_south)) < 0.001, "Chunk road edges do not meet")
	var ditch_count := 0
	var cover_count := 0
	for idx in game.chunks:
		ditch_count += game.chunks[idx].ditches.size()
		cover_count += game.chunks[idx].cover.size()
		for d in game.chunks[idx].ditches:
			check((d.crossings as Array).size() >= 2, "A drainage channel has no crossings")
	check(cover_count >= 2, "Endless chunks have no cover")
	await check_channel()
	await check_endless_fixes()
	var crouch: Rect2 = game.hud.panel.controls()["Crouch"]
	game.handle_pointer(crouch.get_center(), 0)
	for i in range(30):
		await physics_frame
	check(game.crouched and game.camera.position.y < 1.2, "Crouch did not lower the camera")
	game.handle_pointer(crouch.get_center(), 0)
	for i in range(30):
		await physics_frame
	check(not game.crouched and game.camera.position.y > 1.4, "Standing up did not raise the camera")
	# Night vision changes the view and restores it when it expires.
	var env: Environment = w.sky
	var sat: float = env.adjustment_saturation
	var amb: Color = env.ambient_light_color
	var fog_col: Color = env.fog_light_color
	game.grant_power("nightvision")
	await physics_frame
	await physics_frame
	check(env.adjustment_saturation < sat - 0.1 and env.ambient_light_color != amb and env.fog_density < 0.03, "Night vision did not change the environment")
	game.powers["nightvision"] = 0.02
	for i in range(4):
		await physics_frame
	check(not game.has_power("nightvision") and is_equal_approx(env.adjustment_saturation, sat) and env.ambient_light_color == amb
		and env.fog_light_color == fog_col and env.fog_density > 0.03, "Night vision did not restore the environment")
	# Rain is a shader effect. It hides while the game is paused.
	check(w.rain.visible and w.rain_layers.size() == 2 and w.rain_layers[0].material_override is ShaderMaterial, "Endless rain is not the shader effect")
	game.pause_game()
	check(not w.rain.visible and not game.fx.is_processing(), "Rain or effects kept running while paused")
	game.menu_action()
	check(w.rain.visible and game.fx.is_processing(), "Rain or effects did not resume")
	# Graphics quality levels.
	game.quality = 0
	game.apply_quality()
	check(is_equal_approx(game.get_viewport().scaling_3d_scale, 0.75) and not w.sky.glow_enabled and not w.sun.shadow_enabled
		and not w.rain_layers[1].visible and game.fx.density < 0.5, "Low graphics quality did not reduce the load")
	game.quality = 2
	game.apply_quality()
	check(is_equal_approx(game.get_viewport().scaling_3d_scale, 1.0) and w.sky.glow_enabled and w.rain_layers[1].visible, "High graphics quality did not restore the view")
	# Speed cap: outside a lunge, no robot outruns a walking player, even at a high wave with frenzy and bursts.
	for z in game.enemies.duplicate():
		z.body.queue_free()
		game.enemies.erase(z)
	game.spawn_in = 99.0
	game.hp = 999.0
	var pp: Vector3 = game.player.position
	var st: Dictionary = game.spawn_zombie("stalker", w.road_point(pp.z - 16.0, 0.0, 0.03), false, 0, 5.0)
	check(float(st.speed) <= 3.3 + 0.5 + 0.8 + 0.2 + 0.001, "Stalker speed bonuses are not capped (%.2f)" % float(st.speed))
	game.player.rotation.y = PI
	game.alert_zombie(st, pp)
	st.frenzy_t = 30.0
	st.burst_cd = 0.0
	var top := 0.0
	var saw_tele := false
	for i in range(150):
		await physics_frame
		if float(st.tele_t) > 0.0:
			saw_tele = true
		if float(st.lunge_t) <= 0.0:
			top = maxf(top, float(st.last_speed))
	check(top > 2.0 and top < 5.0, "A chasing robot broke the 5 m/s cap (%.2f)" % top)
	check(saw_tele, "A burst started without its telegraph")
	game.player.rotation.y = 0.0
	st.body.queue_free()
	game.enemies.erase(st)
	# Stealth: a wall blocks line of sight, then a gunshot gives the player away.
	for z in game.enemies.duplicate():
		z.body.queue_free()
		game.enemies.erase(z)
	game.spawn_in = 99.0
	var p: Vector3 = game.player.position
	var wall := StaticBody3D.new()
	var hitbox := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 4, 0.5)
	hitbox.shape = box
	wall.add_child(hitbox)
	game.add_child(wall)
	wall.position = Vector3(p.x, 2.0, p.z - 3.5)
	var hidden: Dictionary = game.spawn_zombie("walker", Vector3(p.x, 0.03, p.z - 7.0), false)
	for i in range(20):
		await physics_frame
	check(hidden.state == "idle" and not hidden.aggro, "Zombie noticed the player through a wall")
	game.select_weapon(game.Weapon.ION)
	game.attack_delay = 0
	game.attack(false)
	check(hidden.aggro and hidden.state != "idle", "Gunfire did not alert a nearby zombie")
	wall.queue_free()
	for z in game.enemies.duplicate():
		z.body.queue_free()
		game.enemies.erase(z)
	game.spawn_in = 2.0
	var initial_chunks: int = game.next_chunk
	var d_start: int = game.endless_distance
	game.hp = 999.0
	for _i in range(700):
		game.stamina = 100.0
		var ahead: float = game.player.position.z - 4.0
		var off: Vector3 = Vector3(w.road_x(ahead), 0, ahead) - game.player.position
		var local: Vector3 = game.player.basis.inverse() * Vector3(off.x, 0, off.z)
		game.stick = Vector2(local.x, local.z).normalized()
		await physics_frame
		for pk in game.endless_pickups.duplicate():
			if pk.kind == "arc":
				game.player.position = Vector3(pk.node.position.x, 0.04, pk.node.position.z)
				await physics_frame
				break
	game.stick = Vector2.ZERO
	check(game.endless_distance >= d_start + 25 and game.endless_wave >= 2, "Endless distance or wave did not advance (%d m from %d)" % [game.endless_distance, d_start])
	check(game.next_chunk > initial_chunks, "Endless mode did not stream new chunks forward")
	check(game.unlocked_weapons[game.Weapon.ARC], "Endless mode did not unlock Arc Blaster pickup")
	await check_dawn()

func night_robots() -> int:
	return game.enemies.filter(func(z): return not z.lurker).size()

func check_dawn() -> void:
	# After the third wave the run enters dawn: no new spawns, thin fog and a safe house ahead.
	var w = game.world
	clear_robots()
	game.hp = 999.0
	game.endless_wave = 3
	game.dawn_after = 0
	var night_fog: float = w.sky.fog_density
	var z: float = 8.0 - (105.0 + float(game.dawn_meters) + 1.0)
	game.player.position = w.road_point(z, 0.0, 0.04)
	await physics_frame
	await physics_frame
	check(game.dawn_left > 0.0 and game.endless_wave == 3, "The run did not enter dawn after the third wave")
	var start_count := night_robots()
	var spawned := false
	for i in range(150):
		if i == 30:
			game.player.position = w.road_point(game.player.position.z - 30.0, 0.0, 0.04)
		await physics_frame
		if night_robots() > start_count:
			spawned = true
	check(not spawned, "Robots spawned during dawn")
	check(w.sky.fog_density < night_fog * 0.85, "The fog did not thin at dawn (%.3f vs %.3f)" % [w.sky.fog_density, night_fog])
	var safe := false
	for idx in game.chunks:
		if game.chunks[idx].piece == "safehouse":
			safe = true
	check(safe and game.stations.any(func(st): return st.get("safe", false)), "No safe house generated during dawn")
	game.dawn_left = 0.02
	await physics_frame
	await physics_frame
	check(game.dawn_left == 0.0 and game.endless_wave == 4, "The next wave did not start when dawn ended")
	var before := night_robots()
	for i in range(240):
		await physics_frame
		if night_robots() > before:
			break
	check(night_robots() > before, "No robots spawned after dawn ended")