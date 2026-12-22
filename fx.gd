extends Node3D

# Short-lived combat effects: energy bolts, tracers, sparks, metal fragments, smoke, scorch marks and shockwaves.
const World = preload("res://world.gd")
const MAX_SPLATS := 36

var items: Array[Dictionary] = []
# Graphics quality scales effect particle counts.
var density := 1.0
var splats: Array[Node3D] = []
var glow_tex: GradientTexture2D
var tracer_mesh: BoxMesh
var casing_mesh: CylinderMesh
var splat_mesh: QuadMesh
var bit_mesh: BoxMesh
var puff_mesh: QuadMesh
var casing_mat: StandardMaterial3D
var splat_mats: Array[StandardMaterial3D] = []
var spark_mat: StandardMaterial3D
var metal_mat: StandardMaterial3D
var bolt_mesh: BoxMesh
var orb_mesh: SphereMesh
var ring_mesh: CylinderMesh
var bolt_mats := {}
var dust_mat: StandardMaterial3D
var smoke_mat: StandardMaterial3D
var tracer_mats := {}
var vapor_mat: StandardMaterial3D
var paper_mat: StandardMaterial3D
var paper_mesh: QuadMesh


func _ready() -> void:
	glow_tex = radial_texture(Color(1, 1, 1, 1), Color(1, 1, 1, 0))
	tracer_mesh = BoxMesh.new()
	tracer_mesh.size = Vector3(0.016, 0.016, 1.0)
	casing_mesh = CylinderMesh.new()
	casing_mesh.top_radius = 0.009
	casing_mesh.bottom_radius = 0.009
	casing_mesh.height = 0.034
	casing_mesh.radial_segments = 6
	casing_mesh.rings = 1
	splat_mesh = QuadMesh.new()
	splat_mesh.size = Vector2.ONE
	splat_mesh.orientation = PlaneMesh.FACE_Y
	bit_mesh = BoxMesh.new()
	bit_mesh.size = Vector3(0.035, 0.035, 0.035)
	puff_mesh = QuadMesh.new()
	puff_mesh.size = Vector2(0.5, 0.5)
	casing_mat = StandardMaterial3D.new()
	casing_mat.albedo_color = Color("#c79a4a")
	casing_mat.metallic = 0.8
	casing_mat.roughness = 0.3
	# Scorch marks: charcoal burns left by sparks and blasts.
	for c in [Color("#0b0a09"), Color("#14110e"), Color("#1a1612")]:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(c, 0.82)
		m.albedo_texture = radial_texture(Color(1, 1, 1, 1), Color(1, 1, 1, 0), 0.5)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.9
		splat_mats.append(m)
	spark_mat = unlit(Color("#bdf3ff"), true)
	metal_mat = StandardMaterial3D.new()
	metal_mat.albedo_color = Color("#8a9196")
	metal_mat.metallic = 0.85
	metal_mat.roughness = 0.35
	bolt_mesh = BoxMesh.new()
	bolt_mesh.size = Vector3(0.035, 0.035, 1.0)
	orb_mesh = SphereMesh.new()
	orb_mesh.radius = 0.07
	orb_mesh.height = 0.14
	orb_mesh.radial_segments = 8
	orb_mesh.rings = 4
	ring_mesh = CylinderMesh.new()
	ring_mesh.top_radius = 1.0
	ring_mesh.bottom_radius = 1.0
	ring_mesh.height = 0.06
	ring_mesh.radial_segments = 40
	ring_mesh.rings = 1
	ring_mesh.cap_top = false
	ring_mesh.cap_bottom = false
	dust_mat = unlit(Color("#8a8f86", 0.5), false)
	dust_mat.albedo_texture = glow_tex
	dust_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dust_mat.vertex_color_use_as_albedo = true
	smoke_mat = dust_mat.duplicate() as StandardMaterial3D
	smoke_mat.albedo_color = Color("#2a2c2b", 0.55)
	vapor_mat = dust_mat.duplicate() as StandardMaterial3D
	vapor_mat.albedo_color = Color("#dfe8ea", 0.35)
	paper_mesh = QuadMesh.new()
	paper_mesh.size = Vector2(0.12, 0.16)
	paper_mat = StandardMaterial3D.new()
	paper_mat.albedo_color = Color("#cfc8b4")
	paper_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_setup_blasts()


