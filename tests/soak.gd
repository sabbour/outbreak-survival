extends SceneTree

# Soak test: plays Endless with invincibility, moving north and firing, and prints resource counts.
# Run: godot --headless --path . --script res://tests/soak.gd
var game

func _initialize() -> void:
	run.call_deferred()

const WorldS = preload("res://world.gd")

func sample(label: String) -> void:
	print("%s nodes=%d objects=%d resources=%d static_mb=%.1f orphans=%d enemies=%d chunks=%d fps=%d" % [
		label,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		game.enemies.size(), game.chunks.size(),
		Performance.get_monitor(Performance.TIME_FPS)])
	# Cache sizes and render counters. The headless renderer reports zero draw calls and video memory.
	print("    caches: meshes=%d materials=%d glows=%d special=%d bars=%d holograms=%d  fx=%d drops=%d bolts=%d corpses=%d  draws=%d vmem_mb=%.1f" % [
		WorldS._meshes.size(), WorldS._materials.size(), WorldS._glows.size(), WorldS._special.size(),
		game.bar_cache.size(), game.hologram_mats.size(), game.fx.items.size(), game.drops.size(), game.bolts.size(), game.corpses.size(),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])

func run() -> void:
	change_scene_to_file("res://main.tscn")
	await scene_changed
	game = current_scene
	game.touch = true
	game.invincible = true
	# Phone settings: touch devices default to Low.
	game.quality = 0
	game.apply_quality()
	game.start_endless(4242)
	for i in range(60 * 60 * 10):
		game.stick = Vector2(0.25 * sin(i * 0.01), -1.0)
		if game.enemies.size() > 0:
			var z: Dictionary = game.enemies[0]
			game.camera.look_at((z.body as Node3D).global_position + Vector3.UP)
		game.fire_finger = 0 if i % 3 == 0 else -1
		if i % 900 == 0:
			game.select_weapon((i / 900) % 4)
		if i % 1200 == 0:
			game.throw_grenade()
			game.attack(true)
		await physics_frame
		if i % 1800 == 0:
			sample("t=%ds" % (i / 60))
	sample("end")
	quit(0)
