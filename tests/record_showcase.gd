extends SceneTree

# Cinematic showcase recording: one continuous 60 s take of Endless Run on a phone layout.
# Every weapon gets its own staged encounter, and every robot type appears, ending with a boss.
# Run: godot --path . --rendering-driver opengl3 --write-movie <file>.avi --fixed-fps 30 --resolution 844x390 --script res://tests/record_showcase.gd
# Headless dry run for tuning: godot --headless --path . --fixed-fps 30 --script res://tests/record_showcase.gd
# Limits: health is clamped at 40 or above, and the endless director and roadside lurkers are replaced by staged robots.
const FPS := 30
const LEAD_FRAMES := 30
const RUN_SECONDS := 62.0
const MAX_TURN := PI
const HP_FLOOR := 40.0
const ION := 0
const ARC := 1
const PULSE := 2
const RAIL := 3

var game
var W
var t := 0.0
var dt := 1.0 / FPS
var done := {}
var groups := {}
var drum: Dictionary = {}
var nv_pad := Vector3.INF
var nv_taken := false
var mode := "travel"
var mode_t := 0.0
var target: Dictionary = {}
var yaw_vel := 0.0
var pitch_vel := 0.0
var ff_yaw := 0.0
var ff_pitch := 0.0
var prev_yaw_goal := INF
var prev_pitch_goal := 0.0
var pressed := false
var pulse_latched := false
var burst_left := 0
var burst_rest := 0.0
var repulsed := false
var grenade_thrown := false
var grenade_check := -1.0
var grenade_group := []
var pierce_fired := false
var boss: Dictionary = {}
var boss_dead_t := -1.0
var lane := 0.0
var stuck_pos := Vector3.ZERO
var stuck_t := 0.0
var unstick_t := 0.0
var unstick_dir := 1.0
var hits := 0
var crits := 0
var last_hit_mark := 0.0
var last_crit_mark := 0.0
var shots_at_start := 0
var grenade_table: Array = []
var last_yaw := INF
var last_dyaw := 0.0
var max_turn := 0.0
var reversals := 0

func _initialize() -> void:
	run.call_deferred()

func log_event(msg: String) -> void:
	print("[%5.2f] %s" % [t, msg])

func run() -> void:
	seed(9137)
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game = current_scene
	W = game.world
	game.touch = true
	game.quality = 2
	game.apply_quality()
	game.difficulty = 1
	game.invincible = false
	game.assist_level = 2
	game.power_spawns = false
	game.power_drop_chance = 0.0
	for i in range(LEAD_FRAMES):
		await process_frame
	game.start_endless(9137)
	# The game pauses when its window loses focus. A recording must not, so it resumes before each physics step.
	physics_frame.connect(keep_running)
	# All four weapons, plenty of cells and grenades, and no director spawns: every robot is staged.
	game.unlocked_weapons = [true, true, true, true]
	game.rounds = 200
	game.magazine = game.full_magazines()
	game.grenades = 3
	game.kits = 2
	game.spawn_in = 999.0
	game.spike_cd = 999.0
	game.zrng.seed = 4711
	shots_at_start = game.shots_fired
	stuck_pos = game.player.position
	build_grenade_table()
	var frames := int(RUN_SECONDS * FPS)
	for i in range(frames):
		t = i * dt
		keep_running()
		housekeeping()
		script_events()
		var goal := choose_goal()
		apply_aim(goal)
		handle_fire(goal)
		handle_move(goal)
		track_hits()
		if i % FPS == 0:
			status()
		await process_frame
	log_event("END shots=%d hits=%d crits=%d kills=%d hp=%.0f dist=%d max_turn=%.0f deg/s reversals=%d" % [game.shots_fired - shots_at_start, hits, crits, game.kills, game.hp, game.endless_distance, rad_to_deg(max_turn), reversals])
	quit(0)

# ---------------------------------------------------------------- Housekeeping

var resumes := 0

func keep_running() -> void:
	if game != null and game.paused:
		game.paused = false
		game.set_fx_paused(false)
		resumes += 1
		log_event("window focus lost: resumed")