static func radial_texture(inner: Color, outer: Color, mid := 0.0) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, inner)
	grad.set_color(1, outer)
	if mid > 0.0:
		grad.add_point(mid, Color(inner, inner.a * 0.9))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	return tex


static func unlit(color: Color, additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func flash_sprite(color: Color) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = glow_tex
	sprite.modulate = color
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.pixel_size = 0.0042
	sprite.no_depth_test = false
	sprite.render_priority = 2
	return sprite


func tracer(from: Vector3, to: Vector3, color: Color) -> void:
	var dir := to - from
	var length := dir.length()
	if length < 0.5:
		return
	var key := color.to_rgba32()
	if not tracer_mats.has(key):
		var m := unlit(Color(color.lightened(0.35), 0.9), true)
		tracer_mats[key] = m
	var node := MeshInstance3D.new()
	node.mesh = tracer_mesh
	node.material_override = tracer_mats[key]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	var streak := minf(length * 0.5, 3.2)
	var up := Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.RIGHT
	node.transform = Transform3D(Basis.looking_at(dir, up) * Basis.from_scale(Vector3(1, 1, streak)), from)
	items.append({"node": node, "kind": "tracer", "ttl": length / 140.0, "from": from, "dir": dir / length, "len": length, "streak": streak, "t": 0.0})


func casing(at: Vector3, vel: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = casing_mesh
	node.material_override = casing_mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.position = at
	items.append({"node": node, "kind": "casing", "ttl": 1.4, "vel": vel, "spin": Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))})


func burst(at: Vector3, normal: Vector3, kind: String, count := 12) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = maxi(1, int(round(count * density)))
	p.lifetime = 0.45
	p.direction = normal
	p.spread = 55.0
	p.position = at
	p.local_coords = false
	match kind:
		"spark":
			p.mesh = bit_mesh
			p.material_override = spark_mat
			p.initial_velocity_min = 3.0
			p.initial_velocity_max = 7.5
			p.gravity = Vector3(0, -14, 0)
			p.scale_amount_min = 0.3
			p.scale_amount_max = 0.7
			p.lifetime = 0.3
		"metal":
			p.mesh = bit_mesh
			p.material_override = metal_mat
			p.initial_velocity_min = 1.5
			p.initial_velocity_max = 4.5
			p.gravity = Vector3(0, -16, 0)
			p.scale_amount_min = 0.5
			p.scale_amount_max = 1.4
			p.lifetime = 0.7
		"dust":
			p.mesh = puff_mesh
			p.material_override = dust_mat
			p.initial_velocity_min = 0.4
			p.initial_velocity_max = 1.4
			p.gravity = Vector3(0, 0.3, 0)
			p.scale_amount_min = 0.4
			p.scale_amount_max = 1.0
			p.lifetime = 0.8
			p.color = Color(1, 1, 1, 0.6)
		"smoke":
			p.mesh = puff_mesh
			p.material_override = smoke_mat
			p.initial_velocity_min = 1.0
			p.initial_velocity_max = 3.0
			p.gravity = Vector3(0, 1.2, 0)
			p.scale_amount_min = 1.5
			p.scale_amount_max = 3.5
			p.lifetime = 1.6
			p.spread = 80.0
		"vapor":
			p.mesh = puff_mesh
			p.material_override = vapor_mat
			p.initial_velocity_min = 0.3
			p.initial_velocity_max = 0.9
			p.gravity = Vector3(0, 0.8, 0)
			p.scale_amount_min = 0.25
			p.scale_amount_max = 0.6
			p.lifetime = 0.9
			p.spread = 30.0
		"paper":
			p.mesh = paper_mesh
			p.material_override = paper_mat
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 5.0
			p.gravity = Vector3(0, -1.6, 0)
			p.angular_velocity_min = -360.0
			p.angular_velocity_max = 360.0
			p.lifetime = 1.6
			p.spread = 80.0
			p.damping_min = 1.0
			p.damping_max = 2.0
		"debris":
			p.mesh = bit_mesh
			p.material_override = World._paint(Color("#3b3a34"))
			p.initial_velocity_min = 4.0
			p.initial_velocity_max = 9.0
			p.gravity = Vector3(0, -18, 0)
			p.scale_amount_min = 1.0
			p.scale_amount_max = 3.0
			p.lifetime = 0.9
			p.spread = 70.0
	add_child(p)
	p.emitting = true
	items.append({"node": p, "kind": "particles", "ttl": p.lifetime + 0.3})


