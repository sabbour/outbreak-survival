extends CanvasLayer

var game
var primary := Rect2()
var endless := Rect2()
var restart := Rect2()
var sens := Rect2()
var gfx := Rect2()
var diff := Rect2()
var inv := Rect2()
var controls := Rect2()
var assist := Rect2()
var title_rects: Array = []
var title_sel := 0
var hit_mark := 0.0
var kill_mark := 0.0
var crit_mark := 0.0
var panel: Instrument

func _ready() -> void:
	panel = Instrument.new()
	panel.hud = self
	add_child(panel)

func action_at(at: Vector2) -> String:
	var keys := panel.controls()
	for key in keys:
		if keys[key].has_point(at):
			return key
	return ""

class Instrument extends Node2D:
	const INK := Color("#121b1e")
	const PAPER := Color("#efe8d5")
	const AMBER := Color("#f0ba72")
	const MUTED := Color("#abb9ad")
	const RED := Color("#ff8e78")
	const CRIMSON := Color("#d93829")
	const GREEN := Color("#6de39b")
	const STATIC := Color("#9feaff")
	const STUN := Color("#8a9196")
	const GOLD := Color("#ffd24a")
	const DIFF_COLORS := [Color("#6de39b"), Color("#efe8d5"), Color("#f0ba72"), Color("#ff5a4a")]
	var scan_tex: ImageTexture
	var glitch_frames := 0
	var glitch_cd := 3.0
	var glitch_off := 4.0
	var last_hover := -1

	func _ready() -> void:
		texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		var img := Image.create_empty(4, 3, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for x in range(4):
			img.set_pixel(x, 0, Color(0, 0, 0, 0.28))
		scan_tex = ImageTexture.create_from_image(img)

	var hud
	var font := ThemeDB.fallback_font
	var map_c := Vector2.ZERO
	var map_r := 60.0
	var map_k := 1.0
	var map_o := Vector2.ZERO
	var map_f := Vector2.UP
	var map_x := Vector2.RIGHT
	var map_data := {}
	var map_age := 99.0

	func _process(delta: float) -> void:
		hud.hit_mark = maxf(hud.hit_mark - delta, 0)
		hud.kill_mark = maxf(hud.kill_mark - delta, 0)
		hud.crit_mark = maxf(hud.crit_mark - delta, 0)
		# Title glitch: 1-3 frames every few seconds.
		glitch_frames = maxi(0, glitch_frames - 1)
		glitch_cd -= delta
		if glitch_cd <= 0.0:
			glitch_cd = randf_range(5.0, 9.0)
			glitch_frames = randi_range(1, 2)
			glitch_off = randf_range(2.0, 3.0)
		for i in range(slide.size()):
			slide[i] = move_toward(float(slide[i]), 10.0 if hud.title_sel == i else 0.0, delta * 90.0)
		var g = hud.game
		if g != null and g.phase == "ready" and not g.paused and not g.touch:
			var mp_pos := get_local_mouse_position()
			var over := -1
			for i in range(hud.title_rects.size()):
				if (hud.title_rects[i] as Rect2).has_point(mp_pos):
					over = i
			if over >= 0 and over != last_hover and over != hud.title_sel:
				hud.title_sel = over
				g.play("tick")
			last_hover = over
		queue_redraw()

	func screen() -> Vector2:
		return get_viewport_rect().size

	func controls() -> Dictionary:
		# Touch layout: big Fire bottom right, a second column, a wide third column, and a small row of extras.
		# The center and the upper right stay clear for look drags.
		var s := screen()
		var g = hud.game
		if not g.touch:
			return {}
		var keys := {}
		keys["Pause"] = Rect2(s.x - 70, 10, 58, 40)
		var fire_c := Vector2(s.x - 88, s.y - 92)
		keys["Fire"] = Rect2(fire_c - Vector2(62, 62), Vector2(124, 124))
		var c2 := s.x - 236
		keys["Jump"] = Rect2(c2, s.y - 74, 78, 58)
		keys["Pulse"] = Rect2(s.x - 148, s.y - 214, 104, 50)
		if g.build.active:
			# Build mode: Fire places the piece. Rotate turns it. The item strip replaces the bottom row.
			keys["Rotate"] = Rect2(c2, s.y - 140, 78, 56)
			keys["Build"] = Rect2(c2, s.y - 206, 78, 56)
			var n: int = g.build.ITEMS.size()
			var x0 := 176.0
			var w := minf(96.0, (c2 - 8.0 - x0) / n - 4.0)
			for i in range(n):
				keys["Build%d" % i] = Rect2(x0 + i * (w + 4.0), s.y - 66, w, 56)
			return keys
		keys["Grenade"] = Rect2(c2, s.y - 140, 78, 56)
		if g.weapon == g.Weapon.RAIL:
			keys["Scope"] = Rect2(c2, s.y - 206, 78, 56)
		var c3 := s.x - 398
		keys["Swap"] = Rect2(c3, s.y - 74, 152, 58)
		if g.touch_action() != "":
			keys["Action"] = Rect2(c3, s.y - 140, 152, 56)
		var extras := ["Light", "Heal", "Crouch", "Help"]
		if g.mode == "campaign":
			extras = ["Build", "Light", "Heal", "Crouch", "Help"]
		var x0 := 184.0
		var row := x0 + extras.size() * 64.0 <= c3 - 8.0
		var cols := maxi(2, int((c3 - 8.0 - 176.0) / 62.0))
		for i in range(extras.size()):
			if row:
				keys[extras[i]] = Rect2(x0 + i * 64.0, s.y - 56, 58, 42)
			else:
				keys[extras[i]] = Rect2(176.0 + (i % cols) * 62.0, s.y - 100.0 + float(i / cols) * 46.0, 56, 40)
		return keys

	func text(at: Vector2, value: String, size: int, color := PAPER) -> void:
		draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

	func center(at: Vector2, value: String, size: int, color := PAPER) -> void:
		text(at - Vector2(font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0, 0), value, size, color)

	func plate(rect: Rect2, alpha := 0.91) -> void:
		draw_rect(rect, Color(INK, alpha))
		draw_rect(rect, Color(MUTED, 0.42), false, 1)

	func button(rect: Rect2, label: String, selected := false, size := 17) -> void:
		if selected:
			draw_rect(rect, AMBER)
		else:
			plate(rect, 0.82)
		center(rect.get_center() + Vector2(0, size * 0.36), label, size, INK if selected else PAPER)

	func eye(at: Vector2, level: int, hidden: bool, t: float) -> void:
		# Awareness: red open eye when hunted, amber when searched for, a shut line when hidden.
		var tint := MUTED
		var open := 0.55
		if level == 2:
			tint = CRIMSON.lerp(RED, 0.5 + 0.5 * sin(t * 10.0))
			open = 1.0
		elif level == 1:
			tint = AMBER
			open = 0.75
		elif hidden:
			tint = GREEN
			open = 0.0
		var pts := PackedVector2Array()
		for i in range(13):
			var x := -14.0 + i * (28.0 / 12.0)
			pts.append(at + Vector2(x, -sqrt(maxf(0.0, 1.0 - pow(x / 14.0, 2))) * 8.0 * open))
		for i in range(13):
			var x := 14.0 - i * (28.0 / 12.0)
			pts.append(at + Vector2(x, sqrt(maxf(0.0, 1.0 - pow(x / 14.0, 2))) * 8.0 * open))
		pts.append(pts[0])
		draw_polyline(pts, tint, 2.0, true)
		if open > 0.1:
			draw_circle(at, 3.6 * open + 0.6, tint)

	func meter(at: Vector2, label: String, value: float, tint: Color, width := 154.0, size := 14) -> void:
		text(at, label, size, MUTED)
		text(at + Vector2(width - 27, 0), "%03d" % ceilf(value), size, PAPER)
		draw_rect(Rect2(at + Vector2(0, 6), Vector2(width, 4)), Color(MUTED, 0.22))
		draw_rect(Rect2(at + Vector2(0, 6), Vector2(width * clampf(value, 0.0, 100.0) / 100.0, 4)), tint)

	func hexagon(c: Vector2, r: float, color: Color) -> void:
		var pts := PackedVector2Array()
		for i in range(7):
			var a := TAU * i / 6.0 + PI / 6.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		draw_polyline(pts, color, 1.0)

	# ------------------------------------------------------------ Screen effects

	func screen_effects(g, s: Vector2) -> void:
		var t: float = g.elapsed
		if g.has_power("nightvision"):
			# Image intensifier: green wash, scanlines, grain.
			draw_rect(Rect2(Vector2.ZERO, s), Color(0.2, 1.0, 0.35, 0.08))
			var y := fmod(t * 40.0, 4.0)
			while y < s.y:
				draw_line(Vector2(0, y), Vector2(s.x, y), Color(0.0, 0.08, 0.02, 0.18), 1.0)
				y += 4.0
			for i in range(90):
				draw_rect(Rect2(Vector2(randf() * s.x, randf() * s.y), Vector2(2, 2)), Color(0.7, 1.0, 0.75, 0.12))
			var band := fmod(t * 0.35, 1.0) * s.y
			draw_rect(Rect2(0, band, s.x, 18), Color(0.5, 1.0, 0.6, 0.05))
		if g.has_power("cloak"):
			draw_rect(Rect2(Vector2.ZERO, s), Color(0.55, 0.45, 1.0, 0.05))
			draw_rect(Rect2(Vector2(4, 4), s - Vector2(8, 8)), Color(Color("#b9a6ff"), 0.22 + 0.08 * sin(t * 5.0)), false, 6)
		if g.shield_hp > 0.0 or g.shield_flash > 0.0:
			var a: float = 0.07 + 0.04 * sin(t * 3.0) + g.shield_flash * 0.45
			var step := 34.0
			var cols := int(s.x / step) + 2
			var rows := int(s.y / (step * 0.866)) + 2
			for r in range(rows):
				for q in range(cols):
					var c := Vector2(q * step + (step * 0.5 if r % 2 == 1 else 0.0), r * step * 0.866)
					var edge := minf(minf(c.x, s.x - c.x), minf(c.y, s.y - c.y))
					if edge > 70.0:
						continue
					var k := 1.0 - edge / 70.0
					var shimmer := 0.5 + 0.5 * sin(t * 4.0 + q * 0.7 + r * 1.3)
					hexagon(c, step * 0.5, Color(Color("#5ff2ff"), a * k * (0.5 + shimmer)))
		if g.blast_flash > 0.0:
			# Close blast: a white flash with cyan and amber fringes.
			var bk: float = g.blast_flash
			draw_rect(Rect2(Vector2.ZERO, s), Color(1, 0.97, 0.9, 0.5 * bk))
			draw_rect(Rect2(Vector2(-6, 0), s), Color(STATIC, 0.12 * bk), false, 14)
			draw_rect(Rect2(Vector2(6, 0), s), Color(AMBER, 0.12 * bk), false, 14)
		if g.pulse_lines > 0.0:
			# Repulse Pulse: brief radial distortion lines.
			var pk: float = g.pulse_lines / 0.35
			var c := s * 0.5
			for i in range(18):
				var a: float = TAU * i / 18.0 + g.elapsed
				var d := Vector2(cos(a), sin(a))
				var r0 := s.y * (0.18 + (1.0 - pk) * 0.4)
				draw_line(c + d * r0, c + d * (r0 + s.y * 0.12), Color(STATIC, 0.35 * pk), 2.0)
		if g.emp_flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, s), Color(Color("#d8f6ff"), g.emp_flash * 0.65))
		if g.hp < 35:
			# Warm low-power tint. It reads as an overheated suit, not as a wound.
			var warm := 0.1 + 0.06 * sin(t * 6.0)
			draw_rect(Rect2(Vector2(0, 0), s), Color(Color("#ff9a3a"), warm), false, 34)
		if g.hurt > 0.02:
			# Hit: static-glitch edges with cyan and white flicker and scanline jitter.
			var k: float = g.hurt
			var col := STATIC if randf() < 0.6 else Color.WHITE
			draw_rect(Rect2(Vector2(4, 4), s - Vector2(8, 8)), Color(col, 0.4 * k), false, 3.0 + 10.0 * k)
			for i in range(int(6 + 16 * k)):
				var y := randf() * s.y
				var w := s.x * randf_range(0.12, 0.5)
				var left := randf() < 0.5
				var x := (0.0 if left else s.x - w) + randf_range(-40.0, 40.0) * k
				draw_rect(Rect2(Vector2(x, y), Vector2(w, randf_range(1.0, 4.0))), Color(STATIC if randf() < 0.6 else PAPER, 0.28 * k))
			for i in range(int(60 * k)):
				var p := Vector2(randf() * s.x, randf() * s.y)
				if absf(p.x - s.x * 0.5) < s.x * 0.3 and absf(p.y - s.y * 0.5) < s.y * 0.28:
					continue
				draw_rect(Rect2(p, Vector2(3, 2)), Color(PAPER, 0.45 * k))

	# ------------------------------------------------------------ Minimap

	func mp(p: Vector2) -> Vector2:
		var rel := p - map_o
		return map_c + Vector2(rel.dot(map_x), -rel.dot(map_f)) * map_k

	func clamp_in(p: Vector2, inset := 0.0) -> Vector2:
		var d := p - map_c
		var lim := map_r - inset
		return map_c + d.limit_length(lim)

	func clip_seg(a: Vector2, b: Vector2) -> PackedVector2Array:
		var out := PackedVector2Array()
		var d := b - a
		var f := a - map_c
		var A := d.dot(d)
		if A < 0.0001:
			return out
		var B := 2.0 * f.dot(d)
		var C := f.dot(f) - map_r * map_r
		var disc := B * B - 4.0 * A * C
		if disc <= 0.0:
			return out
		var sq := sqrt(disc)
		var t0 := clampf((-B - sq) / (2.0 * A), 0.0, 1.0)
		var t1 := clampf((-B + sq) / (2.0 * A), 0.0, 1.0)
		if t1 - t0 < 0.0001:
			return out
		out.append(a + d * t0)
		out.append(a + d * t1)
		return out

	func map_rect(f: Dictionary) -> void:
		var p: Vector2 = f.p
		var sz: Vector2 = f.s
		if (mp(p) - map_c).length() > map_r + maxf(sz.x, sz.y) * map_k:
			return
		var yaw: float = f.yaw
		var cs := cos(yaw)
		var sn := sin(yaw)
		var pts := PackedVector2Array()
		for corner in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
			var l: Vector2 = corner * sz
			var w := p + Vector2(l.x * cs + l.y * sn, -l.x * sn + l.y * cs)
			pts.append(clamp_in(mp(w)))
		var fill := Color("#4c5b5e", 0.9)
		var edge := Color(MUTED, 0.55)
		match String(f.c):
			"shelter":
				fill = Color("#5a4a30", 0.95)
				edge = AMBER
			"ditch":
				# Drainage channel: low and walkable, shown as a blue-gray band.
				fill = Color("#22343a", 0.95)
				edge = Color("#4f6f7a", 0.8)
			"bridge":
				fill = Color("#7d5f3e", 0.95)
				edge = Color("#7d5f3e")
			"safehouse":
				fill = Color("#1f4a32", 0.95)
				edge = GREEN
			"cover":
				fill = Color("#8a8f86", 0.85)
				edge = Color("#8a8f86", 0.0)
		if Geometry2D.triangulate_polygon(pts).is_empty():
			return
		draw_colored_polygon(pts, fill)
		if edge.a > 0.0:
			var loop := pts.duplicate()
			loop.append(pts[0])
			draw_polyline(loop, edge, 1.0)

	func map_icon(kind: String, at: Vector2, dim: bool, t: float, tint := Color.WHITE) -> void:
		var a := 0.45 if dim else 1.0
		match kind:
			"clinic", "garage", "outpost":
				var col := Color(GREEN if kind == "clinic" else (AMBER if kind == "garage" else Color("#8fb3c9")), a)
				draw_circle(at, 7.5, Color(INK, 0.9))
				draw_arc(at, 7.5, 0, TAU, 16, col, 1.5, true)
				center(at + Vector2(0, 4), kind.substr(0, 1).to_upper(), 11, col)
			"shelter":
				var col := Color(AMBER, a)
				draw_rect(Rect2(at - Vector2(5, 2), Vector2(10, 7)), col)
				draw_colored_polygon(PackedVector2Array([at + Vector2(-7, -2), at + Vector2(7, -2), at + Vector2(0, -8)]), col)
			"ditch":
				for k in range(2):
					draw_line(at + Vector2(-6, -2 + k * 4), at + Vector2(6, -2 + k * 4), Color(AMBER, 0.9), 1.5)
			"flood":
				draw_circle(at, 3.0, Color(MUTED, 0.6) if dim else AMBER)
			"beacon":
				var col := GREEN if not dim else CRIMSON
				draw_colored_polygon(PackedVector2Array([at + Vector2(0, -5), at + Vector2(5, 0), at + Vector2(0, 5), at + Vector2(-5, 0)]), col)
			"gate":
				var col := Color(PAPER, 0.5)
				if not dim:
					col = GREEN.lerp(Color.WHITE, 0.5 + 0.5 * sin(t * 6.0))
					draw_arc(at, 9.0 + 3.0 * (0.5 + 0.5 * sin(t * 6.0)), 0, TAU, 20, Color(GREEN, 0.6), 1.5, true)
				draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), col, false, 2.0)
			"station":
				draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), AMBER)
			"safehouse":
				draw_rect(Rect2(at - Vector2(6, 5), Vector2(12, 10)), GREEN)
				draw_colored_polygon(PackedVector2Array([at + Vector2(-8, -5), at + Vector2(8, -5), at + Vector2(0, -11)]), GREEN)
			"pickup":
				draw_circle(at, 2.6, Color(AMBER, 0.9))
			"loot":
				draw_circle(at, 2.0, Color(AMBER, 0.75))
			"obj":
				var pulse := 0.5 + 0.5 * sin(t * 5.0)
				draw_arc(at, 7.0 + pulse * 3.0, 0, TAU, 20, Color(AMBER, 0.5), 1.5, true)
				var star := PackedVector2Array()
				for k in range(10):
					var ang := -PI / 2.0 + k * TAU / 10.0
					star.append(at + Vector2(cos(ang), sin(ang)) * (6.5 if k % 2 == 0 else 2.8))
				draw_colored_polygon(star, AMBER)
			"site":
				var col := GREEN
				draw_colored_polygon(PackedVector2Array([at + Vector2(-6, -6), at + Vector2(6, -6), at + Vector2(6, 1), at + Vector2(0, 7), at + Vector2(-6, 1)]), Color(col, 0.95))
				draw_polyline(PackedVector2Array([at + Vector2(-6, -6), at + Vector2(6, -6), at + Vector2(6, 1), at + Vector2(0, 7), at + Vector2(-6, 1), at + Vector2(-6, -6)]), INK, 1.0)
			"event":
				var fl := 0.6 + 0.4 * sin(t * 12.0)
				draw_circle(at, 5.0, Color(Color("#ff5a3a"), fl))
				draw_arc(at, 8.0, 0, TAU, 16, Color(Color("#ff5a3a"), 0.6), 1.5, true)
			"side":
				draw_rect(Rect2(at - Vector2(4.5, 4.5), Vector2(9, 9)), Color("#7fe8ff"))
			"ally":
				draw_rect(Rect2(at - Vector2(3.2, 3.2), Vector2(6.4, 6.4)), tint)
				draw_rect(Rect2(at - Vector2(3.2, 3.2), Vector2(6.4, 6.4)), INK, false, 1.0)
			"power":
				var pulse := 0.6 + 0.4 * sin(t * 7.0)
				draw_colored_polygon(PackedVector2Array([at + Vector2(0, -5), at + Vector2(4, 0), at + Vector2(0, 5), at + Vector2(-4, 0)]), Color(tint, pulse))

	func rim_arrow(at: Vector2, color: Color) -> void:
		var d := (at - map_c).normalized()
		var tip := map_c + d * (map_r - 2.0)
		var side := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([tip, tip - d * 9.0 + side * 5.0, tip - d * 9.0 - side * 5.0]), color)

	func minimap(g, c: Vector2, r: float) -> void:
		# The minimap data refreshes at about 15 Hz. The view still turns every frame.
		map_age += get_process_delta_time()
		if map_age > 0.066 or map_data.is_empty():
			map_data = g.minimap_data()
			map_age = 0.0
		var data: Dictionary = map_data
		var t: float = g.elapsed
		var pp: Vector3 = g.player.position
		var yaw: float = g.player.rotation.y
		map_c = c
		map_r = r
		map_k = r / float(g.MAP_RANGE)
		map_o = Vector2(pp.x, pp.z)
		map_f = Vector2(-sin(yaw), -cos(yaw))
		map_x = Vector2(cos(yaw), -sin(yaw))
		draw_circle(c, r + 3.0, Color(INK, 0.9))
		draw_circle(c, r, Color("#0d1416", 0.92))
		for f in data.static:
			if f.k == "road":
				var pts: PackedVector2Array = f.pts
				var w: float = float(f.w) * map_k
				for i in range(pts.size() - 1):
					var seg := clip_seg(mp(pts[i]), mp(pts[i + 1]))
					if seg.size() == 2:
						draw_line(seg[0], seg[1], Color("#36444a"), w)
						draw_circle(seg[1], w * 0.5, Color("#36444a"))
		for f in data.static:
			if f.k == "rect":
				map_rect(f)
			elif f.k == "border":
				var hb: float = f.half
				var corners := [Vector2(-hb, -hb), Vector2(hb, -hb), Vector2(hb, hb), Vector2(-hb, hb)]
				for i in range(4):
					var seg := clip_seg(mp(corners[i]), mp(corners[(i + 1) % 4]))
					if seg.size() == 2:
						draw_line(seg[0], seg[1], Color(MUTED, 0.6), 1.5)
		draw_arc(c, r * 0.5, 0, TAU, 40, Color(MUTED, 0.18), 1.0, true)
		for it in data.items:
			var at := mp(it.p)
			var outside := (at - c).length() > r - 6.0
			if outside:
				if it.obj:
					var col := AMBER
					match String(it.k):
						"gate", "safehouse", "site":
							col = GREEN
						"side":
							col = Color("#7fe8ff")
						"event":
							col = Color("#ff5a3a")
						"ally":
							col = GREEN
					rim_arrow(at, col)
				continue
			map_icon(it.k, at, it.dim, t, it.get("tint", Color.WHITE))
		for rb in data.robots:
			var at := mp(rb.p)
			if (at - c).length() > r - 3.0:
				if rb.aware:
					rim_arrow(at, Color(CRIMSON, 0.8))
				continue
			var col := STUN if rb.stun else (CRIMSON if rb.aware else Color(RED, 0.75))
			draw_circle(at, 3.4, col)
		# Night approach directions: red wedges on the rim toward each street where robots enter.
		for ap in data.get("approach", []):
			var dirv: Vector2 = mp(ap) - c
			if dirv.length() < 0.01:
				continue
			var dn := dirv.normalized()
			var side := Vector2(-dn.y, dn.x)
			var tip := c + dn * (r + 2.0)
			var pulse := 0.6 + 0.4 * sin(t * 6.0)
			draw_colored_polygon(PackedVector2Array([tip, tip - dn * 12.0 + side * 8.0, tip - dn * 12.0 - side * 8.0]), Color(CRIMSON, pulse))
		# Fixed player arrow, north marker on the rim.
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(5.5, 6), c + Vector2(0, 3), c + Vector2(-5.5, 6)]), PAPER)
		var north := Vector2(Vector2(0, -1).dot(map_x), -Vector2(0, -1).dot(map_f)).normalized()
		var npos := c + north * (r - 8.0)
		draw_circle(npos, 7.0, Color(INK, 0.95))
		center(npos + Vector2(0, 4), "N", 11, AMBER)
		draw_arc(c, r, 0, TAU, 56, Color(MUTED, 0.55), 1.5, true)

	# ------------------------------------------------------------ HUD

	func power_strip(g, at: Vector2, width: float, entry_h: float) -> void:
		var y := at.y
		for kind in g.POWER_KINDS:
			if not g.has_power(kind):
				continue
			var tint: Color = g.POWER_TINTS[kind]
			var left: float = g.powers[kind]
			var total: float = g.POWER_TIME[kind]
			plate(Rect2(Vector2(at.x, y), Vector2(width, entry_h)), 0.88)
			draw_rect(Rect2(Vector2(at.x, y), Vector2(4, entry_h)), tint)
			var icon := Vector2(at.x + 16, y + entry_h * 0.5 - 2)
			draw_colored_polygon(PackedVector2Array([icon + Vector2(0, -6), icon + Vector2(6, 0), icon + Vector2(0, 6), icon + Vector2(-6, 0)]), tint)
			var label: String = g.POWER_NAMES[kind]
			if kind == "shield":
				label += "  %02d" % int(ceilf(g.shield_hp))
			text(Vector2(at.x + 28, y + entry_h * 0.5 + 2), label, 13, tint)
			text(Vector2(at.x + width - 30, y + entry_h * 0.5 + 2), "%02d" % int(ceilf(left)), 13, PAPER)
			draw_rect(Rect2(Vector2(at.x + 6, y + entry_h - 5), Vector2((width - 12), 2)), Color(MUTED, 0.2))
			draw_rect(Rect2(Vector2(at.x + 6, y + entry_h - 5), Vector2((width - 12) * clampf(left / total, 0.0, 1.0), 2)), tint)
			y += entry_h + 4

	func _draw() -> void:
		var g = hud.game
		if g == null:
			return
		var s := screen()
		if not g.active():
			menu(s)
			draw_fade(g, s)
			return
		var night: bool = g.phase == "night"
		var endless_mode: bool = g.mode == "endless"
		var rescue: bool = g.phase == "rescue"
		var phase_color := GREEN if rescue else (CRIMSON if (night or endless_mode) else AMBER)
		var cross := s * 0.5
		var touch: bool = g.touch
		var vig := 0.12 if (g.blackout or endless_mode) else (0.1 if (night or rescue) else 0.06)
		for step in range(3):
			var inset := step * 22.0
			draw_rect(Rect2(Vector2(inset, inset), s - Vector2(inset * 2.0, inset * 2.0)), Color(Color("#030608"), vig * (1.0 - step * 0.3)), false, 24.0)
		if g.threat == 2:
			var pulse := 0.5 + 0.5 * sin(g.elapsed * 9.0)
			draw_rect(Rect2(Vector2(3, 3), s - Vector2(6, 6)), Color(CRIMSON, 0.08 + pulse * 0.12), false, 8)
		screen_effects(g, s)
		var scope_k := clampf((g.VIEW_FOV - g.camera.fov) / (g.VIEW_FOV - g.SCOPE_FOV), 0.0, 1.0)
		if g.scoped and scope_k > 0.6:
			var radius := minf(s.x, s.y) * 0.33
			var outer := s.length() * 0.5
			draw_arc(cross, (radius + outer) * 0.5 + 2, 0, TAU, 96, Color(Color("#05080a"), 0.95), outer - radius + 6, true)
			draw_arc(cross, radius, 0, TAU, 96, Color(INK, 0.88), 12, true)
			draw_arc(cross, radius - 7, 0, TAU, 96, Color(PAPER, 0.65), 1, true)
			for axis in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				draw_line(cross + axis * 7, cross + axis * (radius - 8), PAPER, 1, true)
			center(cross - Vector2(0, radius + 16), "RAIL SCOPE", 15, AMBER)
		# Vitals.
		var vit := Rect2(12, 12, 170, 112) if touch else Rect2(20, 19, 184, 176)
		plate(vit)
		if touch:
			meter(Vector2(24, 32), "HEALTH", g.hp, CRIMSON if g.hp < 35 else PAPER, 146.0, 13)
			if endless_mode:
				text(Vector2(24, 58), "DISTANCE", 13, MUTED)
				text(Vector2(110, 58), "%04d M" % g.endless_distance, 13, PAPER)
			else:
				meter(Vector2(24, 58), "SITE", g.shelter, CRIMSON if g.shelter < 35 else AMBER, 146.0, 13)
			meter(Vector2(24, 84), "STAMINA", g.stamina, MUTED, 146.0, 13)
			var line := "SCORE %05d" % g.score
			if not endless_mode:
				line += "  B%d S%d BAT%d" % [g.boards, g.scrap, g.batteries]
			text(Vector2(24, 112), line, 13, AMBER)
			var cx := chip(Vector2(vit.end.x + 6, vit.position.y), String(g.DIFF_NAMES[g.difficulty]).to_upper(), DIFF_COLORS[g.difficulty])
			if g.invincible:
				chip(Vector2(cx + 4, vit.position.y), "INVINCIBLE", GOLD)
		else:
			meter(Vector2(34, 44), "HEALTH", g.hp, CRIMSON if g.hp < 35 else PAPER)
			if endless_mode:
				text(Vector2(34, 78), "DISTANCE", 14, MUTED)
				text(Vector2(118, 78), "%04d M" % g.endless_distance, 15, PAPER)
			else:
				meter(Vector2(34, 78), "SITE", g.shelter, CRIMSON if g.shelter < 35 else AMBER)
			meter(Vector2(34, 112), "STAMINA", g.stamina, MUTED)
			text(Vector2(34, 146), "SCORE", 14, MUTED)
			text(Vector2(95, 146), "%05d" % g.score, 15, AMBER)
			chip(Vector2(146, 133), String(g.DIFF_NAMES[g.difficulty]).to_upper(), DIFF_COLORS[g.difficulty])
			if g.invincible:
				chip(Vector2(108, 10), "INVINCIBLE", GOLD)
			text(Vector2(34, 172), "STANCE", 14, MUTED)
			text(Vector2(105, 172), "CROUCHED" if g.crouched else ("SPRINT" if g.sprinting else "STANDING"), 15, GREEN if g.crouched else PAPER)
		# Circular minimap under the vitals.
		if touch:
			minimap(g, Vector2(12 + 46, vit.end.y + 8 + 42), 42.0)
		else:
			minimap(g, Vector2(vit.position.x + vit.size.x * 0.5, vit.end.y + 12 + 64), 64.0)
		var dial := Rect2(s.x * 0.5 - 147, 12 if touch else 19, 294, 76)
		plate(dial)
		draw_rect(Rect2(dial.position, Vector2(dial.size.x, 3)), phase_color)
		var dawn: bool = endless_mode and g.dawn_left > 0.0
		var dial_title := ("DAWN  //  %02d S" % int(ceilf(g.dawn_left)) if dawn else "ENDLESS  //  WAVE %02d" % g.endless_wave) if endless_mode else ("MISSION %02d  //  %s" % [g.campaign.mission, "BLACKOUT" if (night and g.blackout) else ("NIGHT" if night else "DAY")])
		center(Vector2(s.x * 0.5, dial.position.y + 28), dial_title, 20, Color("#ffd2a8") if dawn else phase_color)
		if dawn and g.dawn_left <= 15.0:
			var warn := "NIGHT FALLS IN %d" % int(ceilf(g.dawn_left))
			var ww := tracked_width(warn, 22, 4.0)
			tracked(Vector2(s.x * 0.5 - ww * 0.5, dial.end.y + 70), warn, 22, 4.0, CRIMSON.lerp(AMBER, 0.5 + 0.5 * sin(g.elapsed * 8.0)), 6, INK)
		var time_left := int(ceilf(g.clock))
		var reading := "%04d METERS  /  %02d ACTIVE" % [g.endless_distance, g.enemies.size()] if endless_mode else ("%02d:%02d TO NIGHTFALL" % [time_left / 60, time_left % 60])
		if night:
			reading = "%02d ROBOTS LEFT" % (g.enemies.filter(func(z): return not z.dormant).size() + g.unspawned)
		center(Vector2(s.x * 0.5, dial.position.y + 56), reading, 15, PAPER)
		eye(Vector2(dial.position.x + 26, dial.position.y + 38), g.threat, g.crouched, g.elapsed)
		var obj: String = g.objective_hint()
		var obj_w := maxf(294.0, font.get_string_size(obj, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 28.0)
		var obj_y := dial.end.y + 5
		plate(Rect2(s.x * 0.5 - obj_w * 0.5, obj_y, obj_w, 25), 0.86)
		center(Vector2(s.x * 0.5, obj_y + 17), obj, 13, Color("#ffd2a8") if dawn else (CRIMSON if (endless_mode or night) else AMBER))
		var side_y := obj_y + 29
		var side: String = g.side_line()
		if side != "":
			var sw := font.get_string_size(side, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 28.0
			plate(Rect2(s.x * 0.5 - sw * 0.5, side_y, sw, 24), 0.84)
			center(Vector2(s.x * 0.5, side_y + 17), side, 13, Color("#7fe8ff"))
			side_y += 28
		if not endless_mode:
			boss_bar(g, s, side_y)
		var reloading: bool = g.reload_left[g.weapon] > 0.0
		@warning_ignore("integer_division")
		var shots: int = g.loaded_rounds() / int(g.SHOT_COST[g.weapon])
		if g.has_power("infinite"):
			shots = 99
		if not touch:
			var inventory := Vector2(s.x - 205, 19)
			plate(Rect2(inventory, Vector2(173, 142 if endless_mode else 182)))
			text(inventory + Vector2(13, 24), g.WEAPON_NAMES[g.weapon].to_upper() + ("  +DMG" if g.weapon_level[g.weapon] > 0 else ""), 15, AMBER)
			var status := weapon_status(g, reloading, shots)
			text(inventory + Vector2(13, 49), status[0], 17, status[1])
			text(inventory + Vector2(13, 70), "SELF-CHARGING  //  %d CELLS" % g.rounds if g.weapon == g.Weapon.ION else "%d / %d CELLS" % [g.rounds, g.cells_cap()], 13 if g.weapon == g.Weapon.ION else 15, MUTED)
			heat_bar(g, Rect2(inventory + Vector2(13, 76), Vector2(147, 4)))
			pulse_meter(g, inventory + Vector2(-32, 34), 22.0)
			if endless_mode:
				text(inventory + Vector2(13, 93), "%02d  MED KITS" % g.kits, 15, MUTED)
				text(inventory + Vector2(13, 113), "%02d  GRENADES" % g.grenades, 15, MUTED)
				text(inventory + Vector2(13, 133), "%02d  ROBOTS DOWN" % g.kills, 15, CRIMSON)
			else:
				text(inventory + Vector2(13, 93), "%02d  BOARDS" % g.boards, 15, MUTED)
				text(inventory + Vector2(13, 113), "%02d  MED KITS" % g.kits, 15, MUTED)
				text(inventory + Vector2(13, 133), "%02d  BATTERIES" % g.batteries, 15, AMBER if g.batteries > 0 else MUTED)
				text(inventory + Vector2(13, 153), "%02d  GRENADES" % g.grenades, 15, MUTED)
				text(inventory + Vector2(13, 173), "%02d  SCRAP" % g.scrap, 15, Color("#b9c2c6"))
			power_strip(g, Vector2(inventory.x, inventory.y + (142 if endless_mode else 182) + 8), 173.0, 30.0)
		else:
			power_strip(g, Vector2(s.x - 250, 10), 170.0, 26.0)
		muzzle_bloom(g)
		# Crosshair, hit and critical markers. A target in range tightens it and turns it amber.
		var spread_px: float = clampf(g.shot_spread() * 520.0, 0.0, 26.0)
		var ti: Dictionary = g.target_info
		var cross_col := PAPER
		if not ti.is_empty():
			if ti.in_range:
				spread_px *= 0.4
				cross_col = CRIMSON if ti.crit else AMBER
			else:
				cross_col = STUN
		if hud.kill_mark > 0:
			cross_col = CRIMSON
		elif hud.hit_mark > 0:
			cross_col = RED
		if not g.scoped or hud.hit_mark > 0 or hud.kill_mark > 0:
			for v in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				draw_line(cross + v * (5 + spread_px), cross + v * (11 + spread_px), cross_col, 2, true)
		if not ti.is_empty():
			text(cross + Vector2(16, 26), "%d M" % int(round(float(ti.dist))), 12, cross_col)
		if g.charge_t > 0.0:
			var ck: float = 1.0 - g.charge_t / g.RAIL_CHARGE
			draw_arc(cross, 18, -PI / 2.0, -PI / 2.0 + TAU * ck, 32, Color(Color("#dff4ff"), 0.9), 2.5, true)
		if hud.hit_mark > 0 or hud.kill_mark > 0:
			var xm_color := CRIMSON if hud.kill_mark > 0 else PAPER
			for d in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				draw_line(cross + d * 6, cross + d * 12, xm_color, 2, true)
		if hud.crit_mark > 0:
			var ck: float = hud.crit_mark / 0.3
			var r := 14.0 + (1.0 - ck) * 8.0
			var dia := PackedVector2Array([cross + Vector2(0, -r), cross + Vector2(r, 0), cross + Vector2(0, r), cross + Vector2(-r, 0), cross + Vector2(0, -r)])
			draw_polyline(dia, Color(AMBER, ck), 2.5, true)
			center(cross + Vector2(0, -r - 8), "CRITICAL", 13, Color(AMBER, ck))
		var hint: String = g.context_hint()
		if hint != "":
			var hint_text := hint if touch else "E  /  " + hint
			var hw := maxf(254.0, font.get_string_size(hint_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 36.0)
			plate(Rect2(cross.x - hw * 0.5, cross.y + 21, hw, 31), 0.86)
			center(cross + Vector2(0, 43), hint_text, 16, AMBER)
		if g.hurt_dir_t > 0.0:
			var a: float = g.hurt_angle - PI / 2.0
			var alpha: float = minf(1.0, g.hurt_dir_t) * 0.85
			draw_arc(cross, 118, a - 0.38, a + 0.38, 18, Color(AMBER, alpha), 9, true)
			draw_arc(cross, 131, a - 0.22, a + 0.22, 12, Color(STATIC, alpha * 0.8), 4, true)
		var show_callout: bool = g.callout_t > 0.0
		if g.radio_time > 0 and not (touch and show_callout):
			var y := 160.0 if touch else s.y - (236 if g.show_help else (176 if g.build.active else 104))
			var width := font.get_string_size(g.radio, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 101
			plate(Rect2((s.x - width) / 2, y - 25, width, 38))
			text(Vector2((s.x - width) / 2 + 13, y), "RADIO", 14, phase_color)
			text(Vector2((s.x - width) / 2 + 78, y), g.radio, 17)
		if show_callout:
			var ck: float = minf(1.0, g.callout_t / 0.4)
			var pop := 1.0 + maxf(0.0, g.callout_t - 2.0) * 0.6
			var y := 158.0 if touch else cross.y - 72.0
			var size := int(34 * pop)
			var w := font.get_string_size(g.callout, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 60.0
			plate(Rect2(cross.x - w * 0.5, y - size - 4, w, size + 18), 0.8 * ck)
			draw_rect(Rect2(cross.x - w * 0.5, y - size - 4, w, 3), Color(g.callout_tint, ck))
			center(Vector2(cross.x, y), g.callout, size, Color(g.callout_tint, ck))
		if g.build.active:
			build_overlay(g, s, touch)
		if touch:
			touch_controls(g, s, reloading, shots)
		elif g.show_help:
			var look := "Move mouse: Look"
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				look = "Right-drag: Look"
			plate(Rect2(20, s.y - 280, 800, 260), 0.94)
			text(Vector2(34, s.y - 256), "CONTROLS AND GUIDE  (H closes this guide)", 14, AMBER)
			text(Vector2(34, s.y - 232), "WASD: Move   /   Shift: Sprint   /   Space: Jump   /   Ctrl (hold) or X: Crouch", 15)
			text(Vector2(34, s.y - 210), "Click: Fire   /   Q or right click: Repulse Pulse   /   G: Grenade   /   1-4: Weapons   /   Z: Scope   /   R: Recharge", 15)
			text(Vector2(34, s.y - 188), "E: Use, buy, repair   /   B: Build   /   F: Light   /   C: Heal   /   P or Esc: Pause   /   Arrows: Look   /   %s" % look, 15)
			text(Vector2(34, s.y - 162), "Follow the amber star to the objective. At night, defend the green shield. Red arrows show where robots come from.", 14, MUTED)
			text(Vector2(34, s.y - 140), "Build (B): 1 barricade, 2 metal wall, 3 turret, 4 tesla trap, 5 floodlight, 6 decoy, 7 mine. R or wheel turns it.", 14, MUTED)
			text(Vector2(34, s.y - 118), "Boards and scrap build and repair. Robots drop scrap. Press E at a turret with cells to refill it.", 14, MUTED)
			text(Vector2(34, s.y - 96), "The Ion Pistol charges itself. The other weapons use cells. Robots see you in their line of sight. Crouch to hide.", 14, MUTED)
			text(Vector2(34, s.y - 74), "Cell locker: refill for %d score. Bench: more damage for %d score. Hit the optics for critical damage." % [g.AMMO_COST, g.UPGRADE_COST], 14, MUTED)
			text(Vector2(34, s.y - 52), "Boss robots: shoot the glowing weak points on the back and shoulders.", 14, MUTED)
			text(Vector2(34, s.y - 30), "Holograms give power-ups: Night Vision, EMP, Overcharge, Shield, Cloak and Infinite Cells.", 14, MUTED)
		else:
			var tip := "H: Controls and guide"
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				# Pointer lock is lost or not available here: show the other ways to look.
				tip = "Click to capture the mouse   /   Right-drag or arrows: Look   /   H: Guide"
			var tw := font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 28.0
			plate(Rect2(20, s.y - 47, tw, 28), 0.84)
			text(Vector2(34, s.y - 28), tip, 15, AMBER)
		draw_fade(g, s)

	func draw_fade(g, s: Vector2) -> void:
		if g.fade > 0.0:
			draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, clampf(g.fade, 0.0, 1.0)))

	func touch_controls(g, s: Vector2, reloading: bool, shots: int) -> void:
		var keys := controls()
		for key in keys:
			var rect: Rect2 = keys[key]
			match key:
				"Fire" when g.build.active:
					var c := rect.get_center()
					var ok: bool = g.build.ghost_why == ""
					draw_circle(c, 60, Color(GREEN if ok else CRIMSON, 0.45))
					draw_arc(c, 60, 0, TAU, 48, Color(PAPER, 0.9), 3, true)
					center(c + Vector2(0, 7), "PLACE", 20, PAPER)
				"Fire":
					var c := rect.get_center()
					var held: bool = g.fire_finger >= 0
					draw_circle(c, 60, Color(CRIMSON if held else INK, 0.72 if held else 0.6))
					draw_arc(c, 60, 0, TAU, 48, Color(AMBER, 0.9), 3, true)
					draw_arc(c, 46, 0, TAU, 40, Color(PAPER, 0.25), 1, true)
					center(c + Vector2(0, 7), "FIRE", 20, PAPER)
					center(c + Vector2(0, 27), "drag to aim", 11, MUTED)
				"Swap":
					plate(rect, 0.86)
					draw_rect(Rect2(rect.position, Vector2(4, rect.size.y)), g.WEAPON_TINTS[g.weapon])
					text(rect.position + Vector2(12, 22), String(g.WEAPON_NAMES[g.weapon]).to_upper(), 14, AMBER)
					var st := weapon_status(g, reloading, shots)
					var ready_line := "%02d SHOTS  SELF-CHARGING" % shots if g.weapon == g.Weapon.ION else "%02d SHOTS  %d/%d" % [shots, g.rounds, g.cells_cap()]
					text(rect.position + Vector2(12, 40), st[0] if st[0] != "%02d  SHOTS READY" % shots else ready_line, 13, st[1])
					heat_bar(g, Rect2(rect.position + Vector2(12, 48), Vector2(rect.size.x - 24, 3)))
					text(rect.position + Vector2(rect.size.x - 22, 22), "<>", 13, MUTED)
				"Action":
					button(rect, g.touch_action(), true, 18)
				"Grenade":
					button(rect, "GRENADE", false, 13)
					center(rect.get_center() + Vector2(0, 22), "%d" % g.grenades, 12, MUTED)
				"Heal":
					button(rect, "HEAL %d" % g.kits, false, 13)
				"Light", "Crouch", "Help":
					var on: bool = (key == "Light" and g.beam.visible) or (key == "Crouch" and g.crouch_toggle) or (key == "Help" and g.show_help)
					button(rect, key.to_upper(), on, 13)
				"Scope":
					button(rect, "SCOPE", g.scoped, 14)
				"Build":
					button(rect, "EXIT" if g.build.active else "BUILD", g.build.active, 13)
				"Rotate":
					button(rect, "ROTATE", false, 14)
				"Build0", "Build1", "Build2", "Build3", "Build4", "Build5", "Build6":
					build_item(g, rect, int(key.substr(5, 1)), true)
				"Pause":
					button(rect, "II", false, 16)
				"Pulse":
					var off := Vector2(sin(g.elapsed * 60.0) * 4.0 * g.pulse_shake / 0.35, 0)
					var pr := Rect2(rect.position + off, rect.size)
					plate(pr, 0.82)
					var fill: float = 1.0 - g.pulse_cd / g.pulse_recharge()
					draw_rect(Rect2(pr.position, Vector2(pr.size.x * fill, 4)), STATIC)
					var pc := pr.get_center() + Vector2(-30, 0)
					draw_arc(pc, 14, -PI / 2.0, -PI / 2.0 + TAU * fill, 28, STATIC if g.pulse_cd <= 0.0 else MUTED, 3, true)
					if g.pulse_cd <= 0.0:
						draw_circle(pc, 5 + 2 * sin(g.elapsed * 6.0), Color(STATIC, 0.8))
					text(pc + Vector2(22, 6), "PULSE", 15, STATIC if g.pulse_cd <= 0.0 else MUTED)
				_:
					button(rect, key.to_upper(), false, 15)
		var base: Vector2 = g.stick_origin if g.move_finger >= 0 else Vector2(105, s.y - 105)
		draw_circle(base, 57, Color(INK, 0.5))
		draw_arc(base, 57, 0, TAU, 48, Color(PAPER, 0.35), 2, true)
		draw_circle(base + g.stick * 49, 18, Color(PAPER, 0.66))
		if g.show_help:
			var r := Rect2(s.x * 0.5 - 270, 128, 540, 150)
			plate(r, 0.94)
			text(r.position + Vector2(14, 22), "GUIDE", 14, AMBER)
			text(r.position + Vector2(14, 46), "Left side: move. Push the stick to the edge to sprint.", 14)
			text(r.position + Vector2(14, 68), "Right side: drag to look. Hold Fire and drag to aim and shoot.", 14)
			text(r.position + Vector2(14, 90), "Tap the weapon panel to swap. Action shows when you can use something.", 14, MUTED)
			text(r.position + Vector2(14, 112), "Build: place walls, turrets and traps. Robots drop scrap.", 14, MUTED)
			text(r.position + Vector2(14, 134), "Crouch to hide. Light, sprint and weapon fire draw robots.", 14, MUTED)

	# ------------------------------------------------------------ Boss and build mode

	func boss_bar(g, s: Vector2, y: float) -> void:
		var bi: Dictionary = g.campaign.boss_info()
		if bi.is_empty():
			return
		var w := minf(420.0, s.x * 0.5)
		var r := Rect2(s.x * 0.5 - w * 0.5, y, w, 34)
		plate(r, 0.9)
		center(Vector2(s.x * 0.5, y + 14), String(bi.name), 13, Color("#ff5a6a"))
		var k := clampf(float(bi.hp) / float(bi.max), 0.0, 1.0)
		draw_rect(Rect2(r.position + Vector2(8, 20), Vector2(w - 16, 8)), Color(MUTED, 0.2))
		draw_rect(Rect2(r.position + Vector2(8, 20), Vector2((w - 16) * k, 8)), CRIMSON)

	func build_item(g, rect: Rect2, i: int, compact: bool) -> void:
		var b = g.build
		var kind: String = b.ITEMS[i]
		var sel: bool = b.sel == i
		var afford: bool = b.can_afford(kind)
		var full: bool = b.count(kind) >= b.limit(kind)
		plate(rect, 0.9)
		if sel:
			draw_rect(rect, AMBER, false, 2.0)
		var nm: String = b.INFO[kind].name
		var size := 11 if compact else 13
		var col := AMBER if sel else (PAPER if afford and not full else MUTED)
		if not compact:
			text(rect.position + Vector2(6, 15), str(i + 1), 11, MUTED)
		var words := nm.split(" ")
		center(rect.position + Vector2(rect.size.x * 0.5, 18 if compact else 20), words[words.size() - 1], size, col)
		center(rect.position + Vector2(rect.size.x * 0.5, (34 if compact else 38)), b.cost_text(kind).replace("BATTERY", "BAT").replace("BOARDS", "BRD").replace("CELLS", "CEL").replace("SCRAP", "SCR"), 10, GREEN if afford else RED)
		center(rect.position + Vector2(rect.size.x * 0.5, (49 if compact else 55)), "%d / %d" % [b.count(kind), b.limit(kind)], 10, CRIMSON if full else MUTED)

	func build_overlay(g, s: Vector2, touch: bool) -> void:
		var b = g.build
		var kind: String = b.ITEMS[b.sel]
		var why: String = b.ghost_why
		var status := "%s: READY TO PLACE" % b.INFO[kind].name if why == "" else "%s: %s" % [b.INFO[kind].name, why]
		var line := "BUILD MODE  //  %s" % status
		var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 30.0
		var y := s.y * 0.5 + 64.0
		plate(Rect2(s.x * 0.5 - w * 0.5, y, w, 28), 0.9)
		center(Vector2(s.x * 0.5, y + 20), line, 15, GREEN if why == "" else RED)
		if touch:
			return
		var n: int = b.ITEMS.size()
		var bw := 104.0
		var x0 := s.x * 0.5 - n * (bw + 6.0) * 0.5
		var top := s.y - 132.0
		for i in range(n):
			build_item(g, Rect2(x0 + i * (bw + 6.0), top, bw, 64), i, false)
		var tip := "1-7: Item   /   Click: Place   /   R or wheel: Rotate   /   E: Repair or refill   /   B or Esc: Exit"
		var tw := font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 24.0
		plate(Rect2(s.x * 0.5 - tw * 0.5, top - 30, tw, 24), 0.86)
		center(Vector2(s.x * 0.5, top - 13), tip, 13, AMBER)

	# ------------------------------------------------------------ Helpers for readouts

	func chip(at: Vector2, label: String, color: Color) -> float:
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 10.0
		draw_rect(Rect2(at, Vector2(w, 16)), Color(INK, 0.92))
		draw_rect(Rect2(at, Vector2(w, 16)), Color(color, 0.85), false, 1)
		text(at + Vector2(5, 12), label, 10, color)
		return at.x + w

	func weapon_status(g, reloading: bool, shots: int) -> Array:
		if g.vent_t > 0.0:
			return ["OVERHEAT  VENTING", CRIMSON]
		if g.charge_t > 0.0:
			return ["CHARGING", Color("#dff4ff")]
		if reloading:
			return ["RECHARGING", AMBER]
		if shots <= 0 and g.dry_t > 0.0:
			return ["NO CHARGE", CRIMSON]
		return ["%02d  SHOTS READY" % shots, PAPER]

	func heat_bar(g, r: Rect2) -> void:
		var h: float = g.heat[g.weapon]
		draw_rect(r, Color(MUTED, 0.2))
		var col := AMBER.lerp(CRIMSON, clampf((h - 0.5) * 2.0, 0.0, 1.0))
		if g.vent_t > 0.0:
			col = Color.WHITE if fmod(g.elapsed, 0.2) < 0.1 else CRIMSON
		draw_rect(Rect2(r.position, Vector2(r.size.x * h, r.size.y)), col)

	func pulse_meter(g, c: Vector2, r: float) -> void:
		# Repulse Pulse: a radial charge meter. It pulses when ready and shakes on an early press.
		var off := Vector2(sin(g.elapsed * 60.0) * 4.0 * g.pulse_shake / 0.35, 0)
		c += off
		var fill: float = 1.0 - g.pulse_cd / g.pulse_recharge()
		var ready: bool = g.pulse_cd <= 0.0
		draw_circle(c, r + 3, Color(INK, 0.9))
		draw_arc(c, r, 0, TAU, 32, Color(MUTED, 0.25), 3, true)
		draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * fill, 32, STATIC if ready else Color(STATIC, 0.6), 3, true)
		var pulse := 0.5 + 0.5 * sin(g.elapsed * 6.0) if ready else 0.0
		for k in range(3):
			draw_arc(c, 4.0 + k * 4.5, -0.9, 0.9, 8, Color(STATIC, 0.45 + 0.4 * pulse), 2, true)
		if ready:
			draw_arc(c, r + 5 + pulse * 3, 0, TAU, 32, Color(STATIC, 0.25 * pulse), 2, true)
		center(c + Vector2(0, r + 16), "Q PULSE", 10, STATIC if ready else MUTED)

	func muzzle_bloom(g) -> void:
		# A short screen-space bloom at the emitter on each shot.
		if g.flash_t <= 0.0 or not g.hand.visible:
			return
		var p: Vector2 = g.camera.unproject_position(g.hand.to_global(g.muzzles[g.weapon]))
		var k: float = g.flash_t / 0.045
		var tint: Color = g.WEAPON_TINTS[g.weapon]
		for i in range(4):
			draw_circle(p, 10.0 + i * 12.0 * k, Color(tint.lightened(0.5), 0.12 * k))

	# ------------------------------------------------------------ Title screen and menus

	func tracked_width(value: String, size: int, track: float) -> float:
		var w := 0.0
		for i in range(value.length()):
			w += font.get_string_size(value.substr(i, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + track
		return w - track

	func tracked(at: Vector2, value: String, size: int, track: float, color: Color, outline := 0, outline_color := INK) -> void:
		# Wide-tracked caps. The outline goes down first so every letter stays readable.
		var x := at.x
		if outline > 0:
			for i in range(value.length()):
				var ch := value.substr(i, 1)
				draw_string_outline(font, Vector2(x, at.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, outline_color)
				x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + track
			x = at.x
		for i in range(value.length()):
			var ch := value.substr(i, 1)
			draw_string(font, Vector2(x, at.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
			x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + track

	func atmosphere(s: Vector2, strength := 1.0) -> void:
		# Cheap overlay: one tiled scanline texture, one very faint drifting line and a stepped vignette.
		var t := Time.get_ticks_msec() / 1000.0
		draw_texture_rect(scan_tex, Rect2(Vector2.ZERO, s), true, Color(1, 1, 1, 0.5 * strength))
		var ly := fmod(t * 9.0, s.y)
		draw_line(Vector2(0, ly), Vector2(s.x, ly), Color(PAPER, 0.025 * strength), 1.0)
		for step in range(4):
			var inset := step * 26.0
			draw_rect(Rect2(Vector2(inset, inset), s - Vector2(inset * 2.0, inset * 2.0)), Color(Color("#020406"), 0.2 * strength * (1.0 - step * 0.22)), false, 28.0)

	const CREDIT := "CREATED BY M. SABBOUR"

	func credit_size() -> int:
		return 16 if hud.game != null and hud.game.touch else 13

	func credit_rect(s: Vector2) -> Rect2:
		var f := fv(0.0, 4)
		var size := credit_size()
		var w := f.get_string_size(CREDIT, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var base := s.y - 22.0
		return Rect2(s.x - w - 30, base - f.get_ascent(size), w, f.get_ascent(size) + f.get_descent(size))

	func credit(s: Vector2) -> void:
		var r := credit_rect(s)
		var f := fv(0.0, 4)
		draw_string(f, Vector2(r.position.x, r.position.y + f.get_ascent(credit_size())), CREDIT, HORIZONTAL_ALIGNMENT_LEFT, -1, credit_size(), Color(PAPER, 0.7))

	# ------------------------------------------------------------ Title layout

	const MENU := ["CAMPAIGN", "ENDLESS RUN", "CONTROLS"]
	const TITLE_NOTES := ["Endless missions. Objectives by day, defense by night.", "Walk the dark road north.", "Keys and the field guide.",
		"Lower it on phones for a smoother frame rate.", "Robot damage, robot health and energy cells.", "For fun. No damage. No best score.",
		"Touch aim help: Off, Low, Normal or High."]
	const TITLE_HINT := "ENTER  SELECT     ARROWS  CHOOSE     H  CONTROLS"
	var fonts := {}
	var slide := [0.0, 0.0, 0.0]

	func fv(embolden: float, spacing: int) -> FontVariation:
		# Heavy, wide-tracked variants of the fallback font, cached per weight and spacing.
		var key := "%.2f:%d" % [embolden, spacing]
		if not fonts.has(key):
			var f := FontVariation.new()
			f.base_font = ThemeDB.fallback_font
			f.variation_embolden = embolden
			f.spacing_glyph = spacing
			fonts[key] = f
		return fonts[key]

	static func heavy_w(size: int) -> float:
		return roundf(size * 0.04)

	func heavy(f: Font, at: Vector2, value: String, size: int, color: Color) -> void:
		var w := heavy_w(size)
		for i in range(5):
			draw_string(f, at + Vector2(w * i / 4.0, 0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

	static func cap_h(size: int) -> float:
		return size * 0.72

	func str_rect(f: Font, at: Vector2, value: String, size: int) -> Rect2:
		var w := f.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		return Rect2(at.x, at.y - f.get_ascent(size), w, f.get_ascent(size) + f.get_descent(size))

	func title_layout(g, s: Vector2) -> Dictionary:
		# Every string gets a measured rect. "texts" lists them all, so the campaign test can prove that nothing overlaps.
		var touch: bool = g.touch
		var x0 := 56.0 if touch else 64.0
		var texts: Array[Rect2] = []
		var lay := {"x0": x0}
		# Top corners: small radio readouts.
		var rsize := 15 if touch else 11
		var rfont := fv(0.0, 3)
		var top_base := 34.0
		var radio := "SECTOR 04 // SIGNAL LOST"
		var band := "CIVIL DEFENSE BAND  7.30 MHZ"
		var band_w := rfont.get_string_size(band, HORIZONTAL_ALIGNMENT_LEFT, -1, rsize).x
		lay.rsize = rsize
		lay.radio = Vector2(x0 + 16, top_base)
		lay.band = Vector2(s.x - band_w - 30, top_base)
		texts.append(Rect2(x0, top_base - rfont.get_ascent(rsize), 16, rfont.get_ascent(rsize)).merge(str_rect(rfont, lay.radio, radio, rsize)))
		texts.append(str_rect(rfont, lay.band, band, rsize))
		# Title: two heavy lines, about 15% of the height each on desktop and 12% on the phone.
		var tsize := int(s.y * (0.12 if touch else 0.145))
		# Heavy weight from offset passes: variation_embolden fills glyph counters (the B and K) with gray artifacts.
		var tfont := fv(0.0, int(tsize * 0.09) + int(heavy_w(tsize)))
		var base1 := top_base + 24.0 + cap_h(tsize)
		var base2 := base1 + tsize * 0.97
		lay.tsize = tsize
		lay.tfont = tfont
		lay.base1 = base1
		lay.base2 = base2
		for pair in [["OUTBREAK", base1], ["SURVIVAL", base2]]:
			var tb: float = pair[1]
			var tw := tfont.get_string_size(String(pair[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, tsize).x + heavy_w(tsize)
			texts.append(Rect2(x0, tb - cap_h(tsize), tw, cap_h(tsize)))
		# Tagline: 1.2x its line height above it and 2x below it.
		var gsize := 24 if touch else 20
		var glh := font.get_height(gsize)
		var tag_base := base2 + glh * 1.2 + font.get_ascent(gsize)
		lay.gsize = gsize
		lay.tag_base = tag_base
		texts.append(str_rect(font, Vector2(x0, tag_base), "The machines woke up. Hold the line.", gsize))
		var list_top := tag_base + font.get_descent(gsize) + glh * 2.0
		# Main menu: plain text rows with large hit areas.
		var msize := 32 if touch else 26
		var mfont := fv(0.6, 5 if touch else 4)
		var row_h := 64.0 if touch else 52.0
		lay.msize = msize
		lay.mfont = mfont
		var rects: Array[Rect2] = []
		var menu: Array = []
		for i in range(MENU.size()):
			var top := list_top + i * row_h
			var w := mfont.get_string_size(MENU[i], HORIZONTAL_ALIGNMENT_LEFT, -1, msize).x
			var base := top + row_h * 0.5 + cap_h(msize) * 0.5
			menu.append(base)
			rects.append(Rect2(x0 - 14, top, maxf(w + 90.0, 340.0), row_h))
			# The rect covers the amber bar, the text and its slide-in.
			texts.append(Rect2(x0, base - cap_h(msize) - 4, 18 + w + 10, cap_h(msize) + 8))
		lay.menu = menu
		var list_bottom := list_top + MENU.size() * row_h
		# Settings row, bottom left: label muted, value amber. It wraps to a second line when the credit is in the way.
		var ssize := 18 if touch else 13
		var sfont := fv(0.3, 2)
		var cr := credit_rect(s)
		texts.append(cr)
		var max_x := cr.position.x - 24.0
		var values := [String(g.QUALITY_NAMES[g.quality]).to_upper(), String(g.DIFF_NAMES[g.difficulty]).to_upper(), "ON" if g.invincible else "OFF"]
		var names := ["GRAPHICS", "DIFFICULTY", "INVINCIBLE"]
		if touch:
			values.append(String(g.ASSIST_NAMES[g.assist_level]).to_upper())
			names.append("AIM")
		var gap := sfont.get_string_size("  ", HORIZONTAL_ALIGNMENT_LEFT, -1, ssize).x
		var sep := sfont.get_string_size("   ·   ", HORIZONTAL_ALIGNMENT_LEFT, -1, ssize).x
		var items: Array = []
		var line := 0
		var x := x0
		for k in range(names.size()):
			var lw := sfont.get_string_size(names[k], HORIZONTAL_ALIGNMENT_LEFT, -1, ssize).x
			var pw := lw + gap + sfont.get_string_size(values[k], HORIZONTAL_ALIGNMENT_LEFT, -1, ssize).x
			var dot := -1.0
			if k > 0:
				if x + sep + pw > max_x:
					line += 1
					x = x0
				else:
					dot = x + sep * 0.5
					x += sep
			items.append({"k": k, "line": line, "x": x, "lw": lw, "pw": pw, "dot": dot, "label": names[k], "value": values[k]})
			x += pw
		var line_h := 52.0 if touch else 30.0
		var last_base := s.y - (34.0 if touch else 44.0)
		var settings_top := s.y
		for it in items:
			it.base = last_base - (line - int(it.line)) * line_h
			var hb: float = float(it.base) - cap_h(ssize) * 0.5
			var hit := Rect2(float(it.x) - 8.0, hb - line_h * 0.5, float(it.pw) + 16.0, line_h)
			it.hit = hit
			settings_top = minf(settings_top, hit.position.y)
			rects.append(hit)
			texts.append(Rect2(float(it.x), float(it.base) - cap_h(ssize), float(it.pw), cap_h(ssize) + 6))
		lay.settings = items
		lay.ssize = ssize
		lay.sfont = sfont
		# One muted description line for the selected item. It hides when space is short.
		var dsize := 18 if touch else 15
		var desc_base := list_bottom + font.get_ascent(dsize) + 2.0
		var longest := 0.0
		for note in TITLE_NOTES:
			longest = maxf(longest, font.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, dsize).x)
		var desc := Rect2(x0 + 18, desc_base - font.get_ascent(dsize), longest, font.get_ascent(dsize) + font.get_descent(dsize))
		lay.dsize = dsize
		lay.desc_base = desc_base
		lay.desc_on = desc.end.y + 6.0 < settings_top
		if lay.desc_on:
			texts.append(desc)
		# Desktop key hints under the settings row.
		lay.hint_on = not touch
		if not touch:
			var hf := fv(0.0, 2)
			lay.hint = Vector2(x0, s.y - 16)
			texts.append(str_rect(hf, lay.hint, TITLE_HINT, 11))
		lay.rects = rects
		lay.texts = texts
		lay.list_top = list_top
		lay.list_bottom = list_bottom
		return lay

	func title_screen(g, s: Vector2) -> void:
		var lay := title_layout(g, s)
		var rects: Array = lay.rects
		hud.title_rects = rects
		hud.primary = rects[0]
		hud.endless = rects[1]
		hud.controls = rects[2]
		hud.gfx = rects[3]
		hud.diff = rects[4]
		hud.inv = rects[5]
		hud.assist = rects[6] if rects.size() > 6 else Rect2()
		hud.restart = Rect2()
		hud.sens = Rect2()
		var low: bool = g.quality == 0
		var x0: float = lay.x0
		# Legibility gradient: ink at 0.85 on the left edge, clear at 55% of the width. The scene stays visible on the right.
		var gw := s.x * 0.55
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(gw, 0), Vector2(gw, s.y), Vector2(0, s.y)]),
			PackedColorArray([Color(INK, 0.85), Color(INK, 0.0), Color(INK, 0.0), Color(INK, 0.85)]))
		# A low band at the bottom keeps the settings row and the credit readable.
		draw_polygon(PackedVector2Array([Vector2(0, s.y - 110), Vector2(s.x, s.y - 110), Vector2(s.x, s.y), Vector2(0, s.y)]),
			PackedColorArray([Color(INK, 0.0), Color(INK, 0.0), Color(INK, 0.6), Color(INK, 0.6)]))
		atmosphere(s, 0.8)
		if g.title_flash > 0.0 and not low:
			draw_rect(Rect2(Vector2.ZERO, s), Color(0.75, 0.85, 1.0, 0.08 * g.title_flash / 0.3))
		# Top corners: field-radio readouts.
		var t := Time.get_ticks_msec() / 1000.0
		var rsize: int = lay.rsize
		var rfont := fv(0.0, 3)
		var radio_at: Vector2 = lay.radio
		if fmod(t, 1.2) < 0.7:
			draw_circle(Vector2(x0 + 4, radio_at.y - cap_h(rsize) * 0.5), 3, CRIMSON)
		draw_string(rfont, radio_at, "SECTOR 04 // SIGNAL LOST", HORIZONTAL_ALIGNMENT_LEFT, -1, rsize, AMBER)
		draw_string(rfont, lay.band, "CIVIL DEFENSE BAND  7.30 MHZ", HORIZONTAL_ALIGNMENT_LEFT, -1, rsize, MUTED)
		# Title. A rare, subtle chromatic glitch: two faint offset copies for 1-2 frames.
		var tsize: int = lay.tsize
		var tfont: Font = lay.tfont
		var base1: float = lay.base1
		var base2: float = lay.base2
		if glitch_frames > 0 and not low:
			draw_string(tfont, Vector2(x0 - glitch_off, base1), "OUTBREAK", HORIZONTAL_ALIGNMENT_LEFT, -1, tsize, Color(STATIC, 0.22))
			draw_string(tfont, Vector2(x0 + glitch_off, base2), "SURVIVAL", HORIZONTAL_ALIGNMENT_LEFT, -1, tsize, Color(CRIMSON, 0.22))
		var hw := heavy_w(tsize)
		for dx in [0.0, hw]:
			draw_string_outline(tfont, Vector2(x0 + dx, base1), "OUTBREAK", HORIZONTAL_ALIGNMENT_LEFT, -1, tsize, 6, Color(INK, 0.7))
			draw_string_outline(tfont, Vector2(x0 + dx, base2), "SURVIVAL", HORIZONTAL_ALIGNMENT_LEFT, -1, tsize, 6, Color(INK, 0.7))
		heavy(tfont, Vector2(x0, base1), "OUTBREAK", tsize, PAPER)
		heavy(tfont, Vector2(x0, base2), "SURVIVAL", tsize, AMBER)
		draw_string(font, Vector2(x0, lay.tag_base), "The machines woke up. Hold the line.", HORIZONTAL_ALIGNMENT_LEFT, -1, lay.gsize, Color(PAPER, 0.85))
		# Main menu: plain text. The selected row gets an amber bar, amber text and a short slide-in.
		var msize: int = lay.msize
		var mfont: Font = lay.mfont
		for i in range(MENU.size()):
			var base: float = lay.menu[i]
			var sel: bool = hud.title_sel == i
			if sel:
				draw_rect(Rect2(x0, base - cap_h(msize) - 4, 4, cap_h(msize) + 8), AMBER)
			var at := Vector2(x0 + 18 + float(slide[i]), base)
			draw_string_outline(mfont, at, MENU[i], HORIZONTAL_ALIGNMENT_LEFT, -1, msize, 4, Color(INK, 0.5))
			draw_string(mfont, at, MENU[i], HORIZONTAL_ALIGNMENT_LEFT, -1, msize, AMBER if sel else Color(PAPER, 0.7))
		if lay.desc_on:
			draw_string(font, Vector2(x0 + 18, lay.desc_base), TITLE_NOTES[clampi(hud.title_sel, 0, 6)], HORIZONTAL_ALIGNMENT_LEFT, -1, lay.dsize, MUTED)
		# Settings row: each pair cycles on click or tap.
		var ssize: int = lay.ssize
		var sfont: Font = lay.sfont
		for it in lay.settings:
			var k: int = it.k
			var sel: bool = hud.title_sel == 3 + k
			var sb: float = it.base
			var sx: float = it.x
			if float(it.dot) > 0.0:
				draw_circle(Vector2(float(it.dot) - 2.0, sb - cap_h(ssize) * 0.45), 2.0, Color(MUTED, 0.7))
			draw_string(sfont, Vector2(sx, sb), String(it.label), HORIZONTAL_ALIGNMENT_LEFT, -1, ssize, PAPER if sel else Color(MUTED, 0.85))
			var vcol := GOLD if k == 2 and g.invincible else AMBER
			draw_string(sfont, Vector2(sx + float(it.pw) - sfont.get_string_size(String(it.value), HORIZONTAL_ALIGNMENT_LEFT, -1, ssize).x, sb), String(it.value), HORIZONTAL_ALIGNMENT_LEFT, -1, ssize, vcol)
			if sel:
				draw_rect(Rect2(sx, sb + 4, float(it.pw), 2), AMBER)
		if lay.hint_on:
			draw_string(fv(0.0, 2), lay.hint, TITLE_HINT, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(MUTED, 0.8))
		if g.show_help:
			controls_page(g, s)
		credit(s)
	func controls_page(g, s: Vector2) -> void:
		var w := minf(560.0, s.x * 0.46)
		var r := Rect2(s.x - w - 40, 70, w, 400)
		plate(r, 0.94)
		draw_rect(Rect2(r.position, Vector2(4, r.size.y)), AMBER)
		tracked(r.position + Vector2(20, 32), "CONTROLS", 16, 4.0, AMBER)
		var lines := ["WASD: Move.  Mouse or arrows: Look.  Shift: Sprint.", "Space: Jump.  Ctrl or X: Crouch.", "Click: Fire.  Q or right click: Repulse Pulse.",
			"1-4: Weapons.  Z: Rail scope.  R: Recharge.", "G: Grenade.  C: Heal.  F: Light.  E: Use or buy.", "B: Build.  H: Guide.  P or Esc: Pause."]
		if g.touch:
			lines = ["Left side: move. Push to the edge to sprint.", "Right side: drag to look.", "Hold Fire and drag on it to aim.",
				"Tap the weapon panel to swap.", "Pulse: the Repulse Pulse. Grenade: throw.", "Action shows when you can use something."]
		for i in range(lines.size()):
			text(r.position + Vector2(20, 66 + i * 30), lines[i], 15, PAPER if i % 2 == 0 else MUTED)
		text(r.position + Vector2(20, 66 + lines.size() * 30 + 16), "Ion Pistol: semi.  Pulse Carbine: auto.  Arc Blaster: pump.", 13, MUTED)
		text(r.position + Vector2(20, 66 + lines.size() * 30 + 38), "Rail Rifle: charge, then fire. Sustained fire builds heat.", 13, MUTED)
		text(r.position + Vector2(20, r.size.y - 16), "Select Controls again or press H to close.", 12, AMBER)

	func brief_card(g, s: Vector2) -> void:
		# Between missions: the debrief of the last mission, then the briefing for the next one.
		hud.title_rects = []
		hud.endless = Rect2()
		hud.restart = Rect2()
		hud.sens = Rect2()
		hud.gfx = Rect2()
		hud.diff = Rect2()
		hud.inv = Rect2()
		hud.controls = Rect2()
		hud.assist = Rect2()
		draw_rect(Rect2(Vector2.ZERO, s), Color(INK, 0.72))
		atmosphere(s, 0.7)
		var db: Dictionary = g.campaign.debrief
		var w := minf(640.0, s.x - 40.0)
		var hgt := minf(s.y - 20.0, 296.0 + (70.0 if not db.is_empty() else 0.0))
		var r := Rect2((s.x - w) * 0.5, (s.y - hgt) * 0.5, w, hgt)
		plate(r, 0.96)
		draw_rect(Rect2(r.position, Vector2(4, r.size.y)), AMBER)
		var p := r.position + Vector2(28, 0)
		var y := 34.0
		if not db.is_empty():
			var rw: Dictionary = db.reward
			tracked(p + Vector2(0, y), "MISSION %02d COMPLETE" % int(db.mission), 22, 3.0, GREEN)
			y += 26.0
			var parts := ["+%d SCORE" % int(rw.score), "+%d CELLS" % int(rw.cells), "+%d SCRAP" % int(rw.scrap), "+%d BOARDS" % int(rw.boards)]
			if int(rw.get("batteries", 0)) > 0:
				parts.append("+1 BATTERY")
			text(p + Vector2(0, y), ("Objective done.  " if bool(db.objective) else "Objective failed.  ") + "   ".join(PackedStringArray(parts)), 14, PAPER if bool(db.objective) else MUTED)
			y += 14.0
			draw_line(p + Vector2(0, y), p + Vector2(w - 56, y), Color(MUTED, 0.4), 1.0)
			y += 30.0
		var bf: Dictionary = g.campaign.briefing(g.campaign.next_layout)
		tracked(p + Vector2(0, y), "BRIEFING  //  CIVIL DEFENSE BAND", 12, 3.0, AMBER)
		y += 34.0
		text(p + Vector2(0, y), String(bf.title), 24, PAPER)
		y += 28.0
		text(p + Vector2(0, y), "LOCATION: " + String(bf.location), 15, AMBER)
		y += 28.0
		text(p + Vector2(0, y), "OBJECTIVE: " + String(bf.objective), 15, PAPER)
		y += 22.0
		text(p + Vector2(0, y), String(bf.night), 15, PAPER)
		y += 22.0
		text(p + Vector2(0, y), "THREAT: " + String(bf.threat), 15, RED)
		y += 22.0
		text(p + Vector2(0, y), "Follow the amber star on the map. Defend the green shield at night.", 13, MUTED)
		y += 18.0
		var bh := minf(54.0, r.end.y - (r.position.y + y) - 14.0)
		hud.primary = Rect2(p + Vector2(0, y), Vector2(220, maxf(bh, 44.0)))
		button(hud.primary, "Start mission" if db.is_empty() else "Next mission", true, 19)
		text(hud.primary.end + Vector2(16, -18), "Enter or tap", 12, MUTED)

	func menu(s: Vector2) -> void:
		var g = hud.game
		var portrait: bool = g.touch and s.x < s.y
		hud.title_rects = []
		if g.phase == "ready" and not g.paused and not portrait:
			title_screen(g, s)
			return
		if g.phase == "brief" and not portrait:
			brief_card(g, s)
			return
		# Pause, end and portrait screens: a restyled panel over the dimmed game.
		var w := minf(610, s.x - 44)
		var rect := Rect2((s.x - w) / 2, (s.y - 370) / 2, w, 370)
		var p := rect.position + Vector2(31, 0)
		draw_rect(Rect2(Vector2.ZERO, s), Color(INK, 0.55))
		atmosphere(s, 0.7)
		plate(rect, 0.96)
		draw_rect(Rect2(rect.position, Vector2(4, rect.size.y)), AMBER)
		tracked(p + Vector2(0, 40), "CIVIL DEFENSE  //  SECTOR 04", 13, 3.0, AMBER)
		var title := "OUTBREAK SURVIVAL"
		var line := ""
		var detail := ""
		var action := "Resume"
		var ended: bool = g.phase == "won" or g.phase == "lost"
		if portrait:
			title = "TURN YOUR PHONE"
			line = "Play in landscape."
		elif g.paused:
			title = "WATCH PAUSED"
			line = "The clock stops while the game is paused."
			detail = "Change the graphics, the difficulty or invincible mode here."
		elif ended:
			var ed: Dictionary = g.end_data()
			if g.mode == "endless":
				title = "END OF THE ROAD"
				line = "You reached %d m across %d waves." % [g.endless_distance, g.endless_wave]
			else:
				title = "RUN OVER"
				var cause := "The defense site fell." if g.shelter <= 0 else "Your health reached zero."
				line = "%s You survived %d mission%s." % [cause, int(ed.missions), "" if int(ed.missions) == 1 else "s"]
			var diff_name := String(g.DIFF_NAMES[g.difficulty]).to_upper()
			if g.invincible:
				detail = "SCORE %d  //  %s  //  INVINCIBLE: FOR FUN" % [g.score, diff_name]
			else:
				detail = "SCORE %d  //  %s  //  BEST %d" % [g.score, diff_name, maxi(g.best_score, g.score)]
			action = "Play again"
		tracked(p + Vector2(0, 100), title, 38, 4.0, PAPER, 6, INK)
		text(p + Vector2(0, 142), line, 20)
		text(p + Vector2(0, 172), detail, 15, GOLD if ended and g.invincible else MUTED)
		hud.primary = Rect2()
		hud.endless = Rect2()
		hud.restart = Rect2()
		hud.sens = Rect2()
		hud.gfx = Rect2()
		hud.diff = Rect2()
		hud.inv = Rect2()
		hud.controls = Rect2()
		hud.assist = Rect2()
		if portrait:
			return
		hud.primary = Rect2(p + Vector2(0, 226), Vector2(170, 54))
		button(hud.primary, action, true, 19)
		if g.paused:
			hud.restart = Rect2(p + Vector2(180, 226), Vector2(130, 54))
			button(hud.restart, "Restart", false, 19)
			hud.gfx = Rect2(p + Vector2(0, 292), Vector2(150, 52))
			button(hud.gfx, "Graphics: %s" % g.QUALITY_NAMES[g.quality], false, 14)
			hud.diff = Rect2(p + Vector2(160, 292), Vector2(150, 52))
			button(hud.diff, "Difficulty: %s" % g.DIFF_NAMES[g.difficulty], false, 14)
			hud.inv = Rect2(p + Vector2(320, 292), Vector2(130, 52))
			button(hud.inv, "Invincible: %s" % ("On" if g.invincible else "Off"), g.invincible, 14)
			if g.touch:
				hud.sens = Rect2(p + Vector2(460, 292), Vector2(88, 52))
				button(hud.sens, "Look %.1fx" % g.look_sens, false, 13)
				hud.assist = Rect2(p + Vector2(320, 226), Vector2(150, 54))
				button(hud.assist, "Aim assist: %s" % g.ASSIST_NAMES[g.assist_level], g.assist_level > 0, 13)
		if ended:
			credit(s)