func housekeeping() -> void:
	game.spawn_in = 999.0
	game.spike_cd = 999.0
	game.dawn_after = game.endless_wave
	game.rounds = maxi(game.rounds, 120)
	game.hp = maxf(game.hp, HP_FLOOR)
	# Roadside lurkers and weapon pickups from the generator stay out of the take.
	for z in game.enemies.duplicate():
		if not z.has("staged"):
			(z.body as Node3D).queue_free()
			game.enemies.erase(z)
	var kept: Array[Dictionary] = []
	for pk in game.endless_pickups:
		if String(pk.kind) in ["arc", "pulse", "rail", "ammo"]:
			if is_instance_valid(pk.node):
				pk.node.queue_free()
		else:
			kept.append(pk)
	game.endless_pickups = kept
	var keep_drops: Array[Dictionary] = []
	for d in game.drops:
		if String(d.kind) in ["cells", "ammo"]:
			if is_instance_valid(d.node):
				d.node.queue_free()
		else:
			keep_drops.append(d)
	game.drops = keep_drops

func alive(z: Dictionary) -> bool:
	return not z.is_empty() and is_instance_valid(z.body) and (z.body as CharacterBody3D).collision_layer != 0 and int(z.hp) > 0

func staged_alive() -> Array:
	var out := []
	for key in groups:
		for z in groups[key]:
			if alive(z):
				out.append(z)
	return out

func group_alive(key: String) -> Array:
	var out := []
	for z in groups.get(key, []):
		if alive(z):
			out.append(z)
	return out

func in_group(z: Dictionary, key: String) -> bool:
	for g in groups.get(key, []):
		if is_same(g, z):
			return true
	return false

func once(key: String, at: float) -> bool:
	if done.has(key) or t < at:
		return false
	done[key] = true
	return true

# ---------------------------------------------------------------- Road helpers

func road_fwd(z: float) -> Vector3:
	return (W.road_point(z - 1.0, 0.0) - W.road_point(z, 0.0)).normalized()

func road_u(p: Vector3) -> float:
	var f := road_fwd(p.z)
	var right := f.cross(Vector3.UP)
	return (p - W.road_point(p.z, 0.0)).dot(right)

func ahead_point(ahead: float, u: float) -> Vector3:
	# A spawn point on the road ahead. It walks inward until the spot is free of cover.
	var pz: float = game.player.position.z - ahead
	for k in range(6):
		var uu := u * (1.0 - k * 0.2) + (0.6 * k if k % 2 == 1 else 0.0)
		var p: Vector3 = W.road_point(pz, uu, 0.03)
		if game.point_clear(p):
			return p
	return W.road_point(pz, 0.0, 0.03)

func stage(key: String, kind: String, ahead: float, u: float, extra_hp := 0, alert := true) -> Dictionary:
	var p := ahead_point(ahead, u)
	var z: Dictionary = game.spawn_zombie(kind, p, false, extra_hp, 0.0)
	z["staged"] = true
	var to: Vector3 = game.player.position - p
	(z.body as Node3D).rotation.y = atan2(to.x, to.z)
	if alert:
		game.alert_zombie(z, game.player.position)
		z.hunter = true
	if not groups.has(key):
		groups[key] = []
	groups[key].append(z)
	log_event("spawn %s %s at %.1f m (u %.1f)" % [key, kind, game.flat_distance(p, game.player.position), u])
	return z

func stage_pair(key: String, near: float, far: float) -> void:
	# Two walkers on one line from the player, so a single rail bolt can pierce both.
	var pp: Vector3 = game.player.position
	for u in [0.0, 1.0, -1.0, 2.0, -2.0]:
		var aim_at: Vector3 = W.road_point(pp.z - far, u, 0.03)
		var dir := Vector3(aim_at.x - pp.x, 0, aim_at.z - pp.z).normalized()
		var a := Vector3(pp.x, 0.03, pp.z) + dir * near
		var b := Vector3(pp.x, 0.03, pp.z) + dir * far
		if game.point_clear(a) and game.point_clear(b):
			for p in [a, b]:
				var z: Dictionary = game.spawn_zombie("walker", p, false, 0, 0.0)
				z["staged"] = true
				(z.body as Node3D).rotation.y = atan2(-dir.x, -dir.z)
				game.alert_zombie(z, pp)
				z.hunter = true
				if not groups.has(key):
					groups[key] = []
				groups[key].append(z)
				log_event("spawn %s walker at %.1f m (pair)" % [key, game.flat_distance(p, pp)])
			return
	stage(key, "walker", near, 0.0)
	stage(key, "walker", far, 0.0)

# ---------------------------------------------------------------- Timeline

