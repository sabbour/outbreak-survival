extends RefCounted

# Procedural derelict robots, rigged from pivots so every part animates without imported assets.
const World = preload("res://world.gd")
const Fx = preload("res://fx.gd")
const METALS := [Color("#5a6066"), Color("#4a4f52"), Color("#6b6255"), Color("#3d4347"), Color("#5e5248"), Color("#525a52")]
const FRAME := Color("#1c2023")
const SKINS := [Color("#b8a48e"), Color("#9c8f80"), Color("#c9b7a3"), Color("#8f8478")]
const CLOTH := [Color("#2c3236"), Color("#3b2f2a"), Color("#33382b"), Color("#2a2c35"), Color("#4a3a2e")]
const WIRES := [Color("#111314"), Color("#c9a227"), Color("#2a4a8a"), Color("#1d1d1d"), Color("#3a6a3a")]
const SCORCH := Color("#141210")
const SPARK := Color("#9fe8ff")
const ACCENTS := {"walker": Color("#ffb13b"), "brute": Color("#ff7a22"), "stalker": Color("#ff2d2d"),
	"crawler": Color("#b46bff"), "screamer": Color("#4dff7a"), "boss": Color("#ff3355")}
const NAMES := {"walker": "WALKER", "brute": "BRUTE", "stalker": "STALKER", "crawler": "CRAWLER", "screamer": "SCREAMER", "boss": "BOSS"}
const DESIGNATIONS := {"walker": ["UNIT-%02d", "PATROL-%02d"], "brute": ["HAULER", "LOADER-%02d"], "stalker": ["UNIT-%02d", "RECON-%02d"],
	"crawler": ["TORSO-%02d", "SALVAGE-%02d"], "screamer": ["SIREN", "ALARM-%02d"],
	"boss": ["JUGGERNAUT-%02d", "WARDEN-%02d", "COLOSSUS-%02d", "BREAKER-%02d"]}

# Plating with a cold fresnel rim. The rim gets stronger with distance, so silhouettes read through the fog.
const SKIN_SHADER := """
shader_type spatial;
uniform vec4 albedo : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float rough = 0.42;
uniform float metal = 0.55;
uniform vec4 rim_color : source_color = vec4(0.62, 0.88, 1.0, 1.0);
uniform float rim_strength = 0.6;
uniform float power = 1.0;
varying float vdist;

void vertex() {
	vdist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = rough;
	METALLIC = metal;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.6);
	float comp = 1.0 + clamp(vdist * 0.09, 0.0, 2.2);
	EMISSION = rim_color.rgb * fres * rim_strength * comp * power + albedo.rgb * 0.05 * power;
}
"""

# Target outline: an inverted hull pushed out from each part center, pulsing at 2 Hz.
const OUTLINE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.72, 0.3, 1.0);
uniform float grow = 0.018;

void vertex() {
	float l = length(VERTEX);
	VERTEX += (l > 0.0001 ? VERTEX / l : NORMAL) * grow;
}

