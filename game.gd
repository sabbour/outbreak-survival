extends Node3D

const World = preload("res://world.gd")
const Display = preload("res://hud.gd")
const PREP := [70.0, 58.0, 52.0]
const WAVES := [5, 8, 10]
const SUPPLIES := ["Medical supplies", "Garage hardware", "Outpost power cells"]
const LANES := ["WEST FLANK", "CENTER ROAD", "EAST FLANK"]
enum Weapon { ION, ARC, PULSE, RAIL }
const WEAPON_NAMES := ["Ion Pistol", "Arc Blaster", "Pulse Carbine", "Rail Rifle"]
const WEAPON_TINTS := [Color("#7fd8ff"), Color("#75ddcc"), Color("#b4b1ff"), Color("#ff9a5a")]
const MAGAZINE_SIZE := [8, 6, 12, 2]
const CAMPAIGN_CELLS := 90
const ENDLESS_CELLS := 100
const CELL_CAP := 240
const DIFF_NAMES := ["Story", "Normal", "Hard", "Nightmare"]
# One central difficulty table. Every system reads it through dv().
const DIFF_TABLE := [
	{"dmg": 0.5, "hp": 0.7, "speed": 0.85, "count": 0.7, "interval": 1.3, "detect": 0.75, "loot": 1.4, "power": 1.5,
		"assist": 1.5, "score": 0.5, "clock": 1.3, "start_cells": 1.5, "cap": 1.5, "cells": 1.5, "mag": 1.25, "grenades": 1.5},
	{"dmg": 1.0, "hp": 1.0, "speed": 1.0, "count": 1.0, "interval": 1.0, "detect": 1.0, "loot": 1.0, "power": 1.0,
		"assist": 1.0, "score": 1.0, "clock": 1.0, "start_cells": 1.0, "cap": 1.0, "cells": 1.0, "mag": 1.0, "grenades": 1.0},
	{"dmg": 1.35, "hp": 1.25, "speed": 1.08, "count": 1.25, "interval": 0.85, "detect": 1.15, "loot": 0.85, "power": 0.8,
		"assist": 0.7, "score": 1.5, "clock": 0.9, "start_cells": 0.75, "cap": 0.8, "cells": 0.8, "mag": 1.0, "grenades": 0.75},
	{"dmg": 1.8, "hp": 1.6, "speed": 1.15, "count": 1.5, "interval": 0.7, "detect": 1.3, "loot": 0.7, "power": 0.6,
		"assist": 0.4, "score": 2.0, "clock": 0.8, "start_cells": 0.5, "cap": 0.6, "cells": 0.6, "mag": 0.85, "grenades": 0.5},
]
const SHOT_COST := [1, 2, 1, 1]
const RELOAD_TIME := [0.85, 1.05, 0.95, 1.35]
const VIEW_FOV := 77.0
const SCOPE_FOV := 29.0
const GRENADE_RANGE := 5.2
const GRENADE_SPEED := 14.5
const GRENADE_FUSE := 1.05
const Zombies = preload("res://zombies.gd")
const Fx = preload("res://fx.gd")
const Weapons = preload("res://weapons.gd")
const DAMAGE := [1, 2, 1, 3]
const NOISE := [22.0, 15.0, 19.0, 32.0]
const RECOIL := [1.0, 1.5, 0.6, 2.2]
const MUZZLE := [Vector3(0, 0.056, -0.24), Vector3(0, 0.07, -0.37), Vector3(0, 0.05, -0.48), Vector3(0, 0.048, -0.62)]
const AMMO_COST := 500
const AMMO_AMOUNT := 24
const UPGRADE_COST := 1500
const STAND_HEIGHT := 1.57
const CROUCH_HEIGHT := 0.98
const SHRIEK_RADIUS := 28.0
const BOLT_SPEED := [150.0, 55.0, 95.0, 600.0]
const BOLT_GRAVITY := [0.0, 0.0, 9.0, 0.0]
const BOLT_RANGE := [70.0, 12.0, 70.0, 95.0]
const FIRE_AUTO := [false, false, true, false]
const FIRE_DELAY := [0.2, 0.6, 0.1, 1.1]
const RAIL_CHARGE := 0.35
const ARC_PELLETS := 6
const SPREAD_DEG := [0.5, 6.5, 0.9, 0.12]
const BLOOM_DEG := [0.7, 0.0, 0.35, 1.0]
const HEAT_SHOT := [0.08, 0.14, 0.07, 0.3]
const VENT_TIME := 1.2
# Damage falloff per weapon: full damage to x m, then down to z of it at y m.
const FALLOFF := [Vector3(25, 60, 0.5), Vector3(4, 12, 0.0), Vector3(30, 70, 0.5), Vector3(60, 95, 0.7)]
const EFFECTIVE_RANGE := [45.0, 12.0, 55.0, 95.0]
const RECOIL_KICK := [0.026, 0.05, 0.011, 0.075]
const RECOIL_DRIFT := [0.007, 0.014, 0.005, 0.01]
const RECOIL_K := [150.0, 95.0, 190.0, 70.0]
const RECOIL_D := [17.0, 13.0, 21.0, 11.0]
# The carbine drift follows a fixed pattern, so players can learn to pull against it.
const CARBINE_PATTERN := [0.0, 0.35, 0.55, 0.25, -0.2, -0.5, -0.35, 0.05, 0.4, 0.6, 0.3, -0.1]
const PULSE_RADIUS := 6.0
const PULSE_CONE := 75.0
const PULSE_CONE_RADIUS := 8.0
const PULSE_STUN := 1.2
const OUTLINE_COLORS := {"on": Color("#ffb657"), "crit": Color("#ff3b2e"), "far": Color("#8a9196")}
const CRIT_MULT := 2
const SHOT_SOUNDS := ["zap_ion", "zap_arc", "zap_pulse", "zap_rail"]
const POWER_KINDS := ["nightvision", "emp", "overcharge", "shield", "cloak", "infinite"]
const POWER_WEIGHTS := [0.26, 0.2, 0.17, 0.17, 0.1, 0.1]
const POWER_NAMES := {"nightvision": "NIGHT VISION", "emp": "EMP", "overcharge": "OVERCHARGE", "shield": "SHIELD",
	"cloak": "CLOAK", "infinite": "INFINITE CELLS"}
const POWER_TIME := {"nightvision": 25.0, "overcharge": 15.0, "shield": 30.0, "cloak": 10.0, "infinite": 12.0}
const POWER_TINTS := {"nightvision": Color("#7dff8a"), "emp": Color("#9fe8ff"), "overcharge": Color("#ffb04a"),
	"shield": Color("#5ff2ff"), "cloak": Color("#b9a6ff"), "infinite": Color("#fff17a")}
const EMP_RADIUS := 12.0
const EMP_CORE := 4.5
const SHIELD_MAX := 40.0
const MAP_RANGE := 36.0
const ASSIST_CONE := 0.11
const CELL_TINT := Color("#7fe8ff")
const CHASE_CAP := 4.9
const BURST_MUL := 1.25
const LUNGE_TIME := 0.32
const QUALITY_NAMES := ["Low", "Medium", "High"]
const ASSIST_NAMES := ["Off", "Low", "Normal", "High"]
const ASSIST_CONE_DEG := 12.0
const ASSIST_RATE_DEG := 60.0
const WEAK_MULT := 3
const Missions = preload("res://missions.gd")
const Build = preload("res://build.gd")
const KEY_YAW := deg_to_rad(150.0)
const KEY_PITCH := deg_to_rad(100.0)

var world: Node3D
var hud: CanvasLayer
var player: CharacterBody3D
var camera: Camera3D
var beam: SpotLight3D
var hand: Node3D
var lamp_flash: OmniLight3D
var weapon_models: Array[Node3D] = []
var cap_mats: Array[StandardMaterial3D] = []
var coil_mats: Array[StandardMaterial3D] = []
var heat_mats: Array[StandardMaterial3D] = []
var slides: Array[Node3D] = []
var cell_nodes: Array[Node3D] = []
var cell_rest: Array[Vector3] = []
var coil_nodes: Array[Node3D] = []
var arc_segments: Array = []
var gauntlet_mat: StandardMaterial3D
var idle_t := 0.0
var weapon := Weapon.ION
var magazine: Array = MAGAZINE_SIZE.duplicate()
var difficulty := 1
var grenade_credit := 0.0
var calm_t := 0.0
var reload_left := [0.0, 0.0, 0.0, 0.0]
var scoped := false
var jump_requested := false
var audio: Dictionary
var phase := "ready"
var mode := "campaign"
var unlocked_weapons := [true, true, true, true]
var night := 1
var clock := 95.0
var spawn_in := 0.0
var unspawned := 0
var endless_rng := RandomNumberGenerator.new()
var chunks := {}
var next_chunk := 0
var endless_pickups: Array[Dictionary] = []
var endless_distance := 0
var endless_wave := 1
var lightning_cd := 12.0
var lightning_flash := 0.0
var hp := 100.0
var shelter := 100.0
var stamina := 100.0
var rounds := CAMPAIGN_CELLS
var boards := 0
var kits := 0
var batteries := 0
var grenades := 2
var score := 0
var kills := 0
var ditch_bridged := false
var floodlights_powered := false
var beacon_charged := false
var blackout := false
var rescue_open := false
var wave_intel := ""
var next_lane := 1
var n3_spawned := 0
var elapsed := 0.0
var heartbeat_cd := 0.0
var tired := false
var paused := false
var show_help := false
var touch := false
var move_finger := -1
var look_finger := -1
var fire_finger := -1
var stick := Vector2.ZERO
var stick_origin := Vector2.ZERO
var attack_delay := 0.0
var kick := 0.0
var hurt := 0.0
var bob := 0.0
var darkness := 0.0
var radio := ""
var radio_time := 0.0
var enemies: Array[Dictionary] = []
var loot: Array[Node3D] = []
var drums: Array[Dictionary] = []
var drops: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var was_captured := false
var trigger_armed := false
var fx: Node3D
var zrng := RandomNumberGenerator.new()
var weapon_level := [0, 0, 0, 0]
var stations: Array[Dictionary] = []
var corpses: Array[Dictionary] = []
var crouched := false
var crouch_toggle := false
var sprinting := false
var cam_height := STAND_HEIGHT
var sway := Vector2.ZERO
var land_dip := 0.0
var fall_speed := 0.0
var was_floor := true
var sprint_blend := 0.0
var throw_anim := 0.0
var melee_anim := 0.0
var flash_t := 0.0
var shake := 0.0
var recoil_pitch := 0.0
var invuln := 0.0
var hurt_angle := 0.0
var hurt_dir_t := 0.0
var threat := 0
var sting_cd := 0.0
var moan_cd := 9.0
var step_noise_cd := 0.0
var spike_cd := 40.0
var spike_left := 0
var spike_spawn := 0.0
var left_arm: Node3D
var muzzle_sprite: Sprite3D
var moan_player: AudioStreamPlayer3D
var zombie_streams := {}
var bolts: Array[Dictionary] = []
var bloom_deg := 0.0
var heat := [0.0, 0.0, 0.0, 0.0]
var vent_t := 0.0
var charge_t := 0.0
var recoil_pos := Vector2.ZERO
var recoil_vel := Vector2.ZERO
var burst_n := 0
var last_shot := -10.0
var fov_punch := 0.0
var blast_flash := 0.0
var ring_t := 0.0
var dry_t := 0.0
var trigger_was := false
var test_trigger := false
var shots_fired := 0
var coil_flash := 0.0
var switch_t := 0.0
var muzzles: Array[Vector3] = []
var vm_roll := 0.0
var impact_players: Array[AudioStreamPlayer3D] = []
var impact_i := 0
var vented_puff := true
var reload_total := [1.0, 1.0, 1.0, 1.0]
var target_z: Dictionary = {}
var target_info: Dictionary = {}
var outline_state := ""
var pulse_cd := 0.0
var pulse_anim := 0.0
var pulse_lines := 0.0
var pulse_shake := 0.0
var props: Array[RigidBody3D] = []
var invincible := false
var best_score := 0
var title_cam: Camera3D
var title_bots: Array[Dictionary] = []
var title_active := false
var title_t := 0.0
var title_flash := 0.0
var title_flash_cd := 5.0
var title_drone: AudioStreamPlayer
var title_halo: Sprite3D
const TITLE_CAM := Vector3(-2.2, 1.55, -9.5)
const TITLE_LAMP := Color("#ffae52")
const TITLE_LANES := [0.9, 2.7, 1.6]
const TITLE_STARTS := [-18.5, -22.0, -24.5]
var fade := 0.0
var dawn_left := 0.0
var dawn_k := 0.0
var dawn_m := 0.0
var dawn_meters := 0
var dawn_after := 0
var dawn_warned := false
const DAWN_TIME := 90.0
const DAWN_METERS := 120.0
var lowpass: AudioEffectLowPassFilter
var lowpass_idx := 0
var flare_sprite: Sprite3D
# Tests set this so each bolt flight resolves in the same frame with zero spread.
var test_instant_shots := false
var powers := {}
var shield_hp := 0.0
var shield_flash := 0.0
var power_pickups: Array[Dictionary] = []
var power_drop_chance := 0.06
var power_spawns := true
var env_saved := {}
var nv_overlay: StandardMaterial3D
var callout := ""
var callout_t := 0.0
var callout_tint := Color.WHITE
var emp_flash := 0.0
var look_sens := 1.0
var look_last := {}
var last_touch_ms := -100000
var aura: OmniLight3D
var map_static: Array[Dictionary] = []
var map_dirty := false
var key_look := Vector2.ZERO
var quality := 2
var view_ahead := 76.0
var view_behind := 44.0
static var bar_cache := {}
var hologram_mats := {}
var campaign: Node
var build: Node3D
var scrap := 0
var assist_level := 2
var assist_lock: Dictionary = {}
var assist_ramp := 0.0
var fire_was_down := false
var stuck_t := 0.0
var stuck_from := Vector3.ZERO
var last_safe := Vector3(0, 0.04, 8)
var rescues := 0

func _ready() -> void:
	# The graphics quality sets the world detail before the map builds.
	var pre := ConfigFile.new()
	var coarse := DisplayServer.is_touchscreen_available()
	if OS.has_feature("web"):
		coarse = bool(JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches"))
	quality = 0 if coarse else 2
	if pre.load("user://settings.cfg") == OK and pre.has_section_key("graphics", "quality"):
		quality = clampi(int(pre.get_value("graphics", "quality", quality)), 0, 2)
	world = World.new()
	world.detail = quality
	add_child(world)
	touch = DisplayServer.is_touchscreen_available()
	if OS.has_feature("web"):
		touch = bool(JavaScriptBridge.eval("matchMedia('(pointer: coarse)').matches"))
	player = actor(Vector3(0, 0.04, 11), 0.32, 1.65, 2, 1)
	camera = Camera3D.new()
	player.add_child(camera)
	camera.position.y = 1.57
	camera.fov = VIEW_FOV
	camera.near = 0.035
	camera.far = 90
	camera.current = true
	beam = SpotLight3D.new()
	camera.add_child(beam)
	# Wide, soft and weak: it lights the road ahead without a tunnel-vision disc.
	beam.light_color = Color("#ffedc1")
	beam.light_energy = 1.05
	beam.spot_range = 22
	beam.spot_angle = 64
	beam.spot_angle_attenuation = 1.6
	beam.spot_attenuation = 1.2
	beam.shadow_enabled = false
	beam.hide()
	aura = OmniLight3D.new()
	player.add_child(aura)
	aura.position = Vector3(0, 2.3, 0)
	aura.light_color = Color("#9fb8c4")
	aura.light_energy = 0.0
	aura.omni_range = 11.0
	aura.omni_attenuation = 1.1
	aura.shadow_enabled = false
	hand = Node3D.new()
	camera.add_child(hand)
	hand.position = Vector3(0.29, -0.26, -0.52)
	var kit: Dictionary = Weapons.build_all(hand, WEAPON_TINTS)
	weapon_models.assign(kit.models)
	cap_mats.assign(kit.cap_mats)
	coil_mats.assign(kit.coil_mats)
	heat_mats.assign(kit.heat_mats)
	slides.assign(kit.slides)
	cell_nodes.assign(kit.cells)
	coil_nodes.assign(kit.coils)
	muzzles.assign(kit.muzzles)
	arc_segments = kit.arcs
	for i in range(4):
		cell_rest.append((cell_nodes[i] as Node3D).position)
	lamp_flash = OmniLight3D.new()
	hand.add_child(lamp_flash)
	lamp_flash.position.z = -0.22
	lamp_flash.omni_range = 7
	lamp_flash.shadow_enabled = false
	lamp_flash.hide()
	fx = Fx.new()
	add_child(fx)
	zrng.seed = 31337
	muzzle_sprite = fx.flash_sprite(Color("#ffd08a"))
	hand.add_child(muzzle_sprite)
	muzzle_sprite.hide()
	# Left arm for grenade throws. It stays below the view until a throw.
	left_arm = Node3D.new()
	camera.add_child(left_arm)
	gauntlet_mat = Weapons.left_arm(left_arm)
	left_arm.hide()
	flare_sprite = fx.flash_sprite(Color("#cfefff"))
	hand.add_child(flare_sprite)
	flare_sprite.hide()
	for k in range(6):
		var ip := AudioStreamPlayer3D.new()
		ip.unit_size = 5.0
		ip.max_distance = 40.0
		ip.volume_db = -6.0
		add_child(ip)
		impact_players.append(ip)
	# Ringing low-pass on the master bus for very close blasts. It stays off until needed.
	lowpass = AudioEffectLowPassFilter.new()
	lowpass.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(0, lowpass)
	lowpass_idx = AudioServer.get_bus_effect_count(0) - 1
	AudioServer.set_bus_effect_enabled(0, lowpass_idx, false)
	spawn_props_campaign()
	select_weapon(Weapon.ION)
	for sound in ["zap_ion", "zap_arc", "zap_pulse", "zap_rail", "swing", "hit", "radio", "pick", "growl", "blackout", "thump", "blast", "blast_e", "ring", "reload", "recharge", "click", "step", "round_sting", "sting", "shove", "buy", "land", "emp", "power", "shield_hit", "tail", "dry", "dull", "pulse", "ready", "hit_confirm", "rail_charge", "vent", "beep", "hiss", "tick", "thunder", "siren"]:
		audio[sound] = tone(sound)
	for zs in ["growl_a", "growl_b", "growl_c", "moan_a", "moan_b", "radio_a", "radio_b", "shriek", "screech", "zstep", "hiss", "servo", "boot", "power_down", "ping", "crack"]:
		zombie_streams[zs] = zombie_wave(zs)
	nv_overlay = Fx.unlit(Color(0.35, 1.0, 0.45, 0.32), true)
	nv_overlay.disable_fog = true
	var cfg := ConfigFile.new()
	var has_cfg := cfg.load("user://settings.cfg") == OK
	if has_cfg:
		difficulty = clampi(int(cfg.get_value("gameplay", "difficulty", 1)), 0, 3)
		invincible = bool(cfg.get_value("gameplay", "invincible", false))
	if has_cfg:
		look_sens = clampf(float(cfg.get_value("touch", "look_sens", 1.0)), 0.4, 2.0)
		assist_level = clampi(int(cfg.get_value("touch", "assist", 2)), 0, 3)
	# Graphics quality: touch devices start on Low, desktops on High. A saved choice wins.
	quality = 0 if touch else 2
	if has_cfg and cfg.has_section_key("graphics", "quality"):
		quality = clampi(int(cfg.get_value("graphics", "quality", quality)), 0, 2)
	world.attach_rain(player)
	moan_player = AudioStreamPlayer3D.new()
	moan_player.unit_size = 14.0
	moan_player.max_distance = 90.0
	moan_player.volume_db = 2.0
	add_child(moan_player)
	audio["ambient_day"] = ambient_track(false)
	audio["ambient_night"] = ambient_track(true)
	(audio["ambient_day"] as AudioStreamPlayer).play()
	(audio["ambient_night"] as AudioStreamPlayer).play()
	hud = Display.new()
	add_child(hud)
	hud.game = self
	campaign = Missions.new()
	campaign.game = self
	add_child(campaign)
	build = Build.new()
	build.game = self
	add_child(build)
	apply_quality()
	start_title()
	if OS.has_feature("web"):
		# Screenshot hook: ?scene=night|map|robot|endless|nv opens a fixed view for review captures.
		var q := str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('scene') || ''"))
		if q != "":
			dev_scene.call_deferred(q)

func dev_scene(q: String) -> void:
	# Screenshot hook: ?scene=... opens a fixed view for review captures.
	if q in ["endless", "nv", "dawn"]:
		start_endless(4242)
		var z := -64.0
		player.position = world.road_point(z, 0.0, 0.04)
		var d: Vector3 = world.road_point(z - 8.0, 0.0) - world.road_point(z, 0.0)
		player.rotation.y = atan2(-d.x, -d.z)
		camera.rotation.x = -0.06
		stream_chunks()
		if q == "nv":
			grant_power("nightvision")
		elif q == "dawn":
			endless_wave = 3
			begin_dawn()
			dawn_k = 1.0
		return
	power_spawns = false
	start_or_resume()
	campaign.run_seed = 5150
	campaign.next_layout = Missions.generate(5150, 1)
	if q == "brief":
		return
	if q in ["boss", "defense"]:
		campaign.mission = 3
		campaign.next_layout = Missions.generate(5150, 3)
	start_or_resume()
	var site: Vector3 = campaign.site_core()
	var sfwd: Vector3 = campaign.layout.site.fwd
	match q:
		"district":
			var to: Vector3 = (campaign.layout.objective.pos as Vector3) - player.position
			player.rotation.y = atan2(-to.x, -to.z)
		"defense", "night":
			scrap = 30
			boards = 10
			batteries = 3
			rounds = 200
			player.position = site + sfwd * 5.5 + Vector3(0, 0.04, 0)
			player.rotation.y = atan2(-sfwd.x, -sfwd.z)
			camera.rotation.x = -0.1
			var right := Vector3(sfwd.z, 0, -sfwd.x)
			var base: Vector3 = site + sfwd * 10.0
			build.place("barricade", Vector3(roundf(base.x + right.x * 2.5), 0, roundf(base.z + right.z * 2.5)), atan2(-sfwd.x, -sfwd.z))
			build.place("metal", Vector3(roundf(base.x - right.x * 2.5), 0, roundf(base.z - right.z * 2.5)), atan2(-sfwd.x, -sfwd.z))
			var tp: Vector3 = site + sfwd * 8.5 + right * 0.5
			build.place("turret", Vector3(roundf(tp.x), 0, roundf(tp.z)), atan2(-sfwd.x, -sfwd.z))
			build.place("flood", Vector3(roundf(tp.x + right.x * 4.0), 0, roundf(tp.z + right.z * 4.0)), 0.0)
			clock = 0.01
			await get_tree().physics_frame
			await get_tree().physics_frame
			for i in range(3):
				var bot := spawn_zombie(["walker", "brute", "stalker"][i], site + sfwd * (15.0 + i * 2.0) + right * (i - 1) * 2.0, false)
				bot.stealth = false
				bot.aggro = true
				bot.state = "hunt"
				bot.siege = true
			darkness = 1.0
		"boss":
			var bz: Dictionary = campaign.spawn_boss(player.position + (-player.global_transform.basis.z) * 9.0, true)
			bz.charge_cd = 99.0
			bz.stomp_cd = 99.0
			camera.rotation.x = 0.08
		"event":
			# A supply drop flare on the open street ahead of the insertion point.
			var space := get_world_3d().direct_space_state
			var best := Vector3.FORWARD
			for dcand in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
				var a0 := player.position + Vector3.UP
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(a0, a0 + dcand * 16.0, 1)).is_empty():
					best = dcand
					break
			campaign.start_drop(player.position + best * 12.0 - Vector3(0, player.position.y, 0))
			player.rotation.y = atan2(-best.x, -best.z)
			camera.rotation.x = -0.08
		"build", "buildtouch":
			scrap = 20
			boards = 8
			batteries = 2
			camera.rotation.x = -0.35
			build.toggle()
			build.select(2)
		"robot":
			camera.rotation.x = -0.12
			beam.visible = true
			var rb := spawn_zombie("walker", player.position + (-player.global_transform.basis.z) * 2.9, false)
			rb.speed = 0.0
			rb.hunter = true

func actor(at: Vector3, radius: float, height: float, layer: int, mask: int) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	body.collision_layer = layer
	body.collision_mask = mask
	var capsule := CapsuleShape3D.new()
	capsule.height = height
	capsule.radius = radius
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = height / 2.0
	body.add_child(collider)
	add_child(body)
	body.position = at
	return body