func shockwave(at: Vector3, color: Color, radius: float) -> void:
	var node := MeshInstance3D.new()
	node.mesh = ring_mesh
	node.material_override = unlit(Color(color, 0.85), true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.position = at
	node.scale = Vector3(0.3, 1.0, 0.3)
	items.append({"node": node, "kind": "ring", "ttl": 0.7, "t": 0.0, "r": radius, "mat": node.material_override})
	burst(at, Vector3.UP, "spark", 40)


func splat(at: Vector3, size: float) -> void:
	var node: MeshInstance3D
	if splats.size() >= MAX_SPLATS:
		node = splats.pop_front() as MeshInstance3D
	else:
		node = MeshInstance3D.new()
		node.mesh = splat_mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	node.material_override = splat_mats[randi() % splat_mats.size()]
	node.position = Vector3(at.x, maxf(at.y, 0.0) + 0.016 + splats.size() * 0.0004, at.z)
	node.rotation = Vector3(0, randf() * TAU, 0)
	node.scale = Vector3(size * randf_range(0.8, 1.3), 1, size * randf_range(0.6, 1.1))
	splats.append(node)


func clear_all() -> void:
	for item in items:
		if is_instance_valid(item.node):
			item.node.queue_free()
	items.clear()
	for s in splats:
		if is_instance_valid(s):
			s.queue_free()
	splats.clear()


func _process(dt: float) -> void:
	_tick_blasts(dt)
	var kept: Array[Dictionary] = []
	for item in items:
		var node := item.node as Node3D
		if not is_instance_valid(node):
			continue
		item.ttl = float(item.ttl) - dt
		if item.ttl <= 0.0:
			node.queue_free()
			continue
		match item.kind:
			"tracer":
				item.t = float(item.t) + dt
				var travelled := minf(float(item.t) * 140.0, float(item.len))
				var dir: Vector3 = item.dir
				node.position = (item.from as Vector3) + dir * maxf(0.0, travelled - float(item.streak) * 0.5)
			"casing":
				var vel: Vector3 = item.vel
				vel.y -= 14.0 * dt
				var next := node.position + vel * dt
				if next.y < 0.02 and vel.y < 0.0:
					next.y = 0.02
					vel = Vector3(vel.x * 0.5, -vel.y * 0.35, vel.z * 0.5)
					item.spin = (item.spin as Vector3) * 0.5
				node.position = next
				node.rotation += (item.spin as Vector3) * dt
				item.vel = vel
			"beam":
				(item.mat as StandardMaterial3D).albedo_color.a = 0.9 * clampf(float(item.ttl) / float(item.life), 0.0, 1.0)
			"pulse_ring":
				item.t = float(item.t) + dt
				var pk := clampf(float(item.t) / 0.35, 0.0, 1.0)
				var pr := lerpf(0.4, float(item.r), _ease_out(pk))
				node.scale = Vector3(pr, 1.0, pr)
				(item.mat as ShaderMaterial).set_shader_parameter("alpha", 1.0 - pk)
				var dome := item.dome as Node3D
				dome.scale = Vector3(pr * 0.85, pr * 0.5, pr * 0.85)
				(item.dmat as StandardMaterial3D).albedo_color.a = 0.25 * (1.0 - pk)
				if float(item.ttl) <= dt:
					dome.queue_free()
			"ring":
				item.t = float(item.t) + dt
				var k := clampf(float(item.t) / 0.7, 0.0, 1.0)
				var r := lerpf(0.3, float(item.r), 1.0 - pow(1.0 - k, 3.0))
				node.scale = Vector3(r, 1.0 + k * 4.0, r)
				(item.mat as StandardMaterial3D).albedo_color.a = 0.85 * (1.0 - k)
		kept.append(item)
	items = kept


# ---------------------------------------------------------------- Energy bolts, beams and the pulse wave

func bolt_node(color: Color, w: int) -> Node3D:
	# Ion: a small cyan bolt. Arc: short crackling forks. Pulse: a short violet pulse. Rail: a long white-blue core.
	var key := "%s:%d" % [color.to_rgba32(), w]
	if not bolt_mats.has(key):
		bolt_mats[key] = [unlit(Color(color.lightened(0.6), 1.0), true), unlit(Color(color, 0.45), true)]
	var mats: Array = bolt_mats[key]
	var node := Node3D.new()
	add_child(node)
	var core := MeshInstance3D.new()
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core.material_override = mats[0]
	node.add_child(core)
	var trail := MeshInstance3D.new()
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.mesh = bolt_mesh
	trail.material_override = mats[1]
	node.add_child(trail)
	match w:
		1:
			core.mesh = orb_mesh
			core.scale = Vector3(0.9, 0.9, 1.4)
			trail.scale = Vector3(1.2, 1.2, 0.5)
			trail.position.z = 0.25
			for k in range(2):
				var fork := MeshInstance3D.new()
				fork.mesh = bolt_mesh
				fork.material_override = mats[0]
				fork.scale = Vector3(0.4, 0.4, 0.22)
				fork.set_meta("fork", true)
				node.add_child(fork)
		2:
			core.mesh = bolt_mesh
			core.scale = Vector3(1.0, 1.0, 0.22)
			trail.scale = Vector3(1.6, 1.6, 0.45)
			trail.position.z = 0.3
		3:
			core.mesh = bolt_mesh
			core.scale = Vector3(1.2, 1.2, 2.5)
			trail.scale = Vector3(2.0, 2.0, 4.0)
			trail.position.z = 2.0
		_:
			core.mesh = bolt_mesh
			core.scale = Vector3(0.8, 0.8, 0.35)
			trail.scale = Vector3(1.4, 1.4, 1.2)
			trail.position.z = 0.6
	var halo := flash_sprite(color)
	halo.pixel_size = 0.0026 if w != 3 else 0.0034
	halo.modulate = Color(color, 0.8)
	node.add_child(halo)
	return node


func beam(from: Vector3, to: Vector3, color: Color, ttl: float) -> void:
	# Rail beam: a near-instant line that lingers and fades.
	var dir := to - from
	var length := dir.length()
	if length < 0.3:
		return
	var m := unlit(Color(color, 0.9), true)
	var node := MeshInstance3D.new()
	node.mesh = tracer_mesh
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	var up := Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.RIGHT
	node.transform = Transform3D(Basis.looking_at(dir, up) * Basis.from_scale(Vector3(2.2, 2.2, length)), from + dir * 0.5)
	items.append({"node": node, "kind": "beam", "ttl": ttl, "life": ttl, "mat": m})


func pulse_wave(at: Vector3, radius: float) -> void:
	# Repulse Pulse: a cyan-white ground ring and a translucent dome that expand and fade in 0.35 s.
	var ring := MeshInstance3D.new()
	ring.mesh = plane_mesh
	var rm := ShaderMaterial.new()
	rm.shader = ring_shader
	rm.set_shader_parameter("color", Color("#cff6ff"))
	ring.material_override = rm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.position = at + Vector3.UP * 0.04
	var dome := MeshInstance3D.new()
	dome.mesh = dome_mesh
	var dm := unlit(Color(0.62, 0.92, 1.0, 0.25), true)
	dome.material_override = dm
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dome)
	dome.position = at
	items.append({"node": ring, "kind": "pulse_ring", "ttl": 0.45, "t": 0.0, "r": radius, "mat": rm, "dome": dome, "dmat": dm})
	# Dust and paper kicked up in a ring.
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = maxi(4, int(26 * density))
	p.lifetime = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_radius = 1.2
	p.emission_ring_inner_radius = 0.6
	p.emission_ring_height = 0.05
	p.emission_ring_axis = Vector3.UP
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.radial_accel_min = 6.0
	p.radial_accel_max = 10.0
	p.gravity = Vector3(0, -4, 0)
	p.mesh = puff_mesh
	p.material_override = dust_mat
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.8
	p.color = Color(1, 1, 1, 0.7)
	p.local_coords = false
	p.position = at
	add_child(p)
	p.emitting = true
	items.append({"node": p, "kind": "particles", "ttl": 1.3})
	burst(at + Vector3.UP * 0.3, Vector3.UP, "paper", 10)