func switch_to(w: int) -> void:
	if game.weapon != w:
		game.select_weapon(w)
		pressed = false
		game.test_trigger = false
		log_event("switch -> %s" % game.WEAPON_NAMES[w])

func script_events() -> void:
	# Ion Pistol: walkers, a power-cell drum, quick headshot crits.
	if once("a1", 0.4):
		stage("a1", "walker", 15.0, -1.6)
		stage("a1", "walker", 17.5, 1.8)
	if once("a2", 5.0):
		var dp: Vector3 = W.road_point(game.player.position.z - 13.0, 1.2, 0.0)
		var node := Node3D.new()
		node.position = dp
		game.add_child(node)
		W.power_cell(node)
		drum = {"node": node, "position": dp, "exploded": false, "chunk": -1}
		game.drums.append(drum)
		stage("a2", "walker", 17.5, 0.6)
		stage("a2", "walker", 18.5, 2.2)
		stage("a2", "walker", 19.5, 1.0)
		mode = "drum"
		mode_t = t
		log_event("drum placed")
	if once("a3", 8.9):
		stage("a3", "walker", 15.5, -1.2)
		stage("a3", "walker", 18.0, 1.4)
	if not done.has("jump") and t >= 7.6 and (target.is_empty() or not alive(target)) and mode == "travel":
		done["jump"] = true
		game.jump_requested = true
		log_event("jump")
	# Arc Blaster: point blank on a crawler, then a close group and the Repulse Pulse.
	if once("arc", 14.0):
		switch_to(ARC)
	if once("b1", 14.3):
		stage("b1", "crawler", 14.0, 0.0)
		stage("b1", "walker", 16.0, -1.6)
	if once("b2", 18.6):
		stage("b2", "walker", 12.5, -1.0)
		stage("b2", "crawler", 13.5, 0.8)
		stage("b2", "walker", 14.0, 1.8)
		stage("b2", "walker", 15.0, -0.2)
		repulsed = false
	if once("nvpad", 24.6):
		nv_pad = W.road_point(game.player.position.z - 8.0, 0.0, 0.0)
		game.spawn_power_pickup(nv_pad, "nightvision")
		log_event("night vision pad placed")
	# Pulse Carbine: full auto on a screamer and stalkers, then a grenade on a cluster.
	if once("pulse", 27.4):
		switch_to(PULSE)
	if once("c1", 27.6):
		stage("c1", "screamer", 14.5, 1.0)
		stage("c1", "stalker", 16.5, -2.0)
	if once("c2", 31.4):
		stage("c2", "walker", 18.0, -0.8)
		stage("c2", "walker", 18.8, 0.6)
		stage("c2", "stalker", 19.6, -0.1)
		stage("c2", "walker", 20.2, 1.3)
		grenade_group = groups["c2"]
		mode = "grenade"
		mode_t = t
	if once("c3", 35.6):
		stage("c3", "stalker", 14.5, 1.6)
		stage("c3", "screamer", 16.0, -1.4)
		stage("c3", "walker", 17.0, 0.4)
	if once("c4", 38.8):
		stage("c4", "stalker", 14.5, -1.2)
		stage("c4", "walker", 16.0, 1.5)
	# Rail Rifle: scoped pierce through two robots, a brute crit, then the boss.
	if once("rail", 42.4):
		switch_to(RAIL)
	if once("scope", 42.9):
		if not game.scoped:
			game.toggle_scope()
		log_event("scope on")
	if once("d1", 42.6):
		stage_pair("d1", 15.0, 18.0)
		mode = "pierce"
		mode_t = t
	if once("d1b", 45.4):
		stage("d1b", "stalker", 16.0, 1.4)
	if once("d2", 47.4):
		stage("d2", "brute", 17.0, -0.8)
	if once("d2b", 49.8):
		stage("d2b", "brute", 16.5, 1.2)
	if once("d3", 52.8):
		if int(game.magazine[RAIL]) < 2 and float(game.reload_left[RAIL]) <= 0.0:
			game.tactical_recharge()
		boss = stage("d3", "boss", 22.0, 0.0, 0)
	if not boss.is_empty() and boss_dead_t < 0.0 and not alive(boss) and done.has("d3"):
		boss_dead_t = t
		log_event("BOSS DOWN")
	if boss_dead_t > 0.0 and t > boss_dead_t + 0.9 and game.scoped:
		game.toggle_scope()
		log_event("scope off, push into the fog")
	if nv_pad != Vector3.INF and not nv_taken and game.has_power("nightvision"):
		nv_taken = true
		game.powers["nightvision"] = 8.0
		log_event("night vision on")