func spawn_zombie(forced_kind := "", at_pos := Vector3.INF, is_lurker := false, extra_hp := 0, extra_speed := 0.0) -> Dictionary:
	var lane_index: int = next_lane if unspawned % 3 != 0 else (unspawned % 3)
	var lane: float = [-2.4, 0.0, 2.4][lane_index]
	var kind := forced_kind
	if kind == "":
		if phase == "rescue":
			kind = "crawler" if unspawned % 3 != 1 else "stalker"
		elif night == 2 and mode == "campaign" and (unspawned == 6 or unspawned == 2):
			kind = "screamer"
		elif night == 3 and mode == "campaign" and unspawned % 4 == 3:
			kind = "crawler"
		elif (night >= 2 or mode == "endless") and unspawned % 3 == 1:
			kind = "stalker"
		elif unspawned % 2 == 0:
			kind = "brute"
		else:
			kind = "walker"
	var stats: Dictionary = Zombies.stats(kind)
	var size: float = stats.size
	var max_hp: int = maxi(1, int(round((int(stats.hp) + extra_hp) * dv("hp"))))
	var start_pos := at_pos
	if start_pos == Vector3.INF:
		if phase == "rescue":
			# Rescue-run crawlers pour in from the side yards.
			start_pos = Vector3(19.0 if unspawned % 2 == 0 else -19.0, 0.03, -38.0 - (unspawned % 3) * 2.0)
		else:
			start_pos = Vector3(lane, 0.03, -44 - (unspawned % 2) * 2)
	var body := actor(start_pos, float(stats.radius) * size, float(stats.height) * size, 4, 3)
	var rig: Dictionary = Zombies.build(body, kind, size, zrng)
	var bar := Sprite3D.new()
	bar.position.y = 0.95 if kind == "crawler" else 1.75 * size + 0.36
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.pixel_size = 0.018
	bar.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bar.visibility_range_end = 28.0
	bar.visible = false
	body.add_child(bar)
	# Name tag above the health bar: type and designation in the type accent color.
	var tag := Label3D.new()
	tag.text = Zombies.designation(kind, zrng)
	tag.font_size = 30
	tag.pixel_size = 0.0042
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Zombies.ACCENTS.get(kind, Color("#ffb13b"))
	tag.outline_size = 7
	tag.outline_modulate = Color("#07090a")
	tag.position.y = bar.position.y + 0.17
	tag.visible = false
	body.add_child(tag)
	World.shadow_blob(body, Vector3(0, 0.025, 0.3 if kind == "crawler" else 0.0), 0.9 * size, (1.6 if kind == "crawler" else 0.9) * size)
	var voice := AudioStreamPlayer3D.new()
	voice.unit_size = 6.0
	voice.max_distance = 46.0
	voice.position.y = 1.4 * size
	body.add_child(voice)
	var feet := AudioStreamPlayer3D.new()
	feet.unit_size = 2.5
	feet.max_distance = 20.0
	feet.volume_db = -4.0 if kind != "brute" else 2.0
	body.add_child(feet)
	var stealth := mode == "endless" or is_lurker or (mode == "campaign" and phase == "day")
	if kind == "boss":
		bar.visible = false
		bar.visibility_range_end = 0.01
		tag.font_size = 40
		tag.outline_size = 9
	var pitch: float = {"brute": 0.72, "stalker": 1.12, "crawler": 1.25, "screamer": 1.05}.get(kind, 0.92)
	var zombie := {"body": body, "rig": rig, "hp": max_hp, "max_hp": max_hp, "size": size, "bar": bar, "kind": kind,
		"speed": (float(stats.speed) + minf(0.5, night * 0.24) + minf(0.8, extra_speed) + randf() * 0.2) * dv("speed"), "hit": 0.0,
		"hunter": kind in ["stalker", "crawler", "screamer"] or unspawned % 3 != 0, "lane": lane,
		"lurker": is_lurker, "aggro": not stealth, "revealed": false, "stealth": stealth,
		"state": "idle" if stealth else "hunt", "last_known": start_pos, "home": start_pos, "wander": start_pos,
		"wander_t": 0.0, "sense_t": randf() * 0.2, "sees": false, "seen_t": -10.0, "search_t": 0.0,
		"shriek_t": 0.0, "screamed": false, "stagger": 0.0, "flinch": 0.0, "knock": Vector3.ZERO, "vy": 0.0,
		"swipe": 0.0, "scream": 0.0, "lunge_t": 0.0, "lunge_cd": randf_range(1.0, 3.0), "burst_t": 0.0,
		"burst_cd": randf_range(4.0, 8.0), "tele_t": 0.0, "windup_t": 0.0, "stutter_t": randf_range(0.3, 0.8), "frozen": false,
		"flank": -1.0 if randf() < 0.5 else 1.0, "last_speed": 0.0, "glow": 1.0, "probe_t": 0.0, "probe_dir": Vector3.ZERO, "frenzy_t": 0.0, "avoid_t": 0.0, "avoid_dir": Vector3.ZERO,
		"side": -1.0 if randf() < 0.5 else 1.0, "stuck_t": 0.0, "stuck_pos": start_pos, "gait": randf() * TAU,
		"twitch_cd": randf(), "twitch_vec": Vector3.ZERO, "twitch_amt": 0.0, "voice": voice, "feet": feet,
		"voice_cd": randf_range(1.5, 6.0), "pitch": pitch, "step": 0,
		"aim_h": 0.36 if kind == "crawler" else 1.22 * size, "aim_fwd": 0.3 if kind == "crawler" else 0.0,
		"eye_h": 0.5 if kind == "crawler" else 1.45 * size,
		"tag": tag, "lift_t": 0.0, "stun_kind": "", "wall_hit": false,
		"dormant": is_lurker, "power": 0.0 if is_lurker else 1.0, "boot_t": 0.0, "stun": 0.0, "stun_fx": 0.0,
		"siege": false, "lost_t": 0.0, "block": -1, "safe_pos": start_pos, "stuck_long": 0.0, "stuck_from": start_pos}
	update_zombie_bar(zombie)
	enemies.append(zombie)
	if has_power("nightvision") and not is_lurker:
		set_rig_overlay(zombie.rig, nv_overlay)
	return zombie
func update_zombie_bar(zombie: Dictionary) -> void:
	# One cached texture per capacity and health value. Hits do not build new images.
	# More than 10 health points show as 10 segments, so the cache stays small.
	var full: int = zombie.max_hp
	var capacity: int = mini(full, 10)
	var shown := int(ceil(float(clampi(int(zombie.hp), 0, full)) * capacity / float(full)))
	var key := capacity * 100 + shown
	if bar_cache.has(key):
		zombie.bar.texture = bar_cache[key]
		return
	var bar := Image.create_empty(2 + capacity * 20, 10, false, Image.FORMAT_RGBA8)
	bar.fill(Color("#171a20"))
	var tint := Color("#fa8a73") if capacity == 4 else Color("#ffcd80")
	for i in range(capacity):
		var left := 2 + i * 20
		bar.fill_rect(Rect2i(left, 2, 18, 6), Color("#aaa198"))
		bar.fill_rect(Rect2i(left + 1, 3, 16, 4), tint if i < shown else Color("#373039"))
	var tex := ImageTexture.create_from_image(bar)
	bar_cache[key] = tex
	zombie.bar.texture = tex

func start_or_resume() -> void:
	if phase == "ready":
		# Campaign: a new run of generated missions. The briefing card shows first.
		end_title()
		mode = "campaign"
		load_best()
		reset_run_stats()
		unlocked_weapons = [true, true, true, true]
		rounds = start_cells("campaign")
		magazine = full_magazines()
		campaign.begin_run()
		phase = "brief"
		reset_touch()
		return
	if phase == "brief":
		campaign.start_mission()
		set_fx_paused(false)
	paused = false
	trigger_armed = false
	set_fx_paused(false)
	if not touch:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func reset_run_stats() -> void:
	hp = 100.0
	stamina = 100.0
	tired = false
	boards = 0
	batteries = 0
	scrap = 0
	kits = 1
	grenades = 2
	grenade_credit = 0.0
	score = 0
	kills = 0
	weapon_level = [0, 0, 0, 0]
	crouch_toggle = false
	reload_left = [0.0, 0.0, 0.0, 0.0]
	select_weapon(Weapon.ION)

func clear_level() -> void:
	# Frees every runtime object of the current level: robots, effects, pickups and props.
	for z in enemies:
		if is_instance_valid(z.body):
			z.body.queue_free()
	enemies.clear()
	target_z = {}
	target_info = {}
	assist_lock = {}
	for l in loot:
		if is_instance_valid(l):
			l.queue_free()
	loot.clear()
	for d in drums:
		if is_instance_valid(d.node):
			d.node.queue_free()
	drums.clear()
	for p in projectiles:
		if is_instance_valid(p.node):
			p.node.queue_free()
	projectiles.clear()
	for dr in drops:
		if is_instance_valid(dr.node):
			dr.node.queue_free()
	drops.clear()
	for c in corpses:
		if is_instance_valid(c.body):
			c.body.queue_free()
		var head = c.get("head")
		if head != null and is_instance_valid(head):
			head.queue_free()
		for part in c.get("parts", []):
			if is_instance_valid(part.node):
				part.node.queue_free()
	corpses.clear()
	for b in bolts:
		if b.node != null and is_instance_valid(b.node):
			b.node.queue_free()
	bolts.clear()
	clear_power_pickups()
	end_all_powers()
	clear_props()
	fx.clear_all()
	if build != null:
		build.clear()
	stations.clear()
	chunks.clear()
	endless_pickups.clear()
	map_static.clear()
	stuck_t = 0.0

func start_endless(seed_val := 0) -> void:
	end_title()
	if mode == "campaign" and campaign != null:
		campaign.clear_mission()
	mode = "endless"
	phase = "endless"
	load_best()
	blackout = true
	paused = false
	set_fx_paused(false)
	trigger_armed = false
	clear_level()
	if seed_val != 0:
		endless_rng.seed = seed_val
	else:
		endless_rng.randomize()
	world.enter_endless(endless_rng.randf() * TAU)
	next_chunk = 0
	endless_distance = 0
	endless_wave = 1
	spike_cd = 42.0
	spike_left = 0
	dawn_left = 0.0
	dawn_k = 0.0
	dawn_meters = 0
	dawn_after = 0
	lightning_cd = 9.0
	lightning_flash = 0.0
	player.position = Vector3(0, 0.04, 8)
	last_safe = player.position
	player.rotation.y = 0
	camera.rotation.x = 0
	reset_run_stats()
	rounds = start_cells("endless")
	unlocked_weapons = [true, false, false, false]
	magazine = full_magazines()
	select_weapon(Weapon.ION)
	beam.show()
	stream_chunks()
	spawn_in = 6.0
	say("Endless Run: Walk north on the road. Stay out of sight. Weapon fire draws the robots.")
	play("round_sting")
	if not touch:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func pause_game() -> void:
	if phase not in ["day", "night", "rescue", "endless"]:
		return
	paused = true
	jump_requested = false
	reset_touch()
	set_fx_paused(true)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	was_captured = false

func set_fx_paused(p: bool) -> void:
	world.set_fx_paused(p)
	fx.set_process(not p)

func reset_touch() -> void:
	move_finger = -1
	look_finger = -1
	fire_finger = -1
	stick = Vector2.ZERO
	look_last.clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		pause_game()

func active() -> bool:
	return phase in ["day", "night", "rescue", "endless"] and not paused

func _input(event: InputEvent) -> void:
	if hud == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if touch and event.physical_keycode in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_ENTER, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
			touch = false
			reset_touch()
		if not active():
			if phase == "ready" and not paused:
				match event.physical_keycode:
					KEY_UP, KEY_W: title_move(-1)
					KEY_DOWN, KEY_S: title_move(1)
					KEY_LEFT, KEY_RIGHT:
						# Left and right move along the settings row.
						if hud.title_sel >= 3:
							hud.title_sel = 3 + wrapi(hud.title_sel - 3 + (1 if event.physical_keycode == KEY_RIGHT else -1), 0, 4 if touch else 3)
							play("tick")
					KEY_ENTER, KEY_SPACE: title_activate(hud.title_sel)
					KEY_E: start_endless()
					KEY_H: show_help = not show_help
			elif event.physical_keycode in [KEY_ENTER, KEY_SPACE]:
				menu_action()
			return
		if build.active:
			match event.physical_keycode:
				KEY_B, KEY_ESCAPE:
					build.exit()
					return
				KEY_R:
					build.rotate_step()
					return
				KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7:
					build.select(event.physical_keycode - KEY_1)
					return
		match event.physical_keycode:
			KEY_ESCAPE, KEY_P: pause_game()
			KEY_B: build.toggle()
			KEY_E: interact()
			KEY_F:
				beam.visible = not beam.visible
				play("click")
			KEY_G: throw_grenade()
			KEY_Q: attack(true)
			KEY_C: heal()
			KEY_H: show_help = not show_help
			KEY_SPACE: jump_requested = true
			KEY_Z: toggle_scope()
			KEY_R: tactical_recharge()
			KEY_X: crouch_toggle = not crouch_toggle
			KEY_1: select_weapon(Weapon.ION)
			KEY_2: select_weapon(Weapon.ARC)
			KEY_3: select_weapon(Weapon.PULSE)
			KEY_4: select_weapon(Weapon.RAIL)
		return
	if event is InputEventScreenTouch:
		last_touch_ms = Time.get_ticks_msec()
		if not event.pressed or event.canceled:
			release_finger(event.index)
			return
		touch = true
		was_captured = false
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		# A press on a tracked index means its release got lost. Drop the stale role first.
		release_finger(event.index)
		handle_pointer(event.position, event.index)
	elif event is InputEventScreenDrag:
		last_touch_ms = Time.get_ticks_msec()
		if not active():
			return
		if event.index == move_finger:
			stick = ((event.position - stick_origin) / 65.0).limit_length()
		elif event.index == look_finger or event.index == fire_finger:
			touch_look(event.index, event.position)
	elif event is InputEventMouseButton and event.pressed:
		if from_touch(event):
			return
		touch = false
		reset_touch()
		if build.active and active() and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			build.rotate_step(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			if active() and build.active:
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
					was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
				build.confirm()
				trigger_armed = false
			elif active():
				# A click asks for pointer lock again. It still fires, so the game works where the lock is not available.
				if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
					was_captured = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
				attack(false)
			else:
				handle_pointer(event.position, -1)
		elif event.button_index == MOUSE_BUTTON_RIGHT and active() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			attack(true)
	elif event is InputEventMouseMotion and active():
		if from_touch(event):
			return
		# Mouse look is never gated by held movement keys, smoothing or aim assist.
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			if touch:
				touch = false
				reset_touch()
			aim(event.screen_relative * 0.0026)

func from_touch(event: InputEvent) -> bool:
	# Browsers send compatibility mouse events after a tap. They must not steal the touch state.
	return event.device == InputEvent.DEVICE_ID_EMULATION or Time.get_ticks_msec() - last_touch_ms < 900

func release_finger(index: int) -> void:
	if index == move_finger:
		move_finger = -1
		stick = Vector2.ZERO
	if index == look_finger:
		look_finger = -1
	if index == fire_finger:
		fire_finger = -1
	look_last.erase(index)

func touch_look(index: int, pos: Vector2) -> bool:
	# The look delta comes from our own last position for this finger, not from event.relative.
	if not look_last.has(index):
		look_last[index] = pos
		return false
	var delta: Vector2 = pos - (look_last[index] as Vector2)
	var h := get_viewport().get_visible_rect().size.y
	if delta.length() > maxf(90.0, h * 0.3):
		look_last[index] = pos
		return false
	if delta.length() < 1.2:
		return false
	look_last[index] = pos
	delta = delta.limit_length(maxf(36.0, h * 0.11))
	# Friction: drags slow down over a target, so they do not slide off it.
	var friction := 0.45 if (assist_k() > 0.0 and not target_info.is_empty() and not bool(target_info.get("assist", true))) else 1.0
	aim(delta * 0.0042 * look_sens * friction)
	return true

func cycle_weapon() -> void:
	for step in range(1, WEAPON_NAMES.size() + 1):
		var nxt := ((weapon + step) % WEAPON_NAMES.size()) as Weapon
		if unlocked_weapons[nxt]:
			select_weapon(nxt)
			play("click")
			break

func cycle_sensitivity() -> void:
	var steps := [0.6, 0.8, 1.0, 1.25, 1.5, 1.8]
	var idx := 0
	for i in range(steps.size()):
		if absf(float(steps[i]) - look_sens) < 0.01:
			idx = (i + 1) % steps.size()
	look_sens = steps[idx]
	save_setting("touch", "look_sens", look_sens)
	play("click")

func save_setting(section: String, key: String, value: Variant) -> void:
	# Load first, so one setting never wipes the others.
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value(section, key, value)
	cfg.save("user://settings.cfg")

func apply_quality() -> void:
	# Low: a 0.75 render scale, no glow, no sun shadows, sparse rain, fewer effect particles, a short view.
	get_viewport().scaling_3d_scale = [0.75, 0.9, 1.0][quality]
	world.detail = quality
	world.sky.glow_enabled = quality > 0
	world.sun.shadow_enabled = quality > 0
	world.sun.directional_shadow_max_distance = [20.0, 28.0, 42.0][quality]
	world.set_rain_quality(quality)
	fx.density = [0.4, 0.7, 1.0][quality]
	view_ahead = [52.0, 64.0, 76.0][quality]
	view_behind = [30.0, 36.0, 44.0][quality]
	Zombies.low_detail = quality == 0

func cycle_quality() -> void:
	quality = (quality + 1) % 3
	apply_quality()
	save_setting("graphics", "quality", quality)
	play("click")

func handle_pointer(at: Vector2, finger: int) -> void:
	if not active():
		if hud.primary.has_point(at):
			menu_action()
		elif phase == "ready" and hud.endless.has_point(at):
			start_endless()
		elif paused and hud.restart.has_point(at):
			get_tree().reload_current_scene()
		elif hud.sens.has_point(at):
			cycle_sensitivity()
		elif hud.gfx.has_point(at):
			cycle_quality()
		elif hud.diff.has_point(at):
			cycle_difficulty()
		elif hud.inv.has_point(at):
			toggle_invincible()
		elif hud.assist.has_point(at):
			cycle_assist()
		elif hud.controls.has_point(at):
			show_help = not show_help
			play("click")
		return
	match hud.action_at(at):
		"Pause": pause_game()
		"Help": show_help = not show_help
		"Action": interact()
		"Light":
			beam.visible = not beam.visible
			play("click")
		"Heal": heal()
		"Grenade": throw_grenade()
		"Pulse": repulse()
		"Jump": jump_requested = true
		"Scope": toggle_scope()
		"Crouch": crouch_toggle = not crouch_toggle
		"Swap": cycle_weapon()
		"Fire":
			fire_finger = finger
			look_last[finger] = at
			if build.active:
				build.confirm()
			else:
				assist_flick()
				attack(false)
		"Build": build.toggle()
		"Rotate": build.rotate_step()
		"Build0", "Build1", "Build2", "Build3", "Build4", "Build5", "Build6":
			build.select(int(hud.action_at(at).substr(5, 1)))
		_:
			if at.x < get_viewport().get_visible_rect().size.x * 0.42:
				# The left side only ever moves. A second left thumb never becomes look.
				if move_finger < 0:
					move_finger = finger
					stick_origin = at
					stick = Vector2.ZERO
			elif look_finger < 0:
				look_finger = finger
				look_last[finger] = at

func menu_action() -> void:
	if phase in ["won", "lost"]:
		get_tree().reload_current_scene()
	else:
		start_or_resume()

func aim(change: Vector2) -> void:
	if scoped:
		change *= 0.38
	player.rotate_y(-change.x)
	camera.rotation.x = clampf(camera.rotation.x - change.y, -1.32, 1.32)
	sway += Vector2(change.x, change.y) * 6.0
	sway = sway.limit_length(1.0)

func cycle_assist() -> void:
	assist_level = (assist_level + 1) % 4
	save_setting("touch", "assist", assist_level)
	play("click")

func nearby_station() -> Dictionary:
	for st in stations:
		if flat_distance(player.position, st.pos) < 1.7:
			return st
	return {}

func station_hint(st: Dictionary) -> String:
	if st.kind == "ammo":
		if rounds >= cells_cap():
			return "Cell locker: your cells are full"
		if score < AMMO_COST:
			return "Cell locker: need %d score" % AMMO_COST
		return "Refill cells to %d (%d score)" % [cells_cap(), AMMO_COST]
	if weapon_level[weapon] > 0:
		return "%s is upgraded" % WEAPON_NAMES[weapon]
	if score < UPGRADE_COST:
		return "Upgrade bench: need %d score" % UPGRADE_COST
	return "Upgrade %s damage (%d score)" % [WEAPON_NAMES[weapon], UPGRADE_COST]

func buy(st: Dictionary) -> void:
	if st.kind == "ammo":
		if rounds >= cells_cap():
			say("Your cells are full.")
			play("click")
			return
		if score < AMMO_COST:
			say("You need %d score for energy cells." % AMMO_COST)
			play("click")
			return
		score -= AMMO_COST
		rounds = cells_cap()
		say("Cells refilled to %d." % cells_cap())
	else:
		if weapon_level[weapon] > 0:
			say("%s is already upgraded." % WEAPON_NAMES[weapon])
			play("click")
			return
		if score < UPGRADE_COST:
			say("You need %d score for an upgrade." % UPGRADE_COST)
			play("click")
			return
		score -= UPGRADE_COST
		weapon_level[weapon] = 1
		refresh_weapon_glow()
		say("%s upgraded. It does more damage." % WEAPON_NAMES[weapon])
	play("buy")

# ---------------------------------------------------------------- Difficulty and supplies

func dv(key: String) -> float:
	return float(DIFF_TABLE[difficulty][key])

func start_cells(for_mode: String) -> int:
	return int(round((ENDLESS_CELLS if for_mode == "endless" else CAMPAIGN_CELLS) * dv("start_cells")))

func cells_cap() -> int:
	return int(round(CELL_CAP * dv("cap")))

func add_cells(amount: int) -> int:
	# Every cell source goes through here: the difficulty scales it, and the cap limits it.
	var before := rounds
	rounds = mini(cells_cap(), rounds + int(round(amount * dv("cells"))))
	return rounds - before

func add_grenades(amount: int) -> void:
	# Fractions carry over, so 0.5 per pickup gives one grenade every second pickup.
	grenade_credit += amount * dv("grenades")
	var whole := int(floor(grenade_credit + 0.0001))
	grenades += whole
	grenade_credit -= whole

func add_score(amount: int) -> void:
	score += int(round(amount * dv("score")))

func mag_size(i: int) -> int:
	# Whole shots only. The Arc Blaster keeps its two-cell cost per shot.
	var cost: int = SHOT_COST[i]
	var shots := maxi(1, int(round(float(MAGAZINE_SIZE[i]) * dv("mag") / cost)))
	return shots * cost

func full_magazines() -> Array:
	var out := []
	for i in range(MAGAZINE_SIZE.size()):
		out.append(mag_size(i))
	return out

func chase_cap() -> float:
	# Outside a lunge, robots stay under the 5.3 m/s walk speed. Nightmare allows 5.4.
	return 5.4 if difficulty == 3 else CHASE_CAP

func set_difficulty(d: int, save := false) -> void:
	difficulty = clampi(d, 0, 3)
	for i in range(magazine.size()):
		magazine[i] = mini(int(magazine[i]), mag_size(i))
	rounds = mini(rounds, cells_cap())
	world.lurker_chance = 0.45 if difficulty == 3 else 0.26
	if save:
		save_setting("gameplay", "difficulty", difficulty)

func set_invincible(on: bool, save := false) -> void:
	invincible = on
	if save:
		save_setting("gameplay", "invincible", on)

func toggle_invincible() -> void:
	set_invincible(not invincible, true)
	play("click")

func best_key() -> String:
	return "best_%s" % mode

func save_best() -> void:
	# Invincible runs are for fun: they never set a best score.
	if invincible or test_instant_shots:
		return
	if score > best_score:
		best_score = score
		save_setting("scores", best_key(), best_score)

func load_best() -> void:
	var cfg := ConfigFile.new()
	best_score = 0
	if cfg.load("user://settings.cfg") == OK:
		best_score = int(cfg.get_value("scores", best_key(), 0))

# ---------------------------------------------------------------- Loose props

func make_prop(kind: String, at: Vector3, chunk_idx := -1) -> void:
	# Small loose props the Repulse Pulse and blasts throw around. They sleep until something hits them.
	var rb := RigidBody3D.new()
	rb.collision_layer = 8
	rb.collision_mask = 1 | 8
	var shape := CollisionShape3D.new()
	match kind:
		"can":
			rb.mass = 0.4
			var cs := CylinderShape3D.new()
			cs.radius = 0.06
			cs.height = 0.16
			shape.shape = cs
			World.mesh_cyl(rb, Vector3.ZERO, 0.06, 0.06, 0.16, Color("#8a3a2a") if randf() < 0.5 else Color("#5d6b70"), "", 12)
		"barrel":
			rb.mass = 6.0
			var cs := CylinderShape3D.new()
			cs.radius = 0.28
			cs.height = 0.85
			shape.shape = cs
			World.mesh_cyl(rb, Vector3.ZERO, 0.28, 0.28, 0.85, Color("#3f5a55"), "concrete", 16)
			for y in [-0.3, 0.0, 0.3]:
				World.mesh_cyl(rb, Vector3(0, y, 0), 0.29, 0.29, 0.03, Color("#2e3b38"), "", 16)
		_:
			rb.mass = 2.0
			var bs := BoxShape3D.new()
			bs.size = Vector3(0.42, 0.32, 0.36)
			shape.shape = bs
			World.mesh_box(rb, Vector3.ZERO, Vector3(0.42, 0.32, 0.36), Color("#6a5138"), "wood")
			World.mesh_box(rb, Vector3(0, 0.0, 0.182), Vector3(0.44, 0.04, 0.01), Color("#4d3a28"))
	rb.add_child(shape)
	add_child(rb)
	rb.position = at + Vector3.UP * (0.45 if kind == "barrel" else 0.2)
	rb.rotation.y = randf() * TAU
	rb.set_meta("chunk", chunk_idx)
	rb.sleeping = true
	props.append(rb)

func spawn_props_campaign() -> void:
	var spots := [[Vector3(-3.3, 0, -3.0), "can"], [Vector3(3.4, 0, -8.5), "crate"], [Vector3(-3.2, 0, -13.5), "can"],
		[Vector3(3.3, 0, -21.0), "barrel"], [Vector3(-3.4, 0, -28.5), "crate"], [Vector3(3.2, 0, -35.0), "can"],
		[Vector3(-3.3, 0, -40.0), "barrel"], [Vector3(2.8, 0, 3.5), "can"]]
	for s in spots:
		make_prop(s[1], s[0])

func clear_props() -> void:
	for rb in props:
		if is_instance_valid(rb):
			rb.queue_free()
	props.clear()

func cycle_difficulty() -> void:
	set_difficulty((difficulty + 1) % 4, true)
	play("click")

func set_text(l: Label3D, value: String) -> void:
	# Label text changes rebuild the label mesh. Only write when the text changes.
	if l.text != value:
		l.text = value

func update_station_labels() -> void:
	var use_key := "USE" if touch else "E"
	for st in stations:
		var label = st.get("label")
		if label == null or not is_instance_valid(label):
			continue
		var lbl := label as Label3D
		if st.kind == "ammo":
			set_text(lbl, "CELL LOCKER\n[%s] REFILL CELLS: %d SCORE" % [use_key, AMMO_COST])
			lbl.modulate = World.AMBER if score >= AMMO_COST else World.IVORY
		else:
			var done: bool = weapon_level[weapon] > 0
			set_text(lbl, "UPGRADE BENCH\n%s" % ("%s: UPGRADED" % WEAPON_NAMES[weapon].to_upper() if done else "[%s] DAMAGE UP: %d SCORE" % [use_key, UPGRADE_COST]))
			lbl.modulate = World.GREEN if done else (World.AMBER if score >= UPGRADE_COST else World.IVORY)

func refresh_weapon_glow() -> void:
	for i in weapon_models.size():
		var up: bool = weapon_level[i] > 0
		weapon_models[i].scale = Vector3.ONE * (1.06 if up else 1.0)

func objective_hint() -> String:
	if mode == "endless":
		if dawn_left > 0.0:
			return "DAWN: Restock at the safe house"
		if threat == 2 or spike_left > 0:
			return "WAVE %02d  //  %d M  —  Robots hunt you. Fight, or break their line of sight" % [endless_wave, endless_distance]
		return "WAVE %02d  //  %d M  —  Walk north. Outrun robots, or %s behind cover to hide" % [endless_wave, endless_distance, "crouch" if touch else "hold Ctrl and crouch"]
	if campaign.layout.is_empty():
		return ""
	return campaign.objective_line()

func side_line() -> String:
	if mode != "campaign" or campaign.layout.is_empty():
		return ""
	return campaign.side_line()

func context_hint() -> String:
	var st := nearby_station()
	if not st.is_empty():
		return station_hint(st)
	if mode == "endless" or campaign.layout.is_empty():
		return ""
	var h: String = campaign.context_hint()
	if h != "":
		return h
	return build.hint()

func interact() -> void:
	if mode == "campaign" and not campaign.layout.is_empty():
		var ln: Dictionary = campaign.nearby_loot()
		if not ln.is_empty():
			campaign.interact()
			return
	if not nearby_station().is_empty():
		buy(nearby_station())
		return
	if mode != "campaign" or campaign.layout.is_empty():
		return
	if campaign.interact():
		return
	build.interact()

func heal() -> void:
	if kits > 0 and hp < 100:
		kits -= 1
		hp = minf(100, hp + 45)
		say("Medical kit used.")
		play("pick")
	elif kits == 0:
		say("No medical kits.")

func throw_grenade() -> void:
	if grenades <= 0:
		say("No grenades.")
		return
	if not invincible:
		grenades -= 1
	throw_anim = 0.45
	var forward := -camera.global_transform.basis.z
	var start := camera.global_position + forward * 0.65
	var node := Node3D.new()
	node.position = start
	add_child(node)
	World.mesh_sphere(node, Vector3.ZERO, 0.11, Color("#495e46"))
	World.mesh_cyl(node, Vector3(0, 0.11, 0), 0.04, 0.04, 0.06, Color("#e6a953"))
	projectiles.append({
		"node": node,
		"vel": forward * GRENADE_SPEED + Vector3.UP * 3.8,
		"fuse": GRENADE_FUSE,
		"blast": false,
	})
	play("swing")

func zombie_center(zombie: Dictionary) -> Vector3:
	var body := zombie.body as CharacterBody3D
	return body.position + Vector3.UP * float(zombie.aim_h) + body.transform.basis.z * float(zombie.aim_fwd)

func hit_zombie(zombie: Dictionary, dmg: int, push: Vector3, at: Vector3, blast := false) -> bool:
	zombie.hp -= dmg
	zombie.hit = maxf(float(zombie.hit), 0.22)
	zombie.revealed = true
	alert_zombie(zombie, player.position)
	zombie.flinch = clampf(0.45 + dmg * 0.25, 0.45, 1.0)
	# A hit staggers the robot and breaks a lunge wind-up, so close fights stay fair. The boss shrugs most of it off.
	var heavy: bool = zombie.kind == "boss"
	zombie.stagger = maxf(float(zombie.stagger), (0.9 if blast else 0.3 + dmg * 0.15) * (0.25 if heavy else 1.0))
	if not heavy:
		zombie.windup_t = 0.0
		if float(zombie.lunge_t) > 0.0:
			zombie.lunge_t = 0.0
			zombie.lunge_cd = maxf(float(zombie.lunge_cd), 1.0)
	zombie.knock = (zombie.knock as Vector3) + Vector3(push.x, 0, push.z) * (0.3 if heavy else 1.25)
	add_score(10)
	var spray := Vector3(push.x, 0.4, push.z).normalized()
	fx.burst(at, spray, "spark", 8 + dmg * 4)
	fx.burst(at, spray, "metal", 4 + dmg * 2)
	if randf() < 0.5:
		fx.burst(at, Vector3.UP, "smoke", 3)
	var body := zombie.body as CharacterBody3D
	if randf() < 0.25:
		fx.splat(body.position + Vector3(push.x, 0, push.z).normalized() * randf_range(0.4, 1.3), randf_range(0.3, 0.55))
	if zombie.hp <= 0:
		kill_zombie(zombie, push, blast)
		return true
	update_zombie_bar(zombie)
	play_voice(zombie, "growl_c", 1.25)
	return false

func kill_zombie(zombie: Dictionary, push: Vector3, blast := false) -> void:
	enemies.erase(zombie)
	set_rig_overlay(zombie.rig, null)
	if is_same(zombie, target_z):
		Zombies.set_outline(zombie.rig, null)
		target_z = {}
		target_info = {}
	var body := zombie.body as CharacterBody3D
	var death_pos := body.position
	var flat := Vector3(push.x, 0, push.z)
	body.collision_layer = 0
	body.collision_mask = 0
	(zombie.bar as Sprite3D).hide()
	(zombie.tag as Label3D).hide()
	if flat.length() > 0.01:
		body.rotation.y = atan2(-flat.x, -flat.z)
	var corpse := {"body": body, "rig": zombie.rig, "kind": zombie.kind, "t": 0.0, "side": zombie.side, "parts": []}
	# The head pops off and rolls away as the frame collapses.
	var head := zombie.rig.head as Node3D
	if is_instance_valid(head) and randf() < 0.7:
		var xf := head.global_transform
		head.get_parent().remove_child(head)
		add_child(head)
		head.global_transform = xf
		corpse["head"] = head
		corpse["head_vel"] = flat.normalized() * randf_range(1.5, 3.0) + Vector3.UP * randf_range(2.0, 3.5)
	if blast:
		# Blasts tear the arms off and throw them.
		for sh in zombie.rig.shoulders:
			if sh != null and is_instance_valid(sh) and randf() < 0.65:
				var part := sh as Node3D
				var pxf := part.global_transform
				part.get_parent().remove_child(part)
				add_child(part)
				part.global_transform = pxf
				corpse.parts.append({"node": part, "vel": flat.normalized() * randf_range(3.0, 6.0) + Vector3(randf_range(-1.5, 1.5), randf_range(3.0, 5.5), randf_range(-1.5, 1.5)),
					"spin": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))})
	corpses.append(corpse)
	play_voice(zombie, "power_down", 1.0)
	fx.burst(death_pos + Vector3.UP * 1.0, Vector3.UP, "spark", 18)
	fx.burst(death_pos + Vector3.UP * 0.9, Vector3.UP, "metal", 12)
	fx.burst(death_pos + Vector3.UP * 0.8, Vector3.UP, "smoke", 6)
	fx.splat(death_pos + (flat.normalized() * 0.7 if flat.length() > 0.01 else Vector3.ZERO), randf_range(0.7, 1.1))
	on_zombie_killed(death_pos, zombie.lurker, zombie.kind)

