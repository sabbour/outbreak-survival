extends Node3D

const SHELTER := Vector3(0, 0, 9)
const SHELTER_REPAIR := Vector3(0, 0, 7.6)
const GENERATOR := Vector3(-2.35, 0, 8.9)
const BEACON_RELAY := Vector3(2.35, 0, 8.9)
const DITCH_EDGE := Vector3(-12.0, 0, -16.8)
const DITCH_CENTER := Vector3(-12.0, 0, -18.5)
const RESCUE_POINT := Vector3(0, 0, -45.5)
const HOMES := [Vector3(-12, 0, -5), Vector3(12, 0, -17), Vector3(-12, 0, -32)]
const FUEL_DRUM_POSITIONS := [Vector3(4.7, 0, -11.5), Vector3(-4.7, 0, -27.0)]
const CHUNK_LEN := 28.0
const PLAYER_SPAWN := Vector3(0, 0, 11)
const ASPHALT := Color("#2a3237")
const CONCRETE := Color("#666d68")
const STEEL := Color("#253136")
const ROOF := Color("#33464b")
const IVORY := Color("#f0e2bd")
const AMBER := Color("#ffb657")
const GREEN := Color("#6de39b")
const RED := Color("#ff6e5a")

var campaign_root: Node3D
var district_root: Node3D
var sky: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var boards: Array[Node3D] = []
var street_lamps: Array[OmniLight3D] = []
var street_bulbs: Array[StandardMaterial3D] = []
var shelter_lamps: Array[OmniLight3D] = []
var shelter_bulbs: Array[StandardMaterial3D] = []
var floodlight_lamps: Array[OmniLight3D] = []
var floodlight_bulbs: Array[StandardMaterial3D] = []
var interior_lamps: Array[OmniLight3D] = []
var interior_bulbs: Array[StandardMaterial3D] = []
var hazard_lights: Array[OmniLight3D] = []
var hazard_mats: Array[StandardMaterial3D] = []
var garage_sign_light: OmniLight3D
var garage_sign_mat: StandardMaterial3D
var tower_beacon_mat: StandardMaterial3D
var generator_mat: StandardMaterial3D
var beacon_relay_mat: StandardMaterial3D
var rescue_light: OmniLight3D
var rescue_mat: StandardMaterial3D
var ditch_bridge: Node3D
var ditch_bridge_bodies: Array[StaticBody3D] = []
var gen_label: Label3D
var beacon_label: Label3D
var ditch_label: Label3D
var repair_label: Label3D
var rescue_label: Label3D
var dust: CPUParticles3D
var skyline: Node3D
var rain: Node3D
var curve_phase := 0.0
var cur_chunk := -1
var ditches: Array[Dictionary] = []
var flickers: Array[Dictionary] = []
var shelter_stations: Array[Dictionary] = []
var grade_tex: GradientTexture1D
# Drainage channels: shallow, with 28 degree slopes on every side, so the player and robots always walk out.
const DITCH_HALF := 1.6
const DITCH_REACH := 10.0
const DITCH_FLOOR := -0.5
const CHANNEL_RUN := 0.94
const MESH_CAP := 500
const MAT_CAP := 220
const FENCE_U := 18.6
static var _materials := {}
static var _glows := {}
static var _special := {}
static var _textures := {}
static var _normals := {}
static var _meshes := {}


func _ready() -> void:
	_materials.clear()
	_textures.clear()
	_normals.clear()
	_meshes.clear()
	_glows.clear()
	_special.clear()
	_light_world()
	_weather()
	campaign_root = Node3D.new()
	add_child(campaign_root)
	_street(campaign_root)
	_rescue_gate(campaign_root)
	_build_shelter(campaign_root)
	_house(campaign_root, HOMES[0], "01  /  CLINIC", Color("#647e77"), 0)
	_house(campaign_root, HOMES[1], "02  /  GARAGE", Color("#8a6d50"), 1)
	_house(campaign_root, HOMES[2], "03  /  OUTPOST", Color("#5d6880"), 2)
	_props_and_skyline(campaign_root)
	_campaign_dressing(campaign_root)
	_flush_details(campaign_root)


func clear_campaign_root() -> void:
	ditches.clear()
	flickers.clear()
	shelter_stations.clear()
	if is_instance_valid(campaign_root):
		campaign_root.queue_free()
	campaign_root = null
	if is_instance_valid(district_root):
		district_root.queue_free()
	district_root = null
	boards.clear()
	street_lamps.clear()
	street_bulbs.clear()
	shelter_lamps.clear()
	shelter_bulbs.clear()
	floodlight_lamps.clear()
	floodlight_bulbs.clear()
	interior_lamps.clear()
	interior_bulbs.clear()
	hazard_lights.clear()
	hazard_mats.clear()
	ambient_particles.assign(ambient_particles.filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion()))


# Endless night: dark and foggy, but readable. Road edges, cover and silhouettes show at 15 to 25 m.
const NIGHT_FOG := Color("#2c414b")
const NIGHT_FOG_DENSITY := 0.036
const NIGHT_AMBIENT := 0.52
const NIGHT_AMBIENT_COLOR := Color("#8eabb6")


func enter_endless(phase := 0.0) -> void:
	curve_phase = phase
	clear_campaign_root()
	# Dark but readable: a lifted teal fog, so road edges and silhouettes stay visible.
	sky_mat.sky_top_color = Color("#0a141a")
	sky_mat.sky_horizon_color = Color("#253942")
	sky_mat.ground_horizon_color = Color("#1a282e")
	sky.fog_light_color = NIGHT_FOG
	sky.fog_density = NIGHT_FOG_DENSITY
	sky.ambient_light_energy = NIGHT_AMBIENT
	sky.ambient_light_color = NIGHT_AMBIENT_COLOR
	sun.light_energy = 0.3
	sun.light_color = Color("#7ea6bd")
	sun.rotation_degrees = Vector3(-52, 28, 0)
	set_grade(1.0)
	set_rain(true)


static func _q(v: float) -> float:
	# Quantize generated sizes, so random sizes share a small set of cached meshes.
	return snappedf(v, 0.05) if absf(v) >= 0.25 else snappedf(v, 0.005)


static func _cache_put(cache: Dictionary, key: Variant, value: Variant, cap: int) -> void:
	# Bounded cache: the oldest entry goes first. Live nodes keep their own reference.
	if cache.size() >= cap:
		cache.erase(cache.keys()[0])
	cache[key] = value


static func mesh_box(parent: Node3D, at: Vector3, size: Vector3, color: Color, tex_kind := "") -> MeshInstance3D:
	size = Vector3(_q(size.x), _q(size.y), _q(size.z))
	var key := "box:%s" % size
	var mesh: BoxMesh = _meshes.get(key)
	if mesh == null:
		mesh = BoxMesh.new()
		mesh.size = size
		_cache_put(_meshes, key, mesh, MESH_CAP)
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = _paint(color, tex_kind)
	piece.position = at
	parent.add_child(piece)
	return piece


static func mesh_cyl(parent: Node3D, at: Vector3, r_top: float, r_bot: float, height: float, color: Color, tex_kind := "", radial := 10) -> MeshInstance3D:
	r_top = _q(r_top)
	r_bot = _q(r_bot)
	height = _q(height)
	var key := "cyl:%.3f:%.3f:%.3f:%d" % [r_top, r_bot, height, radial]
	var mesh: CylinderMesh = _meshes.get(key)
	if mesh == null:
		mesh = CylinderMesh.new()
		mesh.top_radius = r_top
		mesh.bottom_radius = r_bot
		mesh.height = height
		mesh.radial_segments = radial
		_cache_put(_meshes, key, mesh, MESH_CAP)
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = _paint(color, tex_kind)
	piece.position = at
	parent.add_child(piece)
	return piece


static func mesh_sphere(parent: Node3D, at: Vector3, radius: float, color: Color, tex_kind := "") -> MeshInstance3D:
	radius = _q(radius)
	var key := "sph:%.3f" % radius
	var mesh: SphereMesh = _meshes.get(key)
	if mesh == null:
		mesh = SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		mesh.radial_segments = 10
		mesh.rings = 6
		_cache_put(_meshes, key, mesh, MESH_CAP)
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = _paint(color, tex_kind)
	piece.position = at
	parent.add_child(piece)
	return piece


static func mesh_cap(parent: Node3D, at: Vector3, radius: float, height: float, color: Color, tex_kind := "") -> MeshInstance3D:
	radius = _q(radius)
	height = _q(height)
	var key := "cap:%.3f:%.3f" % [radius, height]
	var mesh: CapsuleMesh = _meshes.get(key)
	if mesh == null:
		mesh = CapsuleMesh.new()
		mesh.radius = radius
		mesh.height = height
		mesh.radial_segments = 8
		mesh.rings = 4
		_cache_put(_meshes, key, mesh, MESH_CAP)
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = _paint(color, tex_kind)
	piece.position = at
	parent.add_child(piece)
	return piece


static func power_cell(node: Node3D) -> void:
	# Explosive power cell: a dark casing with a glowing charge band and hazard caps.
	var cell := Color("#7fe8ff")
	mesh_cyl(node, Vector3(0, 0.48, 0), 0.32, 0.34, 0.96, Color("#262d31"), "concrete", 16)
	shadow_blob(node, Vector3(0, 0.02, 0), 1.1, 1.1)
	for y in [0.2, 0.76]:
		mesh_cyl(node, Vector3(0, y, 0), 0.35, 0.35, 0.1, Color("#d9a441"))
	mesh_cyl(node, Vector3(0, 0.48, 0), 0.345, 0.345, 0.2, cell).material_override = _glow(cell, 2.2)
	mesh_cyl(node, Vector3(0, 0.99, 0), 0.12, 0.14, 0.08, Color("#1a1f22"))
	mesh_sphere(node, Vector3(0, 1.06, 0), 0.06, cell).material_override = _glow(cell, 3.0)


static func _noise_img(kind: String) -> Image:
	var size := 64
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = hash(kind)
	noise.fractal_octaves = 3
	match kind:
		"asphalt":
			noise.frequency = 0.28
		"concrete":
			noise.frequency = 0.16
		"ground":
			noise.frequency = 0.10
		"wood":
			noise.frequency = 0.20
		_:
			noise.frequency = 0.13
	for y in range(size):
		for x in range(size):
			var n := noise.get_noise_2d(x, y * (0.22 if kind == "wood" else 1.0))
			var v := clampf(0.86 + n * 0.24, 0.62, 1.0)
			if kind == "concrete" and (x % 32 == 0 or y % 32 == 0):
				v *= 0.82
			elif kind == "wood" and y % 16 == 0:
				v *= 0.76
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	return img


static func _noise_tex(kind: String) -> ImageTexture:
	if _textures.has(kind):
		return _textures[kind]
	var img := _noise_img(kind)
	var tex := ImageTexture.create_from_image(img)
	_textures[kind] = tex
	var norm_img := img.duplicate() as Image
	norm_img.bump_map_to_normal_map(2.0)
	_normals[kind] = ImageTexture.create_from_image(norm_img)
	return tex


static func _paint(color: Color, tex_kind := "") -> StandardMaterial3D:
	var key := "%s:%s" % [color.to_rgba32(), tex_kind]
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92 if tex_kind in ["asphalt", "ground"] else 0.85
	if tex_kind != "":
		material.albedo_texture = _noise_tex(tex_kind)
		material.normal_enabled = true
		material.normal_texture = _normals[tex_kind]
		material.uv1_triplanar = true
		material.uv1_scale = Vector3.ONE * (0.38 if tex_kind == "ground" else 0.6)
	_cache_put(_materials, key, material, MAT_CAP)
	return material


static func _emissive(color: Color, energy := 1.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.75
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


func _solid(parent: Node3D, at: Vector3, size: Vector3, color: Color, tex_kind := "") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	parent.add_child(body)
	var hitbox := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hitbox.shape = shape
	body.add_child(hitbox)
	mesh_box(body, Vector3.ZERO, size, color, tex_kind)
	return body


func _light_world() -> void:
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#24363d")
	sky_mat.sky_horizon_color = Color("#4d646b")
	sky_mat.ground_bottom_color = Color("#182024")
	sky_mat.ground_horizon_color = Color("#3a4b50")
	var sky_res := Sky.new()
	sky_res.sky_material = sky_mat
	sky = Environment.new()
	sky.background_mode = Environment.BG_SKY
	sky.sky = sky_res
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("#8fa4ad")
	sky.ambient_light_energy = 0.62
	sky.fog_enabled = true
	sky.fog_light_color = Color("#465c63")
	sky.fog_density = 0.024
	sky.fog_sky_affect = 0.85
	sky.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	sky.tonemap_exposure = 1.08
	sky.tonemap_white = 5.0
	sky.glow_enabled = true
	sky.glow_intensity = 0.75
	sky.glow_strength = 1.0
	sky.glow_bloom = 0.03
	sky.glow_hdr_threshold = 0.95
	sky.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	# Split tone: cold teal shadows, warm highlights.
	var grad := Gradient.new()
	grad.set_color(0, Color(0, 0.01, 0.02))
	grad.set_color(1, Color(1.0, 0.95, 0.86))
	grad.add_point(0.22, Color(0.13, 0.21, 0.23))
	grad.add_point(0.55, Color(0.55, 0.57, 0.54))
	grade_tex = GradientTexture1D.new()
	grade_tex.gradient = grad
	grade_tex.width = 128
	sky.adjustment_enabled = true
	sky.adjustment_color_correction = grade_tex
	set_grade(0.0)
	var world_environment := WorldEnvironment.new()
	world_environment.environment = sky
	add_child(world_environment)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -32, 0)
	sun.light_color = Color("#ffdcb0")
	sun.light_energy = 0.82
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 42.0
	add_child(sun)


func set_grade(night: float) -> void:
	sky.adjustment_saturation = lerpf(0.9, 0.62, night)
	sky.adjustment_contrast = lerpf(1.06, 1.17, night)
	sky.adjustment_brightness = lerpf(1.0, 1.04, night)


func set_wet(amount: float) -> void:
	var road := _paint(ASPHALT, "asphalt")
	road.roughness = lerpf(0.92, 0.3, amount)
	road.metallic_specular = lerpf(0.5, 0.85, amount)


const RAIN_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float density = 1.0;
uniform float columns = 220.0;
uniform float speed = 10.0;
uniform float streak = 0.16;
uniform float slant = 0.035;
uniform float intensity = 1.0;
uniform float half_height = 7.0;
uniform vec4 tint : source_color = vec4(0.66, 0.77, 0.83, 1.0);

varying vec3 wpos;
varying float hgt;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hgt = VERTEX.y;
}

