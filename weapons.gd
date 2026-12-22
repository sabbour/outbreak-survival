extends RefCounted

# First-person energy weapons built from cached primitives: chamfered bodies, grips, rails, sights,
# heat sinks, cables, screws, decals, a capacitor window and gloved hands. Each weapon stays under 60 parts.
const World = preload("res://world.gd")

static var _meshes := {}
static var _mats := {}


static func mat(key: String, color: Color, metal: float, rough: float, tex := "", tex_scale := 3.0) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = rough
	if tex != "":
		# Micro-wear: the procedural noise and its normal map, at a fine triplanar scale.
		m.albedo_texture = World._noise_tex(tex)
		m.normal_enabled = true
		m.normal_texture = World._normals[tex]
		m.normal_scale = 0.35
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * tex_scale
	_mats[key] = m
	return m


static func glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.4
	return m


static func _mesh(key: String, make: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = make.call()
	return _meshes[key]


static func _put(parent: Node3D, mesh: Mesh, at: Vector3, m: Material, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, at: Vector3, size: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := _mesh("b%s" % size, func():
		var b := BoxMesh.new()
		b.size = size
		return b)
	return _put(parent, mesh, at, m, rot)


static func bevel(parent: Node3D, at: Vector3, size: Vector3, m: Material, b := 0.007) -> void:
	# A chamfered body: two crossed boxes give stepped edges along the length.
	box(parent, at, Vector3(size.x, size.y - b * 2.0, size.z), m)
	box(parent, at, Vector3(size.x - b * 2.0, size.y, size.z - b), m)


static func cyl(parent: Node3D, at: Vector3, r_top: float, r_bot: float, h: float, m: Material, rot := Vector3.ZERO, seg := 14) -> MeshInstance3D:
	var mesh := _mesh("c%.4f:%.4f:%.4f:%d" % [r_top, r_bot, h, seg], func():
		var c := CylinderMesh.new()
		c.top_radius = r_top
		c.bottom_radius = r_bot
		c.height = h
		c.radial_segments = seg
		c.rings = 1
		return c)
	return _put(parent, mesh, at, m, rot)


static func sph(parent: Node3D, at: Vector3, r: float, m: Material, scl := Vector3.ONE) -> MeshInstance3D:
	var mesh := _mesh("s%.4f" % r, func():
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = 14
		s.rings = 7
		return s)
	return _put(parent, mesh, at, m, Vector3.ZERO, scl)


static func cap(parent: Node3D, at: Vector3, r: float, h: float, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mesh := _mesh("p%.4f:%.4f" % [r, h], func():
		var c := CapsuleMesh.new()
		c.radius = r
		c.height = h
		c.radial_segments = 10
		c.rings = 3
		return c)
	return _put(parent, mesh, at, m, rot)


static func rod(parent: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> MeshInstance3D:
	var d := b - a
	var mi := cyl(parent, (a + b) * 0.5, r, r, 1.0, m, Vector3.ZERO, 8)
	mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1, d.length(), 1)), (a + b) * 0.5)
	return mi


static func rail_teeth(parent: Node3D, y: float, z0: float, z1: float, count: int, m: Material) -> void:
	box(parent, Vector3(0, y, (z0 + z1) * 0.5), Vector3(0.026, 0.006, absf(z1 - z0)), m)
	for k in range(count):
		box(parent, Vector3(0, y + 0.006, lerpf(z0, z1, (k + 0.5) / count)), Vector3(0.03, 0.006, 0.008), m)


static func screws(parent: Node3D, pts: Array, m: Material) -> void:
	for p in pts:
		cyl(parent, p, 0.0035, 0.0035, 0.003, m, Vector3(0, 0, PI / 2.0), 8)


static func decal(parent: Node3D, at: Vector3, m_a: Material, m_b: Material) -> void:
	# A small warning stripe on the left side.
	box(parent, at, Vector3(0.002, 0.008, 0.03), m_a)
	box(parent, at + Vector3(0, -0.009, 0), Vector3(0.002, 0.006, 0.03), m_b)


static func right_hand(grip: Node3D, glove_m: Material, sleeve_m: Material, cuff_m: Material) -> void:
	# Gloved hand wrapped around the grip, a cuff and the sleeve to the lower right of the view.
	cap(grip, Vector3(0.008, -0.062, 0.016), 0.033, 0.11, glove_m)
	for k in range(3):
		cap(grip, Vector3(0.0, -0.036 - k * 0.03, -0.036), 0.013, 0.07, glove_m, Vector3(0, 0, PI / 2.0))
	cap(grip, Vector3(-0.03, -0.004, -0.012), 0.012, 0.06, glove_m, Vector3(1.0, 0, 0.2))
	cyl(grip, Vector3(0.012, -0.12, 0.05), 0.04, 0.042, 0.04, cuff_m, Vector3(0.9, 0, -0.1))
	rod(grip, Vector3(0.014, -0.125, 0.055), Vector3(0.05, -0.3, 0.36), 0.045, sleeve_m)


static func support_hand(parent: Node3D, at: Vector3, glove_m: Material, sleeve_m: Material, cuff_m: Material) -> void:
	# Left hand under the foregrip, with the sleeve to the lower left.
	cap(parent, at + Vector3(0, -0.022, 0), 0.03, 0.09, glove_m, Vector3(PI / 2.0, 0, 0))
	for k in range(2):
		cap(parent, at + Vector3(0.026, -0.004 + k * 0.0, -0.02 + k * 0.03), 0.011, 0.05, glove_m, Vector3(0, 0, 0.3))
	cyl(parent, at + Vector3(-0.03, -0.05, 0.03), 0.036, 0.038, 0.035, cuff_m, Vector3(0.7, 0, 0.8))
	rod(parent, at + Vector3(-0.035, -0.055, 0.035), at + Vector3(-0.22, -0.28, 0.3), 0.042, sleeve_m)


static func build_all(hand: Node3D, tints: Array) -> Dictionary:
	var gun := mat("gunmetal", Color("#4a5157"), 0.8, 0.35, "concrete", 4.0)
	var dark := mat("darkmetal", Color("#2a3034"), 0.75, 0.42, "concrete", 5.0)
	var poly := mat("polymer", Color("#2c3134"), 0.0, 0.7, "ground", 6.0)
	var rubber := mat("rubber", Color("#202325"), 0.0, 0.95, "ground", 9.0)
	var glove := mat("glove", Color("#34302a"), 0.0, 0.85, "ground", 7.0)
	var sleeve := mat("sleeve", Color("#323b34"), 0.0, 1.0, "wall", 5.0)
	var cuff := mat("cuff", Color("#282b27"), 0.0, 0.9)
	var screw := mat("screw", Color("#9aa1a6"), 0.9, 0.3)
	var amber := mat("decal_amber", Color("#d9a441"), 0.2, 0.6)
	var stripe := mat("decal_dark", Color("#24282a"), 0.2, 0.6)
	var frame := mat("frame", Color("#23282b"), 0.6, 0.5)
	var cable := mat("cable", Color("#1e2224"), 0.0, 0.6)
	var glass := mat("glass", Color("#7fa7c8"), 1.0, 0.05)
	var anod := [mat("anod0", Color("#2f5d73"), 0.7, 0.4), mat("anod1", Color("#2f5a52"), 0.7, 0.4),
		mat("anod2", Color("#4a3f6b"), 0.7, 0.4), mat("anod3", Color("#6b4a2f"), 0.7, 0.4)]
	var out := {"models": [], "cap_mats": [], "coil_mats": [], "heat_mats": [], "slides": [], "cells": [], "coils": [],
		"muzzles": [], "arcs": []}
	for w in range(4):
		var tint: Color = tints[w]
		var cap_m := glow(tint, 1.5)
		var coil_m := glow(tint.lightened(0.2), 0.4)
		var heat_m := glow(Color("#ff6a2a"), 0.0)
		var m := Node3D.new()
		hand.add_child(m)
		var slide := Node3D.new()
		m.add_child(slide)
		var cell := Node3D.new()
		m.add_child(cell)
		var coil := Node3D.new()
		m.add_child(coil)
		var arcs: Array[MeshInstance3D] = []
		var muzzle := Vector3.ZERO
		var grip := Node3D.new()
		m.add_child(grip)
		grip.rotation.x = 0.28
		match w:
			0:
				# Ion Pistol: compact sidearm, top-slide emitter, side charge window.
				grip.position = Vector3(0, -0.004, 0.052)
				bevel(slide, Vector3(0, 0.058, -0.045), Vector3(0.062, 0.052, 0.235), gun)
				for k in range(4):
					box(slide, Vector3(0, 0.0845, 0.045 - k * 0.012), Vector3(0.056, 0.004, 0.005), dark)
				for k in range(4):
					box(slide, Vector3(0, 0.088, -0.06 - k * 0.022), Vector3(0.05, 0.01, 0.006), gun)
				box(slide, Vector3(-0.016, 0.092, 0.063), Vector3(0.012, 0.012, 0.01), dark)
				box(slide, Vector3(0.016, 0.092, 0.063), Vector3(0.012, 0.012, 0.01), dark)
				box(slide, Vector3(0, 0.091, -0.152), Vector3(0.008, 0.014, 0.01), dark)
				sph(slide, Vector3(0, 0.099, -0.152), 0.003, glow(Color("#7dff8a"), 1.5))
				cyl(slide, Vector3(0, 0.058, -0.165), 0.024, 0.026, 0.02, dark, Vector3(PI / 2.0, 0, 0))
				cyl(slide, Vector3(0, 0.058, -0.17), 0.013, 0.013, 0.016, coil_m, Vector3(PI / 2.0, 0, 0))
				for k in range(2):
					cyl(coil, Vector3(0, 0.058, -0.13 - k * 0.018), 0.028, 0.028, 0.006, coil_m, Vector3(PI / 2.0, 0, 0))
				box(slide, Vector3(-0.0315, 0.05, -0.11), Vector3(0.003, 0.012, 0.07), heat_m)
				bevel(m, Vector3(0, 0.016, -0.035), Vector3(0.058, 0.036, 0.2), poly)
				rail_teeth(m, -0.005, -0.08, -0.13, 3, dark)
				bevel(grip, Vector3(0, -0.065, 0), Vector3(0.05, 0.13, 0.062), rubber)
				for k in range(3):
					cyl(grip, Vector3(0, -0.035 - k * 0.032, -0.032), 0.011, 0.011, 0.052, poly, Vector3(0, 0, PI / 2.0), 10)
				box(m, Vector3(0, -0.02, -0.025), Vector3(0.012, 0.01, 0.06), poly)
				box(m, Vector3(0, -0.006, -0.054), Vector3(0.012, 0.03, 0.01), poly)
				box(m, Vector3(0, -0.006, -0.014), Vector3(0.007, 0.024, 0.007), screw, Vector3(0.3, 0, 0))
				box(m, Vector3(-0.031, 0.022, -0.06), Vector3(0.004, 0.022, 0.07), frame)
				box(m, Vector3(-0.0335, 0.022, -0.06), Vector3(0.002, 0.014, 0.058), cap_m)
				box(cell, Vector3(0, -0.118, 0.07), Vector3(0.04, 0.03, 0.05), anod[w], Vector3(0.28, 0, 0))
				box(cell, Vector3(0, -0.1, 0.064), Vector3(0.03, 0.006, 0.04), cap_m, Vector3(0.28, 0, 0))
				screws(m, [Vector3(-0.03, 0.01, 0.02), Vector3(-0.03, 0.01, -0.1), Vector3(-0.032, 0.04, 0.03)], screw)
				decal(slide, Vector3(-0.0315, 0.07, 0.01), amber, stripe)
				rod(m, Vector3(-0.031, 0.004, -0.02), Vector3(-0.031, 0.03, -0.15), 0.0035, cable)
				muzzle = Vector3(0, 0.058, -0.185)
			1:
				# Arc Blaster: chunky body, twin prongs and exposed coils that arc between them.
				grip.position = Vector3(0, -0.02, 0.07)
				bevel(m, Vector3(0, 0.045, -0.05), Vector3(0.1, 0.085, 0.24), gun)
				bevel(m, Vector3(0, -0.005, -0.04), Vector3(0.086, 0.03, 0.2), poly)
				for k in range(5):
					box(m, Vector3(0, 0.094, -0.0 - k * 0.026), Vector3(0.08, 0.014, 0.006), gun)
				for sx in [-0.032, 0.032]:
					bevel(m, Vector3(sx, 0.07, -0.25), Vector3(0.018, 0.022, 0.16), anod[w], 0.004)
					sph(m, Vector3(sx, 0.07, -0.335), 0.012, coil_m)
				cyl(m, Vector3(0, 0.07, -0.255), 0.011, 0.011, 0.12, dark, Vector3(PI / 2.0, 0, 0), 10)
				for k in range(4):
					cyl(coil, Vector3(0, 0.07, -0.205 - k * 0.03), 0.02, 0.02, 0.008, coil_m, Vector3(PI / 2.0, 0, 0))
				var arc_m := glow(tint.lightened(0.5), 4.0)
				for k in range(3):
					var a := box(m, Vector3(0, 0.07, -0.33), Vector3(0.004, 0.004, 0.064), arc_m, Vector3(0, PI / 2.0, 0))
					a.visible = false
					arcs.append(a)
				box(m, Vector3(-0.0505, 0.05, -0.12), Vector3(0.003, 0.014, 0.1), heat_m)
				bevel(m, Vector3(0, -0.012, -0.2), Vector3(0.07, 0.04, 0.09), poly)
				for k in range(3):
					box(m, Vector3(0, -0.034, -0.17 - k * 0.028), Vector3(0.072, 0.006, 0.01), rubber)
				bevel(grip, Vector3(0, -0.06, 0), Vector3(0.05, 0.12, 0.062), rubber)
				for k in range(2):
					cyl(grip, Vector3(0, -0.04 - k * 0.034, -0.032), 0.011, 0.011, 0.052, poly, Vector3(0, 0, PI / 2.0), 10)
				box(m, Vector3(0, -0.03, 0.03), Vector3(0.012, 0.01, 0.06), poly)
				box(m, Vector3(0, -0.018, -0.0), Vector3(0.012, 0.026, 0.01), poly)
				box(m, Vector3(0, -0.02, 0.035), Vector3(0.007, 0.022, 0.007), screw, Vector3(0.3, 0, 0))
				box(m, Vector3(0, 0.02, 0.13), Vector3(0.03, 0.06, 0.12), poly)
				box(m, Vector3(0, 0.0, 0.195), Vector3(0.05, 0.1, 0.02), rubber)
				box(m, Vector3(-0.051, 0.045, -0.04), Vector3(0.004, 0.03, 0.08), frame)
				box(m, Vector3(-0.0535, 0.045, -0.04), Vector3(0.002, 0.02, 0.068), cap_m)
				cyl(cell, Vector3(0.056, 0.045, -0.05), 0.017, 0.017, 0.1, anod[w], Vector3(PI / 2.0, 0, 0), 12)
				cyl(cell, Vector3(0.056, 0.045, -0.103), 0.012, 0.012, 0.008, cap_m, Vector3(PI / 2.0, 0, 0), 12)
				rod(m, Vector3(-0.05, 0.02, 0.02), Vector3(-0.034, 0.06, -0.18), 0.004, cable)
				rod(m, Vector3(0.05, 0.02, 0.02), Vector3(0.034, 0.06, -0.18), 0.004, cable)
				screws(m, [Vector3(-0.05, 0.075, 0.04), Vector3(-0.05, 0.075, -0.14), Vector3(-0.05, 0.015, -0.12)], screw)
				decal(m, Vector3(-0.051, 0.075, -0.06), amber, stripe)
				support_hand(m, Vector3(0, -0.035, -0.2), glove, sleeve, cuff)
				muzzle = Vector3(0, 0.07, -0.35)
			2:
				# Pulse Carbine: bullpup with a ribbed shroud, a cell magazine behind the grip and a red-dot sight.
				grip.position = Vector3(0, -0.005, -0.06)
				bevel(m, Vector3(0, 0.04, -0.02), Vector3(0.075, 0.09, 0.42), poly)
				bevel(m, Vector3(0, 0.095, -0.05), Vector3(0.06, 0.02, 0.3), gun, 0.005)
				box(m, Vector3(0, 0.03, 0.195), Vector3(0.07, 0.1, 0.018), rubber)
				box(m, Vector3(0, 0.09, 0.13), Vector3(0.05, 0.02, 0.1), poly)
				cyl(m, Vector3(0, 0.05, -0.33), 0.026, 0.026, 0.2, gun, Vector3(PI / 2.0, 0, 0))
				for k in range(5):
					cyl(m, Vector3(0, 0.05, -0.26 - k * 0.035), 0.03, 0.03, 0.012, dark if k % 2 == 0 else gun, Vector3(PI / 2.0, 0, 0))
				cyl(m, Vector3(0, 0.05, -0.435), 0.022, 0.026, 0.014, dark, Vector3(PI / 2.0, 0, 0))
				cyl(coil, Vector3(0, 0.05, -0.44), 0.012, 0.012, 0.012, coil_m, Vector3(PI / 2.0, 0, 0))
				rail_teeth(m, 0.108, 0.03, -0.17, 6, dark)
				box(m, Vector3(0, 0.124, -0.06), Vector3(0.03, 0.012, 0.05), dark)
				bevel(m, Vector3(0, 0.148, -0.06), Vector3(0.036, 0.034, 0.05), gun, 0.005)
				sph(m, Vector3(0, 0.148, -0.087), 0.012, glass, Vector3(1, 1, 0.3))
				sph(m, Vector3(0, 0.15, -0.05), 0.003, glow(Color("#ff3b2e"), 3.0))
				box(m, Vector3(-0.039, 0.05, -0.21), Vector3(0.003, 0.012, 0.07), heat_m)
				for k in range(4):
					box(m, Vector3(-0.04, 0.03 + k * 0.012, -0.2), Vector3(0.008, 0.004, 0.05), gun)
				bevel(grip, Vector3(0, -0.06, 0), Vector3(0.048, 0.12, 0.06), rubber)
				for k in range(2):
					cyl(grip, Vector3(0, -0.04 - k * 0.034, -0.031), 0.011, 0.011, 0.05, poly, Vector3(0, 0, PI / 2.0), 10)
				box(m, Vector3(0, -0.012, -0.1), Vector3(0.012, 0.01, 0.06), poly)
				box(m, Vector3(0, 0.0, -0.13), Vector3(0.012, 0.026, 0.01), poly)
				box(m, Vector3(0, -0.002, -0.09), Vector3(0.007, 0.022, 0.007), screw, Vector3(0.3, 0, 0))
				bevel(cell, Vector3(0, -0.038, 0.07), Vector3(0.05, 0.08, 0.06), anod[w], 0.005)
				box(cell, Vector3(-0.026, -0.03, 0.07), Vector3(0.002, 0.05, 0.03), cap_m)
				box(m, Vector3(-0.039, 0.05, 0.0), Vector3(0.002, 0.014, 0.1), cap_m)
				rod(m, Vector3(-0.038, 0.02, 0.06), Vector3(-0.034, 0.04, -0.22), 0.004, cable)
				screws(m, [Vector3(-0.038, 0.075, 0.12), Vector3(-0.038, 0.075, -0.12), Vector3(-0.038, 0.01, 0.15)], screw)
				decal(m, Vector3(-0.0385, 0.07, 0.04), amber, stripe)
				support_hand(m, Vector3(0, 0.02, -0.3), glove, sleeve, cuff)
				muzzle = Vector3(0, 0.05, -0.45)
			3:
				# Rail Rifle: long rails, a magnetic coil stack, a scope with a glossy lens and a bipod stub.
				grip.position = Vector3(0, -0.012, 0.03)
				bevel(m, Vector3(0, 0.035, -0.05), Vector3(0.07, 0.08, 0.3), gun)
				for sx in [-0.026, 0.026]:
					box(m, Vector3(sx, 0.055, -0.36), Vector3(0.012, 0.03, 0.4), anod[w])
				box(m, Vector3(0, 0.055, -0.36), Vector3(0.012, 0.008, 0.38), cap_m)
				for k in range(6):
					cyl(coil, Vector3(0, 0.055, -0.22 - k * 0.055), 0.042, 0.042, 0.012, coil_m, Vector3(PI / 2.0, 0, 0))
				box(m, Vector3(0, 0.03, -0.36), Vector3(0.05, 0.012, 0.36), dark)
				box(m, Vector3(-0.034, 0.045, -0.2), Vector3(0.003, 0.012, 0.08), heat_m)
				cyl(m, Vector3(0, 0.118, -0.06), 0.02, 0.02, 0.2, dark, Vector3(PI / 2.0, 0, 0))
				cyl(m, Vector3(0, 0.118, -0.17), 0.029, 0.021, 0.04, dark, Vector3(PI / 2.0, 0, 0))
				cyl(m, Vector3(0, 0.118, 0.05), 0.021, 0.026, 0.03, dark, Vector3(PI / 2.0, 0, 0))
				sph(m, Vector3(0, 0.118, -0.19), 0.026, glass, Vector3(1, 1, 0.25))
				sph(m, Vector3(0, 0.118, 0.066), 0.02, glass, Vector3(1, 1, 0.25))
				for z in [-0.11, 0.0]:
					box(m, Vector3(0, 0.092, z), Vector3(0.022, 0.03, 0.02), gun)
				box(m, Vector3(0, 0.035, 0.12), Vector3(0.02, 0.05, 0.14), poly)
				box(m, Vector3(0, 0.075, 0.12), Vector3(0.026, 0.012, 0.12), poly)
				box(m, Vector3(0, -0.01, 0.13), Vector3(0.02, 0.012, 0.1), poly)
				box(m, Vector3(0, 0.03, 0.2), Vector3(0.05, 0.11, 0.02), rubber)
				for sx in [-0.012, 0.012]:
					cyl(m, Vector3(sx, 0.02, -0.5), 0.006, 0.006, 0.12, dark, Vector3(PI / 2.0 - 0.15, 0, 0), 8)
				bevel(grip, Vector3(0, -0.06, 0), Vector3(0.048, 0.12, 0.06), rubber)
				cyl(grip, Vector3(0, -0.045, -0.031), 0.011, 0.011, 0.05, poly, Vector3(0, 0, PI / 2.0), 10)
				box(m, Vector3(0, -0.02, -0.01), Vector3(0.012, 0.01, 0.06), poly)
				box(m, Vector3(0, -0.006, -0.04), Vector3(0.012, 0.026, 0.01), poly)
				box(m, Vector3(0, -0.008, 0.0), Vector3(0.007, 0.022, 0.007), screw, Vector3(0.3, 0, 0))
				bevel(cell, Vector3(0, -0.02, -0.08), Vector3(0.044, 0.06, 0.05), anod[w], 0.005)
				box(cell, Vector3(-0.0225, -0.015, -0.08), Vector3(0.002, 0.04, 0.026), cap_m)
				for k in range(4):
					box(m, Vector3(0, 0.078, -0.13 - k * 0.02), Vector3(0.06, 0.008, 0.006), gun)
				rod(m, Vector3(-0.034, 0.02, -0.02), Vector3(-0.028, 0.05, -0.2), 0.004, cable)
				screws(m, [Vector3(-0.035, 0.06, 0.06), Vector3(-0.035, 0.06, -0.15), Vector3(-0.035, 0.0, -0.12)], screw)
				decal(m, Vector3(-0.0355, 0.06, -0.04), amber, stripe)
				support_hand(m, Vector3(0, 0.012, -0.28), glove, sleeve, cuff)
				muzzle = Vector3(0, 0.055, -0.57)
		right_hand(grip, glove, sleeve, cuff)
		out.models.append(m)
		out.cap_mats.append(cap_m)
		out.coil_mats.append(coil_m)
		out.heat_mats.append(heat_m)
		out.slides.append(slide)
		out.cells.append(cell)
		out.coils.append(coil)
		out.muzzles.append(muzzle)
		out.arcs.append(arcs)
	return out


static func left_arm(arm: Node3D) -> StandardMaterial3D:
	# Left arm for grenade throws and the Repulse Pulse: sleeve, cuff, glove and a glowing gauntlet.
	var glove := mat("glove", Color("#34302a"), 0.0, 0.85, "ground", 7.0)
	var sleeve := mat("sleeve", Color("#323b34"), 0.0, 1.0, "wall", 5.0)
	var plate := mat("gunmetal", Color("#4a5157"), 0.8, 0.35, "concrete", 4.0)
	var gauntlet := glow(Color("#9fe8ff"), 0.6)
	rod(arm, Vector3(0, -0.02, 0.06), Vector3(0.02, -0.2, 0.42), 0.045, sleeve)
	cyl(arm, Vector3(0, -0.01, 0.04), 0.042, 0.044, 0.06, plate, Vector3(PI / 2.0 - 0.3, 0, 0))
	cyl(arm, Vector3(0, -0.005, 0.015), 0.046, 0.046, 0.012, gauntlet, Vector3(PI / 2.0 - 0.3, 0, 0))
	box(arm, Vector3(0, 0.01, -0.03), Vector3(0.075, 0.07, 0.03), glove)
	for k in range(4):
		cap(arm, Vector3(-0.027 + k * 0.018, 0.06, -0.035), 0.009, 0.05, glove)
	cap(arm, Vector3(0.045, 0.012, -0.03), 0.01, 0.045, glove, Vector3(0, 0, -0.8))
	sph(arm, Vector3(0, 0.012, -0.05), 0.018, gauntlet)
	return gauntlet