func detonate_grenade(at: Vector3, blast_range := GRENADE_RANGE, center_dmg := 4, tint := Color("#ff9b42")) -> void:
	var energy := tint != Color("#ff9b42")
	fx.explode(at, blast_range, energy)
	play("blast_e" if energy else "blast")
	make_noise(at, 30.0)
	var pd := camera.global_position.distance_to(at)
	# Camera: strong shake within 6 m, a short FOV punch, a screen flash, and a ringing low-pass very close.
	shake = maxf(shake, clampf(1.5 - pd / 8.0, 0.12, 1.3))
	fov_punch = maxf(fov_punch, clampf(4.0 - pd * 0.18, 0.0, 4.0))
	blast_flash = maxf(blast_flash, clampf(1.0 - pd / 12.0, 0.0, 1.0))
	if pd < 5.0:
		ring_t = 2.2
		play("ring")
	var hit_any := false
	for zombie in enemies.duplicate():
		var body := zombie.body as CharacterBody3D
		var dist := body.position.distance_to(at)
		if dist <= blast_range:
			hit_any = true
			var push := body.position - at
			push.y = 0
			push = push.normalized() * (9.0 - dist)
			zombie.lift_t = 0.2
			zombie.vy = 3.0 * (1.0 - dist / blast_range) + 0.8
			hit_zombie(zombie, center_dmg if dist <= 2.8 else 2, push, body.position + Vector3.UP, true)
	for drum in drums:
		if not drum.exploded and (drum.position as Vector3).distance_to(at) <= blast_range:
			drum.exploded = true
			if is_instance_valid(drum.node):
				drum.node.queue_free()
			detonate_grenade(drum.position + Vector3(0, 0.45, 0), 5.5, 4, CELL_TINT)
	for pr in props:
		var rb := pr as RigidBody3D
		if is_instance_valid(rb) and rb.global_position.distance_to(at) < blast_range + 2.0:
			var away := (rb.global_position - at).normalized()
			rb.apply_central_impulse((away + Vector3.UP * 0.8) * rb.mass * 9.0)
	if mode == "campaign" and not campaign.nest.is_empty() and flat_distance(campaign.nest.pos, at) < blast_range + 1.0:
		campaign.damage_nest(center_dmg * 2.0, at)
		hit_any = true
	if hit_any:
		hud.hit_mark = 0.24

func tick_projectiles(dt: float) -> void:
	var active_list: Array[Dictionary] = []
	for item in projectiles:
		var node := item.node as Node3D
		item.fuse -= dt
		var vel: Vector3 = item.vel
		vel.y -= 18.0 * dt
		var next_pos: Vector3 = node.position + vel * dt
		if next_pos.y <= 0.14:
			next_pos.y = 0.14
			vel.y = absf(vel.y) * 0.28
			vel.x *= 0.55
			vel.z *= 0.55
		else:
			var ray := PhysicsRayQueryParameters3D.create(node.position, next_pos, 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty():
				next_pos = hit.position + hit.normal * 0.14
				vel = vel.bounce(hit.normal) * 0.35
		node.position = next_pos
		node.rotation.x += dt * 7.0
		item.vel = vel
		if item.fuse <= 0:
			var pos := node.position
			node.queue_free()
			detonate_grenade(pos)
		else:
			active_list.append(item)
	projectiles = active_list

func select_weapon(next: Weapon) -> void:
	if not unlocked_weapons[next]:
		say(WEAPON_NAMES[next] + " not found yet.")
		return
	if scoped and next != weapon:
		toggle_scope()
		camera.fov = VIEW_FOV
	if next != weapon:
		# A swap cancels the recharge and any rail charge-up. The new weapon rises into view.
		if reload_left[weapon] > 0.0:
			reload_left[weapon] = 0.0
		charge_t = 0.0
		switch_t = 0.25
	weapon = next
	for i in weapon_models.size():
		weapon_models[i].visible = i == weapon
	lamp_flash.light_color = WEAPON_TINTS[weapon]
	lamp_flash.position = muzzles[weapon]
	if muzzle_sprite != null:
		muzzle_sprite.position = muzzles[weapon] + Vector3(0, 0, -0.03)
		muzzle_sprite.modulate = (WEAPON_TINTS[weapon] as Color).lightened(0.45)
	if flare_sprite != null:
		flare_sprite.position = muzzles[weapon] + Vector3(0, 0, -0.03)
		flare_sprite.modulate = Color((WEAPON_TINTS[weapon] as Color).lightened(0.3), 0.8)

func toggle_scope() -> void:
	if weapon == Weapon.RAIL:
		scoped = not scoped
		play("click")

func start_recharge(i: int, tactical := false) -> void:
	# A tactical recharge (cells left in the capacitor) is faster than an empty one.
	reload_left[i] = float(RELOAD_TIME[i]) * (0.6 if tactical else 1.0)
	reload_total[i] = reload_left[i]
	if i == weapon:
		audio.recharge.pitch_scale = 1.0 / float(reload_total[i])
		play("recharge")

func tactical_recharge() -> void:
	if reload_left[weapon] > 0.0 or vent_t > 0.0 or int(magazine[weapon]) >= mag_size(weapon):
		return
	if weapon != Weapon.ION and rounds <= loaded_rounds():
		dry_t = 1.0
		play("dry")
		return
	start_recharge(weapon, int(magazine[weapon]) > 0)

func loaded_rounds() -> int:
	# The Ion Pistol is a self-charging sidearm. Its capacitor never draws from the shared cells.
	if weapon == Weapon.ION:
		return magazine[weapon]
	# The other capacitors draw from the same finite supply; switching does not duplicate cells.
	return mini(rounds, magazine[weapon])

func tick_reload(dt: float) -> void:
	for i in WEAPON_NAMES.size():
		if reload_left[i] > 0.0:
			if i == weapon and sprinting:
				# Sprinting cancels the recharge. It starts again when you stop.
				reload_left[i] = 0.0
				continue
			reload_left[i] = maxf(0.0, reload_left[i] - dt)
			if reload_left[i] == 0.0:
				magazine[i] = mag_size(i)
				if i == weapon:
					play("reload")
		elif i == weapon and not sprinting and magazine[i] < SHOT_COST[i] and (i == Weapon.ION or rounds >= SHOT_COST[i]):
			start_recharge(i)

func attack(melee: bool) -> void:
	if melee:
		repulse()
		return
	if build.active:
		return
	if attack_delay > 0 or vent_t > 0.0 or charge_t > 0.0:
		return
	var cost: int = SHOT_COST[weapon]
	if not free_cells() and ((weapon != Weapon.ION and rounds < cost) or loaded_rounds() < cost):
		# Dry fire: a click and the NO CHARGE hint.
		attack_delay = 0.25
		dry_t = 1.2
		play("dry")
		if weapon != Weapon.ION and rounds < cost:
			say("The Arc Blaster needs 2 cells." if rounds > 0 else "No cells. Switch to the self-charging Ion Pistol (1), or find energy cells.")
		return
	if weapon == Weapon.RAIL:
		# Rail Rifle: a 0.35 s charge-up with a rising whine, then the shot.
		charge_t = RAIL_CHARGE
		attack_delay = RAIL_CHARGE + float(FIRE_DELAY[Weapon.RAIL])
		play("rail_charge")
		return
	fire_now()

func free_cells() -> bool:
	return has_power("infinite") or invincible

func fire_now() -> void:
	var w := weapon
	var cost: int = SHOT_COST[w]
	if not free_cells():
		if w != Weapon.ION:
			rounds -= cost
		magazine[w] -= cost
		if magazine[w] < cost and (w == Weapon.ION or rounds >= cost):
			start_recharge(w)
	shots_fired += 1
	var rate_k := 0.65 if has_power("overcharge") else 1.0
	if w != Weapon.RAIL:
		attack_delay = float(FIRE_DELAY[w]) * rate_k
	else:
		attack_delay = float(FIRE_DELAY[w]) * rate_k
	heat[w] = float(heat[w]) + float(HEAT_SHOT[w])
	if float(heat[w]) >= 1.0 and not invincible:
		heat[w] = 1.0
		vent_t = VENT_TIME
		play("vent")
		play("beep")
		say("Overheat. The weapon vents.")
	heat[w] = minf(1.0, float(heat[w]))
	# Recoil: a spring kick with a learnable drift on the carbine. Crouch and scope reduce it.
	var k := (0.6 if crouched else 1.0) * (0.5 if scoped else 1.0)
	if elapsed - last_shot > 0.35:
		burst_n = 0
	var drift: float = randf_range(-1.0, 1.0) * float(RECOIL_DRIFT[w])
	if w == Weapon.PULSE:
		drift = float(CARBINE_PATTERN[burst_n % CARBINE_PATTERN.size()]) * float(RECOIL_DRIFT[w])
	burst_n += 1
	last_shot = elapsed
	recoil_vel += Vector2(drift, float(RECOIL_KICK[w])) * k * 20.0
	kick = float(RECOIL[w]) * k
	vm_roll = randf_range(-1.0, 1.0) * float(RECOIL[w]) * 0.12
	coil_flash = 1.0
	flash_t = 0.045
	muzzle_sprite.scale = Vector3.ONE * randf_range(0.75, 1.15) * (1.5 if w == Weapon.RAIL else 1.0)
	flare_sprite.scale = Vector3(randf_range(2.2, 3.2), 0.35, 1.0) * (1.4 if w == Weapon.RAIL else 1.0)
	bloom_deg = minf(6.0, bloom_deg + float(BLOOM_DEG[w]))
	if w == Weapon.RAIL:
		fov_punch -= 1.0
	shake = maxf(shake, 0.04 * float(RECOIL[w]))
	var snd := audio[SHOT_SOUNDS[w]] as AudioStreamPlayer
	snd.pitch_scale = randf_range(0.95, 1.05) * (0.88 if has_power("overcharge") else 1.0)
	snd.play()
	# The tail is dry inside buildings and long outdoors.
	var up := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + Vector3.UP * 8.0, 1))
	var tail := audio["tail"] as AudioStreamPlayer
	tail.volume_db = -22.0 if not up.is_empty() else -9.0
	tail.pitch_scale = [1.15, 0.8, 1.25, 0.7][w]
	tail.play()
	if touch:
		Input.vibrate_handheld(20)
	make_noise(player.position, NOISE[w])
	fire_bolts(w)

func fire_bolts(w: int) -> void:
	var origin := camera.global_position
	var fwd := -camera.global_transform.basis.z
	var muzzle := hand.to_global(muzzles[w])
	# A wall between the eye and the emitter: the bolt starts at the eye, so it never skips through.
	if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin, muzzle, 1)).is_empty():
		muzzle = origin
	# The bolt flies from the eye along the crosshair. Its visual starts at the emitter and converges.
	var base_dir := fwd
	if touch and assist_k() > 0.0:
		base_dir = magnet_dir(origin, fwd, w)
	var volley := {}
	var dmg := int(DAMAGE[w]) + int(weapon_level[w])
	if has_power("overcharge"):
		dmg *= 2
	var count := ARC_PELLETS if w == Weapon.ARC else 1
	for i in range(count):
		var dir := base_dir
		var spread := shot_spread()
		if not test_instant_shots and spread > 0.0:
			dir = cone(dir, spread)
		fire_bolt(muzzle, dir, w, 1 if w == Weapon.ARC else dmg, volley, dmg, origin)
	if w == Weapon.RAIL:
		fx.beam(muzzle, trace_end(origin, base_dir, float(BOLT_RANGE[w])), Color("#dff4ff"), 0.15)

func magnet_dir(origin: Vector3, dir: Vector3, w: int) -> Vector3:
	# Touch bullet magnetism: a shot that would miss bends to the center of a robot within about 4 degrees.
	# A shot that already hits keeps its line, so critical hits still need the optics.
	if not target_query(origin, dir, float(EFFECTIVE_RANGE[w])).is_empty():
		return dir
	var best := deg_to_rad(4.0) * (2.0 if assist_level == 3 else 1.0)
	var out := dir
	for z in enemies:
		if z.dormant:
			continue
		var c := lead_point(z, origin, w)
		var to := c - origin
		var d := to.length()
		if d < 0.5 or d > float(EFFECTIVE_RANGE[w]):
			continue
		var ang := dir.angle_to(to)
		if ang < best and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin, c, 1)).is_empty():
			best = ang
			out = to / d
	return out

func cone(dir: Vector3, spread: float) -> Vector3:
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	var b := Basis.looking_at(dir, up)
	var ang := randf() * TAU
	var r := tan(spread * sqrt(randf()))
	return (dir + b.x * cos(ang) * r + b.y * sin(ang) * r).normalized()

func aim_point(origin: Vector3, fwd: Vector3, reach: float) -> Vector3:
	var end := origin + fwd * reach
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin, end, 1))
	var best: float = reach if hit.is_empty() else origin.distance_to(hit.position)
	var info := target_query(origin, fwd, best, true)
	if not info.is_empty():
		best = minf(best, float(info.dist))
	return origin + fwd * best

func trace_end(from: Vector3, dir: Vector3, reach: float) -> Vector3:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * reach, 1))
	return from + dir * reach if hit.is_empty() else hit.position

func shot_spread() -> float:
	# Spread is a cone in degrees. Movement, sprint, air and sustained fire add bloom.
	var deg: float = float(SPREAD_DEG[weapon]) + bloom_deg
	var sp := Vector2(player.velocity.x, player.velocity.z).length()
	deg += clampf(sp / 5.3, 0.0, 1.0) * 1.2 + (1.3 if sprinting else 0.0) + (2.5 if not player.is_on_floor() else 0.0)
	if crouched:
		deg *= 0.6
	if scoped:
		deg *= 0.15
	return deg_to_rad(deg)

func falloff(w: int, dist: float) -> float:
	var f: Vector3 = FALLOFF[w]
	if dist <= f.x:
		return 1.0
	return lerpf(1.0, f.z, clampf((dist - f.x) / (f.y - f.x), 0.0, 1.0))

func effective_range() -> float:
	return float(EFFECTIVE_RANGE[weapon])

# ---------------------------------------------------------------- Repulse Pulse

func pulse_recharge() -> float:
	return [6.0, 8.0, 10.0, 12.0][difficulty]

func repulse() -> void:
	if pulse_cd > 0.0:
		# Still recharging: a dull click and a shake of the meter.
		play("dull")
		pulse_shake = 0.35
		return
	pulse_cd = pulse_recharge()
	pulse_anim = 0.4
	pulse_lines = 0.35
	play("pulse")
	shake = maxf(shake, 0.35)
	recoil_vel += Vector2(0.0, 0.25)
	var at := player.position
	fx.pulse_wave(at + Vector3.UP * 0.05, PULSE_RADIUS)
	make_noise(at, 20.0)
	var fwd := -camera.global_transform.basis.z
	var flat_fwd := Vector3(fwd.x, 0, fwd.z).normalized()
	for zombie in enemies.duplicate():
		var body := zombie.body as CharacterBody3D
		var to: Vector3 = body.position - at
		to.y = 0
		var d := to.length()
		var dir := to.normalized() if d > 0.01 else -flat_fwd
		var in_cone := dir.dot(flat_fwd) > cos(deg_to_rad(PULSE_CONE * 0.5))
		var reach := PULSE_CONE_RADIUS if in_cone else PULSE_RADIUS
		if d > reach:
			continue
		var k := 1.0 - d / reach
		var force := lerpf(4.0, 15.0, k) * (1.35 if in_cone else 1.0)
		zombie.knock = (zombie.knock as Vector3) + dir * force
		zombie.vy = 2.5 * k + 1.2
		zombie.lift_t = 0.18
		zombie.dormant = false
		zombie.revealed = true
		zombie.stun = maxf(float(zombie.stun), PULSE_STUN)
		zombie.stun_kind = "pulse"
		zombie.wall_hit = false
		zombie.flinch = 1.0
		if d <= 2.5:
			hit_zombie(zombie, 1, dir * 2.0, zombie_center(zombie))
	for drum in drums:
		if drum.exploded:
			continue
		var dp: Vector3 = drum.position
		var dd := flat_distance(dp, at)
		if dd <= PULSE_RADIUS:
			if dd < 2.6:
				drum.exploded = true
				if is_instance_valid(drum.node):
					drum.node.queue_free()
				detonate_grenade(dp + Vector3(0, 0.45, 0), 5.5, 4, CELL_TINT)
			elif is_instance_valid(drum.node) and not drum.get("tipped", false):
				drum.tipped = true
				var tw := create_tween()
				var side := (dp - at).normalized()
				tw.tween_property(drum.node, "rotation", Vector3(side.z * 1.5, 0, -side.x * 1.5), 0.3).set_ease(Tween.EASE_OUT)
	for item in projectiles:
		var node := item.node as Node3D
		var off := node.position - at
		if off.length() < PULSE_CONE_RADIUS:
			item.vel = (item.vel as Vector3) + (off.normalized() + Vector3.UP * 0.4) * 9.0
	for pr in props:
		var rb := pr as RigidBody3D
		if is_instance_valid(rb):
			var off := rb.global_position - at
			if off.length() < PULSE_CONE_RADIUS:
				var kk := 1.0 - off.length() / PULSE_CONE_RADIUS
				rb.apply_central_impulse((Vector3(off.x, 0, off.z).normalized() + Vector3.UP * 0.6) * rb.mass * (3.0 + 7.0 * kk))
				rb.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * rb.mass * 0.6)

# ---------------------------------------------------------------- Targeting

func zombie_head(zombie: Dictionary) -> Vector3:
	var body := zombie.body as CharacterBody3D
	var size: float = zombie.size
	if zombie.kind == "crawler":
		return body.position + Vector3.UP * 0.45 + body.transform.basis.z * 0.85
	return body.position + Vector3.UP * (1.64 * size) + body.transform.basis.z * (0.22 * size)

func seg_hit(p: Vector3, seg: Vector3, c: Vector3, radius: float, squash: bool) -> float:
	var len2 := seg.length_squared()
	var t := 0.0 if len2 < 0.000001 else clampf((c - p).dot(seg) / len2, 0.0, 1.0)
	var m := c - (p + seg * t)
	if squash:
		m.y *= 0.6
	return t if m.length() < radius else -1.0

func target_query(origin: Vector3, fwd: Vector3, max_d := 100.0, include_dormant := false) -> Dictionary:
	# The robot under the crosshair, with the same hit shapes as the bolts. Walls block it.
	var seg := fwd * max_d
	var best_t := 2.0
	var best: Dictionary = {}
	var crit := false
	for z in enemies:
		if z.dormant and not include_dormant:
			continue
		var size: float = z.size
		var th := seg_hit(origin, seg, zombie_head(z), 0.15 * size, false)
		var tb := seg_hit(origin, seg, zombie_center(z), float([0.32, 0.54, 0.24, 0.30][weapon]) * size, true)
		var tz := th if th >= 0.0 else tb
		if th >= 0.0 and tb >= 0.0:
			tz = minf(th, tb)
		if tz >= 0.0 and tz < best_t:
			best_t = tz
			best = z
			crit = th >= 0.0
	if best.is_empty():
		return {}
	var dist := best_t * max_d
	if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + fwd * maxf(0.0, dist - 0.3), 1)).is_empty():
		return {}
	return {"zombie": best, "dist": dist, "crit": crit, "in_range": dist <= effective_range(), "assist": false}