# ---------------------------------------------------------------- Explosions

const MAX_BLASTS := 3
const N_SPARKS := 28
const N_FRAGS := 9
const N_EMBERS := 8
const N_SMOKE := 6
const N_ARC := 20
const FIRE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform float age = 0.0;
uniform vec4 hot : source_color = vec4(1.0, 0.85, 0.45, 1.0);
uniform vec4 mid : source_color = vec4(1.0, 0.38, 0.08, 1.0);
uniform vec4 cool : source_color = vec4(0.22, 0.05, 0.02, 1.0);
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float h3(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(h3(i), h3(i + vec3(1.0, 0.0, 0.0)), f.x);
	float b = mix(h3(i + vec3(0.0, 1.0, 0.0)), h3(i + vec3(1.0, 1.0, 0.0)), f.x);
	float c = mix(h3(i + vec3(0.0, 0.0, 1.0)), h3(i + vec3(1.0, 0.0, 1.0)), f.x);
	float d = mix(h3(i + vec3(0.0, 1.0, 1.0)), h3(i + vec3(1.0, 1.0, 1.0)), f.x);
	return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}

void fragment() {
	float fres = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float n = vnoise(wp * 3.0 + vec3(0.0, -TIME * 2.0, 0.0));
	float heat = clamp(fres * 1.2 - age * 0.9 + (n - 0.5) * 0.6, 0.0, 1.0);
	vec3 col = mix(cool.rgb, mid.rgb, smoothstep(0.1, 0.5, heat));
	col = mix(col, hot.rgb, smoothstep(0.55, 0.9, heat));
	ALBEDO = col * (1.7 - age);
	ALPHA = clamp(fres * 1.5 * (1.0 - age) * (0.65 + n * 0.55), 0.0, 1.0);
}
"""
const RING_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.8, 0.5, 1.0);
uniform float alpha = 1.0;

void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float ring = smoothstep(0.72, 0.93, d) * (1.0 - smoothstep(0.95, 1.0, d));
	ALBEDO = color.rgb * 2.0;
	ALPHA = clamp(ring * alpha, 0.0, 1.0);
}
"""

