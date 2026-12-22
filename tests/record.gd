extends SceneTree

# Gameplay recording driver: plays Endless Run on a phone layout for 60 s.
# Run with: godot --path . --write-movie <file>.avi --fixed-fps 30 --resolution 844x390 --script res://tests/record.gd
const SECONDS := 60
const FPS := 30
var game

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game = current_scene
	game.touch = true
	game.quality = 1
	game.apply_quality()
	for i in range(FPS):
		await process_frame
	game.start_endless(9137)
	var frames := SECONDS * FPS
	for i in range(frames):
		# A demo player: walk north, steer gently, turn toward the nearest aware robot and fire.
		var target := {}
		var best := 26.0
		for z in game.enemies:
			if z.get("dormant", false):
				continue
			var d: float = (z.body as Node3D).global_position.distance_to(game.player.global_position)
			if d < best:
				best = d
				target = z
		var mv := Vector2(0.18 * sin(i * 0.013), -0.85)
		game.fire_finger = -1
		if not target.is_empty():
			var c: Vector3 = game.zombie_center(target)
			var to: Vector3 = c - game.camera.global_position
			var fwd: Vector3 = -game.camera.global_transform.basis.z
			var yaw_err := atan2(-to.x, -to.z) - atan2(-fwd.x, -fwd.z)
			yaw_err = wrapf(yaw_err, -PI, PI)
			var pitch_err := atan2(to.y, Vector2(to.x, to.z).length()) - asin(clampf(fwd.y, -1.0, 1.0))
			game.aim(Vector2(-clampf(yaw_err, -0.06, 0.06), -clampf(pitch_err, -0.04, 0.04)))
			if absf(yaw_err) < 0.12:
				game.fire_finger = 0
			if best < 6.0:
				mv = Vector2(0.0, 0.4)
			if best < 3.2 and i % 90 == 0:
				game.attack(true)
		else:
			var fwd2: Vector3 = -game.player.global_transform.basis.z
			var yaw_home := wrapf(atan2(-fwd2.x, -fwd2.z), -PI, PI)
			game.aim(Vector2(clampf(yaw_home, -0.02, 0.02) * 0.5, clampf(game.camera.rotation.x, -0.01, 0.01)))
		game.stick = mv
		if i % 420 == 300 and game.enemies.size() >= 3:
			game.throw_grenade()
		# Keep the run going for the full minute.
		if game.hp < 45.0 and game.kits > 0:
			game.heal()
		game.hp = maxf(game.hp, 35.0)
		await process_frame
	quit(0)