# ---------------------------------------------------------------- Targeting

func head_aim() -> bool:
	return game.weapon == ION or game.weapon == RAIL

func max_reach() -> float:
	return [34.0, 16.0, 40.0, 60.0][game.weapon]

func aim_point(z: Dictionary) -> Vector3:
	var origin: Vector3 = game.camera.global_position
	var p: Vector3 = game.zombie_head(z) if head_aim() else game.zombie_center(z)
	if z.kind == "boss" and game.weapon == RAIL:
		p = game.zombie_head(z)
	var w: int = game.weapon
	var d := origin.distance_to(p)
	var tf := d / float(game.BOLT_SPEED[w])
	var v := (z.body as CharacterBody3D).velocity
	v.y = 0.0
	p += v * tf
	p.y += 0.5 * float(game.BOLT_GRAVITY[w]) * tf * tf
	return p

func los(p: Vector3) -> bool:
	var origin: Vector3 = game.camera.global_position
	var q := PhysicsRayQueryParameters3D.create(origin, p, 1)
	return game.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func in_list(z: Dictionary, list: Array) -> bool:
	for g in list:
		if is_same(g, z):
			return true
	return false

func candidate_ok(z: Dictionary) -> bool:
	if not alive(z) or z.dormant:
		return false
	if mode == "grenade" and not grenade_thrown and in_list(z, grenade_group):
		return false
	if mode == "pierce" and not pierce_fired and in_group(z, "d1"):
		return false
	var pp: Vector3 = game.player.position
	var bp: Vector3 = (z.body as Node3D).position
	var d: float = game.flat_distance(pp, bp)
	if d > max_reach():
		return false
	var to := bp - pp
	to.y = 0.0
	if d > 1.5 and road_fwd(pp.z).angle_to(to.normalized()) > deg_to_rad(80.0):
		return false
	return true

func pick_target() -> Dictionary:
	if candidate_ok(target) and los(aim_point(target)):
		# Stay on the current robot, unless another one is right on top of the player.
		var dcur: float = game.flat_distance(game.player.position, (target.body as Node3D).position)
		for z in staged_alive():
			if not is_same(z, target) and candidate_ok(z) and game.flat_distance(game.player.position, (z.body as Node3D).position) < minf(3.0, dcur - 2.0):
				return z
		return target
	var best := INF
	var pick: Dictionary = {}
	var fwd: Vector3 = -game.camera.global_transform.basis.z
	for z in staged_alive():
		if not candidate_ok(z):
			continue
		var p := aim_point(z)
		if not los(p):
			continue
		var to: Vector3 = p - game.camera.global_position
		var score: float = to.length() + rad_to_deg(fwd.angle_to(to.normalized())) * 0.12
		if z.kind == "boss":
			score -= 6.0
		if score < best:
			best = score
			pick = z
	return pick

func drum_ready() -> bool:
	if drum.is_empty() or drum.exploded:
		return false
	var dp: Vector3 = drum.position
	var near := 0
	var passed := false
	var dd: float = game.flat_distance(dp, game.player.position)
	for z in group_alive("a2"):
		var bp: Vector3 = (z.body as Node3D).position
		if game.flat_distance(bp, dp) < 3.4:
			near += 1
		if game.flat_distance(bp, game.player.position) < dd - 0.5:
			passed = true
	return near >= 2 or (passed and near >= 1) or t - mode_t > 6.5