var blasts: Array[Dictionary] = []
var fire_shader: Shader
var ring_shader: Shader
var plane_mesh: PlaneMesh
var dome_mesh: SphereMesh
var sphere_mesh: SphereMesh
var scorch_pool: Array[Dictionary] = []


func _setup_blasts() -> void:
	fire_shader = Shader.new()
	fire_shader.code = FIRE_SHADER
	ring_shader = Shader.new()
	ring_shader.code = RING_SHADER
	plane_mesh = PlaneMesh.new()
	plane_mesh.size = Vector2(2, 2)
	dome_mesh = SphereMesh.new()
	dome_mesh.radius = 1.0
	dome_mesh.height = 1.0
	dome_mesh.is_hemisphere = true
	dome_mesh.radial_segments = 24
	dome_mesh.rings = 6
	sphere_mesh = SphereMesh.new()
	sphere_mesh.radius = 1.0
	sphere_mesh.height = 2.0
	sphere_mesh.radial_segments = 16
	sphere_mesh.rings = 8


func _mm(root: Node3D, mesh: Mesh, count: int, m: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.extra_cull_margin = 16.0
	root.add_child(mmi)
	return mm


func _make_blast() -> Dictionary:
	# One pooled slot: every node is built once and reused.
	var root := Node3D.new()
	root.top_level = true
	add_child(root)
	root.visible = false
	var core := MeshInstance3D.new()
	core.mesh = sphere_mesh
	var core_m := unlit(Color(1, 1, 1, 1), true)
	core.material_override = core_m
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core)
	var light := OmniLight3D.new()
	light.shadow_enabled = false
	root.add_child(light)
	var fires: Array[MeshInstance3D] = []
	for i in range(3):
		var f := MeshInstance3D.new()
		f.mesh = sphere_mesh
		var fm := ShaderMaterial.new()
		fm.shader = fire_shader
		f.material_override = fm
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(f)
		fires.append(f)
	var ring := MeshInstance3D.new()
	ring.mesh = plane_mesh
	var rm := ShaderMaterial.new()
	rm.shader = ring_shader
	ring.material_override = rm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)
	var shell := MeshInstance3D.new()
	shell.mesh = sphere_mesh
	var shell_m := unlit(Color(1.0, 0.85, 0.6, 0.15), true)
	shell.material_override = shell_m
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shell)
	var streak := BoxMesh.new()
	streak.size = Vector3(0.022, 0.022, 1.0)
	var frag := BoxMesh.new()
	frag.size = Vector3(0.09, 0.05, 0.07)
	var ember := SphereMesh.new()
	ember.radius = 0.03
	ember.height = 0.06
	ember.radial_segments = 6
	ember.rings = 3
	var arc_box := BoxMesh.new()
	arc_box.size = Vector3(0.025, 0.025, 1.0)
	var spark_m := unlit(Color("#ffd28a"), true)
	var arc_m := unlit(Color("#bff4ff"), true)
	var smokes: Array[MeshInstance3D] = []
	for i in range(N_SMOKE):
		var s := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		s.mesh = q
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		sm.albedo_texture = glow_tex
		sm.albedo_color = Color(0.29, 0.3, 0.31, 0.0)
		sm.disable_fog = true
		s.material_override = sm
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(s)
		smokes.append(s)
	return {"root": root, "core": core, "core_m": core_m, "light": light, "fires": fires, "ring": ring, "ring_m": rm,
		"shell": shell, "shell_m": shell_m, "smokes": smokes, "t": -1.0, "at": Vector3.ZERO, "r": 5.0, "energy": false,
		"sparks": _mm(root, streak, N_SPARKS, spark_m), "frags": _mm(root, frag, N_FRAGS, metal_mat),
		"embers": _mm(root, ember, N_EMBERS, spark_m), "arcs": _mm(root, arc_box, N_ARC, arc_m),
		"sp": [], "fr": [], "em": [], "arc_cd": 0.0}