func target_robot() -> Dictionary:
	# Test and HUD helper: the in-range robot under the crosshair, or an empty Dictionary.
	var info := target_query(camera.global_position, -camera.global_transform.basis.z)
	if info.is_empty() or not info.in_range:
		return {}
	return info.zombie

func update_target() -> void:
	var origin := camera.global_position
	var fwd := -camera.global_transform.basis.z
	var info := target_query(origin, fwd)
	if info.is_empty() and touch and assist_k() > 0.0:
		# Touch: the aim assist picks the robot nearest the crosshair inside its cone.
		var pick := assist_pick(origin, fwd)
		if not pick.is_empty():
			var dd := origin.distance_to(zombie_center(pick))
			info = {"zombie": pick, "dist": dd, "crit": false, "in_range": dd <= effective_range(), "assist": true}
	var z: Dictionary = info.get("zombie", {})
	if not is_same(z, target_z):
		if not target_z.is_empty():
			Zombies.set_outline(target_z.rig, null)
		target_z = z
		outline_state = ""
	if not z.is_empty():
		var state := "far" if not info.in_range else ("crit" if info.crit else "on")
		if state != outline_state:
			outline_state = state
			Zombies.set_outline(z.rig, OUTLINE_COLORS[state])
	target_info = info

func update_tag(zombie: Dictionary, dist: float) -> void:
	var tag := zombie.tag as Label3D
	var targeted := is_same(zombie, target_z)
	var show: bool = not zombie.dormant and (targeted or dist <= 14.0 or zombie.revealed)
	tag.visible = show
	(zombie.bar as Sprite3D).visible = not zombie.dormant and (zombie.revealed or targeted or (dist <= 13.0 and zombie.aggro))
	if show:
		tag.modulate.a = 1.0 if targeted else clampf((20.0 - dist) / 6.0, 0.2, 1.0)

# ---------------------------------------------------------------- Bolts

func fire_bolt(muzzle: Vector3, dir: Vector3, w: int, dmg: int, volley: Dictionary, cap: int, sim_origin := Vector3.INF) -> void:
	# The collision path starts at sim_origin (the eye for the player), so close targets always register.
	var start := muzzle if sim_origin == Vector3.INF else sim_origin
	var bolt := {"pos": start, "vel": dir * float(BOLT_SPEED[w]), "g": float(BOLT_GRAVITY[w]), "travelled": 0.0,
		"range": float(BOLT_RANGE[w]), "weapon": w, "dmg": dmg, "node": null, "age": 0.0,
		"pierce": 1 if w == Weapon.RAIL else 0, "hit": [], "volley": volley, "cap": cap, "vis": muzzle - start}
	if test_instant_shots:
		# Test-only path: the same per-step collision runs to completion in this frame.
		for i in range(400):
			if not step_bolt(bolt, 1.0 / 240.0):
				break
		fx.tracer(muzzle, bolt.pos, WEAPON_TINTS[w])
		return
	# Point blank: the first 3 m resolve in the firing frame.
	if not step_bolt(bolt, 3.0 / float(BOLT_SPEED[w])):
		fx.tracer(muzzle, bolt.pos, WEAPON_TINTS[w])
		return
	bolt.node = fx.bolt_node(WEAPON_TINTS[w], w)
	bolt.node.global_position = muzzle
	bolts.append(bolt)

func step_bolt(bolt: Dictionary, dt: float) -> bool:
	var pos: Vector3 = bolt.pos
	var vel: Vector3 = bolt.vel
	vel.y -= float(bolt.g) * dt
	var seg := vel * dt
	var next := pos + seg
	var seg_len := seg.length()
	var space := get_world_3d().direct_space_state
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos, next, 1))
	var turret_shot: bool = (bolt.volley as Dictionary).has("turret")
	var best_t := 2.0
	if not wall.is_empty():
		best_t = pos.distance_to(wall.position) / maxf(seg_len, 0.0001)
	var w: int = bolt.weapon
	var hit_z: Dictionary = {}
	var crit := false
	var done: Array = bolt.hit
	for zombie in enemies:
		if done.has(zombie.body.get_instance_id()):
			continue
		var center := zombie_center(zombie)
		if center.distance_to(pos) > seg_len + 3.0:
			continue
		var size: float = zombie.size
		var th := seg_hit(pos, seg, zombie_head(zombie), 0.15 * size, false)
		var tb := seg_hit(pos, seg, center, float([0.32, 0.54, 0.24, 0.30][w]) * size, true)
		# An optic hit wins over the body of the same robot.
		var tz := th if th >= 0.0 else tb
		if th >= 0.0 and tb >= 0.0:
			tz = minf(th, tb)
		var is_crit := th >= 0.0 and w != Weapon.ARC
		var weak_hit := false
		if zombie.kind == "boss":
			# Boss weak points: the glowing cores on the back and the shoulders.
			for wn in zombie.rig.get("weak", []):
				if not is_instance_valid(wn):
					continue
				var tw := seg_hit(pos, seg, (wn as Node3D).global_position, 0.11 * size, false)
				if tw >= 0.0 and (tz < 0.0 or tw <= tz + 0.05):
					tz = tw
					weak_hit = true
		if tz >= 0.0 and tz < best_t:
			best_t = tz
			hit_z = zombie
			crit = is_crit or weak_hit
			bolt.weak = weak_hit
	var hit_drum: Dictionary = {}
	for drum in drums:
		if drum.exploded:
			continue
		var dc: Vector3 = drum.position + Vector3.UP * 0.48
		if dc.distance_to(pos) > seg_len + 2.0:
			continue
		var td := seg_hit(pos, seg, dc, 0.42, false)
		if td >= 0.0 and td < best_t:
			best_t = td
			hit_drum = drum
			hit_z = {}
	if best_t <= 1.0:
		var at := pos + seg * best_t
		var travelled := float(bolt.travelled) + seg_len * best_t
		bolt.pos = at
		if not hit_drum.is_empty():
			hit_drum.exploded = true
			if is_instance_valid(hit_drum.node):
				hit_drum.node.queue_free()
			detonate_grenade(hit_drum.position + Vector3(0, 0.45, 0), 5.5, 4, CELL_TINT)
			return false
		if not hit_z.is_empty():
			# Damage falls off with distance. Arc pellets fade to nothing at the end of their range.
			var f := falloff(w, travelled)
			var dmg: int = int(round(float(bolt.dmg) * f))
			if w != Weapon.ARC:
				dmg = maxi(1, dmg)
			if crit:
				dmg *= WEAK_MULT if bool(bolt.get("weak", false)) else CRIT_MULT
				if not turret_shot:
					hud.crit_mark = 0.3
			var id: int = hit_z.body.get_instance_id()
			var volley: Dictionary = bolt.volley
			if w == Weapon.ARC:
				dmg = mini(dmg, int(bolt.cap) - int(volley.get(id, 0)))
				volley[id] = int(volley.get(id, 0)) + maxi(0, dmg)
			impact_sound(at, "ping")
			if dmg > 0:
				if not turret_shot:
					hud.hit_mark = 0.17
					play("hit_confirm")
				var flat := Vector3(vel.x, 0, vel.z).normalized()
				hit_zombie(hit_z, dmg, flat * (1.5 + dmg * 1.3), at)
			else:
				fx.burst(at, -vel.normalized(), "spark", 3)
			if int(bolt.pierce) > 0:
				# Rail bolts pierce one robot and fly on.
				bolt.pierce = int(bolt.pierce) - 1
				done.append(id)
				bolt.pos = at + vel.normalized() * 0.05
				bolt.vel = vel
				bolt.travelled = travelled
				return true
			return false
		var col = wall.get("collider")
		if col != null and is_instance_valid(col) and (col as Object).has_meta("nest") and mode == "campaign" and not turret_shot:
			campaign.damage_nest(float(bolt.dmg), at)
			return false
		fx.burst(at, wall.normal, "spark", 7)
		fx.burst(at, wall.normal, "dust", 3)
		impact_sound(at, "crack")
		if randf() < 0.4:
			fx.splat(at, 0.3)
		return false
	bolt.pos = next
	bolt.vel = vel
	bolt.travelled = float(bolt.travelled) + seg_len
	return float(bolt.travelled) < float(bolt.range)

func impact_sound(at: Vector3, kind: String) -> void:
	if impact_players.is_empty():
		return
	var p := impact_players[impact_i] as AudioStreamPlayer3D
	impact_i = (impact_i + 1) % impact_players.size()
	p.global_position = at
	p.stream = zombie_streams[kind]
	p.pitch_scale = randf_range(0.9, 1.15)
	p.play()

func tick_bolts(dt: float) -> void:
	var kept: Array[Dictionary] = []
	for bolt in bolts:
		bolt.age = float(bolt.age) + dt
		var alive := step_bolt(bolt, dt)
		var node = bolt.node
		if node != null and is_instance_valid(node):
			var n := node as Node3D
			var vel: Vector3 = bolt.vel
			# The visual starts at the emitter and joins the eye-line path within 0.08 s.
			n.global_position = (bolt.pos as Vector3) + (bolt.vis as Vector3) * maxf(0.0, 1.0 - float(bolt.age) / 0.08)
			if vel.length() > 0.1:
				var up := Vector3.UP if absf(vel.normalized().y) < 0.98 else Vector3.RIGHT
				n.global_basis = Basis.looking_at(vel, up)
			if int(bolt.weapon) == Weapon.ARC:
				# Arc pellets crackle: the forks flicker every frame.
				for ch in n.get_children():
					if ch.has_meta("fork"):
						(ch as Node3D).rotation = Vector3(randf_range(-1.2, 1.2), randf_range(-1.2, 1.2), randf() * TAU)
			if not alive:
				n.queue_free()
		if alive:
			kept.append(bolt)
	bolts = kept

func tick_weapon(dt: float) -> void:
	# Heat cools all the time, faster when you stop firing. A full vent ends with some heat left.
	var cool := 0.6 if elapsed - last_shot > 0.4 else 0.32
	for i in range(heat.size()):
		if i == weapon and vent_t > 0.0:
			continue
		heat[i] = maxf(0.0, float(heat[i]) - cool * dt)
	if vent_t > 0.0:
		vent_t -= dt
		if randf() < dt * 14.0:
			fx.burst(hand.to_global(muzzles[weapon] * 0.5 + Vector3(0, 0.06, 0)), Vector3.UP, "vapor", 2)
		if vent_t <= 0.0:
			vent_t = 0.0
			heat[weapon] = 0.35
	elif float(heat[weapon]) > 0.55 and elapsed - last_shot > 0.35 and not vented_puff:
		# Vent hiss after a hot burst.
		vented_puff = true
		fx.burst(hand.to_global(muzzles[weapon] * 0.5 + Vector3(0, 0.06, 0)), Vector3.UP, "vapor", 6)
		play("hiss")
	if elapsed - last_shot < 0.1:
		vented_puff = false
	if charge_t > 0.0:
		if weapon != Weapon.RAIL:
			charge_t = 0.0
		else:
			charge_t -= dt
			if charge_t <= 0.0:
				charge_t = 0.0
				if free_cells() or loaded_rounds() >= int(SHOT_COST[weapon]):
					fire_now()
	# Camera recoil: a spring per weapon. It stacks during sustained fire and settles on release.
	var kk: float = float(RECOIL_K[weapon]) * (0.35 if elapsed - last_shot < 0.15 else 1.0)
	var dd: float = RECOIL_D[weapon]
	var acc := -recoil_pos * kk - recoil_vel * dd
	recoil_vel += acc * dt
	var prev := recoil_pos
	recoil_pos += recoil_vel * dt
	var delta := recoil_pos - prev
	camera.rotation.x = clampf(camera.rotation.x + delta.y, -1.32, 1.32)
	player.rotate_y(-delta.x)
	bloom_deg = move_toward(bloom_deg, 0.0, dt * 4.0)
	fov_punch = move_toward(fov_punch, 0.0, dt * 10.0)
	blast_flash = maxf(0.0, blast_flash - dt * 2.5)
	dry_t = maxf(0.0, dry_t - dt)
	coil_flash = maxf(0.0, coil_flash - dt * 6.0)
	switch_t = maxf(0.0, switch_t - dt)
	pulse_anim = maxf(0.0, pulse_anim - dt)
	pulse_lines = maxf(0.0, pulse_lines - dt)
	pulse_shake = maxf(0.0, pulse_shake - dt)
	if pulse_cd > 0.0:
		pulse_cd = maxf(0.0, pulse_cd - dt)
		if pulse_cd == 0.0:
			play("ready")
	if ring_t > 0.0:
		ring_t = maxf(0.0, ring_t - dt)
		var k := ring_t / 2.2
		lowpass.cutoff_hz = lerpf(20000.0, 500.0, k * k)
		AudioServer.set_bus_effect_enabled(0, lowpass_idx, ring_t > 0.0)

func on_zombie_killed(at: Vector3, was_lurker: bool, kind := "walker") -> void:
	kills += 1
	add_score(100 if kind != "boss" else 1500)
	hud.kill_mark = 0.22
	if mode == "campaign":
		# Destroyed robots leave scrap for building.
		var sc: int = {"brute": 2, "boss": 12}.get(kind, 1)
		if kind == "boss" or randf() < 0.6:
			spawn_drop(at + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)), "scrap", sc)
	if not was_lurker and power_drop_chance > 0.0 and power_pickups.size() < 2 and randf() < power_drop_chance * dv("power"):
		spawn_power_pickup(Vector3(at.x, 0.0, at.z), random_power(randf()), -1, 22.0)
		return
	if was_lurker:
		return
	# Every 4th kill alternates a big cell drop and a supply drop. Other kills drop a small cell orb at 45%.
	if kills % 4 == 0:
		spawn_drop(at, "ammo" if (kills / 4) % 2 == 1 else "carpenter", 0)
	elif randf() < 0.45:
		spawn_drop(at, "cells", 0)

func spawn_drop(at: Vector3, kind: String, amount: int) -> void:
	var tint := Color("#ffd15c")
	var r := 0.24
	match kind:
		"carpenter":
			tint = Color("#6de39b")
		"cells":
			r = 0.15
		"scrap":
			tint = Color("#b9c2c6")
			r = 0.13
	if drops.size() >= 14:
		var old: Dictionary = drops.pop_front()
		if is_instance_valid(old.node):
			old.node.queue_free()
	var node := Node3D.new()
	node.position = at + Vector3(0, 0.75, 0)
	add_child(node)
	# Glowing orbs, no dynamic lights: drops stay cheap on phones.
	var orb := World.mesh_sphere(node, Vector3.ZERO, r, tint)
	orb.material_override = World._glow(tint, 2.2)
	orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.append({"node": node, "kind": kind, "ttl": 16.0, "amount": amount, "y": 0.75 if kind != "scrap" else 0.35})

func tick_drops(dt: float) -> void:
	var kept: Array[Dictionary] = []
	for d in drops:
		var node := d.node as Node3D
		d.ttl -= dt
		if d.ttl <= 0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			continue
		node.rotate_y(dt * 2.5)
		node.position.y = float(d.get("y", 0.75)) + sin(elapsed * 4.0) * 0.12
		var reach := 2.6 if d.kind == "scrap" else 2.0
		if flat_distance(player.position, node.position) < reach:
			match String(d.kind):
				"cells":
					say("Cell drop: +%d energy cells." % add_cells(10))
				"ammo":
					say("Cell drop: +%d energy cells." % add_cells(24))
				"scrap":
					scrap += int(d.amount)
					say("Scrap +%d. You have %d scrap." % [int(d.amount), scrap])
				_:
					if mode == "endless":
						add_grenades(1)
						stamina = 100.0
						say("Supply drop: +1 grenade and full stamina.")
					else:
						boards += 1
						shelter = minf(100.0, shelter + 10.0)
						say("Supply drop: +1 board. The site barricade is stronger.")
			add_score(50 if d.kind == "scrap" else 100)
			play("pick")
			node.queue_free()
		else:
			kept.append(d)
	drops = kept

func stream_chunks() -> void:
	while float(next_chunk) * World.CHUNK_LEN < -player.position.z + view_ahead:
		var cdata: Dictionary = world.build_endless_chunk(next_chunk, endless_rng)
		chunks[next_chunk] = cdata
		for pos: Vector3 in cdata.drums:
			var node := Node3D.new()
			node.position = pos
			add_child(node)
			World.power_cell(node)
			drums.append({"node": node, "position": pos, "exploded": false, "chunk": next_chunk})
		for spot in cdata.lurkers:
			var extra_hp := endless_extra_hp()
			var lz := spawn_zombie(spot.kind, spot.pos, true, extra_hp, minf(0.8, endless_wave * 0.1))
			if spot.has("yaw"):
				(lz.body as Node3D).rotation.y = float(spot.yaw)
		for p in cdata.pickups:
			spawn_endless_pickup(p.pos, next_chunk, String(p.get("kind", "")))
		for pr in cdata.get("props", []):
			make_prop(pr.kind, pr.pos, next_chunk)
		if power_spawns and next_chunk >= 2 and endless_rng.randf() < (0.6 if cdata.get("rich", false) else 0.24) * dv("power"):
			var side: float = -1.0 if endless_rng.randf() < 0.5 else 1.0
			var hp_pos: Vector3 = world.road_point(float(cdata.z) + endless_rng.randf_range(-8.0, 8.0), side * 5.3, 0.0)
			if point_clear(hp_pos):
				spawn_power_pickup(hp_pos, random_power(endless_rng.randf()), next_chunk)
		for st in cdata.stations:
			var entry: Dictionary = st.duplicate()
			entry["chunk"] = next_chunk
			stations.append(entry)
		next_chunk += 1
		map_dirty = true
	var drop_chunks := []
	for idx in chunks:
		var cdata: Dictionary = chunks[idx]
		if float(cdata.z) > player.position.z + view_behind:
			drop_chunks.append(idx)
	for idx in drop_chunks:
		map_dirty = true
		var cdata: Dictionary = chunks[idx]
		if is_instance_valid(cdata.node):
			cdata.node.queue_free()
		chunks.erase(idx)
		world.drop_chunk(idx)
		stations = stations.filter(func(st): return st.get("chunk", -1) != idx)
		drums = drums.filter(func(d):
			if d.get("chunk", -1) == idx:
				if is_instance_valid(d.node):
					d.node.queue_free()
				return false
			return true)
		endless_pickups = endless_pickups.filter(func(pk):
			if pk.chunk == idx:
				if is_instance_valid(pk.node):
					pk.node.queue_free()
				return false
			return true)
		props = props.filter(func(rb):
			if not is_instance_valid(rb):
				return false
			if int(rb.get_meta("chunk", -1)) == idx:
				rb.queue_free()
				return false
			return true)
		power_pickups = power_pickups.filter(func(pk):
			if pk.chunk == idx:
				if is_instance_valid(pk.node):
					pk.node.queue_free()
				return false
			return true)
	if map_dirty:
		build_endless_map()

func spawn_endless_pickup(pos: Vector3, chunk_idx: int, forced := "") -> void:
	var kind := "ammo"
	if forced != "":
		kind = forced
	elif chunk_idx == 1 and not unlocked_weapons[Weapon.ARC]:
		kind = "arc"
	elif chunk_idx == 3 and not unlocked_weapons[Weapon.PULSE]:
		kind = "pulse"
	elif chunk_idx == 5 and not unlocked_weapons[Weapon.RAIL]:
		kind = "rail"
	else:
		var roll := endless_rng.randf()
		if roll < 0.25:
			kind = "medkit"
		elif roll < 0.48:
			kind = "grenade"
		elif roll < 0.62 and not unlocked_weapons[Weapon.ARC]:
			kind = "arc"
		elif roll < 0.72 and not unlocked_weapons[Weapon.PULSE]:
			kind = "pulse"
		elif roll < 0.80 and not unlocked_weapons[Weapon.RAIL]:
			kind = "rail"
	var color := Color("#f0ba72")
	var label_txt := "ENERGY CELLS +16"
	match kind:
		"medkit":
			color = Color("#ff7b6b")
			label_txt = "MED KIT"
		"grenade":
			color = Color("#70b6a4")
			label_txt = "GRENADE"
		"arc":
			color = WEAPON_TINTS[Weapon.ARC]
			label_txt = "ARC BLASTER"
		"pulse":
			color = WEAPON_TINTS[Weapon.PULSE]
			label_txt = "PULSE CARBINE"
		"rail":
			color = WEAPON_TINTS[Weapon.RAIL]
			label_txt = "RAIL RIFLE"
	var node := Node3D.new()
	node.position = pos + Vector3(0, 0.03, 0)
	add_child(node)
	World.supply_case(node, Vector3(0.56, 0.32, 0.42), color.darkened(0.55), World._glow(color, 1.8))
	var lbl := Label3D.new()
	set_text(lbl, label_txt)
	lbl.font_size = 28
	lbl.pixel_size = 0.007
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position.y = 0.75
	lbl.modulate = color
	lbl.outline_size = 5
	lbl.outline_modulate = Color("#0b1012")
	node.add_child(lbl)
	endless_pickups.append({"node": node, "kind": kind, "chunk": chunk_idx})