func choose_goal() -> Dictionary:
	# The aim goal: a point to look at, the robot it belongs to, and how precisely to aim before firing.
	var pp: Vector3 = game.player.position
	if mode == "drum":
		if drum.exploded or t - mode_t > 8.0:
			mode = "travel"
			log_event("drum detonated" if drum.exploded else "drum mode timed out")
		else:
			var dc: Vector3 = drum.position + Vector3(0, 0.48, 0)
			var d0: float = game.camera.global_position.distance_to(dc)
			# Any robot closer than 5 m gets shot first.
			for z in group_alive("a2"):
				if game.flat_distance(pp, (z.body as Node3D).position) < 5.0:
					target = z
					return {"point": aim_point(z), "z": z, "gate": gate_for(z), "fire": true}
			return {"point": dc, "z": {}, "gate": deg_to_rad(0.9), "fire": drum_ready() and los(dc) and d0 > 6.0, "drum": true}
	if mode == "grenade":
		var live := []
		for z in grenade_group:
			if alive(z):
				live.append(z)
		var others := false
		for z in staged_alive():
			if not in_list(z, grenade_group) and candidate_ok(z):
				others = true
		if grenade_thrown or live.size() < 2 or t - mode_t > 8.0:
			mode = "travel"
		elif not others:
			var c := Vector3.ZERO
			for z in live:
				c += (z.body as Node3D).position
			c /= live.size()
			var dist: float = game.flat_distance(c, pp)
			var pred := dist - 3.0 * 1.05
			var pitch := pitch_for_throw(pred)
			var cam: Vector3 = game.camera.global_position
			var flat := Vector3(c.x - cam.x, 0, c.z - cam.z).normalized()
			var look := cam + (flat * cos(pitch) + Vector3.UP * sin(pitch)) * 10.0
			var spread := 0.0
			for z in live:
				spread = maxf(spread, (z.body as Node3D).position.distance_to(c))
			var ready := pred <= 11.0 and pred > 6.0 and (spread < 3.5 or t - mode_t > 5.5)
			return {"point": look, "z": {}, "gate": deg_to_rad(3.0), "fire": false, "throw": ready, "center": c}
	if mode == "pierce":
		var pair := group_alive("d1")
		var intruder := false
		for z in staged_alive():
			if not in_group(z, "d1") and game.flat_distance(pp, (z.body as Node3D).position) < 10.0:
				intruder = true
		if pierce_fired or pair.size() < 2 or t - mode_t > 6.0:
			mode = "travel"
		elif not intruder:
			var cam: Vector3 = game.camera.global_position
			pair.sort_custom(func(a, b): return cam.distance_to(game.zombie_center(a)) < cam.distance_to(game.zombie_center(b)))
			var near_c: Vector3 = game.zombie_center(pair[0])
			var far_p: Vector3 = game.zombie_center(pair[1])
			var dirv := (far_p - cam).normalized()
			var off := (near_c - cam) - dirv * (near_c - cam).dot(dirv)
			var lined := off.length() < 0.2 and los(far_p)
			target = pair[1]
			return {"point": far_p, "z": pair[1], "gate": deg_to_rad(0.5), "fire": lined and game.scoped and done.has("scope") and t > 43.4, "pierce": true}
	target = pick_target()
	if not target.is_empty():
		return {"point": aim_point(target), "z": target, "gate": gate_for(target), "fire": true}
	# No robot: look down the road ahead, slightly low, like a player scanning the fog.
	var ahead: Vector3 = W.road_point(pp.z - 14.0, clampf(lane * 0.5, -1.0, 1.0), 1.25)
	return {"point": ahead, "z": {}, "gate": 0.0, "fire": false}

func gate_for(z: Dictionary) -> float:
	var cam: Vector3 = game.camera.global_position
	var d := maxf(1.0, cam.distance_to(game.zombie_center(z)))
	var size: float = z.size
	var r: float = 0.15 * size if head_aim() else float([0.32, 0.54, 0.24, 0.30][game.weapon]) * size
	if game.weapon == ARC:
		return deg_to_rad(3.0)
	return clampf(atan(0.6 * r / d), deg_to_rad(0.25), deg_to_rad(1.5))

# ---------------------------------------------------------------- Smooth aim

func smooth_damp(cur: float, goal: float, vel: float, st: float) -> Vector2:
	# Critically damped spring with a speed cap. Returns (new value, new velocity).
	var omega := 2.0 / st
	var x := omega * dt
	var e := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change := clampf(cur - goal, -MAX_TURN * st, MAX_TURN * st)
	var g2 := cur - change
	var temp := (vel + omega * change) * dt
	var nv := (vel - omega * temp) * e
	var out := g2 + (change + temp) * e
	if (goal - cur > 0.0) == (out > goal):
		out = goal
		nv = 0.0
	return Vector2(out, nv)