void fragment() {
	ALBEDO = color.rgb * (0.75 + 0.35 * sin(TIME * 12.566));
}
"""

static var _skin_shader: Shader
static var _outline_mat: ShaderMaterial
static var _halo_tex: Texture2D


static func outline_material() -> ShaderMaterial:
	if _outline_mat == null:
		var sh := Shader.new()
		sh.code = OUTLINE_SHADER
		_outline_mat = ShaderMaterial.new()
		_outline_mat.shader = sh
	return _outline_mat


static func skin_material(color: Color, soft: bool) -> ShaderMaterial:
	if _skin_shader == null:
		_skin_shader = Shader.new()
		_skin_shader.code = SKIN_SHADER
	var m := ShaderMaterial.new()
	m.shader = _skin_shader
	# Lighter plating than the fog and the ground, and low roughness to catch the flashlight.
	m.set_shader_parameter("albedo", color.lightened(0.05 if soft else 0.14))
	m.set_shader_parameter("rough", 0.8 if soft else 0.4)
	m.set_shader_parameter("metal", 0.0 if soft else 0.6)
	m.set_shader_parameter("rim_strength", 0.3 if soft else 0.62)
	return m


static func set_outline(rig: Dictionary, color: Variant) -> void:
	# color null removes the outline pass.
	var mat: ShaderMaterial = null
	if color != null:
		mat = outline_material()
		mat.set_shader_parameter("color", color)
	for m in rig.get("skin_mats", []):
		(m as ShaderMaterial).next_pass = mat


static func set_power_look(rig: Dictionary, power: float) -> void:
	if absf(power - float(rig.get("lp", -1.0))) < 0.02:
		return
	rig.lp = power
	for m in rig.get("skin_mats", []):
		(m as ShaderMaterial).set_shader_parameter("power", power)
	(rig.accent_mat as StandardMaterial3D).emission_energy_multiplier = 1.8 * power
	var halo := rig.halo as Sprite3D
	halo.visible = power > 0.05
	halo.modulate.a = clampf(power, 0.0, 1.0) * 0.85


static func designation(kind: String, rng: RandomNumberGenerator) -> String:
	var opts: Array = DESIGNATIONS.get(kind, ["UNIT-%02d"])
	var pick: String = opts[rng.randi() % opts.size()]
	if pick.contains("%"):
		pick = pick % (rng.randi() % 98 + 1)
	return "%s // %s" % [NAMES.get(kind, kind.to_upper()), pick]


static func stats(kind: String) -> Dictionary:
	match kind:
		"boss":
			return {"size": 2.1, "hp": 18, "speed": 2.25, "radius": 0.36, "height": 1.69}
		"brute":
			return {"size": 1.28, "hp": 4, "speed": 2.45, "radius": 0.32, "height": 1.69}
		"stalker":
			return {"size": 0.82, "hp": 2, "speed": 3.3, "radius": 0.32, "height": 1.69}
		"crawler":
			return {"size": 0.9, "hp": 2, "speed": 3.0, "radius": 0.3, "height": 0.8}
		"screamer":
			return {"size": 0.9, "hp": 2, "speed": 3.2, "radius": 0.3, "height": 1.8}
	return {"size": 0.86, "hp": 2, "speed": 2.8, "radius": 0.32, "height": 1.69}


static func pivot(parent: Node3D, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = at
	parent.add_child(node)
	return node


# Low graphics: small detail parts are skipped, so each robot uses fewer nodes on phones.
static var low_detail := false


static func detail(piece: MeshInstance3D) -> MeshInstance3D:
	piece.visibility_range_end = 17.0
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if low_detail:
		piece.get_parent().remove_child(piece)
		piece.queue_free()
	return piece


static func plate(parent: Node3D, at: Vector3, size: Vector3, color: Color, rng: RandomNumberGenerator) -> MeshInstance3D:
	# Dented armor plate: a slightly skewed box.
	var p := World.mesh_box(parent, at, size, color, "concrete")
	p.rotation = Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.1, 0.1), rng.randf_range(-0.12, 0.12))
	return p


static func wires(parent: Node3D, at: Vector3, count: int, rng: RandomNumberGenerator, length := 0.26) -> void:
	if low_detail:
		count = mini(count, 1)
	for i in range(count):
		var w := detail(World.mesh_box(parent, at + Vector3(rng.randf_range(-0.05, 0.05), -length * 0.5, rng.randf_range(-0.04, 0.04)), Vector3(0.014, length, 0.014), WIRES[rng.randi() % WIRES.size()]))
		w.rotation = Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.5, 0.5))
		w.scale.y = rng.randf_range(0.6, 1.4)


static func servo(parent: Node3D, at: Vector3, r: float) -> void:
	World.mesh_sphere(parent, at, r, FRAME)


static func build(body: Node3D, kind: String, size: float, rng: RandomNumberGenerator) -> Dictionary:
	# The boss uses the brute frame with extra armor and glowing weak points.
	var is_boss := kind == "boss"
	if is_boss:
		kind = "brute"
	var model := Node3D.new()
	body.add_child(model)
	model.scale = Vector3.ONE * size
	var metal: Color = METALS[rng.randi() % METALS.size()]
	var trim: Color = METALS[rng.randi() % METALS.size()].darkened(0.25)
	var skin: Color = SKINS[rng.randi() % SKINS.size()]
	var cloth: Color = CLOTH[rng.randi() % CLOTH.size()]
	var thin := 1.0
	var arm_len := rng.randf_range(0.74, 0.9)
	var hunch := rng.randf_range(0.25, 0.5)
	var eye_color := Color("#ff4a2a")
	var eye_energy := 3.4
	match kind:
		"brute":
			thin = 1.4
			arm_len = rng.randf_range(0.82, 0.95)
			hunch = rng.randf_range(0.45, 0.6)
			metal = Color("#6b5a2a") if rng.randf() < 0.5 else Color("#5c5f3a")
			eye_color = Color("#ffb02a")
		"stalker":
			thin = 0.76
			arm_len = rng.randf_range(0.95, 1.1)
			hunch = rng.randf_range(0.6, 0.85)
			metal = Color("#24282b")
			trim = Color("#15181a")
			eye_color = Color("#ff2418")
			eye_energy = 4.8
		"crawler":
			thin = 0.86
			arm_len = rng.randf_range(0.82, 0.92)
			metal = metal.darkened(0.35)
			eye_color = Color("#7affc4")
			eye_energy = 1.8
		"screamer":
			thin = 0.82
			arm_len = rng.randf_range(0.92, 1.02)
			hunch = rng.randf_range(0.08, 0.22)
			eye_color = Color("#e8f4ff")
			eye_energy = 5.0
	eye_energy *= 1.45
	var eye_mat := World._emissive(eye_color, eye_energy)
	var spark_mat := World._emissive(SPARK, 3.0)
	var sparks: Array[Node3D] = []
	var missing := 0
	if kind in ["walker", "stalker", "crawler"] and rng.randf() < 0.18:
		missing = -1 if rng.randf() < 0.5 else 1
	var hip_y := 0.28 if kind == "crawler" else 0.98
	var hips := pivot(model, Vector3(0, hip_y, 0))
	plate(hips, Vector3(0, 0, 0.02), Vector3(0.32, 0.15, 0.2), trim, rng).scale.x = thin
	World.mesh_cyl(hips, Vector3(0, -0.02, 0), 0.05, 0.05, 0.36 * thin, FRAME).rotation.z = PI / 2.0
	var thighs: Array[Node3D] = []
	var knees: Array[Node3D] = []
	for side in [-1, 1]:
		var thigh := pivot(hips, Vector3(side * 0.12 * thin, -0.04, 0))
		var knee := pivot(thigh, Vector3(0, -0.47, 0))
		if kind == "crawler":
			# Legless torso: torn stubs and dragging cables.
			World.mesh_cyl(thigh, Vector3(0, -0.08, 0), 0.05, 0.06, 0.16, FRAME)
			wires(thigh, Vector3(0, -0.16, 0), 3, rng, 0.4)
		else:
			World.mesh_cyl(thigh, Vector3(0, -0.24, 0), 0.03, 0.035, 0.46, FRAME, "", 6)
			plate(thigh, Vector3(0, -0.22, 0.045), Vector3(0.12, 0.3, 0.05), metal, rng).scale.x = thin
			servo(knee, Vector3.ZERO, 0.055)
			World.mesh_cyl(knee, Vector3(0, -0.24, 0), 0.026, 0.03, 0.46, FRAME, "", 6)
			plate(knee, Vector3(0, -0.2, 0.04), Vector3(0.1, 0.28, 0.04), metal.darkened(0.1), rng)
			World.mesh_box(knee, Vector3(0, -0.49, 0.05), Vector3(0.11, 0.06, 0.24), trim)
			if rng.randf() < 0.4:
				wires(knee, Vector3(0, -0.02, -0.03), 2, rng)
		thighs.append(thigh)
		knees.append(knee)
	var spine := pivot(hips, Vector3(0, 0.06, 0))
	for v in range(3):
		World.mesh_cyl(spine, Vector3(0, 0.06 + v * 0.11, -0.03), 0.045, 0.05, 0.07, FRAME, "", 6)
	World.mesh_cap(spine, Vector3(0.06, 0.18, 0.05), 0.025, 0.32, WIRES[rng.randi() % WIRES.size()])
	World.mesh_cap(spine, Vector3(-0.05, 0.17, 0.06), 0.022, 0.3, WIRES[rng.randi() % WIRES.size()])
	if kind == "brute":
		plate(spine, Vector3(0, 0.18, 0.06), Vector3(0.44, 0.3, 0.2), metal, rng)
		detail(World.mesh_box(spine, Vector3(0, 0.12, 0.165), Vector3(0.4, 0.06, 0.01), Color("#d9a441")))
	var chest := pivot(spine, Vector3(0, 0.36, 0))
	World.mesh_cap(chest, Vector3(0, 0.2, -0.02), 0.13, 0.44, FRAME).scale = Vector3(1.1 * thin, 1, 0.75)
	# Cracked chest plate with an exposed, flickering power core.
	var core := World.mesh_sphere(chest, Vector3(0, 0.16, 0.08), 0.055, SPARK)
	core.material_override = spark_mat
	sparks.append(core)
	for side in [-1, 1]:
		plate(chest, Vector3(side * 0.1 * thin, 0.26, 0.09), Vector3(0.17 * thin, 0.22, 0.05), metal, rng)
	for i in range(3):
		var rib := detail(World.mesh_box(chest, Vector3(0, 0.04 + i * 0.06, 0.1), Vector3(0.24, 0.018, 0.025), trim))
		rib.scale.x = thin * (1.0 - i * 0.1)
	plate(chest, Vector3(0, 0.3, -0.12), Vector3(0.38 * thin, 0.3, 0.06), metal.darkened(0.15), rng)
	if kind == "brute":
		for side in [-1, 1]:
			plate(chest, Vector3(side * 0.28, 0.4, 0), Vector3(0.2, 0.12, 0.26), metal, rng)
	if kind != "stalker":
		# Torn synthetic skin or cloth scraps hanging from the frame.
		for i in range(2 if kind != "screamer" else 5):
			var scrap_color: Color = skin if rng.randf() < 0.5 else cloth
			var strip := detail(World.mesh_box(chest, Vector3(rng.randf_range(-0.16, 0.16) * thin, 0.02, rng.randf_range(-0.12, 0.1)), Vector3(0.07, 0.28, 0.012), scrap_color))
			strip.rotation.z = rng.randf_range(-0.35, 0.35)
			strip.scale.y = rng.randf_range(0.8, 1.3) * (2.0 if kind == "screamer" else 1.0)
			if kind == "screamer":
				strip.position.y = -0.2
	detail(World.mesh_box(chest, Vector3(rng.randf_range(-0.1, 0.1), 0.22, 0.12), Vector3(0.1, 0.08, 0.02), SCORCH))
	var neck := pivot(chest, Vector3(0, 0.44, 0.03))
	World.mesh_cyl(neck, Vector3(0, 0.06, 0), 0.03 * (1.6 if kind == "brute" else 1.0), 0.04, 0.14, FRAME, "", 6)
	wires(neck, Vector3(0, 0.02, 0.03), 2, rng, 0.18)
	var head := pivot(neck, Vector3(0, 0.14, 0.02))
	if kind == "brute":
		head.scale = Vector3.ONE * 0.85
	var skull := World.mesh_sphere(head, Vector3(0, 0.08, -0.01), 0.12, metal.lightened(0.05))
	skull.scale = Vector3(0.92, 1.05, 1.05)
	# Cracked faceplate in two halves with a gap.
	for side in [-1, 1]:
		var half := World.mesh_box(head, Vector3(side * 0.045, 0.08, 0.1), Vector3(0.085, 0.17, 0.03), trim.lightened(0.1))
		half.rotation = Vector3(0, side * 0.2, side * rng.randf_range(0.02, 0.14))
	World.mesh_box(head, Vector3(0, 0.15, 0.11), Vector3(0.2, 0.035, 0.05), FRAME)
	var one_eye := rng.randf() < 0.25
	for side in [-1, 1]:
		World.mesh_sphere(head, Vector3(side * 0.048, 0.1, 0.118), 0.03, Color("#050607"))
		if one_eye and side == 1:
			continue
		World.mesh_sphere(head, Vector3(side * 0.048, 0.1, 0.134), 0.023, eye_color).material_override = eye_mat
	var jaw := pivot(head, Vector3(0, 0.02, 0.03))
	World.mesh_box(jaw, Vector3(0, -0.035, 0.05), Vector3(0.12, 0.035, 0.11), trim)
	detail(World.mesh_box(jaw, Vector3(0, -0.014, 0.1), Vector3(0.09, 0.016, 0.02), Color("#a8aaa6")))
	if kind == "screamer":
		var grille := World.mesh_cyl(head, Vector3(0, 0.02, 0.122), 0.045, 0.045, 0.02, eye_color)
		grille.rotation.x = PI / 2.0
		grille.material_override = eye_mat
		for i in range(5):
			var cable := detail(World.mesh_box(head, Vector3(rng.randf_range(-0.09, 0.09), 0.0, -0.08), Vector3(0.025, 0.55, 0.02), WIRES[rng.randi() % WIRES.size()]))
			cable.rotation = Vector3(rng.randf_range(0.0, 0.25), 0, rng.randf_range(-0.2, 0.2))
	elif rng.randf() < 0.4:
		World.mesh_cyl(head, Vector3(0.07, 0.24, -0.04), 0.008, 0.01, 0.14, FRAME, "", 4)
	if rng.randf() < 0.45 and kind != "stalker":
		detail(World.mesh_box(head, Vector3(-0.07, 0.06, 0.09), Vector3(0.06, 0.1, 0.012), skin)).rotation.z = 0.2
	var shoulders: Array = []
	var elbows: Array = []
	for side in [-1, 1]:
		var shoulder := pivot(chest, Vector3(side * 0.21 * thin, 0.36, 0))
		var bone_r := 0.028 * (1.6 if kind == "brute" else 1.0)
		servo(shoulder, Vector3.ZERO, 0.06 * (1.4 if kind == "brute" else 1.0))
		if side == missing:
			World.mesh_cyl(shoulder, Vector3(0, -0.08, 0), bone_r, bone_r, 0.16, FRAME, "", 6)
			wires(shoulder, Vector3(0, -0.16, 0), 4, rng, 0.3)
			var stub_spark := World.mesh_sphere(shoulder, Vector3(0, -0.17, 0), 0.03, SPARK)
			stub_spark.material_override = spark_mat
			sparks.append(stub_spark)
			shoulders.append(shoulder)
			elbows.append(null)
			continue
		World.mesh_cyl(shoulder, Vector3(0, -arm_len * 0.25, 0), bone_r, bone_r, arm_len * 0.5, FRAME, "", 6)
		plate(shoulder, Vector3(0, -arm_len * 0.2, 0.02), Vector3(0.09, arm_len * 0.32, 0.07) * Vector3(1.5 if kind == "brute" else 1.0, 1, 1), metal, rng)
		var elbow := pivot(shoulder, Vector3(0, -arm_len * 0.5, 0))
		servo(elbow, Vector3.ZERO, 0.045 * (1.4 if kind == "brute" else 1.0))
		World.mesh_cyl(elbow, Vector3(0, -arm_len * 0.25, 0), bone_r * 0.85, bone_r * 0.85, arm_len * 0.5, FRAME, "", 6)
		if kind == "brute":
			World.mesh_cyl(elbow, Vector3(0.05, -arm_len * 0.22, 0.03), 0.022, 0.022, arm_len * 0.4, Color("#a8aaa6"))
		elif rng.randf() < 0.5:
			plate(elbow, Vector3(0, -arm_len * 0.25, 0.02), Vector3(0.07, arm_len * 0.3, 0.05), skin if rng.randf() < 0.4 else metal, rng)
		World.mesh_box(elbow, Vector3(0, -arm_len * 0.5 - 0.04, 0), Vector3(0.07, 0.09, 0.04), trim)
		for f in [-1, 0, 1]:
			var claw := detail(World.mesh_box(elbow, Vector3(f * 0.022, -arm_len * 0.5 - 0.12, 0.012), Vector3(0.012, 0.1 if kind == "stalker" else 0.08, 0.012), Color("#a8aaa6")))
			claw.rotation.x = 0.35
		if rng.randf() < 0.45:
			wires(elbow, Vector3(0, 0, -0.02), 2, rng)
		shoulders.append(shoulder)
		elbows.append(elbow)
	if rng.randf() < 0.5:
		var hip_spark := World.mesh_sphere(hips, Vector3(rng.randf_range(-0.1, 0.1), 0.05, 0.1), 0.025, SPARK)
		hip_spark.material_override = spark_mat
		sparks.append(hip_spark)
	# Faint emissive accent strip per type, front and back.
	var accent: Color = ACCENTS.get("boss" if is_boss else kind, Color("#ffb13b"))
	var weak: Array[Node3D] = []
	if is_boss:
		# Weak points: two cores on the back and one on each shoulder. Hits there are critical.
		var core_mat := World._emissive(Color("#ff5a1f"), 4.0)
		for p in [[chest, Vector3(-0.12, 0.3, -0.17)], [chest, Vector3(0.12, 0.3, -0.17)], [chest, Vector3(-0.3, 0.5, 0.0)], [chest, Vector3(0.3, 0.5, 0.0)]]:
			var c := World.mesh_sphere(p[0], p[1], 0.06, Color("#ff5a1f"))
			c.material_override = core_mat
			weak.append(c)
		for side in [-1, 1]:
			plate(chest, Vector3(side * 0.3, 0.46, 0.02), Vector3(0.26, 0.08, 0.3), Color("#3a2a2a"), rng)
		plate(chest, Vector3(0, 0.12, 0.13), Vector3(0.36, 0.2, 0.05), Color("#3a2a2a"), rng)
		eye_mat.albedo_color = Color("#ff2a2a")
		eye_mat.emission = Color("#ff2a2a")
	var accent_mat := World._emissive(accent, 1.8)
	for zside in [1.0, -1.0]:
		var strip_node := World.mesh_box(chest, Vector3(0, 0.34, 0.125 * zside), Vector3(0.18 * thin, 0.022, 0.012), accent)
		strip_node.material_override = accent_mat
	World.mesh_box(hips, Vector3(0, 0.02, 0.115), Vector3(0.12 * thin, 0.018, 0.012), accent).material_override = accent_mat
	# Optic halo: a billboard glow, not a real light.
	if _halo_tex == null:
		_halo_tex = Fx.radial_texture(Color(1, 1, 1, 1), Color(1, 1, 1, 0))
	var halo := Sprite3D.new()
	halo.texture = _halo_tex
	halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	halo.shaded = false
	halo.pixel_size = 0.0042 * (1.3 if kind == "brute" else 1.0)
	halo.modulate = Color(eye_color, 0.85)
	halo.position = Vector3(0, 0.1, 0.16)
	halo.render_priority = 1
	head.add_child(halo)
	# Swap the shared paint on plating for this robot's own rim-lit materials.
	var skin_mats: Array[ShaderMaterial] = []
	var by_color := {}
	var stack: Array[Node] = [model]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if not (n is MeshInstance3D):
			continue
		var mi := n as MeshInstance3D
		var sm := mi.material_override as StandardMaterial3D
		if sm == null or sm.emission_enabled:
			continue
		var key := sm.albedo_color.to_rgba32()
		if not by_color.has(key):
			var soft: bool = sm.albedo_color in SKINS or sm.albedo_color in CLOTH
			var mat := skin_material(sm.albedo_color, soft)
			by_color[key] = mat
			skin_mats.append(mat)
		mi.material_override = by_color[key]
	return {
		"skin_mats": skin_mats, "accent_mat": accent_mat, "halo": halo, "lp": -1.0,
		"model": model, "hips": hips, "spine": spine, "chest": chest, "neck": neck, "head": head,
		"jaw": jaw, "shoulders": shoulders, "elbows": elbows, "thighs": thighs, "knees": knees,
		"eye_mat": eye_mat, "eye_energy": eye_energy, "spark_mat": spark_mat, "sparks": sparks,
		"hunch": hunch, "hip_y": hip_y, "weak": weak,
		"limp": rng.randf_range(0.0, 0.65), "limp_side": -1 if rng.randf() < 0.5 else 1,
		"tilt": rng.randf_range(-0.3, 0.3), "seed": rng.randf() * TAU,
	}


static func animate(z: Dictionary, dt: float, move: float, aware: bool, look: Vector3, t: float) -> void:
	var rig: Dictionary = z.rig
	var kind: String = z.kind
	var body := z.body as Node3D
	var crawler := kind == "crawler"
	var freq := 7.2 if kind == "stalker" else (4.8 if kind == "brute" else (8.0 if crawler else 6.0))
	var gait: float = z.gait
	gait += dt * (freq * clampf(move, 0.3, 2.3) if move > 0.05 else 1.1)
	z.gait = gait
	z.twitch_cd = float(z.twitch_cd) - dt
	if z.twitch_cd <= 0.0:
		z.twitch_cd = randf_range(0.25, 1.7) * (0.5 if kind in ["stalker", "screamer"] else 1.0)
		z.twitch_vec = Vector3(randf_range(-0.45, 0.45), randf_range(-0.7, 0.7), randf_range(-0.6, 0.6))
		z.twitch_amt = 1.0
	z.twitch_amt = maxf(0.0, float(z.twitch_amt) - dt * 7.5)
	var tw: Vector3 = z.twitch_vec * float(z.twitch_amt)
	var s := sin(gait)
	var stride := clampf(move, 0.0, 1.6)
	var flinch: float = z.flinch
	var swipe: float = z.swipe
	var scream: float = z.scream
	var lean := 0.35 if float(z.lunge_t) > 0.0 else 0.0
	var hunch: float = rig.hunch
	var phase: float = rig.seed
	var local := body.global_transform.basis.inverse() * (look - body.global_position)
	var look_yaw := clampf(atan2(local.x, local.z), -1.1, 1.1)
	var look_pitch := clampf(atan2(local.y - 1.3, Vector2(local.x, local.z).length()), -0.6, 0.6)
	var hips := rig.hips as Node3D
	var spine := rig.spine as Node3D
	var chest := rig.chest as Node3D
	var head := rig.head as Node3D
	var jaw := rig.jaw as Node3D
	var thighs: Array = rig.thighs
	var knees: Array = rig.knees
	var shoulders: Array = rig.shoulders
	var elbows: Array = rig.elbows
	if scream > 0.0:
		tw += Vector3(randf_range(-0.08, 0.08), randf_range(-0.08, 0.08), randf_range(-0.08, 0.08)) * scream
	if float(z.get("stun", 0.0)) > 0.0 or z.get("state", "") == "boot":
		tw += Vector3(randf_range(-0.2, 0.2), randf_range(-0.25, 0.25), randf_range(-0.2, 0.2))
	if crawler:
		hips.position.y = float(rig.hip_y) + absf(s) * 0.03
		hips.rotation = Vector3(0, s * 0.26, s * 0.05)
		spine.rotation = Vector3(1.35 + sin(gait * 2.0) * 0.05 - flinch * 0.3, -s * 0.22 + tw.y * 0.3, 0)
		chest.rotation.x = 0.15
		head.rotation = Vector3(-1.2 - flinch * 0.3 + tw.x, look_yaw * (0.7 if aware else 0.2) + tw.y, float(rig.tilt) + tw.z)
		for i in range(2):
			var off := 0.0 if i == 0 else PI
			(thighs[i] as Node3D).rotation = Vector3(1.45 + sin(gait + off) * 0.12, 0, (i * 2 - 1) * 0.1)
			(knees[i] as Node3D).rotation.x = 0.15 + maxf(0.0, sin(gait + off)) * 0.3
			if shoulders[i] != null:
				(shoulders[i] as Node3D).rotation = Vector3(-2.3 + sin(gait + off) * 0.55 * maxf(stride, 0.3) - swipe * 0.5, 0, (i * 2 - 1) * 0.25)
			if elbows[i] != null:
				(elbows[i] as Node3D).rotation.x = -0.3 - maxf(0.0, cos(gait + off)) * 0.6
	else:
		var limp: float = rig.limp
		var limp_side: int = rig.limp_side
		var dip := absf(s) * 0.035 * stride
		if signf(s) == float(limp_side):
			dip += absf(s) * 0.06 * limp * stride
		hips.position.y = float(rig.hip_y) - dip - flinch * 0.04
		hips.rotation = Vector3(0, s * 0.12 * stride, s * 0.09 * stride + tw.z * 0.25)
		for i in range(2):
			var side := -1 if i == 0 else 1
			var leg_s := s if i == 0 else -s
			var amp := 0.5 * stride * (1.0 - (limp * 0.6 if side == limp_side else 0.0))
			(thighs[i] as Node3D).rotation = Vector3(-leg_s * amp - 0.05, 0, side * 0.04 + (side * 0.08 * limp if side == limp_side else 0.0))
			(knees[i] as Node3D).rotation.x = maxf(0.0, -cos(gait + (0.0 if i == 0 else PI))) * 0.75 * stride + 0.08 + flinch * 0.3
		var breathe := sin(t * 1.7 + phase) * 0.03
		spine.rotation = Vector3(hunch * 0.45 + sin(gait * 2.0) * 0.03 * stride - flinch * 0.5 + tw.x * 0.5 + lean - scream * 0.25, -s * 0.1 * stride + tw.y * 0.4, 0)
		chest.rotation.x = hunch * 0.55 - flinch * 0.35 + breathe
		var head_x := -hunch * 0.85 - look_pitch * (0.6 if aware else 0.0) + tw.x - flinch * 0.45 - scream * 0.6
		head.rotation = Vector3(head_x, look_yaw * (0.85 if aware else 0.25) + tw.y, float(rig.tilt) + sin(gait * 0.5) * 0.12 + tw.z)
		for i in range(2):
			var side := -1 if i == 0 else 1
			if shoulders[i] == null:
				continue
			var off := 0.0 if i == 0 else PI
			var reach := sin(gait + off) * 0.28 * stride - 0.1
			var elbow := -0.2
			var spread := 0.12
			if aware:
				reach = -1.3 - look_pitch * 0.6 - hunch * 0.6 + sin(gait + off) * 0.12
				elbow = -0.25 + sin(t * 5.0 + i) * 0.08
				spread = -0.06
			if swipe > 0.0:
				reach -= swipe * (1.0 if i == 0 else 0.6)
				elbow -= swipe * 0.6
			if scream > 0.0:
				reach = lerpf(reach, -0.7, scream)
				spread = lerpf(spread, 1.2, scream)
			(shoulders[i] as Node3D).rotation = Vector3(reach + flinch * 0.6, 0, side * spread)
			if elbows[i] != null:
				(elbows[i] as Node3D).rotation.x = elbow
	var wind := float(z.get("windup_t", 0.0))
	if wind > 0.0:
		# Lunge wind-up: a deep crouch with the arms pulled back.
		var wk := sin(clampf(1.0 - wind / 0.25, 0.0, 1.0) * PI * 0.5)
		if not crawler:
			hips.position.y -= 0.14 * wk
			spine.rotation.x += 0.4 * wk
			for i in range(2):
				(knees[i] as Node3D).rotation.x += 0.6 * wk
				(thighs[i] as Node3D).rotation.x -= 0.45 * wk
		else:
			spine.rotation.x -= 0.15 * wk
		for i in range(2):
			if shoulders[i] != null:
				(shoulders[i] as Node3D).rotation.x += 0.7 * wk
	if float(z.get("tele_t", 0.0)) > 0.0:
		# Burst telegraph: the head snaps up as the optics flare.
		head.rotation.x -= 0.35
		head.rotation.z += randf_range(-0.12, 0.12)
	var slump := 1.0 if z.get("dormant", false) else 0.0
	if z.get("state", "") == "boot":
		var bk := clampf(float(z.boot_t) / 0.8, 0.0, 1.0)
		slump = bk * bk
	if slump > 0.0:
		apply_slump(rig, crawler, slump, phase)
	jaw.rotation.x = 0.32 + 0.14 * sin(t * 3.0 + phase) + (0.22 if aware else 0.0) + swipe * 0.3 + scream * 0.75
	var power: float = z.get("power", 1.0)
	var eye_mat := rig.eye_mat as StandardMaterial3D
	eye_mat.emission_energy_multiplier = float(rig.eye_energy) * (1.35 if aware else 0.7) * power * float(z.get("glow", 1.0)) * (0.25 if float(z.twitch_amt) > 0.9 and randf() < 0.3 else 1.0)
	var spark_mat := rig.spark_mat as StandardMaterial3D
	spark_mat.emission_energy_multiplier = (4.0 if randf() < 0.12 else 0.6 + 0.4 * sin(t * 23.0 + phase)) * maxf(power, 0.15)
	set_power_look(rig, power)
	(rig.halo as Sprite3D).pixel_size = 0.0042 * clampf(float(z.get("glow", 1.0)), 1.0, 2.2) * (1.3 if kind == "brute" else 1.0)


static func apply_slump(rig: Dictionary, crawler: bool, k: float, phase: float) -> void:
	# Powered-down pose: slumped against a wall, head on the chest, arms limp.
	var hips := rig.hips as Node3D
	var spine := rig.spine as Node3D
	var chest := rig.chest as Node3D
	var head := rig.head as Node3D
	var shoulders: Array = rig.shoulders
	var elbows: Array = rig.elbows
	if crawler:
		spine.rotation.x = lerpf(spine.rotation.x, 1.5, k)
		head.rotation.x = lerpf(head.rotation.x, -0.5, k)
	else:
		hips.position.y = lerpf(hips.position.y, 0.3, k)
		hips.rotation = hips.rotation.lerp(Vector3.ZERO, k)
		spine.rotation = spine.rotation.lerp(Vector3(0.6 + sin(phase) * 0.15, 0, 0), k)
		chest.rotation.x = lerpf(chest.rotation.x, 0.35, k)
		head.rotation = head.rotation.lerp(Vector3(0.8, sin(phase) * 0.4, 0.35 * sin(phase * 2.0)), k)
		for i in range(2):
			var side := -1.0 if i == 0 else 1.0
			var thigh := rig.thighs[i] as Node3D
			thigh.rotation = thigh.rotation.lerp(Vector3(-1.45, 0, side * 0.25), k)
			var knee := rig.knees[i] as Node3D
			knee.rotation.x = lerpf(knee.rotation.x, 1.35, k)
	for i in range(2):
		var side := -1.0 if i == 0 else 1.0
		if shoulders[i] != null:
			var sh := shoulders[i] as Node3D
			sh.rotation = sh.rotation.lerp(Vector3(-1.5 if crawler else 0.25, 0, side * 0.3), k)
		if elbows[i] != null:
			var el := elbows[i] as Node3D
			el.rotation.x = lerpf(el.rotation.x, -0.4, k)


static func corpse_tick(c: Dictionary, dt: float) -> bool:
	c.t = float(c.t) + dt
	var t: float = c.t
	var rig: Dictionary = c.rig
	var model := rig.model as Node3D
	var k := clampf(t / 0.75, 0.0, 1.0)
	var fall := 1.0 - pow(1.0 - k, 3.0)
	if c.kind == "crawler":
		model.rotation.z = fall * 1.25 * float(c.side)
	else:
		model.rotation.x = -1.48 * fall
		(rig.hips as Node3D).position.y = float(rig.hip_y) - 0.15 * minf(1.0, t / 0.3)
		for knee in rig.knees:
			(knee as Node3D).rotation.x = 1.1 * minf(1.0, t / 0.3) * (1.0 - fall * 0.7)
		for i in range(2):
			if rig.shoulders[i] != null:
				var shoulder := rig.shoulders[i] as Node3D
				shoulder.rotation.x = lerpf(shoulder.rotation.x, -2.5 + i * 0.6, fall * 0.2)
		if is_instance_valid(rig.head):
			(rig.head as Node3D).rotation.x = lerpf((rig.head as Node3D).rotation.x, 0.5, fall * 0.2)
			(rig.jaw as Node3D).rotation.x = 0.7
	model.position.y = sin(clampf((t - 0.75) / 0.22, 0.0, 1.0) * PI) * 0.05
	var eye_mat := rig.eye_mat as StandardMaterial3D
	eye_mat.emission_energy_multiplier = maxf(0.0, 1.0 - t * 0.8) * float(rig.eye_energy) * (0.2 if randf() < 0.3 else 1.0)
	(rig.spark_mat as StandardMaterial3D).emission_energy_multiplier = (5.0 if randf() < 0.2 else 0.3) * maxf(0.0, 1.0 - t * 0.5)
	# Death: the rim, the accent and the optic halo power down with the eyes.
	set_power_look(rig, maxf(0.0, 1.0 - t * 0.8))
	var head = c.get("head")
	if head != null and is_instance_valid(head):
		var hv: Vector3 = c.head_vel
		hv.y -= 14.0 * dt
		var hn := head as Node3D
		var hp := hn.position + hv * dt
		if hp.y < 0.12 and hv.y < 0.0:
			hp.y = 0.12
			hv = Vector3(hv.x * 0.45, -hv.y * 0.3, hv.z * 0.45)
		hn.position = hp
		hn.rotation += Vector3(hv.z, 0, -hv.x) * dt * 3.0
		c.head_vel = hv
		if t > 2.8:
			hn.position.y -= dt * 0.45
		if t >= 4.95:
			hn.queue_free()
	var body := c.body as Node3D
	if t > 2.8:
		body.position.y -= dt * 0.45
	return t < 5.0