func point_clear(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.45
	q.shape = s
	q.transform = Transform3D(Basis(), p + Vector3.UP * 0.9)
	q.collision_mask = 1
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return false
	for d in world.ditches:
		if absf(p.z - float(d.z)) < float(d.half) + 0.7 and p.x > float(d.x0) - 0.4 and p.x < float(d.x1) + 0.4:
			return false
	return true

func endless_spawn_point(ahead: bool) -> Vector3:
	# Robots only spawn ahead: on the road ahead, or at the flanks ahead. Never behind the player.
	for attempt in range(6):
		var sz: float = player.position.z - endless_rng.randf_range(22.0, 34.0)
		var u := endless_rng.randf_range(-9.0, 9.0)
		if not ahead:
			sz = player.position.z - endless_rng.randf_range(10.0, 16.0)
			u = (-1.0 if endless_rng.randf() < 0.5 else 1.0) * endless_rng.randf_range(9.0, 13.0)
		var p: Vector3 = world.road_point(sz, u, 0.03)
		if point_clear(p):
			return p
	return world.road_point(player.position.z - 26.0, 0.0, 0.03)

func enemy_cap() -> int:
	# Fewer robots at once on Low, the phone default.
	return [10, 13, 15][quality]

func endless_extra_hp() -> int:
	# Robots gain one health point every third wave, at most three.
	return mini(3, (endless_wave - 1) / 3)

func endless_kind() -> String:
	var r := endless_rng.randf()
	if endless_wave >= 3 and r < 0.18:
		return "crawler"
	if endless_wave >= 2 and r < 0.42:
		return "stalker"
	if r > 0.78:
		return "brute"
	return "walker"

func tick_endless(dt: float) -> void:
	stream_chunks()
	var rz := player.position.z - 12.0
	world.dust.position = Vector3(world.road_x(rz), 1.8, rz)
	var prev_distance := endless_distance
	endless_distance = maxi(endless_distance, int(maxf(0.0, 8.0 - player.position.z)))
	if dawn_left > 0.0:
		tick_dawn(dt, endless_distance - prev_distance)
	else:
		dawn_k = move_toward(dawn_k, 0.0, dt / 6.0)
		# Waves come from distance walked at night. Dawn meters do not count.
		var new_wave := 1 + int((endless_distance - dawn_meters) / 35)
		if new_wave > endless_wave:
			if endless_wave % 3 == 0 and dawn_after != endless_wave:
				begin_dawn()
			else:
				endless_wave = new_wave
				say("Wave %02d. The robots are stronger now." % endless_wave)
				play("round_sting")
	var extra_hp := endless_extra_hp()
	var extra_speed := minf(0.8, endless_wave * 0.12)
	# Director: quiet stretches with wanderers, then a horde spike. Dawn spawns nothing new.
	spike_cd -= dt
	if dawn_left > 0.0:
		spike_left = 0
		spawn_in = maxf(spawn_in, 1.0)
	elif spike_cd <= 0.0 and spike_left == 0:
		spike_left = int(round((3 + endless_wave) * dv("count")))
		spike_spawn = 0.0
		spike_cd = maxf(38.0, endless_rng.randf_range(55.0, 75.0) - endless_wave * 2.0)
		say("A horde comes. Find cover or fight.")
		play("sting")
	if dawn_left > 0.0:
		pass
	elif spike_left > 0:
		spike_spawn -= dt
		if spike_spawn <= 0.0 and enemies.size() < enemy_cap():
			spike_spawn = 1.1
			spike_left -= 1
			var horde := spawn_zombie(endless_kind(), endless_spawn_point(endless_rng.randf() < 0.72), false, extra_hp, extra_speed)
			alert_zombie(horde, player.position)
	else:
		spawn_in -= dt
		var cap := mini(enemy_cap(), int(round(mini(9, 3 + endless_wave) * dv("count"))))
		if enemies.size() < cap and spawn_in <= 0.0:
			var kind: String = "screamer" if (endless_wave >= 2 and endless_rng.randf() < 0.14) else endless_kind()
			spawn_zombie(kind, endless_spawn_point(true), false, extra_hp, extra_speed)
			spawn_in = maxf(3.5, 8.0 - endless_wave * 0.5) * dv("interval")
	var active_pickups: Array[Dictionary] = []
	for pk in endless_pickups:
		var node := pk.node as Node3D
		if not is_instance_valid(node):
			continue
		node.rotate_y(dt * 1.8)
		if flat_distance(player.position, node.position) < 2.2:
			match pk.kind:
				"ammo":
					say("Found energy cells: +%d." % add_cells(24))
				"medkit":
					kits += 1 if dv("loot") >= 0.8 or randf() < 0.75 else 0
					say("Found a med kit. Press C to heal.")
				"grenade":
					add_grenades(1)
					say("Found a grenade. Press G to throw it.")
				"arc":
					unlocked_weapons[Weapon.ARC] = true
					add_cells(20)
					select_weapon(Weapon.ARC)
					say("Unlocked Arc Blaster (press 2).")
				"pulse":
					unlocked_weapons[Weapon.PULSE] = true
					add_cells(20)
					select_weapon(Weapon.PULSE)
					say("Unlocked Pulse Carbine (press 3).")
				"rail":
					unlocked_weapons[Weapon.RAIL] = true
					add_cells(20)
					select_weapon(Weapon.RAIL)
					say("Unlocked Rail Rifle (press 4, Z for scope).")
			add_score(75)
			play("pick")
			node.queue_free()
		else:
			active_pickups.append(pk)
	endless_pickups = active_pickups
	for zombie in enemies.duplicate():
		if not enemies.has(zombie):
			continue
		var body := zombie.body as CharacterBody3D
		var behind: float = body.position.z - player.position.z
		# Robots that fall behind give up: no line of sight for 3 s at 18 m behind, and gone at 26 m.
		# Dormant lurkers stay put until their stretch of road unloads.
		if behind > view_behind or (behind > 26.0 and not zombie.dormant):
			body.queue_free()
			enemies.erase(zombie)
			continue
		if behind > 18.0 and zombie.aggro and not zombie.dormant:
			zombie.lost_t = 0.0 if zombie.sees else float(zombie.lost_t) + dt
			if float(zombie.lost_t) > 3.0:
				zombie.aggro = false
				zombie.state = "idle"
				zombie.frenzy_t = 0.0
				zombie.home = body.position
				zombie.wander = body.position
		else:
			zombie.lost_t = 0.0
		move_zombie(zombie, dt)
	if hp <= 0:
		finish("lost")
		return
	lightning_cd -= dt
	if lightning_cd <= 0:
		lightning_cd = endless_rng.randf_range(10.0, 18.0)
		lightning_flash = 0.24
		play("blast")
	lightning_flash = maxf(0.0, lightning_flash - dt)
	# Dark and foggy, but readable: about 20 m of visibility and a fog that is never pure black.
	var base_fog := minf(0.044, World.NIGHT_FOG_DENSITY + endless_wave * 0.0012)
	var flash_k := lightning_flash / 0.24
	# Dawn blends in and out over 6 s: thin fog, a gray-blue sky with a warm low horizon, no rain.
	var dk := dawn_k
	world.sky.fog_density = lerpf(lerpf(base_fog, 0.022, flash_k), base_fog * 0.4, dk)
	world.sun.light_energy = lerpf(lerpf(0.3, 1.35, flash_k), 0.6, dk)
	world.sun.light_color = Color("#7ea6bd").lerp(Color("#ffd2a8"), dk)
	world.sky.ambient_light_energy = lerpf(lerpf(World.NIGHT_AMBIENT, 0.7, flash_k), 0.8, dk)
	world.sky.ambient_light_color = World.NIGHT_AMBIENT_COLOR.lerp(Color("#aebccb"), dk)
	world.sky.fog_light_color = World.NIGHT_FOG.lerp(Color("#6f7c86"), dk)
	world.sky_mat.sky_top_color = Color("#0a141a").lerp(Color("#4a5a6e"), dk)
	world.sky_mat.sky_horizon_color = Color("#253942").lerp(Color("#c9a582"), dk)
	world.sky_mat.ground_horizon_color = Color("#1a282e").lerp(Color("#3b4146"), dk)
	world.set_grade(lerpf(1.0, 0.45, dk))
	world.set_rain(dk < 0.5)
	# A small ambient lift around the player, so the area outside the beam stays readable.
	aura.light_energy = 0.75 * (1.0 - dk)
	world.tick_lights(elapsed)
# ---------------------------------------------------------------- Endless dawn break

func begin_dawn() -> void:
	# After every third wave: a short dawn break with no new spawns and a safe house ahead.
	dawn_after = endless_wave
	dawn_left = DAWN_TIME
	dawn_m = 0.0
	dawn_warned = false
	world.force_piece = "safehouse"
	world.rich_chunks = 3
	say("Dawn. Restock at the safe house ahead.")
	play("radio")

func tick_dawn(dt: float, walked: int) -> void:
	dawn_left -= dt
	dawn_m += walked
	dawn_meters += walked
	dawn_k = move_toward(dawn_k, 0.0 if dawn_left <= 15.0 - 9.0 else 1.0, dt / 6.0)
	if dawn_m >= DAWN_METERS - 25.0 and dawn_left > 15.0:
		dawn_left = 15.0
	if dawn_left <= 15.0 and not dawn_warned:
		dawn_warned = true
		play("siren")
		say("They're waking up. Move.")
	if dawn_left <= 0.0:
		end_dawn()

func end_dawn() -> void:
	dawn_left = 0.0
	endless_wave += 1
	spike_cd = 2.0
	spawn_in = 1.0
	say("Wave %02d. Night falls. The robots are stronger now." % endless_wave)
	play("round_sting")

func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _physics_process(dt: float) -> void:
	if not active():
		return
	if was_captured and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		pause_game()
		return
	if not touch and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		was_captured = true
	if touch and get_viewport().get_visible_rect().size.aspect() < 1:
		pause_game()
		return
	# Keyboard look on the arrow keys, with a short ease-in. It works with or without a captured mouse.
	var key_turn := Vector2(
		float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP)))
	key_look = key_look.move_toward(key_turn, dt * (8.0 if key_turn != Vector2.ZERO else 14.0))
	if key_look != Vector2.ZERO:
		aim(Vector2(key_look.x * KEY_YAW, key_look.y * KEY_PITCH) * dt)
	var movement := stick
	if not touch:
		movement = Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length()
	var want_crouch := crouch_toggle or (not touch and Input.is_physical_key_pressed(KEY_CTRL))
	if jump_requested and want_crouch:
		crouch_toggle = false
		want_crouch = false
	crouched = want_crouch
	var sprint := not crouched and not tired and stamina > 0 and movement.length() > 0.1 and (
		(touch and movement.length() > 0.93) or Input.is_physical_key_pressed(KEY_SHIFT))
	sprinting = sprint
	stamina = clampf(stamina + (-22.0 if sprint else 16.0) * dt, 0, 100)
	if stamina <= 0:
		tired = true
	elif stamina > 28:
		tired = false
	var direction := player.basis * Vector3(movement.x, 0, movement.y)
	var speed := 8.2 if sprint else (2.6 if crouched else 5.3)
	if player.position.y < -0.2:
		speed *= 0.62
	var vertical := player.velocity.y - 23.0 * dt
	if player.is_on_floor():
		vertical = 5.6 if jump_requested else -1.5
	else:
		fall_speed = maxf(fall_speed, -player.velocity.y)
	jump_requested = false
	player.velocity = direction * speed + Vector3.UP * vertical
	player.move_and_slide()
	rescue_player(dt, movement.length() > 0.1)
	var now_floor := player.is_on_floor()
	if now_floor and not was_floor:
		land_dip = clampf(fall_speed / 9.0, 0.1, 0.6)
		if fall_speed > 3.0:
			play("land")
			shake = maxf(shake, fall_speed * 0.02)
		fall_speed = 0.0
	was_floor = now_floor
	var prev_bob := bob
	var mv := movement.length() * (0.55 if crouched else 1.0)
	bob += dt * (13.0 if sprint else (6.5 if crouched else 9.0)) * movement.length()
	if now_floor and movement.length() > 0.2 and int(floorf(bob / PI)) != int(floorf(prev_bob / PI)):
		audio.step.pitch_scale = randf_range(0.88, 1.12)
		audio.step.volume_db = (-27.0 if crouched else (-12.0 if sprint else -14.5)) + randf_range(-1.5, 1.5)
		play("step")
		if not crouched:
			make_noise(player.position, 7.0 if sprint else 3.5)
	cam_height = move_toward(cam_height, CROUCH_HEIGHT if crouched else STAND_HEIGHT, dt * 4.5)
	land_dip = move_toward(land_dip, 0.0, dt * 1.8)
	camera.position.y = cam_height + sin(bob) * mv * 0.03 - land_dip * 0.22
	camera.position.x = sin(bob * 0.5) * mv * 0.022
	shake = move_toward(shake, 0.0, dt * 2.6)
	camera.h_offset = randf_range(-1.0, 1.0) * shake * 0.05
	camera.v_offset = randf_range(-1.0, 1.0) * shake * 0.05
	camera.rotation.z = sin(elapsed * 41.0) * shake * 0.035 + sin(bob * 0.5) * mv * 0.006
	sprint_blend = move_toward(sprint_blend, 1.0 if sprint else 0.0, dt * 5.0)
	var target_fov := (SCOPE_FOV if scoped else VIEW_FOV + 6.0 * sprint_blend) + fov_punch
	camera.fov = move_toward(camera.fov, target_fov, dt * 170.0)
	attack_delay = maxf(0, attack_delay - dt)
	tick_weapon(dt)
	tick_reload(dt)
	update_target()
	idle_t = 0.0 if (movement.length() > 0.1 or elapsed - last_shot < 2.0 or reload_left[weapon] > 0.0) else idle_t + dt
	animate_hands(dt, mv)
	hurt = move_toward(hurt, 0, dt * 1.8)
	invuln = maxf(0.0, invuln - dt)
	hurt_dir_t = maxf(0.0, hurt_dir_t - dt)
	sting_cd = maxf(0.0, sting_cd - dt)
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		trigger_armed = true
	var held := test_trigger or fire_finger >= 0 or (not touch and trigger_armed and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	# Trigger discipline: auto weapons fire on hold. Semi weapons need a release between shots.
	if held and (FIRE_AUTO[weapon] or not trigger_was):
		attack(false)
	trigger_was = held
	threat = 0
	if mode == "endless":
		tick_endless(dt)
	else:
		campaign.tick(dt)
		build.tick(dt)
		if not active():
			return
	tick_bolts(dt)
	tick_projectiles(dt)
	tick_drops(dt)
	tick_powers(dt)
	calm_t += dt
	if difficulty == 0 and calm_t > 5.0 and threat == 0 and hp < 60.0:
		# Story: out of combat, health regenerates up to 60.
		hp = minf(60.0, hp + 4.0 * dt)
	tick_corpses(dt)
	tick_moans(dt)
	update_station_labels()
	elapsed += dt
	heartbeat_cd = maxf(0, heartbeat_cd - dt)
	if hp < 35 and heartbeat_cd <= 0:
		heartbeat_cd = 0.85
		play("thump")
	radio_time = maxf(0, radio_time - dt)
	callout_t = maxf(0.0, callout_t - dt)
	emp_flash = maxf(0.0, emp_flash - dt * 2.2)
	shield_flash = maxf(0.0, shield_flash - dt * 3.0)
	if touch and (look_finger >= 0 or fire_finger >= 0):
		aim_assist(dt)
	if mode != "endless":
		update_campaign_env(dt)
	apply_vision()

func update_campaign_env(dt: float) -> void:
	if campaign.refs.is_empty():
		return
	var is_dark := phase == "night"
	var target := 1.0 if is_dark else clampf((25.0 - clock) / 30.0, 0.0, 0.7)
	if blackout and not is_dark:
		target = maxf(target, 0.55)
	darkness = move_toward(darkness, target, dt * 0.3)
	if is_dark and blackout and campaign.storm_t <= 0.0:
		lightning_cd -= dt
		if lightning_cd <= 0:
			lightning_cd = randf_range(13.0, 22.0)
			lightning_flash = 0.24
			play("thunder")
	lightning_flash = maxf(0.0, lightning_flash - dt)
	var flash_k := lightning_flash / 0.24
	var day_sky := Color("#3f545b")
	var night_sky := Color("#16252c") if blackout else Color("#1d2f37")
	var sky_color := day_sky.lerp(night_sky, darkness)
	world.sky_mat.sky_horizon_color = sky_color
	world.sky_mat.sky_top_color = Color("#1d2c33").lerp(Color("#060d12") if blackout else Color("#0a141a"), darkness)
	world.sky_mat.ground_horizon_color = sky_color.darkened(0.22)
	world.sky.fog_light_color = sky_color.lerp(World.NIGHT_FOG, darkness * 0.6)
	var storm_fog := 0.008 if campaign.storm_t > 0.0 else 0.0
	world.sky.fog_density = lerpf(lerpf(0.022, 0.042 if blackout else 0.034, darkness) + storm_fog, 0.02, flash_k)
	world.sky.ambient_light_energy = lerpf(lerpf(0.6, 0.36 if blackout else 0.46, darkness), 0.7, flash_k)
	world.sky.ambient_light_color = Color("#8fa4ad").lerp(World.NIGHT_AMBIENT_COLOR, darkness)
	world.sun.light_energy = lerpf(lerpf(0.78, 0.16 if blackout else 0.26, darkness), 1.3, flash_k)
	world.sun.light_color = Color("#ffdcb0").lerp(Color("#8fb3c9"), darkness)
	aura.light_energy = 0.55 * darkness
	world.set_grade(darkness)
	world.set_wet(darkness)
	world.set_rain(darkness > 0.55 or campaign.storm_t > 0.0)
	var r: Dictionary = campaign.refs
	var street_on := not blackout
	for i in range(r.lamps.size()):
		var k := 0.05 if (i == 1 and sin(elapsed * 13.1) + sin(elapsed * 7.3 + 1.7) + sin(elapsed * 29.0) < -1.3) else 1.0
		(r.lamps[i] as OmniLight3D).light_energy = (0.8 * darkness if street_on else 0.0) * k
		(r.lamp_mats[i] as StandardMaterial3D).emission_energy_multiplier = (1.0 if street_on else 0.04) * k
	var flood_on: bool = campaign.floods_on or (not blackout and is_dark)
	for i in range(r.floods.size()):
		(r.floods[i] as OmniLight3D).light_energy = (1.3 if campaign.floods_on else 0.7) * maxf(darkness, 0.2) if flood_on else 0.0
		(r.flood_mats[i] as StandardMaterial3D).emission_energy_multiplier = 1.2 if flood_on else 0.05
	if r.has("site_lamp"):
		(r.site_lamp as OmniLight3D).light_energy = 0.9 if not blackout or campaign.floods_on else 0.2
	for i in range(r.boards.size()):
		(r.boards[i] as Node3D).visible = shelter > 100.0 * (i % 3) / 3.0
	(r.gen_mat as StandardMaterial3D).emission = World.GREEN if campaign.floods_on else World.AMBER
	var use_lbl := "USE" if touch else "E"
	var gl := r.gen_label as Label3D
	if campaign.floods_on:
		set_text(gl, "FLOODLIGHTS: ON")
		gl.modulate = World.GREEN
	else:
		set_text(gl, "FLOODLIGHTS\n[%s] USE BATTERY" % use_lbl if batteries > 0 else "FLOODLIGHTS\nNEED 1 BATTERY")
		gl.modulate = World.AMBER if batteries > 0 else World.IVORY
	var rl := r.repair_label as Label3D
	rl.visible = shelter < 100.0
	if rl.visible:
		set_text(rl, "SITE BARRICADE %d%%\n%s" % [int(shelter), ("[%s] REPAIR (1 BOARD)" % use_lbl) if boards > 0 else "NEED BOARDS"])
		rl.modulate = World.AMBER if boards > 0 else World.RED
	if r.has("panel_mat"):
		(r.panel_mat as StandardMaterial3D).emission = World.GREEN if campaign.obj_done else (World.AMBER if fmod(elapsed, 1.0) < 0.6 else World.RED)
	if r.has("beacon_mat"):
		var bm := r.beacon_mat as StandardMaterial3D
		bm.emission = World.GREEN if campaign.stage >= 1 or campaign.obj_done else World.RED
		bm.emission_energy_multiplier = 1.0 + (1.4 if fmod(elapsed, 1.0) < 0.5 else 0.0)
	world.tick_lights(elapsed)
	world.dust.position = Vector3(player.position.x, 1.8, player.position.z - 10.0)

func animate_hands(dt: float, mv: float) -> void:
	sway = sway.lerp(Vector2.ZERO, minf(1.0, dt * 8.0))
	var reload_k := 0.0
	var rt := 0.0
	if reload_left[weapon] > 0.0:
		rt = 1.0 - float(reload_left[weapon]) / maxf(0.01, float(reload_total[weapon]))
		reload_k = sin(rt * PI)
	throw_anim = maxf(0.0, throw_anim - dt)
	var throw_p := 1.0 - throw_anim / 0.45
	var throw_dip := sin(throw_p * PI) if throw_anim > 0.0 else 0.0
	var crouch_k := (STAND_HEIGHT - cam_height) / (STAND_HEIGHT - CROUCH_HEIGHT)
	kick = move_toward(kick, 0, dt * 5.5)
	vm_roll = move_toward(vm_roll, 0.0, dt * 1.2)
	var k := maxf(kick, 0.0)
	# The new weapon rises into view after a swap.
	var sw := switch_t / 0.25
	# Inspect sway: after a few idle seconds the weapon turns slowly in the hand.
	var ik := clampf((idle_t - 4.0) / 1.5, 0.0, 1.0)
	var pulse_p := 1.0 - pulse_anim / 0.4
	var pulse_k := sin(pulse_p * PI) if pulse_anim > 0.0 else 0.0
	hand.position = Vector3(
		0.29 + sin(bob * 0.5) * 0.016 * mv - sway.x * 0.05 - sprint_blend * 0.05 + pulse_k * 0.04,
		-0.26 - absf(cos(bob * 0.5)) * 0.014 * mv + sway.y * 0.04 + k * 0.02 - reload_k * 0.1 - sprint_blend * 0.07 - throw_dip * 0.16 - land_dip * 0.08 - sw * 0.22 - pulse_k * 0.05,
		-0.52 + k * 0.07 + reload_k * 0.05)
	hand.rotation = Vector3(
		k * 0.2 - reload_k * 0.6 - sprint_blend * 0.42 + sway.y * 0.25 - land_dip * 0.3 - sw * 0.6 + sin(elapsed * 0.9) * 0.05 * ik,
		-sway.x * 0.35 + sprint_blend * 0.62 + reload_k * 0.25 + sin(elapsed * 0.45) * 0.35 * ik,
		-sway.x * 0.25 + reload_k * 0.45 + crouch_k * 0.06 + vm_roll + sin(elapsed * 0.6) * 0.25 * ik)
	hand.visible = camera.fov > SCOPE_FOV + 14.0
	# Pistol slide travel on each shot.
	slides[Weapon.ION].position.z = k * 0.025
	# Recharge: the cell drops out, a new one slides in, then the coils spin up with the whine.
	var cell := cell_nodes[weapon]
	var rest: Vector3 = cell_rest[weapon]
	if rt > 0.0:
		if rt < 0.3:
			cell.position = rest + Vector3(0, -0.14 * (rt / 0.3), 0.02 * (rt / 0.3))
			cell.visible = true
		elif rt < 0.45:
			cell.visible = false
		elif rt < 0.7:
			cell.visible = true
			cell.position = rest + Vector3(0, -0.14 * (1.0 - (rt - 0.45) / 0.25), 0)
		else:
			cell.position = rest
		if rt > 0.6:
			coil_nodes[weapon].rotation.z += dt * 30.0 * rt
	else:
		cell.position = rest
		cell.visible = true
	flash_t = maxf(0.0, flash_t - dt)
	muzzle_sprite.visible = flash_t > 0.0
	flare_sprite.visible = flash_t > 0.0
	lamp_flash.visible = flash_t > 0.0
	# Arc Blaster: arcs jump between the prongs while firing.
	var arcs: Array = arc_segments[Weapon.ARC]
	for a in arcs:
		var seg := a as MeshInstance3D
		seg.visible = weapon == Weapon.ARC and (flash_t > 0.0 or coil_flash > 0.55)
		if seg.visible:
			seg.position = Vector3(randf_range(-0.012, 0.012), 0.07 + randf_range(-0.01, 0.01), -0.32 - randf() * 0.03)
			seg.rotation = Vector3(randf_range(-0.6, 0.6), PI / 2.0 + randf_range(-0.4, 0.4), 0)
	left_arm.visible = throw_anim > 0.0 or pulse_anim > 0.0
	if throw_anim > 0.0:
		var a := Vector3(-0.26, -0.55, -0.25)
		var b := Vector3(-0.2, 0.02, -0.16)
		var c := Vector3(-0.08, -0.04, -0.85)
		var d := Vector3(-0.12, -0.62, -0.6)
		var pos := a.lerp(b, throw_p / 0.35)
		if throw_p >= 0.6:
			pos = c.lerp(d, (throw_p - 0.6) / 0.4)
		elif throw_p >= 0.35:
			pos = b.lerp(c, (throw_p - 0.35) / 0.25)
		left_arm.position = pos
		left_arm.rotation = Vector3(lerpf(0.9, -0.7, throw_p), 0, 0)
	elif pulse_anim > 0.0:
		# Repulse Pulse: a palm-forward thrust with the gauntlet flaring.
		var thrust := clampf(pulse_p / 0.3, 0.0, 1.0)
		var back := clampf((pulse_p - 0.55) / 0.45, 0.0, 1.0)
		left_arm.position = Vector3(-0.3, -0.42, -0.2).lerp(Vector3(-0.1, -0.1, -0.55), thrust).lerp(Vector3(-0.3, -0.45, -0.25), back)
		left_arm.rotation = Vector3(lerpf(0.3, 1.45, thrust), 0.15, 0.1)
	gauntlet_mat.emission_energy_multiplier = 0.6 + pulse_k * 6.0 + (0.6 + 0.4 * sin(elapsed * 6.0) if pulse_cd <= 0.0 else 0.0)
	# Capacitor glow dims as the cells drain and rises again while it recharges.
	var mag_k := clampf(float(loaded_rounds()) / float(mag_size(weapon)), 0.0, 1.0)
	if reload_left[weapon] > 0.0:
		mag_k = rt
	if free_cells():
		mag_k = 1.0
	var glow := lerpf(0.12, 1.5, mag_k) * (1.3 if weapon_level[weapon] > 0 else 1.0)
	if reload_left[weapon] > 0.0:
		glow *= 0.75 + 0.25 * sin(elapsed * 40.0)
	var tint: Color = WEAPON_TINTS[weapon]
	if has_power("overcharge"):
		glow *= 1.5 + 0.4 * sin(elapsed * 22.0)
		tint = tint.lerp(POWER_TINTS["overcharge"], 0.6)
	var cm := cap_mats[weapon]
	cm.emission_energy_multiplier = glow
	cm.emission = tint
	cm.albedo_color = tint
	# The coil ring brightens on each shot and during the rail charge-up.
	var charge_k := 1.0 - charge_t / RAIL_CHARGE if charge_t > 0.0 else 0.0
	coil_mats[weapon].emission_energy_multiplier = 0.4 + coil_flash * 3.0 + charge_k * 5.0 + (0.6 if rt > 0.6 else 0.0)
	# Barrel heat glow builds with sustained fire and cools down.
	var h: float = heat[weapon]
	heat_mats[weapon].emission_energy_multiplier = h * h * 3.5 + (1.5 if vent_t > 0.0 else 0.0)
func tick_corpses(dt: float) -> void:
	var kept: Array[Dictionary] = []
	for c in corpses:
		if not is_instance_valid(c.body):
			continue
		# Torn-off parts tumble, bounce and sink with the corpse.
		for part in c.get("parts", []):
			var pn := part.node as Node3D
			if not is_instance_valid(pn):
				continue
			var pv: Vector3 = part.vel
			pv.y -= 16.0 * dt
			var pp := pn.global_position + pv * dt
			if pp.y < 0.08 and pv.y < 0.0:
				pp.y = 0.08
				pv = Vector3(pv.x * 0.5, -pv.y * 0.3, pv.z * 0.5)
				part.spin = (part.spin as Vector3) * 0.6
			pn.global_position = pp
			pn.rotation += (part.spin as Vector3) * dt
			part.vel = pv
			if float(c.t) > 2.8:
				pn.global_position.y -= dt * 0.45
		if Zombies.corpse_tick(c, dt):
			kept.append(c)
		else:
			c.body.queue_free()
			var head = c.get("head")
			if head != null and is_instance_valid(head):
				head.queue_free()
			for part in c.get("parts", []):
				if is_instance_valid(part.node):
					part.node.queue_free()
	corpses = kept

func tick_moans(dt: float) -> void:
	var dark := mode == "endless" or phase in ["night", "rescue"] or darkness > 0.4
	if not dark:
		return
	moan_cd -= dt
	if moan_cd <= 0.0:
		moan_cd = randf_range(8.0, 17.0)
		var ang := randf() * TAU
		moan_player.position = player.position + Vector3(cos(ang), 0.5, sin(ang)) * randf_range(24.0, 38.0)
		var calls := ["moan_a", "moan_b", "radio_a", "radio_b"]
		moan_player.stream = zombie_streams[calls[randi() % calls.size()]]
		moan_player.pitch_scale = randf_range(0.8, 1.1)
		moan_player.play()
func update_world_lights() -> void:
	var street_on := not blackout
	var broken := 0.05 if sin(elapsed * 13.1) + sin(elapsed * 7.3 + 1.7) + sin(elapsed * 29.0) < -1.3 else 1.0
	for i in range(world.street_lamps.size()):
		var k := broken if i == 1 else 1.0
		world.street_lamps[i].light_energy = (0.55 if street_on else 0.0) * k
		world.street_bulbs[i].emission_energy_multiplier = (1.0 if street_on else 0.04) * k
	var flood_on := not blackout or floodlights_powered
	for i in range(world.floodlight_lamps.size()):
		world.floodlight_lamps[i].light_energy = 1.25 if flood_on else 0.0
		world.floodlight_bulbs[i].emission_energy_multiplier = 1.0 if flood_on else 0.04
	for i in range(world.shelter_lamps.size()):
		world.shelter_lamps[i].light_energy = 1.15 if flood_on else 0.22
		world.shelter_lamps[i].light_color = World.AMBER if flood_on else Color("#d96548")
		world.shelter_bulbs[i].emission = World.AMBER if flood_on else Color("#d96548")
	for i in range(world.interior_lamps.size()):
		var jitter := 0.12 if sin(elapsed * (13.0 + i * 5.0)) + sin(elapsed * 23.0) < -1.2 else 1.0
		world.interior_lamps[i].light_energy = (0.12 if blackout else 0.24) * jitter
		world.interior_bulbs[i].emission_energy_multiplier = (0.3 if blackout else 0.7) * jitter
	for i in range(world.hazard_lights.size()):
		var on := sin(elapsed * 5.0) > 0.1
		world.hazard_lights[i].light_energy = 0.85 if on else 0.0
		world.hazard_mats[i].emission_energy_multiplier = 1.5 if on else 0.1
	var flicker := 0.15 if (sin(elapsed * 19.0) + sin(elapsed * 7.3) < -1.15) else 1.0
	if blackout:
		flicker *= 0.35
	world.garage_sign_light.light_energy = 0.75 * flicker
	world.garage_sign_mat.emission_energy_multiplier = 1.1 * flicker
	world.tower_beacon_mat.emission_energy_multiplier = 1.8 if sin(elapsed * 4.5) > 0.2 else 0.2
	world.generator_mat.emission = World.GREEN if floodlights_powered else World.AMBER
	world.generator_mat.albedo_color = world.generator_mat.emission
	world.beacon_relay_mat.emission = World.GREEN if beacon_charged else World.RED
	world.beacon_relay_mat.albedo_color = world.beacon_relay_mat.emission
	if rescue_open:
		var pulse := 1.0 + 0.5 * sin(elapsed * 6.0)
		world.rescue_light.light_color = World.GREEN
		world.rescue_light.light_energy = 2.4 * pulse
		world.rescue_mat.emission = World.GREEN
		world.rescue_mat.albedo_color = World.GREEN
		world.rescue_mat.emission_energy_multiplier = 1.6 * pulse
	else:
		world.rescue_light.light_energy = 0.0
		world.rescue_mat.emission = World.RED
		world.rescue_mat.albedo_color = World.RED
		world.rescue_mat.emission_energy_multiplier = 0.4
	var use_lbl := "USE" if touch else "E"
	if floodlights_powered:
		set_text(world.gen_label, "FLOODLIGHTS: ON")
		world.gen_label.modulate = World.GREEN
	elif batteries > 0:
		set_text(world.gen_label, "FLOODLIGHTS\n[%s] USE BATTERY" % use_lbl)
		world.gen_label.modulate = World.AMBER
	else:
		set_text(world.gen_label, "FLOODLIGHTS\nGARAGE BATTERY")
		world.gen_label.modulate = World.IVORY
	if beacon_charged:
		set_text(world.beacon_label, "BEACON: READY")
		world.beacon_label.modulate = World.GREEN
	elif batteries > 0:
		set_text(world.beacon_label, "RESCUE BEACON\n[%s] USE BATTERY" % use_lbl)
		world.beacon_label.modulate = World.AMBER
	else:
		set_text(world.beacon_label, "RESCUE BEACON\nGARAGE BATTERY")
		world.beacon_label.modulate = World.IVORY
	world.repair_label.visible = shelter < 100.0
	if shelter < 100.0:
		set_text(world.repair_label, "BARRICADE\n[%s] REPAIR (1 BOARD)" % use_lbl if boards > 0 else "BARRICADE DAMAGED\nNEED BOARD (GARAGE)")
		world.repair_label.modulate = World.AMBER if boards > 0 else World.RED
	set_text(world.rescue_label, "EVACUATION OPEN\nRUN HERE TO ESCAPE" if rescue_open else "NORTH GATE\nRESCUE ON NIGHT 3")
	world.rescue_label.modulate = World.GREEN if rescue_open else World.IVORY

func rescue_player(dt: float, pushing: bool) -> void:
	# Safety net: a fall below the world returns the player to the last safe ground.
	# Stuck in geometry with movement held for 4 s: the player is pushed up and out.
	var pos := player.position
	if player.is_on_floor() and pos.y > -0.05 and pos.y < 0.5:
		last_safe = pos
	if pos.y < -2.0:
		player.position = last_safe + Vector3(0, 0.3, 0)
		player.velocity = Vector3.ZERO
		say("You fell. You are back on safe ground.")
		stuck_t = 0.0
		return
	var stuck := pushing and (not player.is_on_floor() or pos.y < -0.62)
	if not stuck:
		stuck_t = 0.0
		stuck_from = pos
		return
	if stuck_t == 0.0:
		stuck_from = pos
	stuck_t += dt
	if pos.distance_to(stuck_from) > 0.5:
		stuck_t = 0.0
		return
	if stuck_t > 4.0:
		stuck_t = 0.0
		player.position = last_safe + Vector3(0, 0.3, 0)
		player.velocity = Vector3.ZERO
		say("You were stuck. You are back on open ground.")

func detect_range() -> float:
	var r := 13.0 if (mode == "campaign" and phase == "day") else 9.5
	if beam.visible:
		r += 7.0
	if sprinting:
		r *= 1.4
	if crouched:
		r *= 0.55
	if has_power("cloak"):
		r *= 0.2
	return r * dv("detect")

func has_los(zombie: Dictionary) -> bool:
	var body := zombie.body as CharacterBody3D
	var eye := body.position + Vector3.UP * float(zombie.eye_h)
	var ray := PhysicsRayQueryParameters3D.create(eye, camera.global_position, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func alert_zombie(zombie: Dictionary, at: Vector3) -> void:
	zombie.last_known = at
	if float(zombie.stun) > 0.0:
		return
	zombie.aggro = true
	var state: String = zombie.state
	if zombie.dormant:
		zombie.dormant = false
		zombie.revealed = true
		zombie.state = "boot"
		zombie.boot_t = 0.8
		play_voice(zombie, "boot", 1.0)
		if has_power("nightvision"):
			set_rig_overlay(zombie.rig, nv_overlay)
		if flat_distance((zombie.body as Node3D).position, player.position) < 10.0 and sting_cd <= 6.0:
			sting_cd = 8.0
			play("sting")
			shake = maxf(shake, 0.3)
		return
	if state == "idle" or state == "search":
		zombie.state = "hunt"
		if state == "idle":
			play_voice(zombie, "growl_a", 1.15)
			if zombie.kind == "screamer" and not zombie.screamed:
				start_shriek(zombie)

func start_shriek(zombie: Dictionary) -> void:
	zombie.state = "shriek"
	zombie.shriek_t = 1.6
	zombie.screamed = true
	play_voice(zombie, "shriek", 1.0)

func shriek(zombie: Dictionary) -> void:
	var origin := (zombie.body as Node3D).position
	for other in enemies:
		if other == zombie:
			continue
		if (other.body as Node3D).position.distance_to(origin) < SHRIEK_RADIUS:
			other.frenzy_t = 5.0
			other.hunter = true
			if other.stealth:
				alert_zombie(other, player.position)
	shake = maxf(shake, 0.3)
	say("A Screamer called the horde.")

func make_noise(at: Vector3, radius: float) -> void:
	for zombie in enemies:
		if zombie.stealth and (zombie.body as Node3D).position.distance_to(at) < radius:
			alert_zombie(zombie, player.position)

func damage_player(amount: float, from: Vector3) -> void:
	if invuln > 0.0:
		return
	amount *= dv("dmg")
	var local := camera.global_transform.basis.inverse() * (from - player.position)
	hurt_angle = atan2(local.x, -local.z)
	hurt_dir_t = 1.2
	invuln = 0.55
	if invincible:
		# Invincible: full hit feedback, no loss.
		hurt = 0.7
		shake = maxf(shake, 0.4)
		play("hit")
		return
	if shield_hp > 0.0:
		var soak := minf(shield_hp, amount)
		shield_hp -= soak
		amount -= soak
		shield_flash = 1.0
		play("shield_hit")
		if shield_hp <= 0.0:
			powers.erase("shield")
			say("Shield down.")
		if amount <= 0.0:
			shake = maxf(shake, 0.2)
			return
	hp = maxf(0, hp - amount)
	calm_t = 0.0
	hurt = 1.0
	shake = maxf(shake, 0.45)
	play("hit")

func play_voice(zombie: Dictionary, sound: String, pitch := 1.0) -> void:
	var voice = zombie.get("voice")
	if voice == null or not is_instance_valid(voice):
		return
	var player3d := voice as AudioStreamPlayer3D
	player3d.stream = zombie_streams[sound]
	player3d.pitch_scale = float(zombie.pitch) * pitch * randf_range(0.92, 1.08)
	player3d.play()
	zombie.voice_cd = randf_range(2.0, 4.0) if zombie.state == "hunt" else randf_range(5.0, 11.0)

func ray_blocked(space: PhysicsDirectSpaceState3D, origin: Vector3, dir: Vector3, dist: float) -> bool:
	return not space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + dir * dist, 1)).is_empty()