func apply_aim(goal: Dictionary) -> void:
	var cam: Vector3 = game.camera.global_position
	var to: Vector3 = (goal.point as Vector3) - cam
	var yaw_goal := atan2(-to.x, -to.z)
	var pitch_goal := atan2(to.y, Vector2(to.x, to.z).length())
	# Aim the settled view: the recoil spring returns its own offset, so the driver does not fight it.
	var rp0: Vector2 = game.recoil_pos
	# Smoothness stats on the real view: the largest turn per frame, and sharp direction reversals.
	var yaw_now: float = game.player.rotation.y
	if last_yaw != INF:
		var dy := wrapf(yaw_now - last_yaw, -PI, PI)
		max_turn = maxf(max_turn, absf(dy) / dt)
		if absf(dy) > deg_to_rad(0.6) and absf(last_dyaw) > deg_to_rad(0.6) and signf(dy) != signf(last_dyaw):
			reversals += 1
		last_dyaw = dy
	last_yaw = yaw_now
	var cur_yaw: float = game.player.rotation.y + rp0.x
	var cur_pitch: float = game.camera.rotation.x - rp0.y
	# Feed-forward the goal's angular rate, so a moving robot is not trailed by the spring.
	if prev_yaw_goal != INF and not (goal.z as Dictionary).is_empty():
		ff_yaw = lerpf(ff_yaw, wrapf(yaw_goal - prev_yaw_goal, -PI, PI) / dt, 0.35)
		ff_pitch = lerpf(ff_pitch, (pitch_goal - prev_pitch_goal) / dt, 0.35)
	else:
		ff_yaw = 0.0
		ff_pitch = 0.0
	prev_yaw_goal = yaw_goal
	prev_pitch_goal = pitch_goal
	var st := 0.16 if game.scoped else 0.11
	var yg := cur_yaw + wrapf(yaw_goal + clampf(ff_yaw, -1.5, 1.5) * st - cur_yaw, -PI, PI)
	var pg := pitch_goal + clampf(ff_pitch, -0.8, 0.8) * st
	var ry := smooth_damp(cur_yaw, yg, yaw_vel, st)
	var rp := smooth_damp(cur_pitch, pg, pitch_vel, st)
	yaw_vel = ry.y
	pitch_vel = rp.y
	var dyaw := clampf(ry.x - cur_yaw, -MAX_TURN * dt, MAX_TURN * dt)
	var dpitch := clampf(rp.x - cur_pitch, -MAX_TURN * dt, MAX_TURN * dt)
	var k := 1.0 / 0.38 if game.scoped else 1.0
	game.aim(Vector2(-dyaw, -dpitch) * k)

func aim_error(p: Vector3) -> float:
	var cam: Vector3 = game.camera.global_position
	var fwd: Vector3 = -game.camera.global_transform.basis.z
	return fwd.angle_to((p - cam).normalized())

# ---------------------------------------------------------------- Fire control

func weapon_ready(w: int) -> bool:
	return game.attack_delay <= 0.0 and game.vent_t <= 0.0 and game.charge_t <= 0.0 and float(game.reload_left[w]) <= 0.0 \
		and int(game.magazine[w]) >= int(game.SHOT_COST[w]) and game.switch_t <= 0.0