func explode(at: Vector3, radius: float, energy: bool) -> void:
	if fire_shader == null:
		_setup_blasts()
	var slot: Dictionary = {}
	for b in blasts:
		if float(b.t) < 0.0:
			slot = b
			break
	if slot.is_empty():
		if blasts.size() < MAX_BLASTS:
			slot = _make_blast()
			blasts.append(slot)
		else:
			# Cap: at most three explosions at once. The oldest slot restarts.
			var oldest: Dictionary = blasts[0]
			for b in blasts:
				if float(b.t) > float(oldest.t):
					oldest = b
			slot = oldest
	slot.t = 0.0
	slot.at = at
	slot.r = radius
	slot.energy = energy
	var root := slot.root as Node3D
	root.global_position = at
	root.visible = true
	var light := slot.light as OmniLight3D
	light.light_color = Color("#9fe3ff") if energy else Color("#ffb066")
	light.omni_range = radius * 2.4
	for i in range(3):
		var fm := (slot.fires[i] as MeshInstance3D).material_override as ShaderMaterial
		var blue := energy and i == 0
		fm.set_shader_parameter("hot", Color(0.85, 0.97, 1.0) if blue else Color(1.0, 0.86, 0.5))
		fm.set_shader_parameter("mid", Color(0.3, 0.7, 1.0) if blue else Color(1.0, 0.4, 0.1))
		fm.set_shader_parameter("cool", Color(0.05, 0.1, 0.25) if blue else Color(0.22, 0.05, 0.02))
		(slot.fires[i] as MeshInstance3D).position = Vector3(randf_range(-0.4, 0.4), 0.3 + randf() * 0.4, randf_range(-0.4, 0.4))
	(slot.ring_m as ShaderMaterial).set_shader_parameter("color", Color("#bff4ff") if energy else Color("#ffc27a"))
	# Particle counts scale with the graphics quality.
	var sp: Array = []
	for i in range(int(N_SPARKS * density)):
		var d := Vector3(randf_range(-1, 1), randf_range(0.2, 1.2), randf_range(-1, 1)).normalized()
		sp.append({"p": at, "v": d * randf_range(6.0, 15.0), "life": randf_range(0.5, 1.0)})
	var fr: Array = []
	for i in range(int(N_FRAGS * density)):
		var d := Vector3(randf_range(-1, 1), randf_range(0.5, 1.4), randf_range(-1, 1)).normalized()
		fr.append({"p": at, "v": d * randf_range(4.0, 9.0), "spin": Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12)), "rot": Vector3.ZERO, "life": 2.4})
	var em: Array = []
	for i in range(int(N_EMBERS * density)):
		var d := Vector3(randf_range(-1, 1), randf_range(0.6, 1.5), randf_range(-1, 1)).normalized()
		em.append({"p": at + Vector3.UP * 0.3, "v": d * randf_range(1.0, 3.0), "life": randf_range(1.0, 2.0)})
	slot.sp = sp
	slot.fr = fr
	slot.em = em
	(slot.sparks as MultiMesh).visible_instance_count = sp.size()
	(slot.frags as MultiMesh).visible_instance_count = fr.size()
	(slot.embers as MultiMesh).visible_instance_count = em.size()
	(slot.arcs as MultiMesh).visible_instance_count = N_ARC if energy or density > 0.5 else 0
	slot.arc_cd = 0.0
	_scorch(at, radius * 0.42)