func steer(zombie: Dictionary, body: CharacterBody3D, want: Vector3, dt: float) -> Vector3:
	zombie.avoid_t = float(zombie.avoid_t) - dt
	if zombie.avoid_t > 0.0:
		return zombie.avoid_dir
	# Obstacle probes run at about 10 Hz. Between probes a clear heading stays valid.
	zombie.probe_t = float(zombie.get("probe_t", 0.0)) - dt
	if float(zombie.probe_t) > 0.0 and want.dot(zombie.get("probe_dir", Vector3.ZERO)) > 0.97:
		return want
	zombie.probe_t = 0.1
	zombie.probe_dir = want
	var space := get_world_3d().direct_space_state
	var origin := body.position + Vector3.UP * (0.3 if zombie.kind == "crawler" else 0.6)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + want * 1.3, 1))
	if hit.is_empty():
		zombie.block = -1
		return want
	zombie.probe_t = 0.0
	var side: float = zombie.side
	var piece: Dictionary = build.piece_at(hit.get("collider")) if build != null else {}
	# A buildable ahead: walk around it when the way is short, else stop and break it.
	var angles: Array = [0.55, 1.05] if not piece.is_empty() else [0.55, 1.05, 1.6, 2.2]
	for ang in angles:
		for s in [side, -side]:
			var d := want.rotated(Vector3.UP, float(ang) * float(s))
			if not ray_blocked(space, origin, d, 1.3):
				zombie.avoid_dir = d
				zombie.avoid_t = 0.35
				zombie.side = s
				return d
	if not piece.is_empty():
		zombie.block = int(piece.id)
	return want

func siege_goal(zombie: Dictionary, pos: Vector3) -> Vector3:
	# Night robots walk the flow field toward the defense site.
	if mode != "campaign" or campaign.layout.is_empty():
		return player.position
	return campaign.flow_goal(pos)

func robot_damage(zombie: Dictionary) -> float:
	# The base hit before the difficulty scale. Endless starts lower and grows slowly with the waves.
	var base := 7.0 + 0.8 * minf(night, 10)
	if mode == "endless":
		base = 7.5 + 0.35 * minf(endless_wave - 1, 8)
	if zombie.kind == "boss":
		base *= 2.0
	elif zombie.kind == "brute":
		base *= 1.25
	return base

func player_in_channel() -> bool:
	if player.position.y > -0.2:
		return false
	for d in world.ditches:
		if absf(player.position.z - float(d.z)) < float(d.half) and player.position.x > float(d.x0) and player.position.x < float(d.x1):
			return true
	return false

func rescue_robot(zombie: Dictionary, body: CharacterBody3D, dt: float, pushing: bool) -> void:
	# The same safety net as the player: a fall or a 4 s wedge returns the robot to its last safe ground.
	var pos := body.position
	if body.is_on_floor() and pos.y > -0.05 and pos.y < 0.5:
		zombie.safe_pos = pos
	if pos.y < -2.0:
		body.position = (zombie.safe_pos as Vector3) + Vector3(0, 0.3, 0)
		return
	if pushing and (not body.is_on_floor() or pos.y < -0.62):
		zombie.stuck_long = float(zombie.stuck_long) + dt
		if float(zombie.stuck_long) > 4.0:
			if pos.distance_to(zombie.stuck_from) < 0.5:
				body.position = (zombie.safe_pos as Vector3) + Vector3(0, 0.3, 0)
			zombie.stuck_long = 0.0
			zombie.stuck_from = body.position
	else:
		zombie.stuck_long = 0.0
		zombie.stuck_from = pos

func move_zombie(zombie: Dictionary, dt: float) -> void:
	var body := zombie.body as CharacterBody3D
	var pos := body.position
	var to_player := player.position - pos
	to_player.y = 0
	var player_distance := to_player.length()
	zombie.hit = maxf(0, float(zombie.hit) - dt)
	zombie.stagger = maxf(0.0, float(zombie.stagger) - dt)
	zombie.flinch = maxf(0.0, float(zombie.flinch) - dt * 3.5)
	zombie.swipe = maxf(0.0, float(zombie.swipe) - dt * 3.0)
	zombie.lunge_t = maxf(0.0, float(zombie.lunge_t) - dt)
	zombie.lunge_cd = maxf(0.0, float(zombie.lunge_cd) - dt)
	zombie.frenzy_t = maxf(0.0, float(zombie.frenzy_t) - dt)
	zombie.burst_t = maxf(0.0, float(zombie.burst_t) - dt)
	zombie.burst_cd = float(zombie.burst_cd) - dt
	zombie.voice_cd = float(zombie.voice_cd) - dt
	if float(zombie.stun) > 0.0:
		tick_stunned(zombie, body, dt)
		return
	if zombie.kind == "boss" and mode == "campaign" and campaign.tick_boss(zombie, dt):
		update_tag(zombie, player_distance)
		return
	var stealth: bool = zombie.stealth
	var state: String = zombie.state
	zombie.sense_t = float(zombie.sense_t) - dt
	if zombie.sense_t <= 0.0:
		# Line-of-sight rays run at about 5 Hz per robot.
		zombie.sense_t = 0.18 + randf() * 0.06
		var facing := body.transform.basis.z.dot(to_player.normalized()) > -0.25 or state != "idle"
		var reach := detect_range() * (1.0 if facing else 0.45) * (1.0 if state == "idle" else 1.7)
		if zombie.dormant and dawn_left > 0.0:
			# Dawn: lurkers stay dormant in their buildings.
			reach = 0.0
		elif zombie.dormant:
			# Powered-down lurkers wake only at close range, or in the flashlight beam.
			reach = (5.5 + (3.5 if beam.visible else 0.0)) * (0.7 if crouched else 1.0) * (0.25 if has_power("cloak") else 1.0) * dv("detect")
		if crouched and player_in_channel():
			# A crouched player in a drainage channel is low cover.
			reach *= 0.6
		var sees := false
		if player_distance < 1.6:
			sees = true
		elif player_distance < reach and not (crouched and player_in_channel() and player_distance > 6.0):
			sees = has_los(zombie)
		zombie.sees = sees
		if sees:
			zombie.seen_t = elapsed
			zombie.last_known = player.position
			if stealth and (state == "idle" or state == "search"):
				alert_zombie(zombie, player.position)
				state = zombie.state
			elif not stealth and zombie.kind == "screamer" and not zombie.screamed and player_distance < 16.0:
				start_shriek(zombie)
				state = "shriek"
	update_tag(zombie, player_distance)
	var goal := pos
	var wants_move := true
	var chase := false
	var speed_mul := 1.0
	var face_dir := Vector3.ZERO
	if state != "shriek":
		zombie.scream = maxf(0.0, float(zombie.scream) - dt * 2.0)
	match state:
		"idle":
			speed_mul = 0.22
			if zombie.dormant or (zombie.lurker and mode == "campaign"):
				wants_move = false
			else:
				zombie.wander_t = float(zombie.wander_t) - dt
				var wander: Vector3 = zombie.wander
				if zombie.wander_t <= 0.0 or flat_distance(pos, wander) < 0.5:
					zombie.wander_t = randf_range(3.0, 6.5)
					var home: Vector3 = zombie.home
					wander = home + Vector3(randf_range(-4.0, 4.0), 0, randf_range(-4.0, 4.0))
					zombie.wander = wander
				goal = wander
		"shriek":
			wants_move = false
			zombie.shriek_t = float(zombie.shriek_t) - dt
			zombie.scream = minf(1.0, float(zombie.scream) + dt * 4.0)
			if zombie.shriek_t <= 0.0:
				zombie.state = "hunt"
				shriek(zombie)
		"boot":
			# The jump scare: optics flicker on with a rising whine, then it lunges.
			wants_move = false
			zombie.boot_t = float(zombie.boot_t) - dt
			var bk := 1.0 - maxf(0.0, float(zombie.boot_t)) / 0.8
			zombie.power = 1.0 if bk > 0.82 else (1.0 if randf() < bk * 0.9 else 0.0)
			if zombie.boot_t <= 0.0:
				zombie.state = "hunt"
				zombie.power = 1.0
				# It lunges at once if you are in reach, after the same short wind-up as every lunge.
				zombie.lunge_cd = 0.0
				zombie.seen_t = elapsed
				play_voice(zombie, "growl_c", 1.3)
		"hunt":
			if not stealth:
				var chase_range := 30.0 if float(zombie.frenzy_t) > 0.0 else (18.0 if zombie.hunter else 3.5)
				chase = player_distance < chase_range
				goal = player.position if chase else siege_goal(zombie, pos)
			elif zombie.sees or mode == "campaign" or elapsed - float(zombie.seen_t) < 0.6:
				chase = true
				goal = player.position
			else:
				goal = zombie.last_known
				speed_mul = 0.85
				if flat_distance(pos, goal) < 1.3:
					zombie.state = "search"
					zombie.search_t = randf_range(3.0, 4.5)
					zombie.wander = pos
					zombie.wander_t = 0.0
		"search":
			speed_mul = 0.4
			zombie.search_t = float(zombie.search_t) - dt
			zombie.wander_t = float(zombie.wander_t) - dt
			var spot: Vector3 = zombie.wander
			if zombie.wander_t <= 0.0:
				zombie.wander_t = randf_range(1.0, 2.0)
				var lk: Vector3 = zombie.last_known
				spot = lk + Vector3(randf_range(-2.5, 2.5), 0, randf_range(-2.5, 2.5))
				zombie.wander = spot
			goal = spot
			if zombie.search_t <= 0.0:
				zombie.state = "idle"
				zombie.aggro = false
				zombie.home = pos
	zombie.glow = 1.0
	if chase:
		if zombie.kind == "stalker" and player_distance > 4.5 and player_distance < 16.0:
			# Stalkers flank: they circle to one side and close in from the edge of your view.
			var perp := Vector3(-to_player.z, 0, to_player.x).normalized() * float(zombie.flank)
			goal = player.position + perp * clampf((player_distance - 4.0) * 0.45, 0.0, 4.5)
		var bursty: bool = zombie.kind in ["walker", "stalker", "crawler"]
		if bursty and zombie.burst_cd <= 0.0 and float(zombie.tele_t) <= 0.0 and zombie.burst_t <= 0.0 and player_distance > 4.0:
			# Telegraph: the optics flare and it screeches, then the burst starts.
			zombie.tele_t = 0.4
			zombie.burst_cd = randf_range(5.0, 9.0)
			play_voice(zombie, "screech")
		if float(zombie.tele_t) > 0.0:
			zombie.tele_t = float(zombie.tele_t) - dt
			zombie.glow = 3.2
			speed_mul *= 0.6
			if float(zombie.tele_t) <= 0.0:
				zombie.burst_t = randf_range(0.8, 1.3)
		if float(zombie.windup_t) <= 0.0 and zombie.lunge_t <= 0.0 and player_distance < 3.6 and player_distance > 1.3 and zombie.lunge_cd <= 0.0 and zombie.stagger <= 0.0:
			# Lunge wind-up: a short crouch you can see and react to.
			zombie.windup_t = 0.25
			zombie.lunge_cd = randf_range(2.2, 4.0)
			play_voice(zombie, "hiss")
		if float(zombie.windup_t) > 0.0:
			zombie.windup_t = float(zombie.windup_t) - dt
			speed_mul *= 0.1
			if float(zombie.windup_t) <= 0.0 and player_distance < 3.6:
				zombie.lunge_t = LUNGE_TIME
		if zombie.burst_t > 0.0:
			speed_mul *= BURST_MUL
		if zombie.kind == "stalker" and player_distance > 4.0:
			# While you look at a stalker, it freezes and twitches. Then it darts.
			var view_dir := -camera.global_transform.basis.z
			var watched := Vector2(view_dir.x, view_dir.z).normalized().dot(Vector2(-to_player.x, -to_player.z).normalized()) > 0.6
			zombie.stutter_t = float(zombie.stutter_t) - dt
			if not watched:
				zombie.frozen = false
			elif float(zombie.stutter_t) <= 0.0:
				zombie.frozen = not zombie.frozen
				zombie.stutter_t = randf_range(0.25, 0.45) if zombie.frozen else randf_range(0.5, 0.9)
			if zombie.frozen:
				speed_mul = 0.0
				zombie.twitch_cd = minf(float(zombie.twitch_cd), 0.05)
		else:
			zombie.frozen = false
		if zombie.lunge_t > 0.0:
			speed_mul *= 2.3
		if player_distance < 2.6 and sting_cd <= 0.0:
			var view := -camera.global_transform.basis.z
			if Vector2(view.x, view.z).normalized().dot(Vector2(-to_player.x, -to_player.z).normalized()) < 0.3:
				sting_cd = 14.0
				play("sting")
				shake = maxf(shake, 0.35)
	if float(zombie.frenzy_t) > 0.0:
		speed_mul *= 1.3
	if zombie.hit > 0:
		speed_mul *= 0.25
	if zombie.stagger > 0.0:
		speed_mul *= 0.12
	# Decoys and supply-drop flares pull robots that are not right on top of the player.
	var alt := Vector3.INF
	if mode == "campaign" and state == "hunt":
		var lure: Vector3 = build.lure_for(pos)
		if lure == Vector3.INF and zombie.has("lure"):
			lure = zombie.lure
		if lure != Vector3.INF and player_distance > 3.0:
			goal = lure
			chase = false
		var cp: Vector3 = campaign.companion_target()
		if cp != Vector3.INF and flat_distance(pos, cp) < minf(player_distance, 9.0):
			alt = cp
			goal = cp
			chase = false
	if zombie.kind == "stalker" and mode == "campaign" and build.in_flood(pos):
		# Floodlight towers slow stalkers in their light.
		speed_mul *= 0.6
	var next := goal
	var close := false
	var hits_site := false
	if chase:
		close = player_distance < (1.6 if zombie.kind == "brute" else (2.4 if zombie.kind == "boss" else 1.4))
	elif alt != Vector3.INF:
		close = flat_distance(pos, alt) < 1.5
	elif state == "hunt" and not stealth and mode == "campaign":
		close = flat_distance(pos, campaign.site_core()) < 2.4
		hits_site = close
	# A buildable blocks the way: stop and break it.
	var piece: Dictionary = {}
	if int(zombie.get("block", -1)) >= 0 and mode == "campaign":
		piece = build.pieces.get(int(zombie.block), {})
		if piece.is_empty() or flat_distance(pos, piece.pos) > 1.4 + float((piece.size as Vector3).x) * 0.5:
			if piece.is_empty():
				zombie.block = -1
			piece = {}
	if not close and not piece.is_empty():
		wants_move = false
		face_dir = Vector3(piece.pos.x - pos.x, 0, piece.pos.z - pos.z)
		if zombie.hit <= 0:
			zombie.hit = 1.05
			zombie.swipe = 1.0
			build.damage(piece, 8.0 + night * 1.5 * (3.0 if zombie.kind == "boss" else 1.0))
	if close:
		var direct := PhysicsRayQueryParameters3D.create(pos + Vector3.UP, goal + Vector3.UP, 1)
		if not get_world_3d().direct_space_state.intersect_ray(direct).is_empty():
			close = false
	if close:
		wants_move = false
		if zombie.hit <= 0:
			zombie.hit = 1.05
			zombie.swipe = 1.0
			if chase:
				damage_player(robot_damage(zombie), pos)
			elif alt != Vector3.INF:
				campaign.hurt_companion(robot_damage(zombie))
			elif hits_site:
				if not invincible:
					shelter = maxf(0, shelter - (3.0 + night * 0.8) * (3.0 if zombie.kind == "boss" else 1.0))
	var delta := Vector3(next.x - pos.x, 0, next.z - pos.z)
	var dir := Vector3.ZERO
	if wants_move and delta.length() > 0.2:
		dir = steer(zombie, body, delta.normalized(), dt)
	var knock: Vector3 = zombie.knock
	knock = knock.move_toward(Vector3.ZERO, dt * 14.0)
	zombie.knock = knock
	var vy: float = zombie.vy
	zombie.lift_t = maxf(0.0, float(zombie.lift_t) - dt)
	if body.is_on_floor() and float(zombie.lift_t) <= 0.0:
		vy = -1.0
	else:
		vy -= 23.0 * dt
	if pos.y < -0.15 and body.is_on_wall() and dir != Vector3.ZERO:
		vy = 3.8
	zombie.vy = vy
	var moving := 0.0
	if dir != Vector3.ZERO or knock.length() > 0.1:
		# Hard cap: outside a lunge, no robot moves faster than the player walks.
		var move_speed := float(zombie.speed) * speed_mul
		if zombie.lunge_t <= 0.0:
			move_speed = minf(move_speed, chase_cap())
		zombie.last_speed = move_speed
		body.velocity = dir * move_speed + knock + Vector3.UP * vy
		body.move_and_slide()
		moving = Vector2(body.velocity.x, body.velocity.z).length() / maxf(1.0, float(zombie.speed) * 0.85)
	var face := face_dir
	if face != Vector3.ZERO:
		pass
	elif chase or state == "shriek" or state == "boot" or (close and alt == Vector3.INF and not hits_site):
		face = to_player
	elif dir != Vector3.ZERO:
		face = dir
	if face.length() > 0.01:
		var turn := 9.0 if state != "idle" else 3.0
		body.rotation.y = lerp_angle(body.rotation.y, atan2(face.x, face.z), minf(1.0, dt * turn))
	if wants_move and dir != Vector3.ZERO and zombie.stagger <= 0.0:
		zombie.stuck_t = float(zombie.stuck_t) + dt
		if zombie.stuck_t > 0.8:
			if pos.distance_to(zombie.stuck_pos) < 0.3:
				zombie.avoid_dir = dir.rotated(Vector3.UP, float(zombie.side) * randf_range(1.2, 2.2))
				zombie.avoid_t = 0.9
				zombie.side = -float(zombie.side)
				if mode == "campaign" and int(zombie.block) < 0:
					# Stuck next to a buildable: attack it.
					var near_pc: Dictionary = build.blocking_piece_near(pos, 1.2)
					if not near_pc.is_empty():
						zombie.block = int(near_pc.id)
			zombie.stuck_t = 0.0
			zombie.stuck_pos = pos
	rescue_robot(zombie, body, dt, wants_move and dir != Vector3.ZERO)
	var aware := state != "idle" and state != "search"
	if zombie.voice_cd <= 0.0:
		var calls := ["growl_a", "growl_b", "growl_c"] if aware else ["moan_a", "moan_b", "growl_b"]
		play_voice(zombie, calls[randi() % 3], 1.0 if aware else 0.85)
	if aware and chase and (zombie.sees or not stealth) and player_distance < 26.0:
		threat = 2
	elif zombie.aggro and stealth:
		threat = maxi(threat, 1)
	var before: int = int(float(zombie.gait) / PI)
	Zombies.animate(zombie, dt, moving, aware, camera.global_position, elapsed)
	if moving > 0.2 and int(float(zombie.gait) / PI) != before:
		var feet := zombie.feet as AudioStreamPlayer3D
		feet.stream = zombie_streams["zstep"]
		feet.pitch_scale = randf_range(0.8, 1.15) * (0.7 if zombie.kind == "brute" else 1.0)
		feet.play()