func handle_fire(goal: Dictionary) -> void:
	var w: int = game.weapon
	var p: Vector3 = goal.point
	var err := aim_error(p)
	var z: Dictionary = goal.z
	var dist: float = game.camera.global_position.distance_to(p)
	if goal.get("throw", false) and err < deg_to_rad(4.0) and not grenade_thrown:
		game.throw_grenade()
		grenade_thrown = true
		grenade_check = t + 1.25
		log_event("grenade thrown at %.1f m" % game.flat_distance(goal.center, game.player.position))
	if grenade_check > 0.0 and t >= grenade_check:
		grenade_check = -1.0
		var dead := 0
		for gz in grenade_group:
			if not alive(gz):
				dead += 1
		log_event("grenade result: %d of %d down" % [dead, grenade_group.size()])
	var want: bool = goal.fire and err < float(goal.gate) and los(p)
	if want and not z.is_empty():
		match w:
			ARC:
				# Point blank only. During the Repulse set-up, hold fire until the pulse goes off.
				var close: float = game.flat_distance(game.player.position, (z.body as Node3D).position)
				want = close < 5.5 or (float(z.stun) > 0.0 and close < 7.5)
				if groups.has("b2") and not repulsed and in_group(z, "b2"):
					want = false
			ION:
				want = dist < 10.5 and (game.recoil_pos as Vector2).length() < 0.003
			PULSE:
				want = dist < 9.5
			RAIL:
				want = game.scoped and dist < (14.0 if z.kind == "boss" else 60.0) and (game.recoil_pos as Vector2).length() < 0.003
	# The Repulse Pulse: thrown when the group is in close.
	if groups.has("b2") and not repulsed:
		var close_n := 0
		var very := false
		for bz in group_alive("b2"):
			var d: float = game.flat_distance(game.player.position, (bz.body as Node3D).position)
			if d < 3.4:
				close_n += 1
			if d < 1.9:
				very = true
		if (close_n >= 2 or very or (t > 27.0 and close_n >= 1)) and game.pulse_cd <= 0.0:
			game.attack(true)
			repulsed = true
			log_event("REPULSE PULSE (%d close)" % close_n)
	match w:
		ION, ARC:
			if pressed:
				pressed = false
			elif want and weapon_ready(w):
				pressed = true
				if goal.get("drum", false):
					log_event("shoot the drum")
		PULSE:
			# Short controlled bursts keep the heat and the bloom down.
			if pulse_latched and float(game.heat[w]) < 0.3:
				pulse_latched = false
			if float(game.heat[w]) > 0.72:
				pulse_latched = true
			burst_rest = maxf(0.0, burst_rest - dt)
			if want and not pulse_latched and burst_rest <= 0.0:
				pressed = true
				burst_left += 1
				if burst_left >= 7:
					burst_left = 0
					burst_rest = 0.22
			else:
				pressed = false
				if not want:
					burst_left = 0
		RAIL:
			if pressed:
				pressed = false
			elif want and weapon_ready(w):
				pressed = true
				if goal.get("pierce", false):
					pierce_fired = true
					log_event("pierce shot")
				else:
					log_event("rail shot at %s %.1f m" % [z.kind if not z.is_empty() else "-", dist])
	game.test_trigger = pressed
	# Bullet magnetism would bend the drum shot onto a robot beside it, so it is off for that shot only.
	game.assist_level = 0 if goal.get("drum", false) else 2
	# Top up an empty capacitor during lulls, so every encounter starts loaded.
	if goal.z.is_empty() and not goal.get("drum", false) and int(game.magazine[w]) < int(game.MAGAZINE_SIZE[w]) and float(game.reload_left[w]) <= 0.0 and game.charge_t <= 0.0:
		game.tactical_recharge()

# ---------------------------------------------------------------- Movement

func build_grenade_table() -> void:
	# Grenade reach by camera pitch, from the same arc, bounce and fuse as tick_projectiles.
	for k in range(31):
		var pitch := -0.3 + k * 0.025
		var fwd := Vector3(0, sin(pitch), -cos(pitch))
		var pos := Vector3(0, 1.61, 0) + fwd * 0.65
		var vel: Vector3 = fwd * float(game.GRENADE_SPEED) + Vector3.UP * 3.8
		var fuse: float = game.GRENADE_FUSE
		var h := 1.0 / 60.0
		while fuse > 0.0:
			fuse -= h
			vel.y -= 18.0 * h
			var nxt := pos + vel * h
			if nxt.y <= 0.14:
				nxt.y = 0.14
				vel.y = absf(vel.y) * 0.28
				vel.x *= 0.55
				vel.z *= 0.55
			pos = nxt
		grenade_table.append(Vector2(pitch, -pos.z))

func throw_range(pitch: float) -> float:
	var best: Vector2 = grenade_table[0]
	for e in grenade_table:
		if absf(e.x - pitch) < absf(best.x - pitch):
			best = e
	return best.y

func pitch_for_throw(dist: float) -> float:
	var best: Vector2 = grenade_table[0]
	for e in grenade_table:
		if absf(e.y - dist) < absf(best.y - dist):
			best = e
	return best.x

func blocked(from: Vector3, dir: Vector3, reach: float) -> bool:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for h in [0.35, 1.0]:
		var a: Vector3 = from + Vector3.UP * float(h)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + dir * reach, 1)).is_empty():
			return true
	return false