float hash1(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec2 d = wpos.xz - center.xz;
	// The angle is world-fixed, so the streaks stay in place when the player turns.
	float ang = atan(d.y, d.x) * 0.15915494 + 0.5;
	float x = ang * columns + wpos.y * slant;
	float col = floor(x);
	float fx = fract(x);
	float rnd = hash1(col);
	float on = step(1.0 - density, hash1(col + 17.31));
	float cell = 2.2 + rnd * 2.6;
	float fy = fract((wpos.y + TIME * speed * (0.85 + 0.3 * rnd)) / cell + rnd * 7.0);
	float line = 1.0 - smoothstep(0.0, 0.09, abs(fx - 0.5));
	float drop = fy < streak ? sin(3.14159 * fy / streak) : 0.0;
	float edge = 1.0 - smoothstep(half_height * 0.55, half_height, abs(hgt));
	float a = line * drop * on * edge * intensity * 0.42;
	ALBEDO = tint.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
"""

const PUDDLE_SHADER := """
shader_type spatial;

uniform float rain = 0.0;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	ALBEDO = vec3(0.043, 0.07, 0.082);
	ROUGHNESS = 0.05;
	METALLIC = 0.2;
	SPECULAR = 1.0;
	vec2 g = vec2(0.0);
	if (rain > 0.01) {
		// Ripple rings from raindrops in the three by three cells around this pixel.
		vec2 p = wp.xz * 2.2;
		vec2 cell = floor(p);
		for (int i = -1; i <= 1; i++) {
			for (int j = -1; j <= 1; j++) {
				vec2 c = cell + vec2(float(i), float(j));
				float h = h21(c);
				vec2 ctr = c + vec2(h, fract(h * 7.31));
				float t = fract(TIME * (0.9 + h * 0.6) + h * 5.0);
				vec2 dv = p - ctr;
				float dist = length(dv);
				float r = t * 0.9;
				float w = sin((dist - r) * 28.0) * exp(-abs(dist - r) * 10.0) * (1.0 - t);
				g += dist > 0.001 ? dv / dist * w : vec2(0.0);
			}
		}
	}
	NORMAL_MAP = normalize(vec3(g * 0.35 * rain, 1.0)) * 0.5 + 0.5;
}
"""

var rain_layers: Array[MeshInstance3D] = []
var rain_mats: Array[ShaderMaterial] = []
var rain_on := false
var lurker_chance := 0.26
var force_piece := ""
var rich_chunks := 0
var fx_paused := false
var rain_quality := 2
var ambient_particles: Array[CPUParticles3D] = []


func _weather() -> void:
	# Rain is two open cylinders with a procedural streak shader: two draw calls and no CPU simulation.
	rain = Node3D.new()
	add_child(rain)
	var shader := Shader.new()
	shader.code = RAIN_SHADER
	for layer in range(2):
		var mesh := CylinderMesh.new()
		mesh.top_radius = 3.4 if layer == 0 else 8.5
		mesh.bottom_radius = mesh.top_radius
		mesh.height = 14.0
		mesh.radial_segments = 24
		mesh.rings = 1
		mesh.cap_top = false
		mesh.cap_bottom = false
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("columns", 200.0 if layer == 0 else 380.0)
		mat.set_shader_parameter("speed", 11.0 if layer == 0 else 8.5)
		mat.set_shader_parameter("intensity", 1.0 if layer == 0 else 0.55)
		mat.set_shader_parameter("slant", 0.035 if layer == 0 else 0.025)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position.y = 5.0
		mi.extra_cull_margin = 4.0
		rain.add_child(mi)
		rain_layers.append(mi)
		rain_mats.append(mat)
	rain.visible = false


func attach_rain(parent: Node3D) -> void:
	rain.get_parent().remove_child(rain)
	parent.add_child(rain)
	rain.position = Vector3.ZERO


func set_rain(on: bool) -> void:
	if on == rain_on:
		return
	rain_on = on
	_apply_rain()
	var pm := _special_mat("puddle") as ShaderMaterial
	pm.set_shader_parameter("rain", 1.0 if on else 0.0)


func set_rain_quality(q: int) -> void:
	rain_quality = q
	for i in range(rain_mats.size()):
		var dens: float = [0.35, 0.6, 0.9][q] if i == 0 else [0.0, 0.45, 0.8][q]
		if rain_heavy:
			dens = minf(1.0, dens * 1.5 + 0.1)
		rain_mats[i].set_shader_parameter("density", dens)
		rain_mats[i].set_shader_parameter("speed", (11.0 if i == 0 else 8.5) * (1.35 if rain_heavy else 1.0))
	_apply_rain()


var rain_heavy := false


func set_rain_heavy(on: bool) -> void:
	# Storm event: denser, faster rain.
	rain_heavy = on
	set_rain_quality(rain_quality)


func _apply_rain() -> void:
	rain.visible = rain_on and not fx_paused
	if rain_layers.size() > 1:
		rain_layers[1].visible = rain_quality > 0


func set_fx_paused(p: bool) -> void:
	# Paused or hidden: stop the rain and the ambient particle updates.
	fx_paused = p
	_apply_rain()
	ambient_particles.assign(ambient_particles.filter(func(n): return is_instance_valid(n)))
	for n in ambient_particles:
		n.speed_scale = 0.0 if p else 1.0



static func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var key := "%s:%.2f" % [color.to_rgba32(), energy]
	if not _glows.has(key):
		_cache_put(_glows, key, _emissive(color, energy), 120)
	return _glows[key]


static func _special_mat(kind: String) -> Material:
	if _special.has(kind):
		return _special[kind]
	if kind == "puddle":
		var pm := ShaderMaterial.new()
		var ps := Shader.new()
		ps.code = PUDDLE_SHADER
		pm.shader = ps
		_special[kind] = pm
		return pm
	var m := StandardMaterial3D.new()
	match kind:
		"wet_asphalt":
			m = _paint(ASPHALT.darkened(0.12), "asphalt").duplicate() as StandardMaterial3D
			m.roughness = 0.3
			m.metallic_specular = 0.85
		"window":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.vertex_color_use_as_albedo = true
			m.disable_fog = true
		"debris":
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.9
		"scorch":
			m.albedo_color = Color("#0c0b0a", 0.8)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.35
			m.metallic_specular = 0.7
		"fire":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.vertex_color_use_as_albedo = true
			m.albedo_texture = _soft_dot()
		"smoke":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			m.vertex_color_use_as_albedo = true
			m.albedo_texture = _soft_dot()
		"wire":
			m.albedo_color = Color("#101416")
			m.roughness = 0.6
		"glass":
			m.albedo_color = Color("#0e1416")
			m.metallic = 0.9
			m.roughness = 0.05
		"razor":
			m.albedo_color = Color("#9aa2a6")
			m.metallic = 0.8
			m.roughness = 0.35
	_special[kind] = m
	return m


static func _soft_dot() -> GradientTexture2D:
	if _textures.has("soft_dot"):
		return _textures["soft_dot"]
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 48
	tex.height = 48
	_textures["soft_dot"] = tex
	return tex


func _puddle(root: Node3D, at: Vector3, sx: float, sz: float, yaw: float) -> void:
	var key := "puddle_mesh"
	var mesh: CylinderMesh = _meshes.get(key)
	if mesh == null:
		mesh = CylinderMesh.new()
		mesh.top_radius = 1.0
		mesh.bottom_radius = 1.0
		mesh.height = 0.004
		mesh.radial_segments = 14
		mesh.rings = 1
		_meshes[key] = mesh
	var p := MeshInstance3D.new()
	p.mesh = mesh
	p.material_override = _special_mat("puddle")
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = Vector3(at.x, 0.016, at.z)
	p.rotation.y = yaw
	p.scale = Vector3(sx, 1, sz)
	root.add_child(p)


func _multi(root: Node3D, mesh: Mesh, xforms: Array[Transform3D], colors: Array[Color], mat: Material, shadows := false) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		if mm.use_colors:
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)


func _debris(root: Node3D, points: Array[Vector3], rng: RandomNumberGenerator) -> void:
	var mesh: BoxMesh = _meshes.get("box:%s" % Vector3.ONE)
	if mesh == null:
		mesh = BoxMesh.new()
		_meshes["box:%s" % Vector3.ONE] = mesh
	var palette := [Color("#2b2a26"), Color("#4a463d"), Color("#6b6556"), Color("#3a2a22"), Color("#8f8a7a"), Color("#3e3a30"), Color("#2e3a3a")]
	var xf: Array[Transform3D] = []
	var col: Array[Color] = []
	for p in points:
		var s := Vector3(rng.randf_range(0.06, 0.42), rng.randf_range(0.015, 0.12), rng.randf_range(0.05, 0.3))
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2))
		xf.append(Transform3D(b * Basis.from_scale(s), Vector3(p.x, s.y * 0.45, p.z)))
		col.append(palette[rng.randi() % palette.size()])
	_multi(root, mesh, xf, col, _special_mat("debris"))


func _windows_on(root: Node3D, center: Vector3, size: Vector3, yaw: float, rng: RandomNumberGenerator, chance: float, dim: float) -> void:
	# Lit windows on the face of a silhouette block. Face points along local +z after yaw.
	var quad: QuadMesh = _meshes.get("window_quad")
	if quad == null:
		quad = QuadMesh.new()
		quad.size = Vector2(0.75, 1.05)
		_meshes["window_quad"] = quad
	var bas := Basis(Vector3.UP, yaw)
	var xf: Array[Transform3D] = []
	var col: Array[Color] = []
	var width := size.x
	var cols := int(width / 1.7)
	var rows := int(size.y / 2.4)
	for r in range(1, rows):
		for k in range(cols):
			if rng.randf() > chance:
				continue
			var local := Vector3(-width * 0.5 + 0.85 + k * 1.7, -size.y * 0.5 + r * 2.4, size.z * 0.5 + 0.03)
			var warm := rng.randf() < 0.78
			var tint := Color("#ffb45e") if warm else Color("#8fd6d0")
			xf.append(Transform3D(bas, center + bas * local))
			col.append(tint * rng.randf_range(0.35, 1.0) * dim)
	_multi(root, quad, xf, col, _special_mat("window"))


func _wire(root: Node3D, a: Vector3, b: Vector3, sag: float) -> void:
	var mid := (a + b) * 0.5 + Vector3.DOWN * sag
	for pair in [[a, mid], [mid, b]]:
		var p: Vector3 = pair[0]
		var q: Vector3 = pair[1]
		var dir := q - p
		var piece := mesh_cyl(root, (p + q) * 0.5, 0.014, 0.014, 1.0, Color("#101416"), "", 4)
		piece.material_override = _special_mat("wire")
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.transform = Transform3D(Basis(Quaternion(Vector3.UP, dir.normalized())) * Basis.from_scale(Vector3(1, dir.length(), 1)), (p + q) * 0.5)


func _fire(root: Node3D, at: Vector3, scale_k: float, light_energy: float) -> void:
	var fire := CPUParticles3D.new()
	fire.position = at
	fire.amount = 22
	fire.lifetime = 0.7
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = 0.32 * scale_k
	fire.direction = Vector3.UP
	fire.spread = 18.0
	fire.initial_velocity_min = 0.9 * scale_k
	fire.initial_velocity_max = 2.0 * scale_k
	fire.gravity = Vector3(0, 1.4, 0)
	fire.scale_amount_min = 0.8 * scale_k
	fire.scale_amount_max = 1.6 * scale_k
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.75, 0.32, 0.95))
	ramp.add_point(0.45, Color(1.0, 0.36, 0.1, 0.7))
	ramp.set_color(1, Color(0.4, 0.05, 0.02, 0.0))
	fire.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.55)
	fire.mesh = quad
	fire.material_override = _special_mat("fire")
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(fire)
	ambient_particles.append(fire)
	var smoke := CPUParticles3D.new()
	smoke.position = at + Vector3(0, 0.6 * scale_k, 0)
	smoke.amount = 10
	smoke.lifetime = 2.6
	smoke.direction = Vector3.UP
	smoke.spread = 12.0
	smoke.initial_velocity_min = 0.8
	smoke.initial_velocity_max = 1.4
	smoke.gravity = Vector3(0.25, 0.35, 0)
	smoke.scale_amount_min = 1.6 * scale_k
	smoke.scale_amount_max = 3.2 * scale_k
	var sramp := Gradient.new()
	sramp.set_color(0, Color(0.1, 0.1, 0.1, 0.0))
	sramp.add_point(0.2, Color(0.12, 0.12, 0.12, 0.45))
	sramp.set_color(1, Color(0.08, 0.08, 0.08, 0.0))
	smoke.color_ramp = sramp
	var squad := QuadMesh.new()
	squad.size = Vector2(1.0, 1.0)
	smoke.mesh = squad
	smoke.material_override = _special_mat("smoke")
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(smoke)
	ambient_particles.append(smoke)
	_ember(root, at, scale_k)
	if light_energy > 0.0:
		var light := OmniLight3D.new()
		light.position = at + Vector3(0, 0.5, 0)
		light.light_color = Color("#ff8a3a")
		light.light_energy = light_energy
		light.omni_range = 7.5 * scale_k
		light.shadow_enabled = false
		root.add_child(light)
		flickers.append({"light": light, "mat": null, "e": light_energy, "m": 0.0, "seed": randf() * 50.0, "kind": "fire", "chunk": cur_chunk})


func _ember(root: Node3D, at: Vector3, scale_k: float) -> void:
	var ember := mesh_sphere(root, at + Vector3(0, -0.05, 0), 0.26, Color("#ff6a2a"))
	ember.scale = Vector3(1.4, 0.35, 1.4) * scale_k
	ember.material_override = _glow(Color("#ff6a2a"), 2.4)


func tick_lights(t: float) -> void:
	for f in flickers:
		var light = f.light
		var mat = f.mat
		var s: float = f.seed
		var k := 1.0
		match f.kind:
			"broken":
				var n := sin(t * 13.1 + s) + sin(t * 7.3 + s * 1.7) + sin(t * 31.0 + s * 0.3)
				k = 0.04 if n < -1.35 else (0.5 if n < -0.85 else 1.0)
			"blink":
				k = 1.0 if sin(t * 4.2 + s) > 0.2 else 0.08
			"fire":
				k = 0.72 + 0.22 * sin(t * 17.0 + s) + 0.14 * sin(t * 31.0 + s * 2.0) + randf() * 0.08
			"strobe":
				var red := fmod(t * 2.4 + s, 1.0) < 0.5
				k = 1.0
				if light != null and is_instance_valid(light):
					(light as OmniLight3D).light_color = Color("#ff3b30") if red else Color("#3f6bff")
				if f.has("mat_b"):
					var mb = f.mat_b
					if mb != null:
						(mb as StandardMaterial3D).emission_energy_multiplier = 0.15 if red else 2.6
					k = 1.0 if red else 0.1
		if light != null and is_instance_valid(light):
			(light as OmniLight3D).light_energy = float(f.e) * k
		if mat != null:
			(mat as StandardMaterial3D).emission_energy_multiplier = float(f.m) * k


func drop_chunk(idx: int) -> void:
	ditches = ditches.filter(func(d): return d.chunk != idx)
	flickers = flickers.filter(func(f): return f.chunk != idx)
	ambient_particles.assign(ambient_particles.filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion()))


func _street(root: Node3D) -> void:
	_solid(root, Vector3(0, -0.5, -15.5), Vector3(48, 1, 71), Color("#3f4c48"), "ground")
	mesh_box(root, Vector3(0, 0, -15.5), Vector3(8, 0.02, 65), ASPHALT, "asphalt")
	for z in range(-45, 17, 5):
		var dash_len := 1.75 if (z % 10 == 0) else 2.45
		mesh_box(root, Vector3(0, 0.012, z), Vector3(0.13, 0.01, dash_len), Color("#9e9166"))
		if z % 10 == 0:
			mesh_box(root, Vector3(1.4, 0.011, z + 1.2), Vector3(0.95, 0.008, 0.09), Color("#242b2f"))
			mesh_box(root, Vector3(-1.8, 0.011, z - 0.8), Vector3(0.7, 0.008, 0.08), Color("#242b2f"))
	for i in range(-5, 6):
		if i % 2 == 0:
			mesh_box(root, Vector3(i * 0.68, 0.014, 6.9), Vector3(0.42, 0.01, 0.9), Color("#b58c4b"))
	for side in [-1, 1]:
		mesh_box(root, Vector3(side * 3.85, 0.012, -15.5), Vector3(0.10, 0.01, 65), CONCRETE, "concrete")
		mesh_box(root, Vector3(side * 5, 0, -15.5), Vector3(2, 0.025, 65), Color("#5c655f"), "concrete")
		# Perimeter: an invisible wall with a chain-link fence, footings and razor wire on top.
		_collider(root, Vector3(side * 23, 1.65, -15.5), Vector3(0.8, 3.3, 70), 0.0)
		var fz := 19.0
		while fz > -50.0:
			_fence_span(root, Vector3(side * 23, 0, fz), Vector3(side * 23, 0, maxf(-50.0, fz - 6.0)), 2.6)
			fz -= 6.0
		for z in range(-46, 19, 8):
			_trim_box(Transform3D.IDENTITY, Vector3(side * 22.8, 0.7, z), Vector3(0.7, 1.4, 0.6), CONCRETE.darkened(0.1))
			_trim_box(Transform3D.IDENTITY, Vector3(side * 22.8, 1.75, z), Vector3(0.45, 0.7, 0.4), CONCRETE)
	for z in [-50, 19]:
		_collider(root, Vector3(0, 1.65, z), Vector3(46, 3.3, 0.8), 0.0)
		var fx := -23.0
		while fx < 23.0:
			_fence_span(root, Vector3(fx, 0, z), Vector3(minf(23.0, fx + 6.0), 0, z), 2.6)
			fx += 6.0
	for gx in [-2.4, 2.4]:
		mesh_box(root, Vector3(gx, 1.3, -49.55), Vector3(0.18, 2.6, 0.18), STEEL)
	for z in [-41, -24, -10]:
		var x := 5.6 if z == -24 else -5.6
		var pole := mesh_cyl(root, Vector3(x, 1.9, z), 0.06, 0.09, 3.8, STEEL)
		pole.rotation.z = 0.04 if z == -24 else -0.03
		_curved_arm(root, Vector3(x, 3.74, z), Vector3(x * 0.86, 3.62, z))
		var lamp_data := _lamp(root, Vector3(x * 0.86, 3.62, z), Color("#cde3da"), 0.55)
		street_lamps.append(lamp_data[0])
		street_bulbs.append(lamp_data[1])
	# Floating ash/fog motes over the street.
	dust = CPUParticles3D.new()
	dust.position = Vector3(0, 1.8, -16)
	dust.amount = 36
	dust.lifetime = 5.5
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(12, 1.6, 28)
	dust.gravity = Vector3(0.18, -0.05, 0.08)
	dust.initial_velocity_min = 0.1
	dust.initial_velocity_max = 0.35
	var pmesh := SphereMesh.new()
	pmesh.radius = 0.035
	pmesh.height = 0.07
	pmesh.radial_segments = 4
	pmesh.rings = 2
	dust.mesh = pmesh
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color("#9fb3b5", 0.38)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust.material_override = pmat
	add_child(dust)
	ambient_particles.append(dust)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1907
	for p in [Vector3(-1.6, 0, -2.5), Vector3(2.2, 0, -13.0), Vector3(-2.4, 0, -21.5), Vector3(1.2, 0, -30.0), Vector3(-0.8, 0, -38.5), Vector3(5.2, 0, -7.5), Vector3(-5.0, 0, -18.0)]:
		_puddle(root, p, rng.randf_range(0.7, 1.6), rng.randf_range(0.45, 1.0), rng.randf() * TAU)
	var points: Array[Vector3] = []
	for i in range(70):
		points.append(Vector3(rng.randf_range(-6.2, 6.2), 0, rng.randf_range(-46.0, 6.0)))
	_debris(root, points, rng)
	# Scorched drag marks and leaked coolant on the road. They lead north toward the gate.
	for i in range(6):
		var s := mesh_box(root, Vector3(0.6 + sin(i * 1.3) * 0.5, 0.014, -26.0 - i * 1.4), Vector3(0.5, 0.004, 0.8), Color("#0c0b0a"))
		s.material_override = _special_mat("scorch")
		s.rotation.y = i * 0.4
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _rescue_gate(root: Node3D) -> void:
	_sign(root, Vector3(0, 2.4, -49.55), 0.0, "NORTH GATE   /   EVACUATION", STEEL, 4.8)
	for i in range(-4, 5):
		if i % 2 == 0:
			mesh_box(root, Vector3(i * 0.72, 0.014, -45.5), Vector3(0.45, 0.01, 0.9), Color("#7a997e"))
	mesh_box(root, Vector3(0, 1.5, -49.1), Vector3(0.24, 3.0, 0.24), STEEL)
	var beacon := mesh_box(root, Vector3(0, 3.1, -49.1), Vector3(0.38, 0.28, 0.38), RED)
	rescue_mat = _emissive(RED, 0.4)
	beacon.material_override = rescue_mat
	rescue_light = OmniLight3D.new()
	rescue_light.position = Vector3(0, 2.9, -48.6)
	rescue_light.light_color = GREEN
	rescue_light.light_energy = 0.0
	rescue_light.omni_range = 10.0
	rescue_light.shadow_enabled = false
	root.add_child(rescue_light)
	rescue_label = _world_hint(root, RESCUE_POINT + Vector3(0, 2.5, 0), "EVACUATION GATE", IVORY)


func _house(root: Node3D, home: Vector3, title: String, color: Color, style: int) -> void:
	var house := Node3D.new()
	house.position = home
	house.rotation.y = PI / 2.0 if home.x < 0 else -PI / 2.0
	root.add_child(house)
	mesh_box(house, Vector3(0, 0, 0), Vector3(7.7, 0.026, 8.7), CONCRETE.darkened(0.18), "concrete")
	mesh_box(house, Vector3(0, 0, 6.25), Vector3(3.2, 0.024, 3.5), CONCRETE, "concrete")
	_solid(house, Vector3(0, 1.6, -4.5), Vector3(8.4, 3.2, 0.32), color, "wall")
	for side in [-1, 1]:
		_solid(house, Vector3(4.05 * side, 1.6, 0), Vector3(0.32, 3.2, 9), color, "wall")
		_solid(house, Vector3(2.85 * side, 1.6, 4.5), Vector3(2.7, 3.2, 0.32), color, "wall")
		mesh_box(house, Vector3(1.53 * side, 1.22, 4.69), Vector3(0.13, 2.44, 0.12), STEEL)
		_window(house, Vector3(2.88 * side, 1.56, 4.68), side == 1 or style == 1)
		_solid(house, Vector3(3.1 * side, 0.36, -2.6), Vector3(1.1, 0.72, 1.6), color.darkened(0.4), "wood")
		_crate_dress(house, Vector3(3.1 * side, 0.36, -2.6), Vector3(1.1, 0.72, 1.6))
	_solid(house, Vector3(0, 2.82, 4.5), Vector3(3, 0.76, 0.32), color, "wall")
	_solid(house, Vector3(0, 3.25, 0), Vector3(8.65, 0.24, 9.6), ROOF)
	_sign(house, Vector3(0, 2.85, 4.72), 0, title, STEEL, 3.0)
	var hrng := RandomNumberGenerator.new()
	hrng.seed = 400 + style
	_building_dress(house, house.transform, 8.4, 9.0, 3.2, color, hrng)
	# Keep interiors dim and eerie so players sweep corners with their flashlight.
	var interior_lamp := _lamp(house, Vector3(0, 2.55, 0.8), Color("#b9d0c8") if style == 0 else (AMBER if style == 1 else Color("#ff6f5c")), 0.24)
	interior_lamps.append(interior_lamp[0])
	interior_bulbs.append(interior_lamp[1])
	match style:
		0:
			# Clinic: front porch canopy, cylindrical roof vents, glowing medical cross, gurney inside.
			mesh_box(house, Vector3(0, 3.54, 2.8), Vector3(8.35, 0.46, 0.28), color, "wall")
			mesh_box(house, Vector3(0, 2.25, 5.25), Vector3(3.8, 0.14, 1.3), color.lightened(0.24), "concrete")
			for sx in [-1.7, 1.7]:
				mesh_cyl(house, Vector3(sx, 1.12, 5.7), 0.06, 0.07, 2.24, STEEL)
			mesh_box(house, Vector3(-2.6, 2.32, 4.72), Vector3(0.58, 0.18, 0.08), RED).material_override = _emissive(RED, 0.9)
			mesh_box(house, Vector3(-2.6, 2.32, 4.72), Vector3(0.18, 0.58, 0.08), RED).material_override = _emissive(RED, 0.9)
			mesh_cyl(house, Vector3(-2.4, 3.56, -1.5), 0.28, 0.28, 0.42, STEEL)
			mesh_cyl(house, Vector3(2.2, 3.52, -2.2), 0.22, 0.22, 0.34, STEEL)
			mesh_box(house, Vector3(-2.2, 0.58, -1.6), Vector3(0.9, 0.14, 1.9), Color("#b7c4bd"))
			for lx in [-2.55, -1.85]:
				mesh_cyl(house, Vector3(lx, 0.28, -2.3), 0.04, 0.04, 0.56, STEEL)
				mesh_cyl(house, Vector3(lx, 0.28, -0.9), 0.04, 0.04, 0.56, STEEL)
		1:
			# Garage: sloped awning, half-raised corrugated shutter, oil drums & stacked tires.
			mesh_box(house, Vector3(0, 3.54, 0), Vector3(6.6, 0.42, 7.8), color.darkened(0.24), "concrete")
			var awning := mesh_box(house, Vector3(0, 2.48, 5.15), Vector3(4.3, 0.12, 1.25), color.darkened(0.28), "concrete")
			awning.rotation.x = 0.22
			mesh_box(house, Vector3(0, 2.28, 4.54), Vector3(2.86, 0.56, 0.08), Color("#465356"), "concrete")
			for bp in [[Vector3(2.8, 0.46, -1.0), Color("#4e655e")], [Vector3(-2.9, 0.46, 1.6), Color("#854f3d")]]:
				# Barrels with rims and ribs.
				var bpos: Vector3 = bp[0]
				mesh_cyl(house, bpos, 0.32, 0.32, 0.92, bp[1], "concrete", 16)
				for ry in [-0.44, -0.15, 0.15, 0.44]:
					mesh_cyl(house, bpos + Vector3(0, ry, 0), 0.335, 0.335, 0.03, (bp[1] as Color).darkened(0.3), "", 16)
				shadow_blob(house, Vector3(bpos.x, 0.03, bpos.z), 1.0, 1.0)
			mesh_cyl(house, Vector3(-2.8, 0.18, 2.6), 0.34, 0.34, 0.28, Color("#202426"))
			mesh_cyl(house, Vector3(-2.7, 0.44, 2.6), 0.34, 0.34, 0.28, Color("#202426"))
			var strip := mesh_box(house, Vector3(0, 3.12, 4.74), Vector3(2.8, 0.09, 0.08), AMBER)
			garage_sign_mat = _emissive(AMBER, 1.1)
			strip.material_override = garage_sign_mat
			garage_sign_light = OmniLight3D.new()
			garage_sign_light.position = Vector3(0, 3.0, 5.1)
			garage_sign_light.light_color = AMBER
			garage_sign_light.light_energy = 0.75
			garage_sign_light.omni_range = 5.5
			garage_sign_light.shadow_enabled = false
			house.add_child(garage_sign_light)
		2:
			# Outpost: gable bunker roof, sandbag berm at door, tall lattice watchtower + red beacon.
			var gable := MeshInstance3D.new()
			var prism := PrismMesh.new()
			prism.size = Vector3(8.75, 1.45, 9.5)
			gable.mesh = prism
			gable.material_override = _paint(ROOF, "concrete")
			gable.position = Vector3(0, 4.06, 0)
			house.add_child(gable)
			for bx in [-2.3, 2.3]:
				for row in range(2):
					mesh_cap(house, Vector3(bx, 0.2 + row * 0.28, 5.2), 0.22, 1.1, Color("#7d7358"), "wood").rotation.z = PI / 2.0
			for lx in [-0.7, 0.7]:
				for lz in [-2.3, -0.9]:
					var leg := mesh_cyl(house, Vector3(lx, 5.3, lz), 0.06, 0.09, 3.6, STEEL)
					leg.rotation.z = -lx * 0.08
					leg.rotation.x = (lz + 1.6) * 0.08
			mesh_box(house, Vector3(0, 7.05, -1.6), Vector3(1.85, 0.16, 1.85), STEEL)
			mesh_cyl(house, Vector3(0, 7.8, -1.6), 0.04, 0.05, 1.5, STEEL)
			var beacon := mesh_sphere(house, Vector3(0, 8.6, -1.6), 0.16, RED)
			tower_beacon_mat = _emissive(RED, 1.6)
			beacon.material_override = tower_beacon_mat


func _build_shelter(root: Node3D) -> void:
	var frame := Color("#4f5b55")
	mesh_box(root, Vector3(0, 0, 12), Vector3(7.8, 0.035, 7.6), CONCRETE.darkened(0.22), "concrete")
	_solid(root, Vector3(0, 1.55, 15.55), Vector3(8, 3.1, 0.3), frame, "wall")
	_solid(root, Vector3(0, 3.14, 11.9), Vector3(8.7, 0.22, 8.1), ROOF, "concrete")
	_solid(root, Vector3(0, 2.77, 7.98), Vector3(8, 0.5, 0.28), frame, "wall")
	for side in [-1, 1]:
		_solid(root, Vector3(side * 3.86, 1.55, 12), Vector3(0.28, 3.1, 7.1), frame, "wall")
		_solid(root, Vector3(side * 3.38, 0.62, 8.15), Vector3(1.18, 1.24, 0.44), STEEL)
		for row in range(3):
			var plank := mesh_box(root, Vector3(side * 3.37, 0.37 + row * 0.34, 7.87),
				Vector3(1.48, 0.24, 0.14), Color("#9d774d").darkened(row * 0.08), "wood")
			plank.rotation.z = side * (0.09 if row == 1 else -0.04)
			boards.append(plank)
		var flood := _lamp(root, Vector3(side * 2.45, 2.57, 7.70), AMBER, 1.25)
		floodlight_lamps.append(flood[0])
		floodlight_bulbs.append(flood[1])
		_solid(root, Vector3(side * 2.95, 0.45, 14.45), Vector3(1.25, 0.9, 0.95), Color("#6d684a"))
	var interior := _lamp(root, Vector3(0, 2.8, 12.35), AMBER, 1.15)
	shelter_lamps.append(interior[0])
	shelter_bulbs.append(interior[1])
	_sign(root, Vector3(0, 2.81, 7.81), PI, "CIVIL DEFENSE   /   SHELTER", STEEL, 4.6)
	var srng := RandomNumberGenerator.new()
	srng.seed = 515
	var shell := Node3D.new()
	shell.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 11.78))
	root.add_child(shell)
	_building_dress(shell, shell.transform, 8.0, 7.56, 3.1, frame, srng, 6.4)
	# Chalk bunker markings on interior shelter walls.
	var chalk_a := Label3D.new()
	chalk_a.text = "HOLD  THE  LINE   //   IIII"
	chalk_a.font_size = 38
	chalk_a.pixel_size = 0.0055
	chalk_a.modulate = Color("#c8bfa6", 0.72)
	chalk_a.position = Vector3(0, 1.95, 15.36)
	chalk_a.rotation.y = PI
	root.add_child(chalk_a)

	# Generator (floodlight power) and Rescue Beacon Relay inside the shelter doorway.
	_solid(root, GENERATOR + Vector3(0, 0.42, 0), Vector3(0.75, 0.84, 0.65), Color("#465257"))
	var gen_ind := mesh_box(root, GENERATOR + Vector3(0, 0.89, 0), Vector3(0.22, 0.10, 0.22), AMBER)
	generator_mat = _emissive(AMBER, 0.5)
	gen_ind.material_override = generator_mat
	gen_label = _world_hint(root, GENERATOR + Vector3(0, 1.38, 0), "FLOODLIGHTS\nGARAGE BATTERY", AMBER)

	_solid(root, BEACON_RELAY + Vector3(0, 0.42, 0), Vector3(0.75, 0.84, 0.65), Color("#3c4c4f"))
	var bcn_ind := mesh_box(root, BEACON_RELAY + Vector3(0, 0.89, 0), Vector3(0.22, 0.10, 0.22), RED)
	beacon_relay_mat = _emissive(RED, 0.4)
	bcn_ind.material_override = beacon_relay_mat
	beacon_label = _world_hint(root, BEACON_RELAY + Vector3(0, 1.38, 0), "RESCUE BEACON\nGARAGE BATTERY", AMBER)
	repair_label = _world_hint(root, SHELTER_REPAIR + Vector3(0, 1.85, 0), "BARRICADE\n[E] REPAIR (1 BOARD)", AMBER)
	repair_label.visible = false
	# Score buy stations inside the shelter: cell locker (west) and upgrade bench (east).
	_ammo_locker(root, Vector3(-3.42, 0, 11.6), PI / 2.0)
	shelter_stations.append({"pos": Vector3(-2.75, 0, 11.6), "kind": "ammo",
		"label": _world_hint(root, Vector3(-3.0, 2.2, 11.6), "CELL LOCKER", AMBER)})
	_upgrade_bench(root, Vector3(3.3, 0, 11.6), -PI / 2.0)
	shelter_stations.append({"pos": Vector3(2.6, 0, 11.6), "kind": "upgrade",
		"label": _world_hint(root, Vector3(3.0, 1.9, 11.6), "UPGRADE BENCH", AMBER)})


func _ammo_locker(root: Node3D, at: Vector3, yaw: float) -> void:
	var body := _solid(root, at + Vector3(0, 0.9, 0), Vector3(0.9, 1.8, 0.5), Color("#3f4a3a"), "concrete")
	body.rotation.y = yaw
	mesh_box(body, Vector3(0, 0.45, 0.26), Vector3(0.7, 0.5, 0.03), Color("#2a3128"))
	mesh_box(body, Vector3(0, 0.45, 0.28), Vector3(0.5, 0.08, 0.02), AMBER).material_override = _glow(AMBER, 1.6)
	for i in range(3):
		mesh_box(body, Vector3(-0.2 + i * 0.2, -0.25, 0.27), Vector3(0.14, 0.3, 0.05), Color("#7fe8ff")).material_override = _glow(Color("#7fe8ff"), 1.4)


func _upgrade_bench(root: Node3D, at: Vector3, yaw: float) -> void:
	var body := _solid(root, at + Vector3(0, 0.45, 0), Vector3(1.5, 0.9, 0.7), Color("#4a3a2c"), "wood")
	body.rotation.y = yaw
	mesh_box(body, Vector3(0.45, 0.55, 0), Vector3(0.3, 0.2, 0.25), STEEL)
	mesh_cyl(body, Vector3(-0.3, 0.5, 0.05), 0.05, 0.05, 0.5, Color("#2a3336")).rotation.z = PI / 2.0
	mesh_box(body, Vector3(-0.1, 0.47, -0.2), Vector3(0.5, 0.03, 0.2), Color("#75ddcc")).material_override = _glow(Color("#75ddcc"), 1.4)


func _world_hint(root: Node3D, at: Vector3, text: String, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 26
	label.pixel_size = 0.0038
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = at
	label.modulate = color
	label.outline_size = 5
	label.outline_modulate = Color("#0c1316")
	root.add_child(label)
	return label


func _sign(parent: Node3D, at: Vector3, yaw: float, title: String, color: Color, width: float) -> void:
	var panel := mesh_box(parent, at, Vector3(width, 0.38, 0.12), color)
	panel.rotation.y = yaw
	var label := Label3D.new()
	label.text = title
	label.font_size = 48
	label.pixel_size = 0.0044
	label.outline_size = 0
	label.modulate = IVORY
	label.position.z = 0.066
	panel.add_child(label)


func _lamp(parent: Node3D, at: Vector3, color: Color, energy: float) -> Array:
	var bulb := mesh_sphere(parent, at, 0.13, color)
	var material := _emissive(color, 1.0)
	bulb.material_override = material
	var light := OmniLight3D.new()
	light.position = at + Vector3(0, -0.23, 0)
	light.light_color = color
	light.light_energy = energy
	light.omni_range = 6.5
	light.shadow_enabled = false
	parent.add_child(light)
	return [light, material]


func _props_and_skyline(root: Node3D) -> void:
	# Wrecked cars parked along shoulders (clear of road lanes and building doors).
	_wrecked_car(root, Vector3(-5.6, 0, 1.8), 0.22, Color("#49595e"), false)
	_wrecked_car(root, Vector3(5.6, 0, -24.5), -0.35, Color("#6e4d42"), true)
	_wrecked_car(root, Vector3(-5.8, 0, -40.0), 0.18, Color("#444a50"), false)
	# Gnarled dead trees in side yards.
	for t in [
		[Vector3(14.5, 0, 5.5), 1.15],
		[Vector3(-17.8, 0, 3.0), 1.3],
		[Vector3(17.5, 0, -5.5), 1.1],
		[Vector3(15.2, 0, -30.5), 1.25],
		[Vector3(-18.0, 0, -43.0), 1.2],
	]:
		_dead_tree(root, t[0], t[1])
	# Utility poles along the east shoulder, joined by sagging power lines.
	var poles := [-38, -14, 6]
	for z in poles:
		var pole := mesh_cyl(root, Vector3(6.8, 2.7, z), 0.09, 0.12, 5.4, Color("#4a3b2e"), "wood")
		pole.rotation.z = 0.05 if z == -14 else -0.03
		mesh_box(root, Vector3(6.8, 5.05, z), Vector3(1.5, 0.1, 0.1), Color("#3f3227"), "wood")
	for i in range(poles.size() - 1):
		for wx in [-0.65, 0.0, 0.65]:
			var y := 5.12 if wx != 0.0 else 5.4
			_wire(root, Vector3(6.8 + wx, y, poles[i]), Vector3(6.8 + wx, y, poles[i + 1]), 0.75)
	# Distant silhouetted buildings beyond the perimeter wall, with a few lit windows.
	var sky_rng := RandomNumberGenerator.new()
	sky_rng.seed = 5150
	# One holder, so the title screen can hide the far windows that float in the fog.
	skyline = Node3D.new()
	root.add_child(skyline)
	for b in [
		[Vector3(-24, 6.5, -62), Vector3(11, 13, 9)],
		[Vector3(-9, 8.5, -68), Vector3(13, 17, 10)],
		[Vector3(11, 7.0, -64), Vector3(12, 14, 9)],
		[Vector3(26, 9.5, -70), Vector3(14, 19, 11)],
		[Vector3(-33, 6.0, -28), Vector3(8, 12, 16)],
		[Vector3(33, 7.5, -10), Vector3(8, 15, 18)],
	]:
		var size: Vector3 = b[1]
		mesh_box(skyline, b[0], size, Color("#192226"))
		if absf((b[0] as Vector3).x) > 30.0:
			var yaw := PI / 2.0 if (b[0] as Vector3).x < 0 else -PI / 2.0
			_windows_on(skyline, b[0], Vector3(size.z, size.y, size.x), yaw, sky_rng, 0.18, 0.55)
		else:
			_windows_on(skyline, b[0], size, 0.0, sky_rng, 0.18, 0.55)


# ---------------------------------------------------------------- Endless Run road

func road_x(z: float) -> float:
	# Smooth, seeded lateral offset of the road centerline. Straight near the start.
	var d := maxf(0.0, 6.0 - z)
	var amp := smoothstep(0.0, 60.0, d)
	var f := sin(d * 0.024 + curve_phase) * 6.5 + sin(d * 0.061 + curve_phase * 1.7 + 0.8) * 2.4
	var f0 := sin(curve_phase) * 6.5 + sin(curve_phase * 1.7 + 0.8) * 2.4
	return amp * (f - f0)


func road_yaw(z: float) -> float:
	return atan2(-(road_x(z - 0.5) - road_x(z + 0.5)), 1.0)


func road_point(z: float, u: float, y := 0.0) -> Vector3:
	var yaw := road_yaw(z)
	return Vector3(road_x(z) + u * cos(yaw), y, z - u * sin(yaw))


func _flat(piece: MeshInstance3D) -> MeshInstance3D:
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return piece


func _far(piece: MeshInstance3D, dist := 55.0) -> MeshInstance3D:
	piece.visibility_range_end = dist
	return piece


func _solid_yaw(parent: Node3D, at: Vector3, size: Vector3, yaw: float, color: Color, tex_kind := "") -> StaticBody3D:
	var body := _solid(parent, at, size, color, tex_kind)
	body.rotation.y = yaw
	return body


func _collider(parent: Node3D, at: Vector3, size: Vector3, yaw: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.y = yaw
	parent.add_child(body)
	var hitbox := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hitbox.shape = shape
	body.add_child(hitbox)
	return body


func _rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var dir := b - a
	var piece := mesh_cyl(parent, (a + b) * 0.5, radius, radius, 1.0, color, "", 6)
	piece.transform = Transform3D(Basis(Quaternion(Vector3.UP, dir.normalized())) * Basis.from_scale(Vector3(1, dir.length(), 1)), (a + b) * 0.5)
	return piece


func _ground(parent: Node3D, x0: float, x1: float, z0: float, z1: float) -> void:
	var size := Vector3(snappedf(absf(x1 - x0), 0.05), 1.0, snappedf(absf(z1 - z0) + 0.04, 0.05))
	_solid(parent, Vector3((x0 + x1) * 0.5, -0.5, (z0 + z1) * 0.5), size, Color("#2c3532"), "ground")


func build_endless_chunk(chunk_idx: int, rng: RandomNumberGenerator) -> Dictionary:
	cur_chunk = chunk_idx
	var chunk := Node3D.new()
	add_child(chunk)
	var zc := -float(chunk_idx) * CHUNK_LEN
	var zs := zc + CHUNK_LEN * 0.5
	var zn := zc - CHUNK_LEN * 0.5
	var lights := 0
	var cover: Array[Dictionary] = []
	var stations: Array[Dictionary] = []
	var lurkers: Array[Dictionary] = []
	var drums_local: Array[Vector3] = []
	var pickups_local: Array[Dictionary] = []
	var chunk_ditches: Array[Dictionary] = []
	var bags: Array[Transform3D] = []
	var zones: Array[Vector2] = []
	var side_zones: Array[Vector3] = []
	var map_feats: Array[Dictionary] = []
	var cx := road_x(zc)
	var has_ditch := chunk_idx >= 2 and chunk_idx % 3 == 2
	var zt := zc + rng.randf_range(-6.0, 6.0)
	if has_ditch:
		var rx := road_x(zt)
		var gap: float = rx + (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(4.8, 7.0)
		_ground(chunk, cx - 42.0, cx + 42.0, zt + DITCH_HALF, zs)
		_ground(chunk, cx - 42.0, cx + 42.0, zn, zt - DITCH_HALF)
		_ground(chunk, cx - 42.0, rx - DITCH_REACH, zt - DITCH_HALF, zt + DITCH_HALF)
		_ground(chunk, rx + DITCH_REACH, cx + 42.0, zt - DITCH_HALF, zt + DITCH_HALF)
		_channel(chunk, rx - DITCH_REACH, rx + DITCH_REACH, zt, [rx, gap])
		var d := {"chunk": chunk_idx, "z": zt, "x0": rx - DITCH_REACH, "x1": rx + DITCH_REACH, "half": DITCH_HALF,
			"bridge": gap, "crossings": [rx, gap], "gaps": [gap, rx, rx - DITCH_REACH - 1.3, rx + DITCH_REACH + 1.3]}
		chunk_ditches.append(d)
		ditches.append(d)
		zones.append(Vector2(zt, 3.0))
	else:
		_ground(chunk, cx - 42.0, cx + 42.0, zn, zs)
	# Road surface as short rotated segments that follow the curve.
	var spans: Array[Vector2] = [Vector2(zs, zn)]
	if has_ditch:
		spans = [Vector2(zs, zt + DITCH_HALF), Vector2(zt - DITCH_HALF, zn)]
	for span in spans:
		var za := span.x
		while za > span.y + 0.05:
			var zb := maxf(span.y, za - 4.0)
			_road_piece(chunk, za, zb, rng)
			za = zb
	if chunk_idx == 0:
		_solid(chunk, Vector3(0, 1.65, 13.8), Vector3(46, 3.3, 0.8), STEEL)
	# Perimeter fences follow the curve. Dense trees stand behind them.
	var styles := [rng.randi() % 3, rng.randi() % 3]
	for k in range(7):
		var zm := zs - 2.0 - k * 4.0
		var yaw := road_yaw(zm)
		for si in range(2):
			var side: float = -1.0 if si == 0 else 1.0
			var style: int = styles[si]
			var h: float = [2.6, 3.0, 3.4][(k + si) % 3]
			if style == 1:
				h = 2.4
			var colors := [Color("#3a2e27"), Color("#4b524e"), Color("#2c3336")]
			var fxf := Transform3D(Basis(Vector3.UP, yaw), road_point(zm, side * FENCE_U))
			match style:
				0:
					# Chain-link with razor wire over an invisible wall.
					_collider(chunk, road_point(zm, side * FENCE_U, h * 0.5), Vector3(0.3, h, 4.5), yaw)
					_fence_span(chunk, road_point(zm + 2.25, side * FENCE_U), road_point(zm - 2.25, side * FENCE_U), h)
				1:
					# Tapered concrete barrier segments with razor wire.
					_collider(chunk, road_point(zm, side * FENCE_U, 1.2), Vector3(0.6, 2.4, 4.5), yaw)
					_trim_box(fxf, Vector3(0, 0.3, 0), Vector3(0.75, 0.6, 4.4), Color("#7a7e77"))
					_trim_box(fxf, Vector3(0, 1.1, 0), Vector3(0.42, 1.0, 4.4), Color("#80847c"))
					_trim_box(fxf, Vector3(0, 1.75, 0), Vector3(0.3, 0.3, 4.4), Color("#878b83"))
					_trim_box(fxf, Vector3(0, 1.0, 2.21), Vector3(0.44, 2.0, 0.03), Color("#4b4f4a"))
					if detail > 0:
						for c in range(12):
							wire_xf.append(fxf * Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.UP, c * 0.7), Vector3(0, 2.1, -2.1 + c * 0.38)))
				_:
					# Brick wall with a cap and a pilaster.
					var wall := _solid_yaw(chunk, road_point(zm, side * FENCE_U, h * 0.5), Vector3(0.3, h, 4.5), yaw, colors[style], "wall")
					_trim_box(fxf, Vector3(0, h + 0.06, 0), Vector3(0.42, 0.12, 4.55), Color("#5a4b42"))
					_trim_box(fxf, Vector3(0, h * 0.5, 2.2), Vector3(0.44, h, 0.34), Color("#4a3c33"))
					_trim_box(fxf, Vector3(0, 0.15, 0), Vector3(0.4, 0.3, 4.5), Color("#33302c"))
	for si in range(2):
		var side: float = -1.0 if si == 0 else 1.0
		for i in range(4):
			var tz := zs - 3.5 - i * 7.0 + rng.randf_range(-2.0, 2.0)
			var at := road_point(tz, side * rng.randf_range(20.5, 26.0))
			if rng.randf() < 0.5:
				_dead_tree(chunk, at, rng.randf_range(1.0, 1.5))
			else:
				_pine(chunk, at, rng.randf_range(0.9, 1.4))
		if rng.randf() < 0.8:
			var bh := snappedf(rng.randf_range(10.0, 20.0), 2.0)
			var bz := zc + rng.randf_range(-7.0, 7.0)
			var bat := road_point(bz, side * rng.randf_range(31.0, 36.0), bh * 0.5)
			var bsize := Vector3(14.0, bh, 9.0)
			var byaw := road_yaw(bz) + (PI / 2.0 if side < 0 else -PI / 2.0)
			mesh_box(chunk, bat, bsize, Color("#0f1518")).rotation.y = byaw
			_windows_on(chunk, bat, bsize, byaw, rng, 0.2, 0.85)
	# One set piece per chunk keeps each stretch of road distinct.
	var piece := ""
	if chunk_idx % 6 == 4:
		piece = "checkpoint"
	elif chunk_idx >= 1:
		var pieces := ["burning_car", "ambulance", "camp", "bus", "", "burning_car", "ambulance"]
		piece = pieces[rng.randi() % pieces.size()]
	if force_piece != "" and chunk_idx >= 1:
		piece = force_piece
		force_piece = ""
	var zp := zc + rng.randf_range(-7.0, 7.0)
	if has_ditch:
		zp = zt - 8.0 if zt - 8.0 > zn + 3.0 else zt + 8.0
	var piece_side: float = -1.0 if rng.randf() < 0.5 else 1.0
	var yard_avoid: Array[Vector3] = []
	if piece in ["camp", "ambulance", "bus", "safehouse"]:
		var pa := road_point(zp, piece_side * 10.0)
		yard_avoid.append(Vector3(pa.x, pa.z, 7.5))
	elif piece == "checkpoint":
		for sgn in [-1.0, 1.0]:
			var pa := road_point(zp, sgn * 7.2)
			yard_avoid.append(Vector3(pa.x, pa.z, 4.0))
	match piece:
		"checkpoint":
			lights += _checkpoint(chunk, zp, rng, cover, stations, lurkers, bags)
			zones.append(Vector2(zp, 4.5))
		"burning_car":
			lights += _burning_car(chunk, zp, piece_side, rng, cover)
			zones.append(Vector2(zp, 3.0))
		"ambulance":
			lights += _ambulance(chunk, zp, piece_side, rng, cover, lurkers)
			zones.append(Vector2(zp, 3.5))
			side_zones.append(Vector3(zp, 4.0, piece_side))
		"camp":
			lights += _camp(chunk, zp, piece_side, rng, cover, lurkers, bags)
			side_zones.append(Vector3(zp, 40.0, piece_side))
		"bus":
			_bus(chunk, zp, piece_side, rng, cover, lurkers)
			zones.append(Vector2(zp, 5.0))
			side_zones.append(Vector3(zp, 6.0, piece_side))
		"safehouse":
			lights += _safehouse(chunk, zp, piece_side, rng, stations, pickups_local, map_feats)
			zones.append(Vector2(zp, 3.5))
			side_zones.append(Vector3(zp, 8.0, piece_side))
	# Roadside buildings: varied silhouettes, some collapsed, some with lit windows.
	var titles := ["RUINED CLINIC", "DARK GARAGE", "PHARMACY", "SAFEHOUSE", "MORGUE", "MOTEL", "POLICE POST", "CHAPEL"]
	var tints := [Color("#4e635d"), Color("#6b5645"), Color("#4a5369"), Color("#57484d"), Color("#44524a"), Color("#5e5a4a")]
	var bsides: Array[float] = [-1.0, 1.0]
	if rng.randf() < 0.45:
		var only: float = -1.0 if rng.randf() < 0.5 else 1.0
		bsides = [only]
	for side in bsides:
		var options: Array[float] = []
		for cand in [zc - 7.0, zc, zc + 7.0]:
			var ok := true
			if has_ditch and absf(cand - zt) < 7.5:
				ok = false
			for sz in side_zones:
				if sz.z == side and absf(cand - sz.x) < sz.y + 4.6:
					ok = false
			if ok:
				options.append(cand)
		if options.is_empty():
			continue
		var bz: float = options[rng.randi() % options.size()]
		var at := road_point(bz, side * 12.6)
		yard_avoid.append(Vector3(at.x, at.z, 5.6))
		var yaw := road_yaw(bz) + (PI / 2.0 if side < 0 else -PI / 2.0)
		var spots := _endless_building(chunk, at, yaw, titles[rng.randi() % titles.size()], tints[rng.randi() % tints.size()], rng.randi() % 5, rng)
		map_feats.append({"k": "rect", "c": "building", "p": Vector2(at.x, at.z), "s": Vector2(8.0, 8.4), "yaw": yaw})
		# Lurkers stay rare: about one building in four hides one.
		if chunk_idx >= 1 and rng.randf() < lurker_chance:
			var roll := rng.randf()
			var kind: String = "stalker" if (chunk_idx >= 2 and roll < 0.4) else ("crawler" if (chunk_idx >= 4 and roll < 0.65) else "walker")
			var spot: Dictionary = spots[rng.randi() % spots.size()]
			lurkers.append({"pos": spot.pos, "yaw": spot.yaw, "kind": kind})
	# Cover on the road lanes. The center lane (|u| < 1) stays clear.
	var cover_count := 1 if chunk_idx == 0 else rng.randi_range(2, 4)
	var used: Array[float] = []
	for i in range(cover_count):
		for attempt in range(6):
			var cz := zc + rng.randf_range(-12.0, 12.0)
			if chunk_idx == 0:
				cz = rng.randf_range(-12.0, -3.0)
			var ok := true
			for zone in zones:
				if absf(cz - zone.x) < zone.y + 2.2:
					ok = false
			for uz in used:
				if absf(cz - uz) < 3.6:
					ok = false
			if not ok:
				continue
			used.append(cz)
			_cover_piece(chunk, cz, rng, cover, bags)
			break
	# Broken streetlight.
	if lights < 2 and rng.randf() < 0.6:
		var side: float = -1.0 if rng.randf() < 0.5 else 1.0
		var lz := zc + rng.randf_range(-9.0, 9.0)
		if has_ditch and absf(lz - zt) < 3.0:
			lz = zt + 4.5
		var base := road_point(lz, side * 6.0)
		var head := road_point(lz, side * 4.7, 3.7)
		mesh_cyl(chunk, base + Vector3(0, 1.95, 0), 0.06, 0.09, 3.9, STEEL).rotation.z = rng.randf_range(-0.07, 0.07)
		_curved_arm(chunk, base + Vector3(0, 3.85, 0), head)
		var col: Color = Color("#9fd6cc") if rng.randf() < 0.5 else Color("#ffb36b")
		var ldata := _lamp(chunk, head, col, 0.9)
		(ldata[0] as OmniLight3D).omni_range = 9.5
		flickers.append({"light": ldata[0], "mat": ldata[1], "e": 0.9, "m": 1.0, "seed": rng.randf() * 60.0,
			"kind": "broken" if rng.randf() < 0.7 else "steady", "chunk": chunk_idx})
		lights += 1
	# Utility poles on fixed 14 m spacing with power lines to the next pole.
	var pz := floorf(zs / 14.0) * 14.0
	while pz > zn:
		if pz <= 6.0:
			_power_pole(chunk, pz)
		pz -= 14.0
	for i in range(rng.randi_range(3, 5)):
		var qz := zc + rng.randf_range(-12.0, 12.0)
		if has_ditch and absf(qz - zt) < 1.8:
			continue
		var q := road_point(qz, rng.randf_range(-5.5, 5.5))
		_puddle(chunk, q, rng.randf_range(0.6, 1.7), rng.randf_range(0.4, 1.0), rng.randf() * TAU)
	var points: Array[Vector3] = []
	for i in range(42):
		var dz := zc + rng.randf_range(-13.5, 13.5)
		if has_ditch and absf(dz - zt) < 1.3:
			continue
		points.append(road_point(dz, rng.randf_range(-7.5, 7.5)))
	_debris(chunk, points, rng)
	if rng.randf() < 0.35:
		var tz := zc + rng.randf_range(-9.0, 9.0)
		if not (has_ditch and absf(tz - zt) < 4.0):
			for i in range(5):
				var s := mesh_box(chunk, road_point(tz - i * 1.3, sin(i * 1.4) * 0.6 + 1.6, 0.014), Vector3(0.5, 0.004, 0.8), Color("#0c0b0a"))
				s.material_override = _special_mat("scorch")
				s.rotation.y = road_yaw(tz) + i * 0.4
				_flat(s)
	_sandbag_mesh(chunk, bags)
	if chunk_idx > 0 and rng.randf() < 0.55:
		var dz := zc + rng.randf_range(-9.0, 9.0)
		if not (has_ditch and absf(dz - zt) < 2.0):
			drums_local.append(road_point(dz, (-1.0 if rng.randf() < 0.5 else 1.0) * 4.8))
	var pick_z := zc
	for attempt in range(8):
		pick_z = zc + rng.randf_range(-10.0, 10.0)
		var ok := true
		for zone in zones:
			if absf(pick_z - zone.x) < zone.y + 0.8:
				ok = false
		if ok:
			break
	pickups_local.append({"pos": road_point(pick_z, rng.randf_range(-0.8, 0.8))})
	var rich := rich_chunks > 0
	if rich:
		# Dawn: the next three chunks hold slightly richer loot.
		rich_chunks -= 1
		pickups_local.append({"pos": road_point(zc + rng.randf_range(-9.0, 9.0), (-1.0 if rng.randf() < 0.5 else 1.0) * 4.6), "kind": "ammo"})
	var props_local: Array[Dictionary] = []
	for k in range(2):
		var prop_z := zc + rng.randf_range(-11.0, 11.0)
		if has_ditch and absf(prop_z - zt) < 2.5:
			continue
		var kinds := ["can", "crate", "barrel", "can"]
		props_local.append({"pos": road_point(prop_z, (-1.0 if rng.randf() < 0.5 else 1.0) * rng.randf_range(4.3, 5.4)), "kind": kinds[rng.randi() % kinds.size()]})
	# Uneven yards between the shoulders and the fences, then one batched draw per detail kind.
	for si in range(2):
		_yard_strip(chunk, -1.0 if si == 0 else 1.0, zs, zn, yard_avoid, zt if has_ditch else 1e9, chunk_idx * 7 + si)
	_flush_details(chunk)
	# Minimap features, cached once per chunk.
	var road_pts := PackedVector2Array()
	var rz := zs
	while rz > zn:
		road_pts.append(Vector2(road_x(rz), rz))
		rz -= 3.5
	road_pts.append(Vector2(road_x(zn), zn))
	map_feats.insert(0, {"k": "road", "pts": road_pts, "w": 8.0})
	for d in chunk_ditches:
		map_feats.append({"k": "rect", "c": "ditch", "p": Vector2((float(d.x0) + float(d.x1)) * 0.5, float(d.z)), "s": Vector2(float(d.x1) - float(d.x0), float(d.half) * 2.0), "yaw": 0.0})
		for cxp in d.crossings:
			map_feats.append({"k": "rect", "c": "bridge", "p": Vector2(float(cxp), float(d.z)), "s": Vector2(2.4, float(d.half) * 2.0 + 0.6), "yaw": 0.0})
	for cv in cover:
		var cp: Vector3 = cv.pos
		var big: bool = cv.kind in ["bus", "ambulance", "car", "burning_car"]
		map_feats.append({"k": "rect", "c": "cover", "p": Vector2(cp.x, cp.z), "s": Vector2(1.9, 4.0) if big else Vector2(2.2, 0.8), "yaw": road_yaw(cp.z)})
	return {
		"idx": chunk_idx,
		"node": chunk,
		"z": zc,
		"lamps": [],
		"drums": drums_local,
		"pickups": pickups_local,
		"lurkers": lurkers,
		"cover": cover,
		"ditches": chunk_ditches,
		"stations": stations,
		"piece": piece,
		"lights": lights,
		"map": map_feats,
		"rich": rich,
		"props": props_local,
		"edge_south": road_x(zs),
		"edge_north": road_x(zn),
	}


func _road_piece(chunk: Node3D, za: float, zb: float, rng: RandomNumberGenerator) -> void:
	var pa := Vector3(road_x(za), 0, za)
	var pb := Vector3(road_x(zb), 0, zb)
	var d := pb - pa
	var length := d.length()
	var seg := Node3D.new()
	seg.position = (pa + pb) * 0.5
	seg.rotation.y = atan2(d.x, d.z)
	chunk.add_child(seg)
	var k := (length + 0.3) / 4.0
	var asphalt := _flat(mesh_box(seg, Vector3.ZERO, Vector3(8, 0.02, 4), ASPHALT))
	asphalt.material_override = _special_mat("wet_asphalt")
	asphalt.scale.z = k
	if length > 2.6:
		_flat(mesh_box(seg, Vector3(0, 0.012, 0), Vector3(0.13, 0.01, 2.1), Color("#8c815c")))
	for side in [-1, 1]:
		_flat(mesh_box(seg, Vector3(side * 3.85, 0.012, 0), Vector3(0.1, 0.01, 4), Color("#7b7f78"))).scale.z = k
		_flat(mesh_box(seg, Vector3(side * 4.1, 0.05, 0), Vector3(0.22, 0.1, 4), CONCRETE, "concrete")).scale.z = k
		_flat(mesh_box(seg, Vector3(side * 5.2, 0.0, 0), Vector3(2.0, 0.025, 4), Color("#3e4642"), "concrete")).scale.z = k
	if rng.randf() < 0.5:
		var crack := _flat(mesh_box(seg, Vector3(rng.randf_range(-3.0, 3.0), 0.011, rng.randf_range(-1.5, 1.5)), Vector3(0.9, 0.008, 0.07), Color("#15191c")))
		crack.rotation.y = rng.randf_range(-1.2, 1.2)
	_road_dressing(chunk, seg.position, seg.rotation.y, length, rng, 0.12)


func _channel(chunk: Node3D, x0: float, x1: float, zt: float, crossings: Array, label := true) -> void:
	# A shallow drainage channel: 0.5 m deep with 28 degree slopes on all four sides.
	# The player and robots always walk in and out. Crouch in it for low cover.
	var depth := -DITCH_FLOOR
	var run := CHANNEL_RUN
	var half := DITCH_HALF
	var xs: Array[float] = [x0, x0 + run]
	var xx := x0 + run + 2.0
	while xx < x1 - run - 0.5:
		xs.append(xx)
		xx += 2.0
	xs.append(x1 - run)
	xs.append(x1)
	var zs: Array[float] = [zt - half, zt - half + run, zt + half - run, zt + half]
	var height := func(x: float, z: float) -> float:
		var ex := clampf(minf(x - x0, x1 - x) / run, 0.0, 1.0)
		var ez := clampf((half - absf(z - zt)) / run, 0.0, 1.0)
		return -depth * minf(ex, ez)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	for i in range(xs.size() - 1):
		for j in range(zs.size() - 1):
			var p00 := Vector3(xs[i], height.call(xs[i], zs[j]), zs[j])
			var p10 := Vector3(xs[i + 1], height.call(xs[i + 1], zs[j]), zs[j])
			var p01 := Vector3(xs[i], height.call(xs[i], zs[j + 1]), zs[j + 1])
			var p11 := Vector3(xs[i + 1], height.call(xs[i + 1], zs[j + 1]), zs[j + 1])
			for p in [p00, p10, p11, p00, p11, p01]:
				st.set_uv(Vector2(p.x, p.z) * 0.38)
				st.add_vertex(p)
				faces.append(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _paint(Color("#2a3330"), "ground")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(mi)
	var body := StaticBody3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	chunk.add_child(body)
	var water := _flat(mesh_box(chunk, Vector3((x0 + x1) * 0.5, DITCH_FLOOR + 0.012, zt), Vector3(x1 - x0 - run * 2.0, 0.01, (half - run) * 2.0 - 0.1), Color("#0b1215")))
	water.material_override = _special_mat("puddle")
	for s in [-1.0, 1.0]:
		_trim_box(Transform3D.IDENTITY, Vector3((x0 + x1) * 0.5, 0.012, zt + s * (half + 0.12)), Vector3(x1 - x0, 0.02, 0.24), Color("#5e625d"))
	for cx in crossings:
		_crossing(chunk, float(cx), zt)
	if label:
		_world_hint(chunk, Vector3((x0 + x1) * 0.5 + 3.0, 1.4, zt + half + 1.2), "DRAINAGE CHANNEL\nCROUCH IN IT FOR LOW COVER", IVORY)


func _crossing(chunk: Node3D, x: float, zt: float) -> void:
	# A plank crossing at road level, with a thin collider so nobody needs to step down.
	var length := DITCH_HALF * 2.0 + 0.6
	_collider(chunk, Vector3(x, -0.02, zt), Vector3(2.3, 0.08, length), 0.0)
	for i in range(3):
		var plank := mesh_box(chunk, Vector3(x - 0.75 + i * 0.75, 0.03, zt), Vector3(0.7, 0.05, length), Color("#7d5f3e"), "wood")
		plank.rotation.y = (i - 1) * 0.02
		plank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pipe := mesh_cyl(chunk, Vector3(x, DITCH_FLOOR + 0.2, zt), 0.22, 0.22, length - 0.4, Color("#4a4f4c"), "concrete", 10)
	pipe.rotation.x = PI / 2.0


func _pine(root: Node3D, at: Vector3, s: float) -> void:
	var tree := Node3D.new()
	tree.position = at
	tree.scale = Vector3.ONE * s
	root.add_child(tree)
	_far(mesh_cyl(tree, Vector3(0, 1.2, 0), 0.1, 0.16, 2.4, Color("#2b241f"), "wood", 6), 70.0)
	for i in range(3):
		_far(mesh_cyl(tree, Vector3(0, 2.0 + i * 1.15, 0), 0.02, 1.5 - i * 0.38, 2.0, Color("#16201c"), "", 7), 70.0)


func _power_pole(chunk: Node3D, pz: float) -> void:
	var yaw := road_yaw(pz)
	var base := road_point(pz, 7.6)
	_far(mesh_cyl(chunk, base + Vector3(0, 2.9, 0), 0.09, 0.13, 5.8, Color("#3f3127"), "wood"), 70.0)
	_far(mesh_box(chunk, base + Vector3(0, 5.5, 0), Vector3(1.7, 0.1, 0.1), Color("#3a2d24"), "wood"), 70.0).rotation.y = yaw
	for wu in [6.85, 8.35]:
		_wire(chunk, road_point(pz, wu, 5.56), road_point(pz - 14.0, wu, 5.56), 0.8)
	_wire(chunk, road_point(pz, 7.6, 5.8), road_point(pz - 14.0, 7.6, 5.8), 0.7)


func _sandbag_mesh(chunk: Node3D, bags: Array[Transform3D]) -> void:
	if bags.is_empty():
		return
	var mesh: CapsuleMesh = _meshes.get("sandbag")
	if mesh == null:
		mesh = CapsuleMesh.new()
		mesh.radius = 0.14
		mesh.height = 0.52
		mesh.radial_segments = 8
		mesh.rings = 2
		_meshes["sandbag"] = mesh
	var empty: Array[Color] = []
	_multi(chunk, mesh, bags, empty, _paint(Color("#6f6650"), "wood"), true)


func _sandbag_wall(chunk: Node3D, at: Vector3, yaw: float, bags: Array[Transform3D]) -> void:
	_collider(chunk, at + Vector3(0, 0.52, 0), Vector3(2.4, 1.05, 0.7), yaw)
	var bas := Basis(Vector3.UP, yaw)
	for row in range(4):
		var count := 5 if row % 2 == 0 else 4
		for i in range(count):
			var x: float = -1.0 + i * 0.5 + (0.25 if row % 2 == 1 else 0.0)
			var depth: float = 0.16 if row < 2 else 0.0
			var offsets: Array[float] = [0.0]
			if depth > 0.0:
				offsets = [-depth, depth]
			for dz in offsets:
				var local := Vector3(x, 0.14 + row * 0.24, dz)
				var b := bas * Basis(Vector3.FORWARD, PI / 2.0) * Basis(Vector3.UP, randf_range(-0.15, 0.15))
				bags.append(Transform3D(b * Basis.from_scale(Vector3(0.8, 1.15, 1.0)), at + bas * local))


func _jersey(chunk: Node3D, at: Vector3, yaw: float) -> void:
	var body := _collider(chunk, at + Vector3(0, 0.53, 0), Vector3(2.6, 1.06, 0.62), yaw)
	mesh_box(body, Vector3(0, -0.37, 0), Vector3(2.6, 0.32, 0.62), Color("#7d7f78"), "concrete")
	mesh_box(body, Vector3(0, 0.16, 0), Vector3(2.6, 0.74, 0.32), Color("#7d7f78"), "concrete")
	for i in range(3):
		var stripe := _flat(mesh_box(body, Vector3(-0.8 + i * 0.8, 0.2, 0.165), Vector3(0.3, 0.5, 0.01), RED if i % 2 == 0 else IVORY))
		stripe.rotation.z = 0.5


func _cover_piece(chunk: Node3D, cz: float, rng: RandomNumberGenerator, cover: Array[Dictionary], bags: Array[Transform3D]) -> void:
	var side: float = -1.0 if rng.randf() < 0.5 else 1.0
	var kinds := ["jersey", "sandbags", "car", "crates", "jersey"]
	var kind: String = kinds[rng.randi() % kinds.size()]
	var shoulder := rng.randf() < 0.3
	var yaw := road_yaw(cz)
	var u: float = side * (rng.randf_range(5.0, 6.3) if shoulder else rng.randf_range(2.45, 3.0))
	match kind:
		"jersey":
			_jersey(chunk, road_point(cz, u), yaw + rng.randf_range(-0.35, 0.35))
		"sandbags":
			_sandbag_wall(chunk, road_point(cz, u), yaw + rng.randf_range(-0.3, 0.3), bags)
		"car":
			u = side * (5.6 if shoulder else rng.randf_range(2.8, 3.3))
			var cyaw := yaw + rng.randf_range(-0.45, 0.45)
			var at := road_point(cz, u)
			var holder := Node3D.new()
			holder.position = at
			holder.rotation.y = cyaw
			chunk.add_child(holder)
			var colors := [Color("#3c464a"), Color("#5a3b33"), Color("#2f3b33"), Color("#4f4f52")]
			var car := _wrecked_car(holder, Vector3.ZERO, 0.0, colors[rng.randi() % colors.size()], false)
			if rng.randf() < 0.5:
				car.rotation.z = PI
				car.position.y = 1.27
			else:
				car.rotation.z = PI / 2.0 * side
				car.position = Vector3(-side * 0.55, 0.83, 0)
			_collider(chunk, at + Vector3(0, 0.65, 0), Vector3(1.75, 1.3, 3.6), cyaw)
		"crates":
			u = side * rng.randf_range(2.1, 2.9)
			var at := road_point(cz, u)
			var holder := Node3D.new()
			holder.position = at
			holder.rotation.y = yaw + rng.randf_range(-0.5, 0.5)
			chunk.add_child(holder)
			_solid(holder, Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.0), Color("#6a5138"), "wood")
			_crate_dress(holder, Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.0))
			var top_crate := _solid(holder, Vector3(0.05, 1.4, 0.05), Vector3(0.8, 0.8, 0.8), Color("#5a4530"), "wood")
			top_crate.rotation.y = 0.3
			_crate_dress(top_crate, Vector3.ZERO, Vector3(0.8, 0.8, 0.8))
			if rng.randf() < 0.6:
				_solid(holder, Vector3(0, 0.4, 0.85), Vector3(0.8, 0.8, 0.7), Color("#4d5a40"), "wood")
				_crate_dress(holder, Vector3(0, 0.4, 0.85), Vector3(0.8, 0.8, 0.7))
			shadow_blob(holder, Vector3(0, 0.02, 0.3), 1.8, 2.4)
	cover.append({"pos": road_point(cz, u), "kind": kind})


func _endless_building(root: Node3D, pos: Vector3, yaw: float, title: String, color: Color, style: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var house := Node3D.new()
	house.position = pos
	house.rotation.y = yaw
	root.add_child(house)
	var tall := style == 3
	var h := 5.6 if tall else 3.2
	_flat(mesh_box(house, Vector3(0, 0.013, 0), Vector3(7.4, 0.026, 8.2), CONCRETE.darkened(0.3), "concrete"))
	_solid(house, Vector3(0, h * 0.5, -4.2), Vector3(8.0, h, 0.32), color, "wall")
	for side in [-1, 1]:
		_solid(house, Vector3(3.85 * side, h * 0.5, 0), Vector3(0.32, h, 8.4), color, "wall")
		if style == 2 and side == -1:
			# Broken front wall: a low jagged stub and rubble.
			_solid(house, Vector3(2.7 * side, 0.6, 4.2), Vector3(2.5, 1.2, 0.32), color, "wall")
			var shard := mesh_box(house, Vector3(2.2 * side, 1.5, 4.2), Vector3(0.9, 0.7, 0.3), color, "wall")
			shard.rotation.z = 0.5
			for r in range(3):
				var rubble := mesh_box(house, Vector3(2.6 * side + rng.randf_range(-0.6, 0.6), 0.15, 4.9 + rng.randf_range(0.0, 0.6)), Vector3(0.5, 0.3, 0.4), color.darkened(0.3), "concrete")
				rubble.rotation = Vector3(rng.randf(), rng.randf(), rng.randf())
		else:
			_solid(house, Vector3(2.7 * side, h * 0.5, 4.2), Vector3(2.5, h, 0.32), color, "wall")
			_window_lit(house, Vector3(2.7 * side, 1.56, 4.38), rng.randf() < 0.6, rng.randf() < 0.28)
		if tall:
			_window_lit(house, Vector3(2.7 * side, 4.1, 4.38), false, rng.randf() < 0.35)
			if side == 1:
				_window_lit(house, Vector3(0, 4.1, 4.38), false, rng.randf() < 0.25)
	_solid(house, Vector3(0, (2.44 + h) * 0.5, 4.2), Vector3(3.0, h - 2.44, 0.32), color, "wall")
	if style == 1:
		_solid(house, Vector3(0, h + 0.12, -2.2), Vector3(8.3, 0.24, 4.6), ROOF, "concrete")
		var slab := mesh_box(house, Vector3(0, h - 0.42, 2.2), Vector3(8.3, 0.24, 4.6), ROOF, "concrete")
		slab.rotation.x = 0.18
		for b in range(3):
			var beam := mesh_box(house, Vector3(-2.5 + b * 2.4, h - 0.7, 1.4), Vector3(0.16, 0.16, 3.6), Color("#3a2d24"), "wood")
			beam.rotation = Vector3(0.35 + b * 0.1, rng.randf_range(-0.2, 0.2), 0)
		for r in range(4):
			mesh_box(house, Vector3(rng.randf_range(-2.5, 2.5), 0.2, rng.randf_range(0.0, 2.5)), Vector3(0.7, 0.4, 0.6), CONCRETE.darkened(0.4), "concrete").rotation.y = rng.randf()
	else:
		_solid(house, Vector3(0, h + 0.05, 0), Vector3(8.3, 0.24, 9.0), ROOF, "concrete")
	_sign(house, Vector3(0, 2.85, 4.42), 0, title, STEEL, 3.0)
	var crate_at := Vector3(rng.randf_range(-2.0, 2.0), 0.4, rng.randf_range(-3.2, -2.2))
	_solid(house, crate_at, Vector3(1.0, 0.8, 0.9), Color("#4f3c2b"), "wood")
	_crate_dress(house, crate_at, Vector3(1.0, 0.8, 0.9))
	_building_dress(house, house.transform, 8.0, 8.4, h, color, rng, 3.0, style == 2)
	if style == 2:
		_rebar(house, Vector3(-2.2, 1.7, 4.2), 5, rng)
	elif style == 1:
		# Collapsed corner: stepped rubble and bent rebar.
		for k in range(4):
			mesh_box(house, Vector3(3.2 - k * 0.35, 0.25 + k * 0.4, 3.6 - k * 0.2), Vector3(0.9 - k * 0.15, 0.5, 0.8), color.darkened(0.2 + k * 0.05), "wall").rotation = Vector3(0.2 * k, 0.3, 0.1)
		_rebar(house, Vector3(3.0, h - 0.5, 3.8), 6, rng)
	match style:
		0:
			mesh_box(house, Vector3(0, 2.25, 4.9), Vector3(3.6, 0.14, 1.2), color.darkened(0.2), "concrete")
		4:
			for lx in [-0.6, 0.6]:
				mesh_cyl(house, Vector3(lx, h + 1.5, -1.2), 0.06, 0.08, 2.8, STEEL)
			mesh_box(house, Vector3(0, h + 2.8, -1.2), Vector3(1.6, 0.14, 1.6), STEEL)
			mesh_sphere(house, Vector3(0, h + 3.25, -1.2), 0.14, RED).material_override = _glow(RED, 1.5)
	var xf := Transform3D(Basis(Vector3.UP, yaw), pos)
	# Varied hiding spots: dark back corners, beside the door, against a side wall, under a fallen slab.
	var locals := [[Vector3(-3.15, 0.03, -3.5), 0.0], [Vector3(3.15, 0.03, -3.5), 0.0], [Vector3(2.0, 0.03, 3.45), PI],
		[Vector3(-2.0, 0.03, 3.45), PI], [Vector3(-3.15, 0.03, 0.3), PI / 2.0], [Vector3(3.15, 0.03, 0.9), -PI / 2.0]]
	if style == 1:
		locals.append([Vector3(0.4, 0.03, 1.8), 0.0])
	var spots: Array[Dictionary] = []
	for l in locals:
		spots.append({"pos": xf * (l[0] as Vector3), "yaw": yaw + float(l[1])})
	return spots


func _checkpoint(chunk: Node3D, zp: float, rng: RandomNumberGenerator, cover: Array[Dictionary], stations: Array[Dictionary], lurkers: Array[Dictionary], bags: Array[Transform3D]) -> int:
	var yaw := road_yaw(zp)
	for side in [-1.0, 1.0]:
		var booth := _solid_yaw(chunk, road_point(zp, side * 6.7, 1.25), Vector3(2.0, 2.5, 2.2), yaw, Color("#4d5650"), "concrete")
		mesh_box(booth, Vector3(0, 1.32, 0), Vector3(2.4, 0.14, 2.6), STEEL)
		var glass := mesh_box(booth, Vector3(-side * 1.01, 0.35, 0), Vector3(0.04, 0.6, 1.6), Color("#121a1c"))
		if side < 0:
			glass.material_override = _glow(Color("#6fb8b0"), 0.6)
		_flat(mesh_box(booth, Vector3(0, -1.0, 1.11), Vector3(2.0, 0.24, 0.02), AMBER))
		var jz: float = zp + (1.6 if side < 0 else -1.6)
		_jersey(chunk, road_point(jz, side * 2.6), yaw)
		cover.append({"pos": road_point(jz, side * 2.6), "kind": "jersey"})
		_sandbag_wall(chunk, road_point(zp - side * 3.4, side * 5.4), yaw + PI / 2.0, bags)
		cover.append({"pos": road_point(zp - side * 3.4, side * 5.4), "kind": "sandbags"})
	var post := road_point(zp, 4.4)
	mesh_box(chunk, post + Vector3(0, 0.55, 0), Vector3(0.25, 1.1, 0.25), STEEL)
	var arm := Node3D.new()
	arm.position = post + Vector3(0, 1.05, 0)
	arm.rotation.y = yaw
	chunk.add_child(arm)
	var lift := Node3D.new()
	lift.rotation.z = -1.05
	arm.add_child(lift)
	for i in range(5):
		mesh_box(lift, Vector3(-0.4 - i * 0.8, 0, 0), Vector3(0.8, 0.1, 0.1), RED if i % 2 == 0 else IVORY)
	var fl_base := road_point(zp - 3.5, -7.9)
	mesh_cyl(chunk, fl_base + Vector3(0, 2.4, 0), 0.07, 0.1, 4.8, STEEL)
	var ldata := _lamp(chunk, road_point(zp - 3.5, -7.5, 4.7), Color("#dfe8ff"), 1.3)
	(ldata[0] as OmniLight3D).omni_range = 12.0
	flickers.append({"light": ldata[0], "mat": ldata[1], "e": 1.3, "m": 1.0, "seed": rng.randf() * 40.0, "kind": "broken", "chunk": cur_chunk})
	_ammo_locker(chunk, road_point(zp + 3.4, -5.6), yaw + PI / 2.0)
	stations.append({"pos": road_point(zp + 3.4, -4.7), "kind": "ammo", "label": _world_hint(chunk, road_point(zp + 3.4, -5.2, 2.25), "CELL LOCKER", AMBER)})
	_upgrade_bench(chunk, road_point(zp + 3.4, 5.5), yaw - PI / 2.0)
	stations.append({"pos": road_point(zp + 3.4, 4.6), "kind": "upgrade", "label": _world_hint(chunk, road_point(zp + 3.4, 5.1, 1.95), "UPGRADE BENCH", AMBER)})
	_world_hint(chunk, road_point(zp + 6.0, 0.0, 2.8), "ARMY CHECKPOINT\nSPEND SCORE HERE", IVORY)
	if rng.randf() < 0.4:
		lurkers.append({"pos": road_point(zp - 2.0, -9.6, 0.03), "yaw": yaw + PI / 2.0, "kind": "walker"})
	elif rng.randf() < 0.3:
		lurkers.append({"pos": road_point(zp + 1.5, 9.6, 0.03), "yaw": yaw - PI / 2.0, "kind": "stalker"})
	return 1


func _burning_car(chunk: Node3D, zp: float, side: float, rng: RandomNumberGenerator, cover: Array[Dictionary]) -> int:
	var u := side * rng.randf_range(2.8, 3.3)
	var yaw := road_yaw(zp) + rng.randf_range(-0.4, 0.4)
	var at := road_point(zp, u)
	var car := _wrecked_car(chunk, at, yaw, Color("#1f1c1a"), false)
	car.rotation.z = rng.randf_range(-0.06, 0.06)
	_collider(chunk, at + Vector3(0, 0.65, 0), Vector3(1.75, 1.3, 3.6), yaw)
	var scorch := _flat(mesh_cyl(chunk, at + Vector3(0, 0.014, 0), 2.6, 2.6, 0.004, Color("#0b0a09"), "", 14))
	scorch.scale = Vector3(1.0, 1.0, 1.4)
	_fire(chunk, at + Vector3(0, 1.05, 0), 1.0, 2.2)
	cover.append({"pos": at, "kind": "burning_car"})
	return 1


func _ambulance(chunk: Node3D, zp: float, side: float, rng: RandomNumberGenerator, cover: Array[Dictionary], lurkers: Array[Dictionary]) -> int:
	var u := side * rng.randf_range(5.0, 5.6)
	var yaw := road_yaw(zp) + side * rng.randf_range(0.45, 0.65)
	var at := road_point(zp, u)
	var van := Node3D.new()
	van.position = at
	van.rotation = Vector3(0, yaw, side * 0.06)
	chunk.add_child(van)
	_collider(chunk, at + Vector3(0, 1.15, 0), Vector3(2.1, 2.3, 5.2), yaw)
	var white := Color("#c9c6bb")
	mesh_box(van, Vector3(0, 1.35, -0.5), Vector3(2.1, 2.1, 3.6), white, "concrete")
	mesh_box(van, Vector3(0, 1.0, 1.85), Vector3(2.0, 1.4, 1.3), white.darkened(0.06), "concrete")
	mesh_box(van, Vector3(0, 1.45, 2.51), Vector3(1.8, 0.55, 0.04), Color("#151d20"))
	mesh_box(van, Vector3(0, 1.0, -0.5), Vector3(2.12, 0.22, 3.62), Color("#a3241c"))
	for sx in [-1.07, 1.07]:
		mesh_box(van, Vector3(sx, 1.75, -0.6), Vector3(0.02, 0.5, 0.16), Color("#a3241c"))
		mesh_box(van, Vector3(sx, 1.75, -0.6), Vector3(0.02, 0.16, 0.5), Color("#a3241c"))
		for wz in [-1.6, 1.7]:
			mesh_cyl(van, Vector3(sx * 0.9, 0.34, wz), 0.34, 0.34, 0.24, Color("#1b1f22")).rotation.z = PI / 2.0
	var red_mat := _emissive(Color("#ff3b30"), 2.6)
	var blue_mat := _emissive(Color("#3f6bff"), 2.6)
	mesh_box(van, Vector3(-0.45, 2.47, 1.0), Vector3(0.7, 0.14, 0.24), Color("#ff3b30")).material_override = red_mat
	mesh_box(van, Vector3(0.45, 2.47, 1.0), Vector3(0.7, 0.14, 0.24), Color("#3f6bff")).material_override = blue_mat
	for dx in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(dx, 1.3, -2.3)
		hinge.rotation.y = dx * 1.9
		van.add_child(hinge)
		mesh_box(hinge, Vector3(-dx * 0.5, 0, 0), Vector3(1.0, 1.9, 0.05), white, "concrete")
	mesh_box(van, Vector3(0.3, 0.6, -3.9), Vector3(0.6, 0.1, 1.9), Color("#8c8f8a"))
	mesh_cap(van, Vector3(0.3, 0.78, -3.9), 0.2, 1.7, Color("#16191a")).rotation.x = PI / 2.0
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.8, 1.0)
	light.light_color = Color("#ff3b30")
	light.light_energy = 1.4
	light.omni_range = 9.0
	light.shadow_enabled = false
	van.add_child(light)
	flickers.append({"light": light, "mat": red_mat, "mat_b": blue_mat, "e": 1.4, "m": 2.6, "seed": rng.randf(), "kind": "strobe", "chunk": cur_chunk})
	if rng.randf() < 0.4:
		lurkers.append({"pos": road_point(zp - 3.2, side * 8.2, 0.03), "yaw": yaw + PI, "kind": "walker"})
	cover.append({"pos": at, "kind": "ambulance"})
	return 1


func _camp(chunk: Node3D, zp: float, side: float, rng: RandomNumberGenerator, cover: Array[Dictionary], lurkers: Array[Dictionary], bags: Array[Transform3D]) -> int:
	var yaw := road_yaw(zp)
	var center := road_point(zp, side * 11.5)
	_fire(chunk, center + Vector3(0, 0.15, 0), 0.6, 1.5)
	for i in range(7):
		var a := i * TAU / 7.0
		mesh_sphere(chunk, center + Vector3(cos(a) * 0.55, 0.06, sin(a) * 0.55), 0.13, Color("#3d3d38"))
	var tent_mesh: PrismMesh = _meshes.get("tent")
	if tent_mesh == null:
		tent_mesh = PrismMesh.new()
		tent_mesh.size = Vector3(2.2, 1.5, 2.6)
		_meshes["tent"] = tent_mesh
	var canvas := [Color("#4d5238"), Color("#7a4a2a"), Color("#33465a"), Color("#5a5a4a")]
	var start := rng.randf() * TAU
	for i in range(3):
		var ang := start + i * 2.1
		var tpos := center + Vector3(cos(ang), 0, sin(ang)) * 3.3
		var tyaw := atan2(-cos(ang), -sin(ang))
		var tent := MeshInstance3D.new()
		tent.mesh = tent_mesh
		tent.material_override = _paint(canvas[rng.randi() % canvas.size()], "wall")
		tent.position = tpos + Vector3(0, 0.75, 0)
		tent.rotation = Vector3(0, tyaw, rng.randf_range(-0.08, 0.08))
		chunk.add_child(tent)
		_collider(chunk, tpos + Vector3(0, 0.6, 0), Vector3(1.9, 1.2, 2.4), tyaw)
		var flap := mesh_box(chunk, tpos + Vector3(sin(tyaw) * 1.3, 0.5, cos(tyaw) * 1.3), Vector3(0.9, 1.0, 0.02), Color("#0a0b0a"))
		flap.rotation.y = tyaw
	for i in range(2):
		var a := start + 1.05 + i * 2.1
		var bag := mesh_cap(chunk, center + Vector3(cos(a) * 1.6, 0.1, sin(a) * 1.6), 0.18, 1.6, Color("#5a3a2a") if i == 0 else Color("#2f4a52"))
		bag.rotation = Vector3(PI / 2.0, 0, a)
	_solid(chunk, center + Vector3(0, 0.4, 0) + Basis(Vector3.UP, yaw) * Vector3(side * 2.2, 0, 2.4), Vector3(0.9, 0.8, 0.9), Color("#5d4a33"), "wood")
	_sandbag_wall(chunk, road_point(zp + 1.2, side * 7.4), yaw + PI / 2.0, bags)
	cover.append({"pos": road_point(zp + 1.2, side * 7.4), "kind": "sandbags"})
	if rng.randf() < 0.5:
		lurkers.append({"pos": center + Vector3(1.4, 0.03, 0.4), "yaw": rng.randf() * TAU, "kind": "crawler" if rng.randf() < 0.5 else "walker"})
	return 1


func _safehouse(chunk: Node3D, zp: float, side: float, rng: RandomNumberGenerator, stations: Array[Dictionary], pickups: Array[Dictionary], map_feats: Array[Dictionary]) -> int:
	# Dawn safe house: a lit shelter with a cell locker, an upgrade bench and one med kit.
	var at := road_point(zp, side * 12.6)
	var yaw := road_yaw(zp) + (PI / 2.0 if side < 0 else -PI / 2.0)
	_endless_building(chunk, at, yaw, "SAFE HOUSE", Color("#4e6355"), 0, rng)
	var ldata := _lamp(chunk, road_point(zp, side * 8.6, 3.2), GREEN, 1.1)
	(ldata[0] as OmniLight3D).omni_range = 10.0
	_world_hint(chunk, road_point(zp, side * 7.2, 2.7), "SAFE HOUSE\nRESTOCK HERE", GREEN)
	var face := road_yaw(zp) + (PI / 2.0 if side < 0 else -PI / 2.0)
	_ammo_locker(chunk, road_point(zp + 2.2, side * 6.6), face)
	stations.append({"pos": road_point(zp + 2.2, side * 5.7), "kind": "ammo", "safe": true,
		"label": _world_hint(chunk, road_point(zp + 2.2, side * 6.2, 2.25), "CELL LOCKER", AMBER)})
	_upgrade_bench(chunk, road_point(zp - 2.2, side * 6.6), face)
	stations.append({"pos": road_point(zp - 2.2, side * 5.7), "kind": "upgrade", "safe": true,
		"label": _world_hint(chunk, road_point(zp - 2.2, side * 6.2, 1.95), "UPGRADE BENCH", AMBER)})
	pickups.append({"pos": road_point(zp, side * 5.2), "kind": "medkit"})
	map_feats.append({"k": "rect", "c": "safehouse", "p": Vector2(at.x, at.z), "s": Vector2(8.0, 8.4), "yaw": yaw})
	return 1


func _bus(chunk: Node3D, zp: float, side: float, rng: RandomNumberGenerator, cover: Array[Dictionary], lurkers: Array[Dictionary]) -> void:
	var u := side * rng.randf_range(5.4, 6.0)
	var yaw := road_yaw(zp) + side * rng.randf_range(0.25, 0.4)
	var at := road_point(zp, u)
	var bus := Node3D.new()
	bus.position = at
	bus.rotation = Vector3(0, yaw, side * 0.04)
	chunk.add_child(bus)
	_collider(chunk, at + Vector3(0, 1.4, 0), Vector3(2.5, 2.8, 10.0), yaw)
	var paint: Color = Color("#7d6f38") if rng.randf() < 0.5 else Color("#3f5b5e")
	mesh_box(bus, Vector3(0, 1.55, 0), Vector3(2.5, 2.3, 10.0), paint, "concrete")
	mesh_box(bus, Vector3(0, 0.45, 0), Vector3(2.4, 0.3, 9.6), Color("#1a1d1e"))
	for sx in [-1.26, 1.26]:
		mesh_box(bus, Vector3(sx, 1.95, 0.3), Vector3(0.03, 0.8, 8.4), Color("#0e1416"))
		for wz in [-3.6, 0.0, 3.4]:
			mesh_cyl(bus, Vector3(sx * 0.85, 0.42, wz), 0.42, 0.42, 0.28, Color("#161a1c")).rotation.z = PI / 2.0
	mesh_box(bus, Vector3(0, 1.9, 5.01), Vector3(2.2, 1.1, 0.03), Color("#0e1416"))
	var dest := Label3D.new()
	dest.text = "NOT IN SERVICE"
	dest.font_size = 40
	dest.pixel_size = 0.004
	dest.modulate = Color("#ff9a3a")
	dest.position = Vector3(0, 2.6, 5.03)
	bus.add_child(dest)
	if rng.randf() < 0.4:
		lurkers.append({"pos": road_point(zp + 4.0, side * 9.4, 0.03), "yaw": yaw + PI, "kind": "walker"})
	cover.append({"pos": at, "kind": "bus"})


func _wrecked_car(root: Node3D, at: Vector3, yaw: float, color: Color, hazard: bool) -> Node3D:
	# Rounded body: a chamfered lower shell, a curved hood and roof, wheel arches, glass, bumpers and lights.
	var car := Node3D.new()
	car.position = at
	car.rotation.y = yaw
	root.add_child(car)
	mesh_box(car, Vector3(0, 0.46, 0), Vector3(1.65, 0.42, 3.5), color, "concrete")
	mesh_box(car, Vector3(0, 0.46, 0), Vector3(1.55, 0.5, 3.6), color, "concrete")
	var hood := mesh_sphere(car, Vector3(0, 0.66, 1.15), 0.5, color, "concrete")
	hood.scale = Vector3(1.55, 0.32, 1.95)
	var trunk := mesh_sphere(car, Vector3(0, 0.66, -1.35), 0.5, color, "concrete")
	trunk.scale = Vector3(1.55, 0.28, 1.4)
	var roof := mesh_cap(car, Vector3(0, 1.02, -0.15), 0.42, 1.9, color.darkened(0.15), "concrete")
	roof.rotation.x = PI / 2.0
	roof.scale = Vector3(1.72, 1.0, 0.72)
	var glass_m := _special_mat("glass")
	var front := mesh_box(car, Vector3(0, 0.98, 0.62), Vector3(1.32, 0.04, 0.6), Color("#0e1416"))
	front.rotation.x = -0.95
	front.material_override = glass_m
	var back := mesh_box(car, Vector3(0, 0.98, -0.95), Vector3(1.32, 0.04, 0.5), Color("#0e1416"))
	back.rotation.x = 0.95
	back.material_override = glass_m
	for sx in [-1.0, 1.0]:
		mesh_box(car, Vector3(sx * 0.74, 1.0, -0.15), Vector3(0.02, 0.32, 1.35), Color("#0e1416")).material_override = glass_m
		for wz in [-1.1, 1.1]:
			var arch := mesh_cyl(car, Vector3(sx * 0.8, 0.42, wz), 0.38, 0.38, 0.06, color.darkened(0.45), "", 14)
			arch.rotation.z = PI / 2.0
			arch.scale = Vector3(1, 1, 1)
			var wheel := mesh_cyl(car, Vector3(sx * 0.8, 0.3, wz), 0.3, 0.3, 0.24, Color("#1b1f22"), "", 16)
			wheel.rotation.z = PI / 2.0
			mesh_cyl(car, Vector3(sx * 0.93, 0.3, wz), 0.14, 0.14, 0.02, Color("#6d7377"), "", 12).rotation.z = PI / 2.0
	for bz in [1.82, -1.82]:
		mesh_box(car, Vector3(0, 0.34, bz), Vector3(1.62, 0.14, 0.12), Color("#2a2e30"))
	for sx in [-0.55, 0.55]:
		mesh_box(car, Vector3(sx, 0.55, 1.8), Vector3(0.3, 0.1, 0.04), Color("#c9c6bb")).material_override = _glow(Color("#d8d2c0"), 0.25)
		mesh_box(car, Vector3(sx, 0.58, -1.8), Vector3(0.3, 0.1, 0.04), Color("#7a1f18")).material_override = _glow(Color("#8a2a20"), 0.3)
	shadow_blob(car, Vector3(0, 0.018, 0), 2.4, 4.4)
	if hazard:
		var mat := _emissive(AMBER, 1.4)
		var blinker := mesh_sphere(car, Vector3(-0.72, 0.56, 1.8), 0.08, AMBER)
		blinker.material_override = mat
		var light := OmniLight3D.new()
		light.position = Vector3(-0.72, 0.65, 2.0)
		light.light_color = AMBER
		light.light_energy = 0.8
		light.omni_range = 4.5
		light.shadow_enabled = false
		car.add_child(light)
		hazard_lights.append(light)
		hazard_mats.append(mat)
	return car


func _dead_tree(root: Node3D, at: Vector3, s: float) -> void:
	# Tapered trunk, primary and secondary branches, and a few clusters of dead leaves.
	var tree := Node3D.new()
	tree.position = at
	tree.scale = Vector3.ONE * s
	root.add_child(tree)
	var bark := Color("#3a322c")
	var trunk := mesh_cyl(tree, Vector3(0, 1.35, 0), 0.12, 0.27, 2.7, bark, "wood", 9)
	trunk.rotation.z = 0.08
	mesh_cyl(tree, Vector3(0, 0.12, 0), 0.27, 0.38, 0.24, bark.darkened(0.1), "wood", 9)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 37.0 + at.z * 11.0)
	var tips: Array[Vector3] = []
	for k in range(5):
		var ang := k * TAU / 5.0 + rng.randf_range(-0.4, 0.4)
		var start := Vector3(0, 1.9 + k * 0.18, 0)
		var dir := Vector3(cos(ang), rng.randf_range(0.6, 1.1), sin(ang)).normalized()
		var end := start + dir * rng.randf_range(0.9, 1.4)
		_rod(tree, start, end, 0.06 - k * 0.006, bark).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var dir2 := (dir + Vector3(rng.randf_range(-0.6, 0.6), 0.3, rng.randf_range(-0.6, 0.6))).normalized()
		var tip := end + dir2 * rng.randf_range(0.4, 0.7)
		_rod(tree, end, tip, 0.025, bark).visibility_range_end = 45.0
		tips.append(tip)
	if detail > 0:
		for i in range(2):
			var leaf := mesh_sphere(tree, tips[rng.randi() % tips.size()], 0.28, Color("#4a3b26"))
			leaf.scale = Vector3(1.3, 0.55, 1.0)
			leaf.visibility_range_end = 45.0
	shadow_blob(tree, Vector3(0, 0.02, 0), 2.2, 2.2)


func _window(parent: Node3D, at: Vector3, boarded := false) -> void:
	mesh_box(parent, at, Vector3(1.4, 0.98, 0.09), STEEL)
	mesh_box(parent, at + Vector3(0, 0, 0.05), Vector3(1.20, 0.79, 0.04), Color("#41585f"))
	mesh_box(parent, at + Vector3(0, 0, 0.08), Vector3(0.08, 0.79, 0.04), STEEL)
	# Sill and lintel break the wall face.
	mesh_box(parent, at + Vector3(0, -0.56, 0.1), Vector3(1.62, 0.08, 0.22), CONCRETE.lightened(0.1), "concrete")
	mesh_box(parent, at + Vector3(0, 0.55, 0.06), Vector3(1.56, 0.12, 0.12), CONCRETE.darkened(0.1), "concrete")
	if boarded:
		for i in [-0.22, 0.2]:
			var plank := mesh_box(parent, at + Vector3(0, i, 0.12), Vector3(1.48, 0.17, 0.05), Color("#8c6842"), "wood")
			plank.rotation.z = 0.09 if i > 0 else -0.07


func _window_lit(parent: Node3D, at: Vector3, boarded: bool, lit: bool) -> void:
	mesh_box(parent, at, Vector3(1.4, 0.98, 0.09), STEEL)
	var glass := mesh_box(parent, at + Vector3(0, 0, 0.05), Vector3(1.20, 0.79, 0.04), Color("#1a2427"))
	if lit:
		glass.material_override = _glow(Color("#ffb05c") if at.y < 3.0 else Color("#e8c48a"), 1.1)
	mesh_box(parent, at + Vector3(0, 0, 0.08), Vector3(0.08, 0.79, 0.04), STEEL)
	mesh_box(parent, at + Vector3(0, -0.56, 0.1), Vector3(1.62, 0.08, 0.22), CONCRETE.lightened(0.05), "concrete")
	mesh_box(parent, at + Vector3(0, 0.55, 0.06), Vector3(1.56, 0.12, 0.12), CONCRETE.darkened(0.15), "concrete")
	if boarded:
		for i in [-0.22, 0.2]:
			var plank := mesh_box(parent, at + Vector3(0, i, 0.12), Vector3(1.48, 0.17, 0.05), Color("#6c5034"), "wood")
			plank.rotation.z = 0.09 if i > 0 else -0.07


static func supply_case(parent: Node3D, size: Vector3, color: Color, accent: Material) -> void:
	# A beveled hard case with a handle, two latches and corner caps instead of a plain box.
	var b := 0.03
	mesh_box(parent, Vector3(0, size.y * 0.5, 0), Vector3(size.x, size.y - b * 2.0, size.z), color, "concrete")
	mesh_box(parent, Vector3(0, size.y * 0.5, 0), Vector3(size.x - b * 2.0, size.y, size.z - b * 2.0), color, "concrete")
	mesh_box(parent, Vector3(0, size.y * 0.62, 0), Vector3(size.x + 0.01, 0.015, size.z + 0.01), color.darkened(0.4))
	var dark := Color("#23282b")
	for sx in [-1.0, 1.0]:
		mesh_box(parent, Vector3(sx * size.x * 0.32, size.y * 0.62, size.z * 0.5 + 0.012), Vector3(0.06, 0.08, 0.025), Color("#8a8f92"))
		mesh_box(parent, Vector3(sx * size.x * 0.18, size.y + 0.035, 0), Vector3(0.025, 0.07, 0.04), dark)
		for sz in [-1.0, 1.0]:
			mesh_box(parent, Vector3(sx * (size.x * 0.5 - 0.02), 0.03, sz * (size.z * 0.5 - 0.02)), Vector3(0.07, 0.06, 0.07), dark)
	mesh_box(parent, Vector3(0, size.y + 0.07, 0), Vector3(size.x * 0.4, 0.025, 0.045), dark)
	mesh_box(parent, Vector3(0, size.y * 0.35, size.z * 0.5 + 0.006), Vector3(size.x * 0.6, 0.04, 0.012), color).material_override = accent
	shadow_blob(parent, Vector3(0, 0.015, 0), size.x * 1.6, size.z * 1.8)


func _crate_dress(parent: Node3D, center: Vector3, size: Vector3) -> void:
	# Plank seams and corner brackets on a wooden crate.
	var dark := Color("#3e2f20")
	for k in [-0.25, 0.25]:
		mesh_box(parent, center + Vector3(0, size.y * k, size.z * 0.5 + 0.005), Vector3(size.x - 0.04, 0.025, 0.01), dark)
		mesh_box(parent, center + Vector3(size.x * 0.5 + 0.005, size.y * k, 0), Vector3(0.01, 0.025, size.z - 0.04), dark)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			mesh_box(parent, center + Vector3(sx * (size.x * 0.5 - 0.02), 0, sz * (size.z * 0.5 - 0.02)), Vector3(0.06, size.y + 0.01, 0.06), Color("#4a4f52"))


func _curved_arm(parent: Node3D, top: Vector3, head: Vector3) -> void:
	# A lamp arm that curves out from the pole in three segments.
	var mid1 := top.lerp(head, 0.33) + Vector3.UP * 0.32
	var mid2 := top.lerp(head, 0.7) + Vector3.UP * 0.26
	_rod(parent, top, mid1, 0.045, STEEL)
	_rod(parent, mid1, mid2, 0.04, STEEL)
	_rod(parent, mid2, head + Vector3.UP * 0.12, 0.035, STEEL)


# ---------------------------------------------------------------- De-blocking helpers

# Detail level from the graphics quality: 0 skips tufts, gravel and the extra trim.
var detail := 2
var trim_xf: Array[Transform3D] = []
var trim_col: Array[Color] = []
var tuft_xf: Array[Transform3D] = []
var gravel_xf: Array[Transform3D] = []
var gravel_col: Array[Color] = []
var wire_xf: Array[Transform3D] = []
var post_xf: Array[Transform3D] = []


static func shadow_blob(parent: Node3D, at: Vector3, sx: float, sz: float) -> MeshInstance3D:
	# Soft contact shadow: a dark radial decal that grounds props and robots.
	var mesh: QuadMesh = _meshes.get("blob")
	if mesh == null:
		mesh = QuadMesh.new()
		mesh.size = Vector2.ONE
		mesh.orientation = PlaneMesh.FACE_Y
		_meshes["blob"] = mesh
	var m: StandardMaterial3D = _special.get("blob")
	if m == null:
		m = StandardMaterial3D.new()
		m.albedo_color = Color(0, 0, 0, 0.55)
		m.albedo_texture = _soft_dot()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.disable_receive_shadows = true
		_special["blob"] = m
	var b := MeshInstance3D.new()
	b.mesh = mesh
	b.material_override = m
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.position = at
	b.scale = Vector3(sx, 1, sz)
	b.visibility_range_end = 30.0
	parent.add_child(b)
	return b


func _trim_box(xf: Transform3D, center: Vector3, size: Vector3, color: Color) -> void:
	# Collect a trim piece for the batched MultiMesh of this root.
	trim_xf.append(xf * Transform3D(Basis.from_scale(size), center))
	trim_col.append(color * randf_range(0.92, 1.06))


func _flush_details(root: Node3D) -> void:
	# One draw call each for trim, tufts, gravel, razor wire and fence posts of this root.
	var unit: BoxMesh = _meshes.get("box:%s" % Vector3.ONE)
	if unit == null:
		unit = BoxMesh.new()
		_meshes["box:%s" % Vector3.ONE] = unit
	if not trim_xf.is_empty():
		_multi(root, unit, trim_xf, trim_col, _trim_mat(), true)
	if not tuft_xf.is_empty() and detail > 0:
		var empty: Array[Color] = []
		_multi(root, _tuft_mesh(), tuft_xf, empty, _tuft_mat())
	if not gravel_xf.is_empty() and detail > 0:
		_multi(root, unit, gravel_xf, gravel_col, _special_mat("debris"))
	if not wire_xf.is_empty():
		var torus: TorusMesh = _meshes.get("razor")
		if torus == null:
			torus = TorusMesh.new()
			torus.inner_radius = 0.17
			torus.outer_radius = 0.2
			torus.rings = 10
			torus.ring_segments = 4
			_meshes["razor"] = torus
		var empty2: Array[Color] = []
		_multi(root, torus, wire_xf, empty2, _special_mat("razor"))
	if not post_xf.is_empty():
		var post: CylinderMesh = _meshes.get("post")
		if post == null:
			post = CylinderMesh.new()
			post.top_radius = 0.035
			post.bottom_radius = 0.04
			post.height = 1.0
			post.radial_segments = 8
			post.rings = 1
			_meshes["post"] = post
		var empty3: Array[Color] = []
		_multi(root, post, post_xf, empty3, _paint(Color("#6d757a")), true)
	trim_xf = []
	trim_col = []
	tuft_xf = []
	gravel_xf = []
	gravel_col = []
	wire_xf = []
	post_xf = []


static func _trim_mat() -> StandardMaterial3D:
	if _special.has("trim"):
		return _special["trim"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.85
	m.albedo_texture = _noise_tex("concrete")
	m.normal_enabled = true
	m.normal_texture = _normals["concrete"]
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.8
	_special["trim"] = m
	return m


static func _tuft_mesh() -> ArrayMesh:
	# Two crossed quads: a cheap weed tuft.
	if _meshes.has("tuft"):
		return _meshes["tuft"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in [0.0, PI / 2.0]:
		var d := Vector3(cos(a), 0, sin(a)) * 0.22
		var quad := [[-d, Vector2(0, 1)], [d, Vector2(1, 1)], [d + Vector3.UP * 0.32, Vector2(1, 0)], [-d + Vector3.UP * 0.32, Vector2(0, 0)]]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(quad[idx][1])
			st.add_vertex(quad[idx][0])
	var mesh := st.commit()
	_meshes["tuft"] = mesh
	return mesh


static func _tuft_mat() -> StandardMaterial3D:
	if _special.has("tuft"):
		return _special["tuft"]
	var img := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for blade in range(9):
		var x0 := rng.randi_range(3, 28)
		var lean := rng.randf_range(-0.35, 0.35)
		var hgt := rng.randi_range(14, 31)
		for y in range(hgt):
			var x := int(x0 + lean * y)
			if x >= 0 and x < 32:
				var shade := 0.55 + 0.45 * float(y) / hgt
				img.set_pixel(x, 31 - y, Color(0.42 * shade, 0.44 * shade, 0.27 * shade, 1.0))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	_special["tuft"] = m
	return m


static func _chainlink_mat() -> StandardMaterial3D:
	if _special.has("chainlink"):
		return _special["chainlink"]
	var img := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in range(32):
		for w in range(2):
			img.set_pixel((i + w) % 32, i, Color(1, 1, 1, 1))
			img.set_pixel((31 - i + w) % 32, i, Color(1, 1, 1, 1))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = Color("#9aa2a6")
	m.metallic = 0.6
	m.roughness = 0.45
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 3.2
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_special["chainlink"] = m
	return m


func _fence_span(root: Node3D, a: Vector3, b: Vector3, h: float) -> void:
	# Chain-link fence: posts, top rail with sag, a mesh panel, a tapered concrete footing and razor wire.
	var d := b - a
	var length := d.length()
	if length < 0.5:
		return
	var yaw := atan2(d.x, d.z)
	var bas := Basis(Vector3.UP, yaw)
	var posts := maxi(1, int(length / 3.0))
	for k in range(posts + 1):
		var p := a + d * (float(k) / posts)
		post_xf.append(Transform3D(Basis.from_scale(Vector3(1, h + 0.25, 1)), p + Vector3.UP * (h + 0.25) * 0.5))
	var panel := MeshInstance3D.new()
	var q: QuadMesh = _meshes.get("fence_quad")
	if q == null:
		q = QuadMesh.new()
		q.size = Vector2.ONE
		_meshes["fence_quad"] = q
	panel.mesh = q
	panel.material_override = _chainlink_mat()
	panel.transform = Transform3D(bas * Basis(Vector3.UP, PI / 2.0) * Basis.from_scale(Vector3(length, h - 0.3, 1)), (a + b) * 0.5 + Vector3.UP * (0.3 + (h - 0.3) * 0.5))
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.visibility_range_end = 60.0
	root.add_child(panel)
	_wire(root, a + Vector3.UP * h, b + Vector3.UP * h, 0.08)
	# Tapered footing: a wide base and a narrower top.
	_trim_box(Transform3D(bas, (a + b) * 0.5), Vector3(0, 0.1, 0), Vector3(0.42, 0.2, length), Color("#6b706a"))
	_trim_box(Transform3D(bas, (a + b) * 0.5), Vector3(0, 0.26, 0), Vector3(0.26, 0.14, length), Color("#757a73"))
	if detail > 0:
		var coils := int(length / 0.34)
		for k in range(coils):
			var p := a + d * ((k + 0.5) / coils) + Vector3.UP * (h + 0.22)
			wire_xf.append(Transform3D(bas * Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.UP, k * 0.7), p))


func _yard_mesh(root: Node3D, x0: float, x1: float, z0: float, z1: float, avoid: Array[Rect2], seed_v: int, cells := 24) -> void:
	# Slightly uneven yard: a low-poly grid with vertex noise. It sinks under houses, pads and the ditch.
	var noise := FastNoiseLite.new()
	noise.seed = seed_v
	noise.frequency = 0.18
	var nx := cells
	var nz := maxi(4, int(cells * absf(z1 - z0) / maxf(1.0, absf(x1 - x0))))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hgt := func(x: float, z: float) -> float:
		for r in avoid:
			if r.grow(0.6).has_point(Vector2(x, z)):
				return -0.08
		var e := minf(minf(absf(x - x0), absf(x - x1)), minf(absf(z - z0), absf(z - z1)))
		return (0.05 + noise.get_noise_2d(x, z) * 0.09) * clampf(e / 1.5, 0.0, 1.0) - 0.01
	for i in range(nx):
		for j in range(nz):
			var xa := lerpf(x0, x1, float(i) / nx)
			var xb := lerpf(x0, x1, float(i + 1) / nx)
			var za := lerpf(z0, z1, float(j) / nz)
			var zb := lerpf(z0, z1, float(j + 1) / nz)
			var p00 := Vector3(xa, hgt.call(xa, za), za)
			var p10 := Vector3(xb, hgt.call(xb, za), za)
			var p01 := Vector3(xa, hgt.call(xa, zb), zb)
			var p11 := Vector3(xb, hgt.call(xb, zb), zb)
			for p in [p00, p10, p11, p00, p11, p01]:
				st.set_uv(Vector2(p.x, p.z) * 0.38)
				st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _paint(Color("#3f4c48"), "ground")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


func _scatter_edges(xf_root: Transform3D, x_from: float, x_to: float, z0: float, z1: float, count: int, rng: RandomNumberGenerator) -> void:
	# Weed tufts and gravel along an edge strip.
	if detail <= 0:
		return
	for i in range(count):
		var p := xf_root * Vector3(rng.randf_range(x_from, x_to), 0.0, rng.randf_range(z0, z1))
		tuft_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.6, 1.4)), p))
	for i in range(count * 2):
		var p := xf_root * Vector3(rng.randf_range(x_from, x_to), 0.0, rng.randf_range(z0, z1))
		var s := rng.randf_range(0.02, 0.06)
		gravel_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s, s * 0.6, s * 1.2)), p + Vector3.UP * s * 0.3))
		gravel_col.append(Color("#6b6556") * rng.randf_range(0.7, 1.2))


func _building_dress(parent: Node3D, xf: Transform3D, w: float, d: float, h: float, color: Color, rng: RandomNumberGenerator, door_w := 3.0, damaged := false) -> void:
	# Breaks up flat box walls: plinth, cornice, corner pillars, panel courses, door frame,
	# gutters, downpipes and roof units. Local frame: door on +z.
	var base := color.darkened(0.35)
	var cap := color.lightened(0.12)
	var hw := w * 0.5
	var hd := d * 0.5
	_trim_box(xf, Vector3(0, 0.12, hd + 0.03), Vector3(w + 0.1, 0.24, 0.14), base)
	_trim_box(xf, Vector3(0, 0.12, -hd - 0.03), Vector3(w + 0.1, 0.24, 0.14), base)
	_trim_box(xf, Vector3(hw + 0.03, 0.12, 0), Vector3(0.14, 0.24, d + 0.1), base)
	_trim_box(xf, Vector3(-hw - 0.03, 0.12, 0), Vector3(0.14, 0.24, d + 0.1), base)
	if not damaged:
		_trim_box(xf, Vector3(0, h - 0.05, hd + 0.05), Vector3(w + 0.3, 0.16, 0.18), cap)
		_trim_box(xf, Vector3(0, h - 0.05, -hd - 0.05), Vector3(w + 0.3, 0.16, 0.18), cap)
	_trim_box(xf, Vector3(hw + 0.05, h - 0.05, 0), Vector3(0.18, 0.16, d + 0.3), cap)
	_trim_box(xf, Vector3(-hw - 0.05, h - 0.05, 0), Vector3(0.18, 0.16, d + 0.3), cap)
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			# Corner pillars, slightly proud and chamfered.
			_trim_box(xf, Vector3(cx * (hw + 0.02), h * 0.5, cz * (hd + 0.02)), Vector3(0.3, h, 0.24), color.darkened(0.12))
			_trim_box(xf, Vector3(cx * (hw + 0.02), h * 0.5, cz * (hd + 0.02)), Vector3(0.24, h, 0.3), color.darkened(0.12))
	if detail > 0:
		for y in [1.05, 2.25]:
			if y > h - 0.4:
				continue
			_trim_box(xf, Vector3(0, y, -hd - 0.02), Vector3(w - 0.4, 0.05, 0.05), color.darkened(0.2))
			_trim_box(xf, Vector3(hw + 0.02, y, 0), Vector3(0.05, 0.05, d - 0.4), color.darkened(0.2))
			_trim_box(xf, Vector3(-hw - 0.02, y, 0), Vector3(0.05, 0.05, d - 0.4), color.darkened(0.2))
	# Door frame with a header.
	for sx in [-1.0, 1.0]:
		_trim_box(xf, Vector3(sx * (door_w * 0.5 + 0.06), 1.22, hd + 0.08), Vector3(0.14, 2.44, 0.12), STEEL.lightened(0.1))
	_trim_box(xf, Vector3(0, 2.5, hd + 0.08), Vector3(door_w + 0.3, 0.14, 0.14), STEEL.lightened(0.1))
	if damaged:
		return
	# Gutter along the front eave and a downpipe at one corner.
	var gutter := mesh_cyl(parent, Vector3(0, h + 0.02, hd + 0.32), 0.06, 0.06, w + 0.3, Color("#59605f"), "", 8)
	gutter.rotation.z = PI / 2.0
	gutter.visibility_range_end = 45.0
	var dx := (hw + 0.12) * (1.0 if rng.randf() < 0.5 else -1.0)
	var pipe := mesh_cyl(parent, Vector3(dx, h * 0.5, hd + 0.28), 0.045, 0.045, h, Color("#59605f"), "", 8)
	pipe.visibility_range_end = 45.0
	# Roof unit: an AC box with a grille, and a vent stack.
	if rng.randf() < 0.75:
		var ac := Vector3(rng.randf_range(-hw + 1.2, hw - 1.2), h + 0.36, rng.randf_range(-hd + 1.2, 0.0))
		_trim_box(xf, ac, Vector3(1.1, 0.6, 0.8), Color("#8b908c"))
		_trim_box(xf, ac + Vector3(0, 0, 0.41), Vector3(0.9, 0.42, 0.02), Color("#3a3f40"))
		mesh_cyl(parent, Vector3(-ac.x * 0.6, h + 0.4, -hd + 1.0), 0.12, 0.14, 0.7, Color("#6b706a"), "", 10).visibility_range_end = 50.0


func _rebar(parent: Node3D, at: Vector3, count: int, rng: RandomNumberGenerator) -> void:
	# Exposed rebar on broken edges.
	for i in range(count):
		var a := at + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.3, 0.3), 0)
		var b := a + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.2, 0.6), rng.randf_range(-0.15, 0.15))
		var r := _rod(parent, a, b, 0.012, Color("#5a3b2a"))
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		r.visibility_range_end = 30.0


func _road_dressing(root: Node3D, center: Vector3, yaw: float, length: float, rng: RandomNumberGenerator, feature := 0.6) -> void:
	# Ground detail for a road stretch: rounded curbs, sidewalk seams, patches, potholes,
	# a manhole or storm drain, cracked edges, weeds and gravel.
	var bas := Basis(Vector3.UP, yaw)
	var xf := Transform3D(bas, center)
	for side in [-1.0, 1.0]:
		var curb := mesh_cyl(root, xf * Vector3(side * 4.1, 0.1, 0), 0.07, 0.07, length, CONCRETE.lightened(0.08), "concrete", 10)
		curb.basis = bas * Basis(Vector3.RIGHT, PI / 2.0)
		curb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var seams := int(length / 1.5)
		for k in range(seams):
			_trim_box(xf, Vector3(side * 5.2, 0.026, -length * 0.5 + (k + 0.5) * length / seams), Vector3(1.9, 0.006, 0.04), Color("#2e3532"))
		for k in range(int(length / 2.5)):
			_trim_box(xf, Vector3(side * rng.randf_range(3.7, 3.95), 0.011, rng.randf_range(-length * 0.5, length * 0.5)), Vector3(rng.randf_range(0.2, 0.5), 0.006, rng.randf_range(0.05, 0.12)), Color("#15191c"))
		_scatter_edges(xf, side * 6.3, side * 7.4, -length * 0.5, length * 0.5, int(length / 2.0), rng)
	for k in range(maxi(1, int(length / 10.0))):
		var pz := rng.randf_range(-length * 0.5, length * 0.5)
		var px := rng.randf_range(-3.0, 3.0)
		if rng.randf() < 0.5:
			_trim_box(xf, Vector3(px, 0.012, pz), Vector3(rng.randf_range(0.8, 1.8), 0.006, rng.randf_range(0.6, 1.4)), Color("#222a2f"))
		else:
			var hole := mesh_cyl(root, xf * Vector3(px, 0.008, pz), 0.38, 0.42, 0.01, Color("#0f1214"), "", 12)
			hole.scale = Vector3(rng.randf_range(0.8, 1.4), 1, rng.randf_range(0.6, 1.0))
			hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var roll := rng.randf()
	if roll < feature * 0.5:
		var mh := mesh_cyl(root, xf * Vector3(rng.randf_range(-1.8, 1.8), 0.013, rng.randf_range(-length * 0.3, length * 0.3)), 0.36, 0.36, 0.012, Color("#2a2d2e"), "concrete", 16)
		mh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif roll < feature:
		var side2: float = -1.0 if rng.randf() < 0.5 else 1.0
		_trim_box(xf, Vector3(side2 * 3.75, 0.014, rng.randf_range(-length * 0.3, length * 0.3)), Vector3(0.3, 0.01, 0.8), Color("#101314"))


func _yard_strip(chunk: Node3D, side: float, zs: float, zn: float, avoid: Array[Vector3], ditch_z: float, seed_v: int) -> void:
	# Endless yards follow the road curve: a road-space grid with vertex noise. It sinks under buildings and the ditch.
	var noise := FastNoiseLite.new()
	noise.seed = seed_v
	noise.frequency = 0.2
	var us := [6.7, 8.6, 10.5, 12.4, 14.3, 16.2, 18.1]
	var nz := 14
	var grid: Array = []
	for j in range(nz + 1):
		var z := lerpf(zs, zn, float(j) / nz)
		var row: Array[Vector3] = []
		for u in us:
			var p := road_point(z, side * float(u))
			var h := 0.05 + noise.get_noise_2d(p.x, p.z) * 0.09
			if float(u) < 7.0 or float(u) > 18.0:
				h = -0.01
			for a in avoid:
				if Vector2(p.x - a.x, p.z - a.y).length() < a.z:
					h = -0.08
			if absf(z - ditch_z) < DITCH_HALF + 0.4:
				# Sink the yard under the channel, so the channel surface shows.
				h = -0.7 if float(u) < DITCH_REACH + 1.0 else -0.08
			row.append(Vector3(p.x, h, p.z))
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(nz):
		for i in range(us.size() - 1):
			var a: Vector3 = grid[j][i]
			var b: Vector3 = grid[j][i + 1]
			var c: Vector3 = grid[j + 1][i]
			var d: Vector3 = grid[j + 1][i + 1]
			for p in [a, b, d, a, d, c]:
				st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _paint(Color("#2c3532"), "ground")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chunk.add_child(mi)


func _campaign_dressing(root: Node3D) -> void:
	# Street and yard detail for the campaign map.
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	_road_dressing(root, Vector3(0, 0, -15.5), 0.0, 64.0, rng, 1.0)
	for i in range(-4, 5):
		if i % 2 == 0:
			mesh_box(root, Vector3(i * 0.72, 0.014, -24.0), Vector3(0.45, 0.01, 0.9), Color("#b58c4b"))
	var avoid: Array[Rect2] = []
	for h: Vector3 in HOMES:
		avoid.append(Rect2(h.x - 4.8, h.z - 4.7, 12.8, 9.4) if h.x < 0 else Rect2(h.x - 8.0, h.z - 4.7, 12.8, 9.4))
	avoid.append(Rect2(-16.6, -20.2, 9.2, 3.4))
	for c in [Vector3(-5.6, 0, 1.8), Vector3(5.6, 0, -24.5), Vector3(-5.8, 0, -40.0)]:
		avoid.append(Rect2(c.x - 1.4, c.z - 2.4, 2.8, 4.8))
	_yard_mesh(root, 6.3, 22.6, -49.6, 18.6, avoid, 11, 26)
	_yard_mesh(root, -22.6, -6.3, -49.6, 18.6, avoid, 12, 26)
	if detail > 0:
		for i in range(170):
			var p := Vector3(rng.randf_range(6.5, 22.0) * (-1.0 if rng.randf() < 0.5 else 1.0), 0, rng.randf_range(-48.5, 17.5))
			var blocked := false
			for r in avoid:
				if r.has_point(Vector2(p.x, p.z)):
					blocked = true
			if not blocked:
				tuft_xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.6, 1.4)), p + Vector3.UP * 0.05))

# ---------------------------------------------------------------- Mission districts

static func _cull(node: Node, dist: float) -> void:
	# Far detail stops drawing. The fog hides the cut.
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D and (n as GeometryInstance3D).visibility_range_end == 0.0:
			(n as GeometryInstance3D).visibility_range_end = dist
		stack.append_array(n.get_children())


func _cover_at(root: Node3D, kind: String, at: Vector3, yaw: float, rng: RandomNumberGenerator, bags: Array[Transform3D]) -> void:
	match kind:
		"jersey":
			_jersey(root, at, yaw)
		"sandbags":
			_sandbag_wall(root, at, yaw, bags)
		"car":
			var colors := [Color("#3c464a"), Color("#5a3b33"), Color("#2f3b33"), Color("#4f4f52")]
			_wrecked_car(root, at, yaw, colors[rng.randi() % colors.size()], false)
			_collider(root, at + Vector3(0, 0.65, 0), Vector3(1.75, 1.3, 3.6), yaw)
		_:
			var holder := Node3D.new()
			holder.position = at
			holder.rotation.y = yaw
			root.add_child(holder)
			_solid(holder, Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.0), Color("#6a5138"), "wood")
			_crate_dress(holder, Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.0))
			_solid(holder, Vector3(0, 0.4, 0.85), Vector3(0.8, 0.8, 0.7), Color("#4d5a40"), "wood")
			shadow_blob(holder, Vector3(0, 0.02, 0.3), 1.8, 2.4)


func _tree_line(root: Node3D, points: Array[Vector3], rng: RandomNumberGenerator) -> void:
	# Dense pines behind the fence: four batched draws for the whole tree line.
	var trunk: CylinderMesh = _meshes.get("pine_trunk")
	if trunk == null:
		trunk = CylinderMesh.new()
		trunk.top_radius = 0.1
		trunk.bottom_radius = 0.16
		trunk.height = 2.4
		trunk.radial_segments = 6
		_meshes["pine_trunk"] = trunk
	var tier: CylinderMesh = _meshes.get("pine_tier")
	if tier == null:
		tier = CylinderMesh.new()
		tier.top_radius = 0.02
		tier.bottom_radius = 1.5
		tier.height = 2.0
		tier.radial_segments = 7
		_meshes["pine_tier"] = tier
	var none: Array[Color] = []
	var txf: Array[Transform3D] = []
	var tiers: Array = [[], [], []]
	for p in points:
		var s := rng.randf_range(0.9, 1.5)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		txf.append(Transform3D(b, p + Vector3(0, 1.2 * s, 0)))
		for i in range(3):
			var k := 1.0 - i * 0.25
			(tiers[i] as Array).append(Transform3D(b * Basis.from_scale(Vector3(k, 1, k)), p + Vector3(0, (2.0 + i * 1.15) * s, 0)))
	_multi(root, trunk, txf, none, _paint(Color("#2b241f"), "wood"))
	for i in range(3):
		var arr: Array[Transform3D] = []
		arr.assign(tiers[i])
		_multi(root, tier, arr, none, _paint(Color("#16201c")))


func build_district(lay: Dictionary) -> Dictionary:
	# Builds a generated mission district from its seeded layout data.
	clear_campaign_root()
	cur_chunk = -1
	var root := Node3D.new()
	add_child(root)
	district_root = root
	var H := 66.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(lay.seed) * 13 + int(lay.mission) * 101
	var xs: Array = lay.xs
	var zs: Array = lay.zs
	var ch: Dictionary = lay.channel
	var gx := H + 14.0
	if ch.is_empty():
		_ground(root, -gx, gx, -gx, gx)
	else:
		var cz: float = ch.z
		_ground(root, -gx, gx, cz + DITCH_HALF, gx)
		_ground(root, -gx, gx, -gx, cz - DITCH_HALF)
		_ground(root, -gx, float(ch.x0), cz - DITCH_HALF, cz + DITCH_HALF)
		_ground(root, float(ch.x1), gx, cz - DITCH_HALF, cz + DITCH_HALF)
		_channel(root, float(ch.x0), float(ch.x1), cz, [ch.crossing])
	# Streets: one strip per street line, sidewalks, center dashes and crosswalks.
	var asphalt := _special_mat("wet_asphalt")
	for axis in range(2):
		var lines: Array = xs if axis == 0 else zs
		for c in lines:
			var cv: float = c
			var spans: Array = [[-H - 4.0, H + 4.0]]
			if axis == 0 and not ch.is_empty() and absf((float(ch.x0) + float(ch.x1)) * 0.5 - cv) < 0.5:
				spans = [[-H - 4.0, float(ch.z) - DITCH_HALF], [float(ch.z) + DITCH_HALF, H + 4.0]]
			for sp in spans:
				var a: float = sp[0]
				var b: float = sp[1]
				var mid := (a + b) * 0.5
				var length := b - a
				var y := 0.0 if axis == 0 else 0.004
				var at := Vector3(cv, y, mid) if axis == 0 else Vector3(mid, y, cv)
				var size := Vector3(8.0, 0.02, length) if axis == 0 else Vector3(length, 0.02, 8.0)
				var strip := _flat(mesh_box(root, at, size, ASPHALT))
				strip.material_override = asphalt
				for side in [-1.0, 1.0]:
					var off := Vector3(side * 4.95, 0.006, 0) if axis == 0 else Vector3(0, 0.006, side * 4.95)
					var ssize := Vector3(1.9, 0.02, length) if axis == 0 else Vector3(length, 0.02, 1.9)
					_flat(mesh_box(root, at + off, ssize, Color("#545c57"), "concrete"))
			var t := -H
			while t < H:
				var near_x := false
				for o in (zs if axis == 0 else xs):
					if absf(t - float(o)) < 5.5:
						near_x = true
				if not ch.is_empty() and axis == 0 and absf(t - float(ch.z)) < 3.0:
					near_x = true
				if not near_x:
					var dp := Vector3(cv, 0.016, t) if axis == 0 else Vector3(t, 0.02, cv)
					_trim_box(Transform3D.IDENTITY, dp, Vector3(0.13, 0.01, 2.2) if axis == 0 else Vector3(2.2, 0.01, 0.13), Color("#8c815c"))
				t += 6.0
	for x in xs:
		for z in zs:
			for k in range(-3, 4):
				_trim_box(Transform3D.IDENTITY, Vector3(float(x) + k * 0.9, 0.02, float(z) + 5.0), Vector3(0.45, 0.01, 1.0), Color("#9a9a8a"))
	# Debris and puddles on the streets.
	var points: Array[Vector3] = []
	for i in range(130):
		var c: float = (xs if i % 2 == 0 else zs)[rng.randi() % 4]
		var t := rng.randf_range(-H, H)
		var lane := rng.randf_range(-4.5, 4.5)
		points.append(Vector3(c + lane, 0, t) if i % 2 == 0 else Vector3(t, 0, c + lane))
	_debris(root, points, rng)
	for i in range(9):
		var c: float = (xs if i % 2 == 0 else zs)[rng.randi() % 4]
		var t := rng.randf_range(-H + 4, H - 4)
		var p := Vector3(c + rng.randf_range(-3, 3), 0, t) if i % 2 == 0 else Vector3(t, 0, c + rng.randf_range(-3, 3))
		_puddle(root, p, rng.randf_range(0.7, 1.6), rng.randf_range(0.45, 1.0), rng.randf() * TAU)
	# Boundary: chain-link fence over an invisible wall, a tree line and a far skyline.
	for side in [-1.0, 1.0]:
		_collider(root, Vector3(side * H, 1.65, 0), Vector3(0.8, 3.3, H * 2.0 + 2.0), 0.0)
		_collider(root, Vector3(0, 1.65, side * H), Vector3(H * 2.0 + 2.0, 3.3, 0.8), 0.0)
		var f := -H
		while f < H - 0.1:
			_fence_span(root, Vector3(side * H, 0, f), Vector3(side * H, 0, minf(H, f + 11.0)), 2.6)
			_fence_span(root, Vector3(f, 0, side * H), Vector3(minf(H, f + 11.0), 0, side * H), 2.6)
			f += 11.0
	var trees: Array[Vector3] = []
	for side in [-1.0, 1.0]:
		var f := -H - 6.0
		while f < H + 6.0:
			trees.append(Vector3(side * rng.randf_range(H + 2.5, H + 9.0), 0, f + rng.randf_range(-2, 2)))
			trees.append(Vector3(f + rng.randf_range(-2, 2), 0, side * rng.randf_range(H + 2.5, H + 9.0)))
			f += 6.5
	_tree_line(root, trees, rng)
	for i in range(10):
		var ang := TAU * i / 10.0 + rng.randf_range(-0.2, 0.2)
		var bh := snappedf(rng.randf_range(10.0, 18.0), 1.0)
		var bp := Vector3(sin(ang) * 86.0, bh * 0.5, cos(ang) * 86.0)
		var bsize := Vector3(14.0, bh, 9.0)
		var byaw := ang + PI
		mesh_box(root, bp, bsize, Color("#0f1518")).rotation.y = byaw
		_windows_on(root, bp, bsize, byaw, rng, 0.18, 0.7)
	# Buildings, typed and placed by the layout.
	var site: Dictionary = lay.site
	var refs := {"root": root, "stations": [], "floods": [], "flood_mats": [], "lamps": [], "lamp_mats": [], "boards": []}
	for k in range(lay.buildings.size()):
		var bd: Dictionary = lay.buildings[k]
		var brng := RandomNumberGenerator.new()
		brng.seed = int(bd.seed)
		var before := root.get_child_count()
		_endless_building(root, bd.pos, float(bd.yaw), String(bd.title), bd.tint, int(bd.style), brng)
		var house := root.get_child(before) as Node3D
		_building_extras(house, String(bd.type), int(bd.style), brng)
		_cull(house, 80.0)
	# Objective structures.
	var o: Dictionary = lay.objective
	match String(o.kind):
		"power":
			var panel := _solid(root, (o.pos as Vector3) + Vector3(0, 0.7, 0), Vector3(0.9, 1.4, 0.5), Color("#3c4650"), "concrete")
			var bd: Dictionary = lay.buildings[int(o.building)]
			panel.rotation.y = float(bd.yaw)
			var pm := _emissive(AMBER, 1.6)
			mesh_box(panel, Vector3(0, 0.25, 0.26), Vector3(0.6, 0.35, 0.03), AMBER).material_override = pm
			refs.panel_mat = pm
			for s in [-1.0, 1.0]:
				var tp: Vector3 = (o.pos as Vector3) + Basis(Vector3.UP, float(bd.yaw)) * Vector3(s * 1.6 - 1.2, 0, 1.6)
				_solid(root, tp + Vector3(0, 0.8, 0), Vector3(1.1, 1.6, 0.9), Color("#5b6366"), "concrete")
				for ix in [-0.3, 0.0, 0.3]:
					mesh_cyl(root, tp + Vector3(ix, 1.85, 0), 0.06, 0.08, 0.5, Color("#c9b98a"))
		"radio":
			var bd: Dictionary = lay.buildings[int(o.building)]
			var console := _solid(root, (o.pos as Vector3) + Vector3(0, 0.6, 0), Vector3(0.9, 1.2, 0.6), Color("#3e4640"), "concrete")
			console.rotation.y = float(bd.yaw)
			var cm := _emissive(Color("#7fe8ff"), 1.4)
			mesh_box(console, Vector3(0, 0.3, 0.31), Vector3(0.6, 0.3, 0.03), Color("#7fe8ff")).material_override = cm
			refs.panel_mat = cm
	# Street cover.
	var bags: Array[Transform3D] = []
	for cv in lay.cover:
		_cover_at(root, String(cv.kind), cv.pos, float(cv.yaw), rng, bags)
	_sandbag_mesh(root, bags)
	# Street lamps: a few work, and they share the light budget with the site.
	for lp in lay.lamps:
		var base: Vector3 = lp
		mesh_cyl(root, base + Vector3(0, 1.95, 0), 0.06, 0.09, 3.9, STEEL)
		var head := base + Vector3(-1.2, 3.7, -1.2)
		_curved_arm(root, base + Vector3(0, 3.85, 0), head)
		var ld := _lamp(root, head, Color("#cde3da") if rng.randf() < 0.6 else Color("#ffb36b"), 0.8)
		(ld[0] as OmniLight3D).omni_range = 9.5
		refs.lamps.append(ld[0])
		refs.lamp_mats.append(ld[1])
	# The defense site: floodlights, a generator, the barricade boards and the buy stations.
	var core: Vector3 = site.core
	var syaw: float = site.yaw
	var sb := Basis(Vector3.UP, syaw)
	var sxf := Transform3D(sb, core)
	if String(site.kind) == "beacon":
		_solid(root, core + Vector3(0, 0.3, 0), Vector3(1.4, 0.6, 1.4), Color("#3a4448"), "concrete")
		mesh_cyl(root, core + Vector3(0, 2.4, 0), 0.12, 0.16, 3.6, STEEL)
		_collider(root, core + Vector3(0, 2.0, 0), Vector3(0.4, 3.4, 0.4), 0.0)
		var bm := _emissive(RED, 2.4)
		mesh_sphere(root, core + Vector3(0, 4.35, 0), 0.32, RED).material_override = bm
		var dish := mesh_cyl(root, core + Vector3(0.4, 3.6, 0), 0.5, 0.1, 0.2, Color("#9aa2a6"))
		dish.rotation.z = 1.1
		refs.beacon_mat = bm
		sxf = Transform3D(Basis.IDENTITY, core)
	else:
		# Barricade boards on the front wall beside the door. They fall away as the site takes damage.
		var bd: Dictionary = lay.buildings[int(site.building)]
		var bxf := Transform3D(Basis(Vector3.UP, float(bd.yaw)), bd.pos)
		for side in [-1.0, 1.0]:
			for row in range(3):
				var plank := mesh_box(root, bxf * Vector3(side * 2.0, 0.4 + row * 0.36, 4.5), Vector3(1.5, 0.24, 0.12), Color("#9d774d").darkened(row * 0.08), "wood")
				plank.rotation = Vector3(0, float(bd.yaw), side * (0.09 if row == 1 else -0.04))
				refs.boards.append(plank)
		_ammo_locker(root, bxf * Vector3(-3.38, 0, 0.6), float(bd.yaw) + PI / 2.0)
		refs.stations.append({"pos": bxf * Vector3(-2.7, 0, 0.6), "kind": "ammo", "label": _world_hint(root, bxf * Vector3(-3.0, 2.2, 0.6), "CELL LOCKER", AMBER)})
		_upgrade_bench(root, bxf * Vector3(3.25, 0, 0.6), float(bd.yaw) - PI / 2.0)
		refs.stations.append({"pos": bxf * Vector3(2.55, 0, 0.6), "kind": "upgrade", "label": _world_hint(root, bxf * Vector3(3.0, 1.9, 0.6), "UPGRADE BENCH", AMBER)})
		var inner := _lamp(root, bxf * Vector3(0, 2.6, 0.5), AMBER, 0.9)
		refs.site_lamp = inner[0]
		sxf = Transform3D(Basis(Vector3.UP, float(bd.yaw)), core)
	if String(site.kind) == "beacon":
		_ammo_locker(root, core + Vector3(-4.2, 0, 2.0), PI / 2.0)
		refs.stations.append({"pos": core + Vector3(-3.5, 0, 2.0), "kind": "ammo", "label": _world_hint(root, core + Vector3(-3.8, 2.2, 2.0), "CELL LOCKER", AMBER)})
		_upgrade_bench(root, core + Vector3(4.2, 0, 2.0), -PI / 2.0)
		refs.stations.append({"pos": core + Vector3(3.5, 0, 2.0), "kind": "upgrade", "label": _world_hint(root, core + Vector3(3.8, 1.9, 2.0), "UPGRADE BENCH", AMBER)})
	for side in [-1.0, 1.0]:
		var fp := sxf * Vector3(side * 3.6, 0, 1.6)
		mesh_cyl(root, fp + Vector3(0, 1.9, 0), 0.06, 0.08, 3.8, STEEL)
		var fl := _lamp(root, fp + Vector3(0, 3.7, 0), AMBER, 1.2)
		(fl[0] as OmniLight3D).omni_range = 11.0
		refs.floods.append(fl[0])
		refs.flood_mats.append(fl[1])
	var gen := sxf * Vector3(2.2, 0, 2.6)
	_solid(root, gen + Vector3(0, 0.42, 0), Vector3(0.75, 0.84, 0.65), Color("#465257"))
	var gm := _emissive(AMBER, 0.6)
	mesh_box(root, gen + Vector3(0, 0.89, 0), Vector3(0.22, 0.1, 0.22), AMBER).material_override = gm
	refs.gen_mat = gm
	refs.generator = gen
	refs.gen_label = _world_hint(root, gen + Vector3(0, 1.4, 0), "FLOODLIGHTS\nNEED BATTERY", AMBER)
	refs.repair_label = _world_hint(root, core + Vector3(0, 2.0, 0), "SITE BARRICADE", AMBER)
	_flush_details(root)
	return refs


func _building_extras(house: Node3D, kind: String, style: int, rng: RandomNumberGenerator) -> void:
	# Small cues that tell the building type from the street. Local frame: the door is on +z.
	var h := 5.6 if style == 3 else 3.2
	match kind:
		"clinic", "hospital":
			for r in [Vector3(0.58, 0.18, 0.08), Vector3(0.18, 0.58, 0.08)]:
				mesh_box(house, Vector3(-2.6, 2.3 if kind == "clinic" else 4.3, 4.42), r, RED).material_override = _glow(RED, 0.9)
		"garage", "warehouse":
			mesh_box(house, Vector3(0, 2.3, 4.5), Vector3(2.9, 0.4, 0.12), Color("#465356"), "concrete")
			mesh_box(house, Vector3(0, 3.1, 4.42), Vector3(2.8, 0.09, 0.08), AMBER).material_override = _glow(AMBER, 1.1)
		"outpost", "checkpoint":
			for bx in [-2.3, 2.3]:
				for row in range(2):
					mesh_cap(house, Vector3(bx, 0.2 + row * 0.28, 5.0), 0.22, 1.1, Color("#7d7358"), "wood").rotation.z = PI / 2.0
		"substation":
			for i in range(3):
				mesh_cyl(house, Vector3(-2.0 + i * 2.0, h + 0.5, -1.0), 0.08, 0.1, 1.0, Color("#c9b98a"))
			mesh_box(house, Vector3(0, 2.3, 4.45), Vector3(0.5, 0.5, 0.05), AMBER).material_override = _glow(AMBER, 1.2)
		"radio":
			for lx in [-0.8, 0.8]:
				for lz in [-0.8, 0.8]:
					_rod(house, Vector3(lx, h, lz - 1.0), Vector3(lx * 0.2, h + 11.0, lz * 0.2 - 1.0), 0.05, STEEL)
			for k in range(4):
				var y := h + 2.0 + k * 2.4
				var w := 1.6 - k * 0.3
				mesh_box(house, Vector3(0, y, -1.0), Vector3(w, 0.05, w), STEEL)
			mesh_sphere(house, Vector3(0, h + 11.3, -1.0), 0.18, RED).material_override = _glow(RED, 2.4)
		"safehouse":
			mesh_box(house, Vector3(0, 3.0, 4.45), Vector3(2.4, 0.12, 0.06), GREEN).material_override = _glow(GREEN, 1.4)
		"apartments":
			mesh_box(house, Vector3(0, h + 0.45, -2.0), Vector3(2.0, 0.9, 1.6), CONCRETE.darkened(0.2), "concrete")