func end_data() -> Dictionary:
	# The end screen data: missions survived, score and difficulty.
	return {"mode": mode, "missions": campaign.survived if mode == "campaign" else 0, "score": score,
		"difficulty": DIFF_NAMES[difficulty], "best": maxi(best_score, score), "invincible": invincible,
		"distance": endless_distance, "wave": endless_wave}

func finish(result: String) -> void:
	if build != null and build.active:
		build.exit()
	phase = result
	save_best()
	set_fx_paused(true)
	reset_touch()
	was_captured = false
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	play("radio" if phase == "won" else "hit")

func say(message: String) -> void:
	radio = message
	radio_time = 5.5

func play(sound: String) -> void:
	(audio[sound] as AudioStreamPlayer).play()

# ---------------------------------------------------------------- Power-ups

func has_power(kind: String) -> bool:
	return float(powers.get(kind, 0.0)) > 0.0

func random_power(roll: float) -> String:
	var acc := 0.0
	for i in range(POWER_KINDS.size()):
		acc += float(POWER_WEIGHTS[i])
		if roll < acc:
			return POWER_KINDS[i]
	return POWER_KINDS[0]

func hologram_mat(kind: String) -> StandardMaterial3D:
	if not hologram_mats.has(kind):
		var m := Fx.unlit(Color(POWER_TINTS[kind], 0.7), true)
		m.disable_fog = true
		hologram_mats[kind] = m
	return hologram_mats[kind]

func spawn_power_pickup(pos: Vector3, kind: String, chunk_idx := -1, ttl := -1.0) -> void:
	var node := Node3D.new()
	node.position = Vector3(pos.x, maxf(pos.y, 0.0), pos.z)
	add_child(node)
	var tint: Color = POWER_TINTS[kind]
	var mat := hologram_mat(kind)
	World.mesh_cyl(node, Vector3(0, 0.05, 0), 0.34, 0.4, 0.1, Color("#1a2226"))
	World.mesh_cyl(node, Vector3(0, 0.11, 0), 0.28, 0.28, 0.02, tint).material_override = mat
	var cone := World.mesh_cyl(node, Vector3(0, 0.55, 0), 0.34, 0.06, 0.86, tint)
	cone.material_override = hologram_mats[kind + "_beam"] if hologram_mats.has(kind + "_beam") else beam_mat(kind)
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holo := Node3D.new()
	holo.position.y = 1.05
	node.add_child(holo)
	var parts: Array[MeshInstance3D] = []
	match kind:
		"nightvision":
			for sx in [-0.11, 0.11]:
				var lens := World.mesh_cyl(holo, Vector3(sx, 0, 0), 0.09, 0.09, 0.14, tint)
				lens.rotation.x = PI / 2.0
				parts.append(lens)
			parts.append(World.mesh_box(holo, Vector3(0, 0.05, 0), Vector3(0.4, 0.05, 0.08), tint))
		"emp":
			parts.append(World.mesh_sphere(holo, Vector3.ZERO, 0.12, tint))
			for k in range(2):
				var ring := World.mesh_cyl(holo, Vector3.ZERO, 0.3, 0.3, 0.015, tint, "", 18)
				ring.rotation = Vector3(0.6 + k * 1.2, 0, 0.4)
				parts.append(ring)
		"overcharge":
			var a := World.mesh_box(holo, Vector3(0.04, 0.12, 0), Vector3(0.07, 0.24, 0.06), tint)
			a.rotation.z = -0.5
			var b := World.mesh_box(holo, Vector3(-0.04, -0.12, 0), Vector3(0.07, 0.24, 0.06), tint)
			b.rotation.z = -0.5
			parts.append_array([a, b, World.mesh_box(holo, Vector3.ZERO, Vector3(0.18, 0.05, 0.06), tint)])
		"shield":
			var hexa := World.mesh_cyl(holo, Vector3.ZERO, 0.26, 0.26, 0.06, tint, "", 6)
			hexa.rotation.x = PI / 2.0
			parts.append(hexa)
		"cloak":
			var gem := World.mesh_box(holo, Vector3.ZERO, Vector3(0.24, 0.24, 0.24), tint)
			gem.rotation = Vector3(PI / 4.0, 0, PI / 4.0)
			parts.append(gem)
		_:
			for sx in [-0.13, 0.13]:
				var loop := World.mesh_cyl(holo, Vector3(sx, 0, 0), 0.12, 0.12, 0.04, tint, "", 14)
				loop.rotation.x = PI / 2.0
				parts.append(loop)
	for part in parts:
		part.material_override = mat
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lbl := Label3D.new()
	set_text(lbl, POWER_NAMES[kind])
	lbl.font_size = 26
	lbl.pixel_size = 0.0065
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position.y = 1.55
	lbl.modulate = tint
	lbl.outline_size = 5
	lbl.outline_modulate = Color("#0b1012")
	lbl.no_depth_test = false
	node.add_child(lbl)
	power_pickups.append({"node": node, "holo": holo, "kind": kind, "chunk": chunk_idx, "ttl": ttl})

func beam_mat(kind: String) -> StandardMaterial3D:
	var m := Fx.unlit(Color(POWER_TINTS[kind], 0.16), true)
	m.disable_fog = true
	hologram_mats[kind + "_beam"] = m
	return m

func clear_power_pickups() -> void:
	for pk in power_pickups:
		if is_instance_valid(pk.node):
			pk.node.queue_free()
	power_pickups.clear()

func grant_power(kind: String) -> void:
	callout = POWER_NAMES[kind]
	callout_t = 2.4
	callout_tint = POWER_TINTS[kind]
	play("power")
	add_score(50)
	if kind == "emp":
		trigger_emp(player.position)
		return
	var fresh := not has_power(kind)
	powers[kind] = float(POWER_TIME[kind])
	match kind:
		"nightvision":
			if fresh:
				start_night_vision()
			say("Night vision is on. Robots glow in the dark.")
		"shield":
			shield_hp = SHIELD_MAX
			say("Shield is on. It absorbs %d damage." % int(SHIELD_MAX))
		"overcharge":
			say("Overcharge: double damage and faster fire.")
		"cloak":
			say("Cloak is on. Robots see you only at close range.")
		"infinite":
			say("Infinite cells: your weapons do not drain.")

func expire_power(kind: String, quiet := false) -> void:
	powers.erase(kind)
	match kind:
		"nightvision":
			end_night_vision()
		"shield":
			shield_hp = 0.0
	if not quiet:
		say("%s ended." % String(POWER_NAMES[kind]).capitalize())

func end_all_powers() -> void:
	for kind in powers.keys():
		expire_power(kind, true)
	powers.clear()
	shield_hp = 0.0

func tick_powers(dt: float) -> void:
	for kind in powers.keys():
		powers[kind] = float(powers[kind]) - dt
		if float(powers[kind]) <= 0.0:
			expire_power(kind)
	var flick := 0.55 + 0.15 * sin(elapsed * 31.0) + (0.25 if randf() < 0.06 else 0.0)
	for key in hologram_mats:
		var m := hologram_mats[key] as StandardMaterial3D
		m.albedo_color.a = flick * (0.25 if String(key).ends_with("_beam") else 1.0)
	var kept: Array[Dictionary] = []
	for pk in power_pickups:
		var node := pk.node as Node3D
		if not is_instance_valid(node):
			continue
		if float(pk.ttl) > 0.0:
			pk.ttl = float(pk.ttl) - dt
			if float(pk.ttl) <= 0.0:
				node.queue_free()
				continue
		var holo := pk.holo as Node3D
		holo.rotate_y(dt * 2.2)
		holo.position.y = 1.05 + sin(elapsed * 3.0 + node.position.x) * 0.08
		node.visible = not (float(pk.ttl) > 0.0 and float(pk.ttl) < 4.0 and fmod(elapsed, 0.3) < 0.1)
		if flat_distance(player.position, node.position) < 1.3 and absf(player.position.y - node.position.y) < 1.6:
			grant_power(pk.kind)
			node.queue_free()
			continue
		kept.append(pk)
	power_pickups = kept

func start_night_vision() -> void:
	var env: Environment = world.sky
	env_saved = {"ambient_light_color": env.ambient_light_color, "adjustment_saturation": env.adjustment_saturation,
		"adjustment_brightness": env.adjustment_brightness, "adjustment_contrast": env.adjustment_contrast,
		"fog_light_color": env.fog_light_color, "fog_density": env.fog_density,
		"ambient_light_energy": env.ambient_light_energy}
	for z in enemies:
		if not z.dormant:
			set_rig_overlay(z.rig, nv_overlay)

func end_night_vision() -> void:
	var env: Environment = world.sky
	for key in env_saved:
		env.set(key, env_saved[key])
	env_saved.clear()
	for z in enemies:
		set_rig_overlay(z.rig, null)
	for c in corpses:
		set_rig_overlay(c.rig, null)

func apply_vision() -> void:
	if not has_power("nightvision"):
		return
	# Green image intensifier: bright view, thin fog.
	var env: Environment = world.sky
	env.fog_density *= 0.22
	env.ambient_light_energy = maxf(env.ambient_light_energy, 1.5)
	env.ambient_light_color = Color("#8dffa0")
	env.fog_light_color = Color("#123a1c")
	env.adjustment_saturation = 0.2
	env.adjustment_brightness = 1.35
	env.adjustment_contrast = 1.12

func set_rig_overlay(rig: Dictionary, mat: Material) -> void:
	var model = rig.get("model")
	if model == null or not is_instance_valid(model):
		return
	var stack: Array[Node] = [model]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D:
			(n as GeometryInstance3D).material_overlay = mat
		stack.append_array(n.get_children())

func trigger_emp(at: Vector3) -> void:
	emp_flash = 1.0
	shake = maxf(shake, 0.55)
	play("emp")
	fx.shockwave(at + Vector3.UP * 0.5, POWER_TINTS["emp"], EMP_RADIUS)
	var stunned := 0
	var destroyed := 0
	for zombie in enemies.duplicate():
		var body := zombie.body as CharacterBody3D
		var d := flat_distance(body.position, at)
		if d > EMP_RADIUS:
			continue
		if d <= EMP_CORE and int(zombie.max_hp) <= 2:
			var push := body.position - at
			push.y = 0
			fx.burst(zombie_center(zombie), Vector3.UP, "spark", 18)
			add_score(10)
			destroyed += 1
			kill_zombie(zombie, push.normalized() * 3.0)
			continue
		zombie.stun = randf_range(4.0, 6.0)
		zombie.stun_kind = "emp"
		zombie.dormant = false
		if zombie.state == "boot":
			zombie.state = "hunt"
		zombie.stun_fx = 0.0
		zombie.power = 0.05
		zombie.flinch = 1.0
		zombie.stagger = 0.5
		zombie.revealed = true
		fx.burst(zombie_center(zombie), Vector3.UP, "spark", 10)
		stunned += 1
	say("EMP: %d robots stunned, %d destroyed." % [stunned, destroyed])

func tick_stunned(zombie: Dictionary, body: CharacterBody3D, dt: float) -> void:
	# Stunned robots stand dark and twitch while sparks run over the frame.
	zombie.stun = float(zombie.stun) - dt
	var pulsed: bool = zombie.stun_kind == "pulse"
	zombie.power = (0.4 + 0.6 * randf() if pulsed else (0.7 if randf() < 0.06 else 0.04))
	zombie.stun_fx = float(zombie.stun_fx) - dt
	if float(zombie.stun_fx) <= 0.0:
		zombie.stun_fx = randf_range(0.3, 0.8)
		zombie.flinch = 0.6
		fx.burst(zombie_center(zombie) + Vector3(randf_range(-0.2, 0.2), randf_range(-0.3, 0.3), 0), Vector3.UP, "spark", 5)
	var knock: Vector3 = (zombie.knock as Vector3).move_toward(Vector3.ZERO, dt * 14.0)
	zombie.knock = knock
	zombie.lift_t = maxf(0.0, float(zombie.lift_t) - dt)
	var vy: float = -1.0 if (body.is_on_floor() and float(zombie.lift_t) <= 0.0) else float(zombie.vy) - 23.0 * dt
	zombie.vy = vy
	body.velocity = knock + Vector3.UP * vy
	var speed_before := Vector2(knock.x, knock.z).length()
	body.move_and_slide()
	if pulsed and not zombie.wall_hit and speed_before > 6.0 and body.is_on_wall():
		# Thrown into a wall or cover at speed: 1 extra damage.
		zombie.wall_hit = true
		zombie.knock = Vector3.ZERO
		fx.burst(zombie_center(zombie), Vector3.UP, "metal", 8)
		impact_sound(body.position + Vector3.UP, "crack")
		if hit_zombie(zombie, 1, Vector3.ZERO, zombie_center(zombie)):
			return
	update_tag(zombie, flat_distance(body.position, player.position))
	Zombies.animate(zombie, dt, 0.0, false, camera.global_position, elapsed)
	if float(zombie.stun) <= 0.0:
		zombie.stun = 0.0
		zombie.power = 1.0
		zombie.stun_kind = ""
		alert_zombie(zombie, player.position)

func assist_k() -> float:
	# Touch aim assist strength: the setting times the difficulty value. Off on desktop.
	if not touch or assist_level == 0:
		return 0.0
	return float([0.0, 0.5, 1.0, 2.0][assist_level]) * dv("assist")

func assist_cone() -> float:
	return deg_to_rad(ASSIST_CONE_DEG) * float([0.0, 0.75, 1.0, 2.0][assist_level]) * clampf(dv("assist"), 0.6, 1.4)

func lead_point(z: Dictionary, origin: Vector3, w: int) -> Vector3:
	# Center mass, led by the bolt travel time so moving robots still get hit.
	var c := zombie_center(z)
	var v := (z.body as CharacterBody3D).velocity
	v.y = 0.0
	return c + v * (origin.distance_to(c) / float(BOLT_SPEED[w]))

func assist_valid(z: Dictionary, origin: Vector3, fwd: Vector3, cone_k: float) -> bool:
	if z.is_empty() or not enemies.has(z) or z.dormant:
		return false
	var c := zombie_center(z)
	var to := c - origin
	var d := to.length()
	if d < 0.8 or d > effective_range():
		return false
	if fwd.angle_to(to) > assist_cone() * cone_k:
		return false
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin, c, 1)).is_empty()

func assist_pick(origin: Vector3, fwd: Vector3) -> Dictionary:
	# Keep the current target during a burst unless it dies or leaves the cone.
	if fire_finger >= 0 and assist_valid(assist_lock, origin, fwd, 1.5):
		return assist_lock
	var best := INF
	var pick: Dictionary = {}
	for z in enemies:
		if z.dormant:
			continue
		var to := zombie_center(z) - origin
		var d := to.length()
		if d < 0.8 or d > effective_range():
			continue
		var ang := fwd.angle_to(to)
		if ang > assist_cone():
			continue
		var score := ang + d * 0.004
		if score < best and assist_valid(z, origin, fwd, 1.0):
			best = score
			pick = z
	return pick

func assist_turn(target: Vector3, max_step: float, frac: float) -> void:
	var origin := camera.global_position
	var local := camera.global_transform.basis.inverse() * (target - origin)
	var yaw_err := atan2(-local.x, -local.z)
	var pitch_err := atan2(local.y, Vector2(local.x, local.z).length())
	player.rotate_y(clampf(yaw_err * frac, -max_step, max_step))
	camera.rotation.x = clampf(camera.rotation.x + clampf(pitch_err * frac, -max_step, max_step), -1.32, 1.32)

func aim_assist(dt: float) -> void:
	# Touch magnetism: while Fire is held or the player drags, the view eases toward the target.
	# It never snaps and never overshoots: each step is a fraction of the error.
	var k := assist_k()
	if k <= 0.0:
		return
	var origin := camera.global_position
	var fwd := -camera.global_transform.basis.z
	var pick := assist_pick(origin, fwd)
	if pick.is_empty():
		assist_lock = {}
		assist_ramp = 0.0
		return
	if not is_same(pick, assist_lock):
		assist_ramp = 0.0
	assist_lock = pick
	assist_ramp = minf(1.0, assist_ramp + dt / 0.2)
	var max_step := deg_to_rad(ASSIST_RATE_DEG) * k * assist_ramp * dt
	assist_turn(lead_point(pick, origin, weapon), max_step, minf(1.0, dt * 12.0))

func assist_flick() -> void:
	# A Fire tap with nothing under the crosshair turns the view 70% of the way to a robot in the cone.
	if assist_k() <= 0.0:
		return
	var origin := camera.global_position
	var fwd := -camera.global_transform.basis.z
	if not target_query(origin, fwd).is_empty():
		return
	var pick := assist_pick(origin, fwd)
	if pick.is_empty():
		return
	assist_lock = pick
	assist_turn(lead_point(pick, origin, weapon), PI, 0.7)

func touch_action() -> String:
	# Label for the contextual Action button. Empty when there is nothing to do here.
	var st := nearby_station()
	if not st.is_empty():
		if st.kind == "ammo":
			return "BUY CELLS" if score >= AMMO_COST and rounds < cells_cap() else ""
		return "UPGRADE" if weapon_level[weapon] == 0 and score >= UPGRADE_COST else ""
	if mode == "endless" or campaign.layout.is_empty():
		return ""
	var a: String = campaign.touch_action()
	if a != "":
		return a
	var h: String = build.hint()
	if h.begins_with("Refill"):
		return "REFILL"
	if h.begins_with("Repair"):
		return "REPAIR"
	return ""

# ---------------------------------------------------------------- Minimap