func handle_move(goal: Dictionary) -> void:
	var pp: Vector3 = game.player.position
	var f := road_fwd(pp.z)
	var right := f.cross(Vector3.UP)
	var nearest := INF
	for z in staged_alive():
		nearest = minf(nearest, game.flat_distance(pp, (z.body as Node3D).position))
	var w: int = game.weapon
	var fwd_k := 0.8
	var strafe := 0.0
	var engaged := nearest < 30.0
	if engaged:
		strafe = sin(t * 1.25) * 1.3
		if w == ARC:
			fwd_k = 0.6 if nearest > 6.0 else (0.15 if nearest > 3.5 else -0.3)
		elif w == RAIL:
			fwd_k = 0.4 if nearest > 9.0 else -0.25
			strafe = sin(t * 0.9) * 0.8
			if mode == "pierce":
				fwd_k = 0.0
				strafe = 0.0
		else:
			fwd_k = 0.45 if nearest > 15.0 else (0.15 if nearest > 9.0 else (0.0 if nearest > 5.0 else -0.35))
	if mode == "drum":
		fwd_k = minf(fwd_k, 0.1 if game.flat_distance(pp, drum.position) > 10.0 else -0.2)
	if mode == "grenade" and not grenade_thrown:
		fwd_k = minf(fwd_k, 0.1)
	if boss_dead_t > 0.0:
		fwd_k = 1.0 if t > boss_dead_t + 1.6 else 0.7
		strafe = 0.0
	if nv_pad != Vector3.INF and not nv_taken:
		# Walk over the night vision pad on the road.
		lane = road_u(nv_pad)
		strafe = 0.0
		fwd_k = maxf(fwd_k, 0.55)
	else:
		lane = 0.0
	for d in W.ditches:
		if absf(pp.z - float(d.z)) < 7.0:
			lane = road_u(Vector3(float(d.crossings[0]), 0, float(d.z)))
			strafe = 0.0
	var u := road_u(pp)
	var lat := clampf((lane + strafe - u) * 0.7, -0.75, 0.75)
	var world_dir := f * fwd_k + right * lat
	var mag := minf(world_dir.length(), 0.88 if boss_dead_t < 0.0 or t < boss_dead_t + 1.6 else 1.0)
	if w != ARC and not (goal.z as Dictionary).is_empty() and boss_dead_t < 0.0:
		# A slow strafe while firing keeps the movement spread small.
		var tdist: float = game.flat_distance(pp, ((goal.z as Dictionary).body as Node3D).position)
		mag = minf(mag, 0.15 if (w != RAIL and tdist < 18.0) else 0.3)
	if mag < 0.05:
		game.stick = Vector2.ZERO
		return
	var dir := world_dir.normalized()
	if unstick_t > 0.0:
		unstick_t -= dt
		dir = (dir + right * unstick_dir * 1.2).normalized()
	elif blocked(pp, dir, 1.6):
		for ang in [0.45, -0.45, 0.9, -0.9, 1.35, -1.35]:
			var cand := dir.rotated(Vector3.UP, ang)
			if not blocked(pp, cand, 1.6):
				dir = cand
				break
	# Stuck: no progress for a second while pushing. Hop and side-step.
	stuck_t += dt
	if stuck_t > 1.0:
		if pp.distance_to(stuck_pos) < 0.35 and mag > 0.3:
			game.jump_requested = true
			unstick_t = 0.8
			unstick_dir = -1.0 if u > 0.0 else 1.0
			log_event("unstick")
		stuck_t = 0.0
		stuck_pos = pp
	var local: Vector3 = game.player.global_transform.basis.inverse() * (dir * mag)
	game.stick = Vector2(local.x, local.z)

# ---------------------------------------------------------------- Logging

func track_hits() -> void:
	# A hit is a frame where a staged robot loses health. The bolt count is from the game.
	for key in groups:
		for z in groups[key]:
			var hp_now: int = int(z.hp)
			if hp_now < int(z.get("_hp_seen", z.max_hp)):
				hits += 1
			z["_hp_seen"] = hp_now
	var cm: float = game.hud.crit_mark
	if cm > last_crit_mark + 0.01:
		crits += 1
	last_crit_mark = cm

func status() -> void:
	var names := []
	for z in staged_alive():
		names.append("%s@%.0f" % [z.kind, game.flat_distance(game.player.position, (z.body as Node3D).position)])
	log_event("w=%s hp=%.0f dist=%d kills=%d shots=%d hits=%d crits=%d heat=%.2f mode=%s tgt=%s %s" % [
		game.WEAPON_NAMES[game.weapon], game.hp, game.endless_distance, game.kills, game.shots_fired - shots_at_start,
		hits, crits, float(game.heat[game.weapon]), mode, (target.kind if alive(target) else "-"), ", ".join(names)])