func _scorch(at: Vector3, size: float) -> void:
	# Ground scorch decal that fades over 20 s. Six decals are pooled.
	var entry: Dictionary = {}
	if scorch_pool.size() < 6:
		var node := MeshInstance3D.new()
		node.mesh = splat_mesh
		var m := (splat_mats[0] as StandardMaterial3D).duplicate() as StandardMaterial3D
		node.material_override = m
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		entry = {"node": node, "mat": m, "t": 0.0}
		scorch_pool.append(entry)
	else:
		entry = scorch_pool[0]
		for s in scorch_pool:
			if float(s.t) > float(entry.t):
				entry = s
	entry.t = 0.0
	var n := entry.node as MeshInstance3D
	n.visible = true
	n.position = Vector3(at.x, 0.02, at.z)
	n.rotation.y = randf() * TAU
	n.scale = Vector3(size * 2.0, 1, size * 2.0)


func _ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


func _tick_blasts(dt: float) -> void:
	for s in scorch_pool:
		s.t = float(s.t) + dt
		(s.mat as StandardMaterial3D).albedo_color.a = 0.85 * clampf(1.0 - float(s.t) / 20.0, 0.0, 1.0)
		if float(s.t) > 20.0:
			(s.node as Node3D).visible = false
	for b in blasts:
		if float(b.t) < 0.0:
			continue
		b.t = float(b.t) + dt
		var t: float = b.t
		var r: float = b.r
		var at: Vector3 = b.at
		var root := b.root as Node3D
		if t > 2.8:
			b.t = -1.0
			root.visible = false
			(b.light as OmniLight3D).light_energy = 0.0
			continue
		# Frame-one white-hot core: 0.2 to 1.6 m, gone in 0.12 s.
		var core := b.core as MeshInstance3D
		core.visible = t < 0.14
		core.scale = Vector3.ONE * lerpf(0.2, 1.6, _ease_out(t / 0.12))
		(b.core_m as StandardMaterial3D).albedo_color.a = clampf(1.0 - t / 0.13, 0.0, 1.0)
		# Light: peaks at 8 and decays over about 0.4 s.
		(b.light as OmniLight3D).light_energy = 8.0 * exp(-t * 7.5)
		(b.light as OmniLight3D).visible = t < 0.6
		# Fireballs expand, rise and fade over 0.7 s.
		for i in range(3):
			var f := b.fires[i] as MeshInstance3D
			var a := clampf(t / (0.62 + i * 0.06), 0.0, 1.0)
			f.visible = a < 1.0
			f.scale = Vector3.ONE * (0.3 + r * (0.28 + i * 0.06) * _ease_out(a))
			f.position.y = 0.3 + i * 0.2 + t * 0.9
			(f.material_override as ShaderMaterial).set_shader_parameter("age", a)
		# Ground ring to the blast radius in 0.25 s, and a faint shell.
		var ring := b.ring as MeshInstance3D
		ring.visible = t < 0.55
		ring.global_position = Vector3(at.x, 0.06, at.z)
		ring.scale = Vector3.ONE * maxf(0.05, r * _ease_out(t / 0.25))
		(b.ring_m as ShaderMaterial).set_shader_parameter("alpha", clampf(1.0 - t / 0.55, 0.0, 1.0))
		var shell := b.shell as MeshInstance3D
		shell.visible = t < 0.35
		shell.scale = Vector3.ONE * maxf(0.05, r * 0.8 * _ease_out(t / 0.3))
		(b.shell_m as StandardMaterial3D).albedo_color.a = 0.15 * clampf(1.0 - t / 0.35, 0.0, 1.0)
		# Hot sparks with gravity, bounce and short streaks.
		var smm := b.sparks as MultiMesh
		var sp: Array = b.sp
		for i in range(sp.size()):
			var p: Dictionary = sp[i]
			p.life = float(p.life) - dt
			var v: Vector3 = p.v
			v.y -= 18.0 * dt
			var pos: Vector3 = (p.p as Vector3) + v * dt
			if pos.y < 0.02 and v.y < 0.0:
				pos.y = 0.02
				v = Vector3(v.x * 0.55, -v.y * 0.35, v.z * 0.55)
			p.p = pos
			p.v = v
			var slen := clampf(v.length() * 0.025, 0.04, 0.4) if float(p.life) > 0.0 else 0.0001
			var up := Vector3.UP if absf(v.normalized().y) < 0.98 else Vector3.RIGHT
			var bas := Basis.looking_at(v if v.length() > 0.01 else Vector3.FORWARD, up) * Basis.from_scale(Vector3(1, 1, slen))
			smm.set_instance_transform(i, Transform3D(bas, pos - root.global_position))
		# Chunky metal fragments that tumble.
		var fmm := b.frags as MultiMesh
		var fr: Array = b.fr
		for i in range(fr.size()):
			var p: Dictionary = fr[i]
			var v: Vector3 = p.v
			v.y -= 16.0 * dt
			var pos: Vector3 = (p.p as Vector3) + v * dt
			if pos.y < 0.03 and v.y < 0.0:
				pos.y = 0.03
				v = Vector3(v.x * 0.45, -v.y * 0.3, v.z * 0.45)
				p.spin = (p.spin as Vector3) * 0.5
			p.p = pos
			p.v = v
			p.rot = (p.rot as Vector3) + (p.spin as Vector3) * dt
			var sc := 1.0 if t < 2.4 else 0.0001
			fmm.set_instance_transform(i, Transform3D(Basis.from_euler(p.rot) * Basis.from_scale(Vector3.ONE * sc), pos - root.global_position))
		# Glowing embers that linger 1-2 s.
		var emm := b.embers as MultiMesh
		var em: Array = b.em
		for i in range(em.size()):
			var p: Dictionary = em[i]
			p.life = float(p.life) - dt
			var v: Vector3 = p.v
			v.y -= 2.0 * dt
			v *= 0.985
			var pos: Vector3 = (p.p as Vector3) + v * dt
			pos.y = maxf(0.03, pos.y)
			p.p = pos
			p.v = v
			var sc := clampf(float(p.life), 0.0001, 1.0)
			emm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * sc), pos - root.global_position))
		# Smoke column: soft billboards that rise and widen for 2.5 s.
		for i in range(N_SMOKE):
			var s := b.smokes[i] as MeshInstance3D
			var st := t - 0.06 - i * 0.08
			s.visible = st > 0.0 and st < 2.5 and i < int(ceil(N_SMOKE * maxf(density, 0.5)))
			if s.visible:
				var k := st / 2.5
				s.scale = Vector3.ONE * (1.0 + r * 0.5 * k + i * 0.15)
				s.position = Vector3(sin(i * 2.1) * 0.5 * k, 0.6 + st * (0.7 + i * 0.12), cos(i * 1.7) * 0.5 * k)
				(s.material_override as StandardMaterial3D).albedo_color.a = 0.55 * sin(PI * clampf(k * 1.2, 0.0, 1.0)) * (1.0 - k)
		# Electric arcs: jagged lines that flicker for 0.2 s.
		var amm := b.arcs as MultiMesh
		if amm.visible_instance_count > 0:
			if t > 0.2:
				amm.visible_instance_count = 0
			else:
				b.arc_cd = float(b.arc_cd) - dt
				if float(b.arc_cd) <= 0.0:
					b.arc_cd = 0.05
					for a in range(4):
						var p := Vector3(0, 0.4, 0)
						var dir := Vector3(randf_range(-1, 1), randf_range(-0.2, 0.8), randf_range(-1, 1)).normalized()
						for seg in range(5):
							var step := (dir + Vector3(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6), randf_range(-0.6, 0.6))).normalized() * randf_range(0.25, 0.45)
							var mid := p + step * 0.5
							var upv := Vector3.UP if absf(step.normalized().y) < 0.98 else Vector3.RIGHT
							amm.set_instance_transform(a * 5 + seg, Transform3D(Basis.looking_at(step, upv) * Basis.from_scale(Vector3(1, 1, step.length())), mid))
							p += step