static func v2(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func build_endless_map() -> void:
	map_dirty = false
	map_static.clear()
	var keys := chunks.keys()
	keys.sort()
	for idx in keys:
		var cdata: Dictionary = chunks[idx]
		var feats: Array = cdata.get("map", [])
		for f in feats:
			map_static.append(f)

func minimap_data() -> Dictionary:
	var items: Array[Dictionary] = []
	var approach: Array = []
	if mode == "campaign":
		if not campaign.layout.is_empty():
			if map_dirty or map_static.is_empty():
				map_dirty = false
				map_static = campaign.map_static()
			campaign.minimap_items(items)
			build.minimap_items(items)
			approach = campaign.approach_points()
	else:
		for st in stations:
			var safe: bool = st.get("safe", false)
			items.append({"k": "safehouse" if safe else "station", "p": v2(st.pos), "obj": safe and dawn_left > 0.0, "dim": false})
	for pk in endless_pickups:
		if is_instance_valid(pk.node):
			items.append({"k": "pickup", "p": v2((pk.node as Node3D).position), "obj": false, "dim": false})
	for d in drops:
		if is_instance_valid(d.node):
			items.append({"k": "pickup", "p": v2((d.node as Node3D).position), "obj": false, "dim": false})
	for pk in power_pickups:
		if is_instance_valid(pk.node):
			items.append({"k": "power", "p": v2((pk.node as Node3D).position), "obj": false, "dim": false, "tint": POWER_TINTS[pk.kind]})
	var robots: Array[Dictionary] = []
	var nv := has_power("nightvision")
	for z in enemies:
		if z.dormant:
			continue
		var bp := (z.body as Node3D).position
		var aware: bool = z.state in ["hunt", "shriek", "boot"]
		var near_d := flat_distance(bp, player.position)
		if difficulty == 3 and near_d > 8.0:
			continue
		var lit: bool = mode == "campaign" and (build.in_flood(bp) or (campaign.floods_on and flat_distance(bp, campaign.site_core()) < 16.0))
		if aware or nv or lit or near_d <= 12.0:
			robots.append({"p": v2(bp), "stun": float(z.stun) > 0.0, "aware": aware, "kind": z.kind})
	return {"static": map_static, "items": items, "robots": robots, "approach": approach}

func _process(dt: float) -> void:
	update_ambient(dt)
	if title_active:
		tick_title(dt)
	fade = maxf(0.0, fade - dt * 2.2)

# ---------------------------------------------------------------- Title screen

func start_title() -> void:
	# Live backdrop: a slow dolly down the rainy night street, with shambling silhouettes in the fog.
	title_active = true
	title_cam = Camera3D.new()
	add_child(title_cam)
	title_cam.fov = 66.0
	title_cam.near = 0.05
	title_cam.far = 90.0
	title_cam.current = true
	world.attach_rain(title_cam)
	# The far skyline windows and the ash motes read as floating squares over the title. Hide them here.
	if world.skyline != null:
		world.skyline.visible = false
	if world.dust != null:
		world.dust.visible = false
	# The sky would draw the sun disk as a gray disc behind the title letters.
	world.sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	for i in range(3):
		var node := Node3D.new()
		add_child(node)
		var kind: String = ["walker", "brute", "stalker"][i]
		var st: Dictionary = Zombies.stats(kind)
		var rig: Dictionary = Zombies.build(node, kind, float(st.size), zrng)
		var bot := {"rig": rig, "kind": kind, "body": node, "gait": randf() * TAU, "twitch_cd": randf(), "twitch_vec": Vector3.ZERO,
			"twitch_amt": 0.0, "flinch": 0.0, "swipe": 0.0, "scream": 0.0, "lunge_t": 0.0, "glow": 1.7, "power": 1.0,
			"speed": randf_range(0.22, 0.32), "aware": i == 1, "lane": TITLE_LANES[i]}
		title_bots.append(bot)
		place_title_bot(bot, TITLE_STARTS[i])
	# The focal point: the street lamp on the right, turned amber and flickering behind the robots.
	var lamp: OmniLight3D = world.street_lamps[1]
	title_halo = fx.flash_sprite(Color(TITLE_LAMP, 0.5))
	title_halo.pixel_size = 0.03
	add_child(title_halo)
	title_halo.global_position = lamp.global_position + Vector3(0, 0.2, 0)
	title_drone = title_track()
	title_drone.play()

func place_title_bot(bot: Dictionary, z: float) -> void:
	# Mid-distance on the right half of the frame, walking slowly toward the camera.
	var node := bot.body as Node3D
	node.position = Vector3(float(bot.lane) + randf_range(-0.3, 0.3), 0.03, z)
	var to_cam := TITLE_CAM - node.position
	node.rotation.y = atan2(to_cam.x, to_cam.z) + randf_range(-0.15, 0.15)

func title_move(d: int) -> void:
	hud.title_sel = wrapi(hud.title_sel + d, 0, 7 if touch else 6)
	play("tick")

func title_activate(i: int) -> void:
	match i:
		0: menu_action()
		1: start_endless()
		2:
			show_help = not show_help
			play("click")
		3: cycle_quality()
		4: cycle_difficulty()
		5: toggle_invincible()
		6: cycle_assist()

func tick_title(dt: float) -> void:
	title_t += dt
	elapsed += dt
	# A fixed, slowly breathing shot from the left curb: the road leads from the bottom right into the fog.
	title_cam.position = TITLE_CAM + Vector3(sin(title_t * 0.13) * 0.12, sin(title_t * 0.7) * 0.03, sin(title_t * 0.09) * 0.2)
	title_cam.look_at(TITLE_CAM + Vector3(-2.0 + sin(title_t * 0.11) * 0.15, -0.12, -14.0), Vector3.UP)
	title_cam.rotation.z += sin(title_t * 0.21) * 0.008
	# Lightning every 6-12 s. It reveals the silhouettes. Low graphics skips it.
	if quality > 0:
		title_flash_cd -= dt
		if title_flash_cd <= 0.0:
			title_flash_cd = randf_range(6.0, 12.0)
			title_flash = 0.3
			play("thunder")
	title_flash = maxf(0.0, title_flash - dt)
	var k := title_flash / 0.3
	if fmod(title_flash, 0.1) < 0.04:
		k *= 0.4
	world.sky_mat.sky_horizon_color = Color("#0f1c23")
	world.sky_mat.sky_top_color = Color("#050b10")
	world.sky_mat.ground_horizon_color = Color("#0b151a")
	world.sky.fog_light_color = Color("#13222a")
	world.sky.fog_density = lerpf(0.04, 0.02, k)
	world.sky.ambient_light_energy = lerpf(0.24, 0.75, k)
	world.sun.light_energy = lerpf(0.12, 1.4, k)
	world.sun.light_color = Color("#8fb3c9")
	world.set_grade(1.0)
	world.set_wet(1.0)
	world.set_rain(true)
	blackout = false
	update_world_lights()
	# The amber lamp flickers: steady most of the time, with short stutters every few seconds.
	var lamp: OmniLight3D = world.street_lamps[1]
	var bulb: StandardMaterial3D = world.street_bulbs[1]
	var flick := 1.0
	var ft := fmod(title_t, 5.3)
	if ft < 0.45:
		flick = 0.15 if fmod(ft, 0.12) < 0.05 else 0.85
	elif fmod(title_t, 1.7) < 0.04:
		flick = 0.6
	lamp.light_color = TITLE_LAMP
	lamp.omni_range = 12.0
	lamp.light_energy = 2.6 * flick
	bulb.albedo_color = TITLE_LAMP
	bulb.emission = TITLE_LAMP
	bulb.emission_energy_multiplier = 3.0 * flick
	title_halo.modulate = Color(TITLE_LAMP, 0.5 * flick)
	for bot in title_bots:
		var node := bot.body as Node3D
		var dir := Vector3(sin(node.rotation.y), 0.0, cos(node.rotation.y))
		node.position += dir * float(bot.speed) * dt
		Zombies.animate(bot, dt, 0.9, bot.aware, title_cam.global_position, title_t)
		# Reset deep in the fog, where the fog hides the jump.
		if node.position.z > TITLE_CAM.z - 7.5:
			place_title_bot(bot, TITLE_CAM.z - randf_range(16.0, 18.0))

func end_title() -> void:
	if not title_active:
		return
	title_active = false
	for bot in title_bots:
		(bot.body as Node3D).queue_free()
	title_bots.clear()
	if world.skyline != null:
		world.skyline.visible = true
	if world.dust != null:
		world.dust.visible = true
	world.sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_AND_SKY
	world.street_lamps[1].light_color = Color("#cde3da")
	world.street_lamps[1].omni_range = 6.5
	world.street_bulbs[1].albedo_color = Color("#cde3da")
	world.street_bulbs[1].emission = Color("#cde3da")
	title_halo.queue_free()
	world.attach_rain(player)
	camera.current = true
	title_cam.queue_free()
	darkness = 0.0
	lightning_flash = 0.0
	title_flash = 0.0
	fade = 1.0
	show_help = false

func title_track() -> AudioStreamPlayer:
	# A low drone and radio static. The loop is exactly 5 s, so every tone completes whole cycles.
	var rate := 11025
	var length := 5.0
	var frames := int(rate * length)
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 1977
	var lp := 0.0
	var hold := 0.0
	for i in range(frames):
		var t := float(i) / rate
		var n := noise.randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.3
		if noise.randf() < 0.002:
			hold = n
		hold *= 0.995
		var swell := 0.55 + 0.45 * sin(TAU * t / length)
		var drone := (sin(TAU * 41.2 * t) + 0.8 * sin(TAU * 42.0 * t) + 0.35 * sin(TAU * 82.4 * t)) * 0.22
		var stat := (n - lp) * 0.12 * swell + hold * 0.25
		var carrier := sin(TAU * 1400.0 * t) * 0.012 * (0.5 + 0.5 * sin(TAU * 0.4 * t))
		bytes.encode_s16(i * 2, int(clampf(drone + stat + carrier, -0.95, 0.95) * 22000.0))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = rate
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_begin = 0
	wave.loop_end = frames
	wave.data = bytes
	var p := AudioStreamPlayer.new()
	p.stream = wave
	p.volume_db = -60.0
	add_child(p)
	return p

func update_ambient(dt: float) -> void:
	var day_p := audio.get("ambient_day") as AudioStreamPlayer
	var night_p := audio.get("ambient_night") as AudioStreamPlayer
	if day_p == null or night_p == null:
		return
	var is_night := phase in ["night", "rescue", "endless"]
	var day_target := -11.0 if (active() and not is_night) else -32.0
	var night_target := (-6.5 if blackout else -9.0) if (active() and is_night) else -32.0
	if not active():
		day_target = -24.0
		night_target = -36.0
	if phase == "ready" and not paused:
		day_target = -40.0
		night_target = -20.0
	day_p.volume_db = move_toward(day_p.volume_db, day_target, dt * 16.0)
	night_p.volume_db = move_toward(night_p.volume_db, night_target, dt * 16.0)
	if title_drone != null:
		# The drone fades out on Start.
		var drone_target := -10.0 if title_active else -70.0
		title_drone.volume_db = move_toward(title_drone.volume_db, drone_target, dt * (30.0 if title_active else 20.0))
		if not title_active and title_drone.volume_db <= -69.0:
			title_drone.queue_free()
			title_drone = null

func ambient_track(is_night: bool) -> AudioStreamPlayer:
	var rate := 16000
	var length := 6.0
	var frames := int(rate * length)
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = 409 if is_night else 211
	var lp := 0.0
	for i in range(frames):
		var t := float(i) / rate
		var lfo := 0.55 + 0.45 * sin(TAU * t / length)
		var w := noise.randf_range(-1.0, 1.0)
		lp = lp * 0.94 + w * 0.06
		var wind := lp * (0.65 if is_night else 0.48) * lfo
		var f1 := 36.708 if is_night else 48.999
		var f2 := 38.891 if is_night else 51.913
		var drone := (sin(TAU * f1 * t) + 0.72 * sin(TAU * f2 * t)) * (0.28 if is_night else 0.18)
		var pulse := sin(TAU * (110.0 if is_night else 146.83) * t) * (0.08 * (0.5 + 0.5 * sin(TAU * t * (2.0 if is_night else 0.5))))
		var chime := sin(TAU * (233.08 if is_night else 293.66) * t) * maxf(0.0, sin(TAU * t / length)) * 0.06
		var sample := clampf(wind + drone + pulse + chime, -0.95, 0.95)
		bytes.encode_s16(i * 2, int(sample * 21000))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = rate
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_begin = 0
	wave.loop_end = frames
	wave.data = bytes
	var p := AudioStreamPlayer.new()
	p.stream = wave
	p.volume_db = -26.0
	add_child(p)
	return p
func tone(sound: String) -> AudioStreamPlayer:
	var rate := 22050
	var lengths := {"zap_ion": 0.2, "zap_arc": 0.34, "zap_pulse": 0.13, "zap_rail": 0.62, "swing": 0.18, "hit": 0.32,
		"radio": 0.43, "pick": 0.18, "growl": 0.6, "blackout": 0.8, "thump": 0.18, "blast": 1.8, "reload": 0.16,
		"recharge": 1.0, "click": 0.06, "step": 0.08, "round_sting": 1.45, "sting": 1.1, "shove": 0.2, "buy": 0.36,
		"land": 0.14, "emp": 1.3, "power": 0.7, "shield_hit": 0.3, "blast_e": 1.8, "ring": 2.0, "tail": 1.2,
		"dry": 0.05, "dull": 0.12, "pulse": 0.95, "ready": 0.45, "hit_confirm": 0.09, "rail_charge": 0.36, "vent": 1.2, "beep": 0.5,
		"hiss": 0.6, "tick": 0.035, "thunder": 2.2, "siren": 3.0}
	var length: float = lengths.get(sound, 0.18)
	var frames := int(rate * length)
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = hash(sound)
	var lp := 0.0
	var hold := 0.0
	var ph := 0.0
	for i in range(frames):
		var t := float(i) / rate
		var u := t / length
		var env := minf(1.0, t * 400.0) * pow(1.0 - u, 2.0)
		var n := noise.randf_range(-1.0, 1.0)
		var value := 0.0
		match sound:
			"zap_ion":
				# Bright falling zap with a short electric crackle.
				var f := 2400.0 * pow(0.18, u)
				ph += f / rate
				value = sin(TAU * ph) * 0.5 + signf(sin(TAU * ph * 0.5)) * 0.12 + n * 0.3 * exp(-t * 60.0)
				env = minf(1.0, t * 900.0) * pow(1.0 - u, 2.4)
			"zap_arc":
				# Crackling arc: random spikes over a 60 Hz buzz.
				if noise.randf() < 0.08:
					hold = noise.randf_range(-1.0, 1.0)
				hold *= 0.94
				var f := 900.0 * pow(0.25, u)
				ph += f / rate
				value = hold * 0.7 + signf(sin(TAU * 60.0 * t)) * 0.12 + sin(TAU * ph) * 0.28
				env = minf(1.0, t * 600.0) * pow(1.0 - u, 1.6)
			"zap_pulse":
				var f := 1500.0 - 800.0 * u
				ph += f / rate
				value = signf(sin(TAU * ph)) * 0.3 + sin(TAU * ph * 2.0) * 0.18
				env = minf(1.0, t * 1200.0) * pow(1.0 - u, 3.0)
			"zap_rail":
				# Sharp snap, a deep falling sweep and a long metallic ring.
				var f := 3200.0 * pow(0.025, u)
				ph += f / rate
				value = sin(TAU * ph) * 0.55 + n * 0.8 * exp(-t * 90.0) + sin(TAU * 3150.0 * t) * 0.12 * exp(-t * 6.0)
				env = minf(1.0, t * 1500.0) * pow(1.0 - u, 1.4)
			"recharge":
				# Rising capacitor whine.
				var f := 260.0 * pow(6.0, u)
				ph += f / rate
				value = sin(TAU * ph) * 0.26 + sin(TAU * ph * 2.01) * 0.09 + sin(TAU * 100.0 * t) * 0.06
				env = minf(1.0, t * 30.0) * (0.55 + 0.45 * u) * minf(1.0, (1.0 - u) * 20.0)
			"reload":
				value = (sin(TAU * 1320.0 * t) if t < 0.05 else sin(TAU * 1980.0 * t)) * 0.3
			"swing":
				lp += (n - lp) * 0.3
				value = lp * sin(PI * u) * 0.9
			"hit":
				# Player hit: a static burst and a low thud.
				if i % 3 == 0:
					hold = n
				value = hold * 0.5 * exp(-t * 9.0) + sin(TAU * (90.0 - 60.0 * u) * t) * 0.5
				env = minf(1.0, t * 400.0) * pow(1.0 - u, 1.5)
			"shield_hit":
				var f := 700.0 + 200.0 * sin(t * 90.0)
				ph += f / rate
				value = sin(TAU * ph) * 0.35 + sin(TAU * ph * 1.5) * 0.18 + n * 0.15 * exp(-t * 30.0)
			"radio":
				value = sin(TAU * (520.0 if t < 0.16 else 780.0) * t) * 0.42 if t < 0.12 or t > 0.16 else 0.0
			"pick":
				value = sin(TAU * 620.0 * t) * 0.25 + sin(TAU * 930.0 * t) * 0.18
			"click":
				value = n * 0.25 + sin(TAU * 1500.0 * t) * 0.25
				env = pow(1.0 - u, 4.0)
			"step":
				# Soft scuff: filtered noise and a faint low tap.
				lp += (n - lp) * 0.08
				value = lp * 0.42 + sin(TAU * 70.0 * t) * 0.1
				env = minf(1.0, t * 160.0) * pow(1.0 - u, 3.0)
			"growl":
				# Horde call: a low, bit-crushed electronic groan.
				var f := 55.0 + sin(t * 20.0) * 8.0
				ph += f / rate
				value = clampf((fmod(ph, 1.0) * 2.0 - 1.0) * 1.6 * (0.6 + 0.4 * sin(TAU * 31.0 * t)), -0.8, 0.8)
				value = snappedf(value, 0.125)
				env = minf(1.0, t * 40.0) * pow(1.0 - u, 1.2)
			"blackout":
				var f := 520.0 * pow(0.08, u)
				ph += f / rate
				value = sin(TAU * ph) * 0.4 + signf(sin(TAU * ph)) * 0.15
				env = minf(1.0, t * 100.0) * pow(1.0 - u, 1.2)
			"thump":
				value = sin(TAU * (54.0 - 40.0 * t) * t) * 0.6
			"blast", "blast_e":
				# Layered boom: a crack transient, a sub-bass thump, a crackle tail and a distant echo.
				lp += (n - lp) * 0.16
				if noise.randf() < 0.025 * (1.0 - u):
					hold = n
				hold *= 0.96
				var crack := n * exp(-t * 70.0) * 0.9
				var sub := sin(TAU * (48.0 - 22.0 * minf(1.0, t * 2.0)) * t) * exp(-t * 2.6) * 0.75
				var body := lp * exp(-t * 3.2) * 0.7
				var tail := hold * 0.32 * exp(-t * 1.5)
				var te := t - 0.38
				var echo := (sin(TAU * 42.0 * te) * 0.3 + n * 0.15) * exp(-te * 4.0) if te > 0.0 else 0.0
				value = crack + sub + body + tail + echo
				if sound == "blast_e":
					# Energy blast: an electric zap-sizzle layer.
					ph += (2400.0 * pow(0.1, minf(1.0, u * 2.0))) / rate
					value += sin(TAU * ph) * 0.25 * exp(-t * 4.0) + (n * 0.35 if noise.randf() < 0.2 else 0.0) * exp(-t * 2.5)
				env = minf(1.0, t * 1500.0) * pow(1.0 - u, 1.1)
			"ring":
				# Ear ringing after a very close blast.
				value = sin(TAU * 3400.0 * t) * 0.12 + sin(TAU * 3410.0 * t) * 0.06
				env = minf(1.0, t * 20.0) * pow(1.0 - u, 1.5)
			"tail":
				# Shot tail: a soft decay with two echo taps. Volume sets indoor or outdoor.
				lp += (n - lp) * 0.06
				var e1 := exp(-maxf(0.0, t - 0.18) * 9.0) * (0.5 if t > 0.18 else 0.0)
				var e2 := exp(-maxf(0.0, t - 0.42) * 7.0) * (0.3 if t > 0.42 else 0.0)
				value = lp * (exp(-t * 6.0) + e1 + e2) * 1.4
				env = minf(1.0, t * 300.0) * pow(1.0 - u, 1.2)
			"dry":
				value = n * 0.3 + sin(TAU * 900.0 * t) * 0.2
				env = pow(1.0 - u, 5.0)
			"dull":
				value = sin(TAU * (180.0 - 80.0 * u) * t) * 0.4 + n * 0.1
				env = pow(1.0 - u, 3.0)
			"pulse":
				# Repulse Pulse: a rising whine, a deep whump and a crackle tail.
				if t < 0.12:
					ph += (300.0 + 2600.0 * t / 0.12) / rate
					value = sin(TAU * ph) * 0.3 * (t / 0.12)
				else:
					var tt := t - 0.12
					if noise.randf() < 0.06 * exp(-tt * 3.0):
						hold = n
					hold *= 0.92
					value = sin(TAU * (60.0 - 25.0 * minf(1.0, tt * 3.0)) * tt) * 0.8 * exp(-tt * 4.0) + n * 0.5 * exp(-tt * 30.0) + hold * 0.35
				env = minf(1.0, t * 300.0) * pow(1.0 - u, 0.9)
			"ready":
				value = (sin(TAU * 880.0 * t) * 0.18 + sin(TAU * 1318.5 * t) * 0.12 * float(t > 0.12)) * exp(-fmod(t, 0.12) * 8.0)
				env = minf(1.0, t * 200.0) * pow(1.0 - u, 0.8)
			"hit_confirm":
				value = sin(TAU * 2100.0 * t) * 0.22 + sin(TAU * 3150.0 * t) * 0.12
				env = minf(1.0, t * 2000.0) * pow(1.0 - u, 2.5)
			"rail_charge":
				ph += (500.0 * pow(5.0, u)) / rate
				value = sin(TAU * ph) * 0.25 + signf(sin(TAU * ph * 0.5)) * 0.06
				env = minf(1.0, t * 60.0)
			"vent":
				# Steam vent: a long hiss.
				lp += (n - lp) * 0.5
				value = (n - lp) * 0.6
				env = minf(1.0, t * 20.0) * pow(1.0 - u, 0.7)
			"hiss":
				lp += (n - lp) * 0.5
				value = (n - lp) * 0.35
				env = sin(PI * u)
			"beep":
				value = signf(sin(TAU * 1600.0 * t)) * 0.12 if fmod(t, 0.16) < 0.08 else 0.0
				env = 1.0
			"tick":
				value = sin(TAU * 2600.0 * t) * 0.2 + n * 0.1
				env = pow(1.0 - u, 3.0)
			"thunder":
				lp += (n - lp) * 0.03
				value = lp * 3.0 * (0.6 + 0.4 * sin(TAU * 3.0 * t)) + sin(TAU * 32.0 * t) * 0.2 * exp(-t * 1.5)
				env = minf(1.0, t * 6.0) * pow(1.0 - u, 1.4)
			"siren":
				# Distant air-raid siren for the end of dawn.
				ph += (420.0 + 160.0 * sin(TAU * 0.33 * t)) / rate
				value = sin(TAU * ph) * 0.22 + sin(TAU * ph * 2.0) * 0.06
				env = minf(1.0, t * 1.5) * minf(1.0, (1.0 - u) * 3.0)
			"emp":
				# Zap-boom: a hard electric snap into a deep pulse and a fading crackle.
				lp += (n - lp) * 0.1
				if noise.randf() < 0.05 * (1.0 - u):
					hold = n
				hold *= 0.93
				var f := 1800.0 * pow(0.02, minf(1.0, u * 3.0))
				ph += f / rate
				value = sin(TAU * ph) * 0.4 * exp(-t * 5.0) + sin(TAU * (48.0 - 20.0 * u) * t) * 0.65 * exp(-t * 2.2) + hold * 0.45 + lp * 0.3 * exp(-t * 4.0)
				env = minf(1.0, t * 800.0) * pow(1.0 - u, 1.2)
			"power":
				# Pickup sting: a fast rising arpeggio with shimmer.
				var notes := [523.25, 659.25, 783.99, 1046.5]
				var idx := mini(3, int(t / 0.09))
				var f: float = notes[idx]
				var lt := t - idx * 0.09
				value = (sin(TAU * f * t) * 0.3 + sin(TAU * f * 2.003 * t) * 0.12) * exp(-lt * 6.0) + sin(TAU * 2093.0 * t) * 0.05 * sin(PI * u)
				env = minf(1.0, t * 300.0) * pow(1.0 - u, 0.8)
			"sting":
				var trem := 0.6 + 0.4 * sin(TAU * 13.0 * t)
				value = (sin(TAU * 740.0 * t) + sin(TAU * 784.0 * t) + sin(TAU * 831.0 * t) + sin(TAU * 1109.0 * t) * 0.6) * 0.13 * trem
				value += sin(TAU * (58.0 - 22.0 * t) * t) * 0.55 * exp(-t * 3.5) + n * 0.5 * exp(-t * 14.0)
				value = snappedf(value, 0.06)
			"shove":
				value = n * 0.5 + sin(TAU * 120.0 * t) * 0.35
			"buy":
				value = sin(TAU * (880.0 if t < 0.12 else 1320.0) * t) * 0.3 + sin(TAU * 440.0 * t) * 0.14
			"land":
				value = n * 0.4 + sin(TAU * (70.0 - 40.0 * t) * t) * 0.5
			"round_sting":
				var note := 146.83 if t < 0.32 else (174.61 if t < 0.64 else (220.0 if t < 0.96 else 277.18))
				var local_t := fmod(t, 0.32) if t < 0.96 else (t - 0.96)
				value = (sin(TAU * note * t) * 0.42 + sin(TAU * note * 2.0 * t) * 0.14) * exp(-local_t * 3.8)
				env = minf(1.0, t * 400.0) * pow(1.0 - u, 2.0)
		bytes.encode_s16(i * 2, int(clampf(value * env, -1.0, 1.0) * 23000.0))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = rate
	wave.data = bytes
	var sound_player := AudioStreamPlayer.new()
	sound_player.stream = wave
	add_child(sound_player)
	return sound_player

func zombie_wave(sound: String) -> AudioStreamWAV:
	# Robot voices: bit-crushed, ring-modulated and glitched so they never sound human.
	var rate := 11025
	var lengths := {"growl_a": 0.9, "growl_b": 1.1, "growl_c": 0.6, "moan_a": 2.0, "moan_b": 2.4, "radio_a": 1.8,
		"radio_b": 2.2, "shriek": 1.5, "screech": 0.4, "zstep": 0.14, "hiss": 0.45, "servo": 0.35, "boot": 0.95, "power_down": 1.2, "ping": 0.3, "crack": 0.12}
	var length: float = lengths[sound]
	var frames := int(rate * length)
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	var noise := RandomNumberGenerator.new()
	noise.seed = hash(sound)
	var ph := 0.0
	var ph2 := 0.0
	var lp := 0.0
	var hold := 0.0
	var gate := 1.0
	var pitch := 120.0
	var form := 800.0
	var on := true
	var syl := int(rate * 0.13)
	for i in range(frames):
		var t := float(i) / rate
		var u := t / length
		var env := minf(1.0, t * 30.0) * pow(1.0 - u, 1.5)
		var n := noise.randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.18
		var v := 0.0
		match sound:
			"growl_a", "growl_b", "growl_c":
				if i % 330 == 0:
					hold = noise.randf_range(-1.0, 1.0)
				var base := 70.0 if sound == "growl_a" else (52.0 if sound == "growl_b" else 96.0)
				var f := base * (1.0 + hold * 0.12) + sin(t * 9.0) * 8.0
				ph += f / rate
				var saw := fmod(ph, 1.0) * 2.0 - 1.0
				var sq := signf(sin(TAU * ph * 0.5))
				v = (saw * 0.55 + sq * 0.25) * (0.5 + 0.5 * sin(TAU * 37.0 * t)) + lp * 0.25
				v = snappedf(clampf(v * 2.2, -0.85, 0.85), 0.14)
				if fmod(t, 0.11) < 0.014 and hold > 0.3:
					v *= 0.1
				env = minf(1.0, t * 30.0) * pow(1.0 - u, 1.3) * (0.6 + 0.4 * sin(PI * u))
			"moan_a", "moan_b":
				var f := (120.0 if sound == "moan_a" else 88.0) * (1.0 - u * 0.3) + sin(t * 5.5) * 5.0
				ph += f / rate
				ph2 += f * 1.013 / rate
				v = (fmod(ph, 1.0) * 2.0 - 1.0) * 0.35 + (fmod(ph2, 1.0) * 2.0 - 1.0) * 0.3 + sin(TAU * ph * 0.5) * 0.2
				v *= 0.55 + 0.45 * sin(TAU * 23.0 * t)
				v = snappedf(clampf(v * 1.6, -0.9, 0.9), 0.1)
				if i % 260 == 0:
					gate = 0.1 if noise.randf() < 0.12 else 1.0
				v *= gate
				env = sin(PI * u)
			"radio_a", "radio_b":
				# A broken radio voice: buzzing syllables, static and dropouts.
				if i % syl == 0:
					pitch = noise.randf_range(95.0, 160.0)
					form = noise.randf_range(500.0, 1300.0)
					on = noise.randf() > 0.25
				ph += pitch / rate
				var pulse := 1.0 if fmod(ph, 1.0) < 0.12 else 0.0
				var syl_env := sin(PI * fmod(t, 0.13) / 0.13)
				var voice := pulse * (sin(TAU * form * t) + 0.6 * sin(TAU * form * 1.9 * t)) * 0.6 * syl_env
				v = (voice if on else 0.0) + (n - lp) * 0.22
				if t < 0.25:
					v += sin(TAU * (2000.0 - 6000.0 * t) * t) * 0.2
				v = snappedf(clampf(v, -1.0, 1.0), 0.12)
				env = minf(1.0, t * 10.0) * minf(1.0, (1.0 - u) * 6.0)
			"shriek":
				# Distorted siren.
				var f := 700.0 + 420.0 * sin(TAU * 1.4 * t) + u * 200.0
				ph += f / rate
				ph2 += f * 1.5 / rate
				v = signf(sin(TAU * ph)) * 0.4 + (fmod(ph2, 1.0) * 2.0 - 1.0) * 0.3 + n * 0.12
				v = snappedf(clampf(v * 1.5, -0.85, 0.85), 0.2)
				env = minf(1.0, t * 12.0) * pow(1.0 - u, 0.6)
			"screech":
				# Short glitchy screech that warns of a sprint burst.
				var f := 1800.0 + 900.0 * sin(TAU * 14.0 * t) - 600.0 * u
				ph += f / rate
				v = snappedf(clampf(signf(sin(TAU * ph)) * 0.45 + (n - lp) * 0.3, -0.9, 0.9), 0.2)
				env = minf(1.0, t * 80.0) * pow(1.0 - u, 0.8)
			"zstep":
				# Metal foot clank.
				v = n * exp(-t * 120.0) * 0.6 + (sin(TAU * 420.0 * t) * 0.3 + sin(TAU * 690.0 * t) * 0.2 + sin(TAU * 1130.0 * t) * 0.12) * exp(-t * 40.0)
				v += sin(TAU * (65.0 - 30.0 * u) * t) * 0.35 * exp(-t * 25.0)
				env = 1.0
			"hiss":
				# Servo whir that rises into a lunge.
				var f := 260.0 + 600.0 * u
				ph += f / rate
				v = (fmod(ph, 1.0) * 2.0 - 1.0) * 0.4 * (0.6 + 0.4 * sin(TAU * 45.0 * t)) + (n - lp) * 0.25
				env = sin(PI * u)
			"servo":
				var f := 180.0 + 260.0 * sin(PI * u)
				ph += f / rate
				v = (fmod(ph, 1.0) * 2.0 - 1.0) * 0.35 + sin(TAU * ph * 3.0) * 0.1
				env = sin(PI * u)
			"boot":
				# Boot-up whine with relay clicks and a final burst.
				var f := 140.0 * pow(18.0, u)
				ph += f / rate
				v = sin(TAU * ph) * 0.45 + signf(sin(TAU * ph)) * 0.1
				if fmod(t, 0.12) < 0.006:
					v += n * 0.9
				if u > 0.85:
					v += n * 0.5 * (u - 0.85) * 6.0
				env = minf(1.0, t * 8.0) * minf(1.0, (1.0 - u) * 12.0)
			"ping":
				# Metal ping on a robot hit.
				v = (sin(TAU * 1850.0 * t) * 0.4 + sin(TAU * 2930.0 * t) * 0.25 + sin(TAU * 4410.0 * t) * 0.12) * exp(-t * 18.0) + n * 0.4 * exp(-t * 200.0)
				env = 1.0
			"crack":
				# Bolt impact on a wall or the ground.
				v = n * exp(-t * 60.0) * 0.8 + sin(TAU * (220.0 - 120.0 * u) * t) * 0.3 * exp(-t * 30.0)
				env = 1.0
			"power_down":
				var f := 1700.0 * pow(0.03, u)
				ph += f / rate
				v = sin(TAU * ph) * 0.45 + (n * 0.35 if noise.randf() < 0.05 else 0.0)
				env = minf(1.0, t * 50.0) * pow(1.0 - u, 0.9)
		bytes.encode_s16(i * 2, int(clampf(v * env, -1.0, 1.0) * 26000.0))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = rate
	wave.data = bytes
	return wave
