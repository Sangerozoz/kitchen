extends StaticBody2D
class_name LawnObstacle

enum Kind { ROCK, TREE, POND }
enum LakeStyle { CRESCENT, LAGOON, STREAM_LAKE, COVE_LAKE }

var kind: Kind = Kind.ROCK
var radius: float = 28.0
var canopy_radius: float = 54.0
var is_shattered: bool = false

var _seed_val: float = 0.0
var _rock_pts: PackedVector2Array = PackedVector2Array()
var _rock_hi_pts: PackedVector2Array = PackedVector2Array()
var _moss_pts: PackedVector2Array = PackedVector2Array()
var _canopy_node: Node2D = null
var _canopy_alpha: float = 1.0
var _mower_ref: Node2D = null
var _rock_tex: Texture2D = null
var _rot_angle: float = 0.0
var _pond_redraw_accum: float = 0.0

# Rich Organic Lake Data (Metaball Contours + Natural Ecology!)
var _lake_style: LakeStyle = LakeStyle.CRESCENT
var _pond_lobes: Array[Dictionary] = []
var _pond_bank_poly: PackedVector2Array = PackedVector2Array()
var _pond_water_poly: PackedVector2Array = PackedVector2Array()
var _pond_mid_poly: PackedVector2Array = PackedVector2Array()
var _pond_deep_poly: PackedVector2Array = PackedVector2Array()
var _pond_pebbles: Array[Dictionary] = []
var _pond_reeds: Array[Dictionary] = []
var _pond_pads: Array[Dictionary] = []
var _pond_koi: Array[Dictionary] = []
var _pond_shimmers: Array[Dictionary] = []
var _pond_dock: Dictionary = {}
var _pond_reef: Dictionary = {}
var _lake_anim_node: LakeAnimOverlay = null
var _tree_accum: float = 0.0

func setup(obs_kind: Kind, pos: Vector2, rad: float, mower: Node2D = null) -> void:
	kind = obs_kind
	position = pos
	radius = rad
	canopy_radius = rad * 2.55
	_mower_ref = mower
	_seed_val = randf() * 1000.0
	_rot_angle = randf() * TAU
	if kind == Kind.POND:
		_generate_organic_lake()

func get_pond_lobes_world() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kind != Kind.POND or _pond_lobes.is_empty():
		out.append({"pos": position, "rad": radius})
		return out
	for lb in _pond_lobes:
		out.append({"pos": position + Vector2(lb["offset"]), "rad": float(lb["rad"])})
	return out

func get_pond_extent_radius() -> float:
	if kind != Kind.POND or _pond_lobes.is_empty():
		return radius
	var max_e := radius
	for lb in _pond_lobes:
		max_e = maxf(max_e, Vector2(lb["offset"]).length() + float(lb["rad"]))
	return max_e

func _ready() -> void:
	collision_layer = 2
	collision_mask = 0
	add_to_group("obstacles")
	if kind == Kind.ROCK:
		add_to_group("rocks")
		z_index = 12
		_rock_tex = load("res://assets/sprites/rock_boulder.png")
		_generate_rock_shape()
	elif kind == Kind.POND:
		add_to_group("ponds")
		z_index = 5
		if _pond_lobes.is_empty():
			_generate_organic_lake()
		_lake_anim_node = LakeAnimOverlay.new()
		_lake_anim_node.owner_lake = self
		_lake_anim_node.z_index = 1
		add_child(_lake_anim_node)
	else:
		add_to_group("trees")
		z_index = 12
		_build_tree_canopy()

	if kind == Kind.POND and not _pond_lobes.is_empty():
		# Exact multi-circle spine collision matching every organic curve, bay & bend!
		for lb in _pond_lobes:
			var shape := CircleShape2D.new()
			shape.radius = float(lb["rad"]) * 0.94
			var col := CollisionShape2D.new()
			col.position = Vector2(lb["offset"])
			col.shape = shape
			add_child(col)
	else:
		var shape := CircleShape2D.new()
		shape.radius = radius * (0.86 if kind == Kind.ROCK else 0.92)
		var col := CollisionShape2D.new()
		col.shape = shape
		add_child(col)
	queue_redraw()

func shatter() -> void:
	if is_shattered or kind == Kind.POND:
		return
	is_shattered = true
	collision_layer = 0
	collision_mask = 0
	visible = false
	queue_free()

func _process(delta: float) -> void:
	if kind == Kind.TREE and _canopy_node != null:
		_tree_accum += delta
		if _tree_accum < 0.055:
			return
		var dt := _tree_accum
		_tree_accum = 0.0
		var near_mower := true
		var target_alpha := 1.0
		if is_instance_valid(_mower_ref):
			var dist_sq := global_position.distance_squared_to(_mower_ref.global_position)
			near_mower = dist_sq < 620.0 * 620.0
			var check_r := canopy_radius + 26.0
			if dist_sq < check_r * check_r:
				target_alpha = 0.42
		if absf(_canopy_alpha - target_alpha) > 0.005:
			_canopy_alpha = lerpf(_canopy_alpha, target_alpha, minf(dt * 8.0, 1.0))
			_canopy_node.modulate.a = _canopy_alpha
		if near_mower:
			var t := Time.get_ticks_msec() * 0.001 + _seed_val
			_canopy_node.position = Vector2(sin(t * 1.5) * 3.0, cos(t * 1.2) * 1.8)
	elif kind == Kind.POND and _lake_anim_node != null:
		_pond_redraw_accum += delta
		if _pond_redraw_accum >= 0.085:
			_pond_redraw_accum = 0.0
			if not is_instance_valid(_mower_ref) or global_position.distance_squared_to(_mower_ref.global_position) <= 680.0 * 680.0:
				_lake_anim_node.queue_redraw()

# ==============================================================================
# ORGANIC NATURAL LAKE GENERATOR (4 SHAPES + METABALL SHORELINE + LIVING ECOLOGY!)
# ==============================================================================
func _generate_organic_lake() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_seed_val * 1000.0) + 91

	var styles := [LakeStyle.CRESCENT, LakeStyle.LAGOON, LakeStyle.STREAM_LAKE, LakeStyle.COVE_LAKE]
	_lake_style = styles[rng.randi() % styles.size()]
	var base_rot := rng.randf_range(0.0, TAU)
	var flip_y := -1.0 if rng.randf() < 0.5 else 1.0

	_pond_lobes.clear()
	var s := radius # Base scale ranges broadly (~46 small creek pool -> ~102 grand lake!)
	match _lake_style:
		LakeStyle.CRESCENT:
			# Curved kidney / crescent lake with natural inner bay!
			var raw_c := [
				{"p": Vector2(-0.88, 0.24), "r": 0.64},
				{"p": Vector2(-0.18, -0.22), "r": 0.72},
				{"p": Vector2(0.56, -0.08), "r": 0.68},
				{"p": Vector2(0.96, 0.34), "r": 0.52},
			]
			for item in raw_c:
				var p: Vector2 = item["p"]
				p.y *= flip_y
				_pond_lobes.append({"offset": p.rotated(base_rot) * s, "rad": float(item["r"]) * s})
		LakeStyle.LAGOON:
			# Asymmetric twin-basin peanut / gourd lagoon with gentle waist!
			var raw_l := [
				{"p": Vector2(-0.82, -0.10), "r": 0.80},
				{"p": Vector2(-0.08, 0.04), "r": 0.48},
				{"p": Vector2(0.68, 0.14), "r": 0.64},
			]
			for item in raw_l:
				var p: Vector2 = item["p"]
				p.y *= flip_y
				_pond_lobes.append({"offset": p.rotated(base_rot) * s, "rad": float(item["r"]) * s})
		LakeStyle.STREAM_LAKE:
			# Elongated meandering creek / S-bend river pool (true route-shaping landmark!)
			var raw_s := [
				{"p": Vector2(-1.42, -0.22), "r": 0.46},
				{"p": Vector2(-0.74, 0.14), "r": 0.54},
				{"p": Vector2(0.02, -0.12), "r": 0.56},
				{"p": Vector2(0.76, 0.18), "r": 0.50},
				{"p": Vector2(1.38, -0.06), "r": 0.40},
			]
			for item in raw_s:
				var p: Vector2 = item["p"]
				p.y *= flip_y
				_pond_lobes.append({"offset": p.rotated(base_rot) * s, "rad": float(item["r"]) * s})
		LakeStyle.COVE_LAKE:
			# Grand irregular multi-headland natural lake!
			var raw_v := [
				{"p": Vector2(0.0, 0.0), "r": 0.84},
				{"p": Vector2(-0.78, -0.44), "r": 0.58},
				{"p": Vector2(0.82, -0.30), "r": 0.64},
				{"p": Vector2(0.18, 0.74), "r": 0.56},
			]
			for item in raw_v:
				var p: Vector2 = item["p"]
				p.y *= flip_y
				_pond_lobes.append({"offset": p.rotated(base_rot) * s, "rad": float(item["r"]) * s})

	# Extract smooth natural iso-contours via fast metaball marching squares (2x faster chunk creation!)
	var ext := get_pond_extent_radius() + 34.0
	_pond_bank_poly = _extract_metaball_loop(0.76, ext, 22)
	_pond_water_poly = _extract_metaball_loop(1.00, ext, 22)
	_pond_mid_poly = _extract_metaball_loop(1.42, ext, 20)
	_pond_deep_poly = _extract_metaball_loop(2.05, ext, 18)

	# Populate rich shoreline pebbles, swaying reed clusters, wooden pier, koi fish & notched lily pads!
	_pond_pebbles.clear()
	_pond_reeds.clear()
	_pond_pads.clear()
	_pond_koi.clear()
	_pond_shimmers.clear()
	_pond_dock.clear()
	_pond_reef.clear()

	if _pond_water_poly.size() >= 8:
		var wn := _pond_water_poly.size()
		# 1. Scattered river pebbles along the damp shoreline
		var peb_n := rng.randi_range(12, 22)
		for _i in range(peb_n):
			var idx := rng.randi() % wn
			var pt := _pond_water_poly[idx]
			var nxt := _pond_water_poly[(idx + 1) % wn]
			var prev := _pond_water_poly[(idx - 1 + wn) % wn]
			var tan_v := (nxt - prev).normalized()
			var out_n := Vector2(tan_v.y, -tan_v.x)
			if _metaball_field(pt + out_n * 8.0) > _metaball_field(pt - out_n * 8.0):
				out_n = -out_n
			var ppos := pt + out_n * rng.randf_range(2.0, 9.0) + tan_v * rng.randf_range(-6.0, 6.0)
			var shade := rng.randf_range(0.54, 0.80)
			_pond_pebbles.append({
				"pos": ppos,
				"rx": rng.randf_range(3.5, 8.2),
				"ry": rng.randf_range(2.6, 5.8),
				"rot": rng.randf_range(0.0, TAU),
				"col": Color(shade, shade * 0.96, shade * 0.86),
			})

		# 2. Swaying reed & cattail clusters along 2-4 shore banks!
		var reed_clusters := rng.randi_range(2, 4)
		for rc in range(reed_clusters):
			var idx := int(fposmod(float(rc) * (float(wn) / float(reed_clusters)) + rng.randf_range(-2.0, 2.0), float(wn)))
			var pt := _pond_water_poly[idx]
			var nxt := _pond_water_poly[(idx + 1) % wn]
			var prev := _pond_water_poly[(idx - 1 + wn) % wn]
			var tan_v := (nxt - prev).normalized()
			var out_n := Vector2(tan_v.y, -tan_v.x)
			if _metaball_field(pt + out_n * 8.0) > _metaball_field(pt - out_n * 8.0):
				out_n = -out_n
			var base_p := pt + out_n * rng.randf_range(4.0, 10.0)
			var stalks := rng.randi_range(4, 7)
			for sk in range(stalks):
				_pond_reeds.append({
					"pos": base_p + tan_v * rng.randf_range(-14.0, 14.0) + out_n * rng.randf_range(-3.0, 5.0),
					"len": rng.randf_range(12.0, 22.0),
					"ang": out_n.angle() + rng.randf_range(-0.55, 0.55),
					"cattail": (sk % 3 == 0),
					"phase": rng.randf_range(0.0, TAU),
				})

		# 3. Rustic Wooden Pier / Fishing Dock on ~48% of medium-to-large lakes!
		if radius >= 58.0 and rng.randf() < 0.48:
			var d_idx := rng.randi() % wn
			var d_pt := _pond_water_poly[d_idx]
			var d_nxt := _pond_water_poly[(d_idx + 1) % wn]
			var d_prev := _pond_water_poly[(d_idx - 1 + wn) % wn]
			var d_tan := (d_nxt - d_prev).normalized()
			var in_n := Vector2(d_tan.y, -d_tan.x)
			if _metaball_field(d_pt + in_n * 10.0) < _metaball_field(d_pt - in_n * 10.0):
				in_n = -in_n
			_pond_dock = {
				"origin": d_pt - in_n * 10.0,
				"dir": in_n,
				"len": rng.randf_range(34.0, 48.0),
				"w": rng.randf_range(18.0, 23.0),
			}

	# 4. Natural Notched Lily Pad Clusters (grouped near calm coves, varied sizes + lotus blooms!)
	var pad_target := rng.randi_range(4, 8)
	var cluster_centers: Array[Vector2] = []
	for ci in range(mini(2, _pond_lobes.size())):
		var lb: Dictionary = _pond_lobes[(ci * 2) % _pond_lobes.size()]
		var off := Vector2(lb["offset"]) + Vector2(cos(rng.randf() * TAU), sin(rng.randf() * TAU)) * (float(lb["rad"]) * 0.36)
		cluster_centers.append(off)
	for pi in range(pad_target):
		var anchor := cluster_centers[pi % cluster_centers.size()]
		var cand := anchor + Vector2(rng.randf_range(-26.0, 26.0), rng.randf_range(-26.0, 26.0))
		if _metaball_field(cand) > 1.32:
			var ok := true
			for ex in _pond_pads:
				if cand.distance_to(Vector2(ex["pos"])) < float(ex["r"]) + 10.0:
					ok = false
					break
			if ok:
				_pond_pads.append({
					"pos": cand,
					"r": rng.randf_range(7.5, 15.5),
					"notch": rng.randf_range(0.0, TAU),
					"has_lotus": (pi == 0 or (pi == 3 and rng.randf() < 0.65)),
					"lotus_pink": rng.randf() < 0.72,
					"phase": rng.randf_range(0.0, TAU),
				})

	# 5. Swimming Colorful Koi Fish inside the deep basins!
	var koi_n := rng.randi_range(2, 3)
	for ki in range(koi_n):
		var lb: Dictionary = _pond_lobes[ki % _pond_lobes.size()]
		var k_col := Color(1.0, 0.44, 0.14) if ki % 2 == 0 else Color(1.0, 0.86, 0.28)
		if ki == 2:
			k_col = Color(0.98, 0.96, 0.92)
		_pond_koi.append({
			"center": Vector2(lb["offset"]),
			"orbit_rx": float(lb["rad"]) * rng.randf_range(0.24, 0.44),
			"orbit_ry": float(lb["rad"]) * rng.randf_range(0.18, 0.36),
			"speed": rng.randf_range(0.45, 0.82) * (1.0 if ki % 2 == 0 else -1.0),
			"phase": rng.randf_range(0.0, TAU),
			"rot": rng.randf_range(0.0, TAU),
			"size": rng.randf_range(7.0, 10.5),
			"col": k_col,
		})

	# 6. Gentle sunlit water shimmer bands
	for si in range(rng.randi_range(5, 9)):
		var lb: Dictionary = _pond_lobes[si % _pond_lobes.size()]
		var sp := Vector2(lb["offset"]) + Vector2(rng.randf_range(-0.45, 0.45), rng.randf_range(-0.45, 0.45)) * float(lb["rad"])
		if _metaball_field(sp) > 1.25:
			_pond_shimmers.append({
				"pos": sp,
				"w": rng.randf_range(12.0, 26.0),
				"phase": rng.randf_range(0.0, TAU),
			})

	# 7. Occasional tiny mossy reef boulder emerging inside Cove Lakes!
	if _lake_style == LakeStyle.COVE_LAKE and radius >= 64.0 and rng.randf() < 0.60:
		var lb0: Dictionary = _pond_lobes[0]
		_pond_reef = {
			"pos": Vector2(lb0["offset"]) + Vector2(rng.randf_range(-14.0, 14.0), rng.randf_range(-14.0, 14.0)),
			"r": rng.randf_range(11.0, 16.0),
		}

func _metaball_field(p: Vector2) -> float:
	var v := 0.0
	for lb in _pond_lobes:
		var d2 := p.distance_squared_to(Vector2(lb["offset"]))
		var r: float = float(lb["rad"])
		v += (r * r) / maxf(d2, 4.0)
	return v

func _extract_metaball_loop(threshold: float, half_ext: float, grid_n: int) -> PackedVector2Array:
	var step := (half_ext * 2.0) / float(grid_n)
	var vals := PackedFloat32Array()
	vals.resize((grid_n + 1) * (grid_n + 1))
	for gy in range(grid_n + 1):
		var wy := -half_ext + float(gy) * step
		for gx in range(grid_n + 1):
			var wx := -half_ext + float(gx) * step
			vals[gy * (grid_n + 1) + gx] = _metaball_field(Vector2(wx, wy))

	# Collect oriented contour segments via Marching Squares
	var segs: Array[Array] = []
	for gy in range(grid_n):
		for gx in range(grid_n):
			var v0 := vals[gy * (grid_n + 1) + gx]
			var v1 := vals[gy * (grid_n + 1) + gx + 1]
			var v2 := vals[(gy + 1) * (grid_n + 1) + gx + 1]
			var v3 := vals[(gy + 1) * (grid_n + 1) + gx]
			var mask := (1 if v0 >= threshold else 0) | (2 if v1 >= threshold else 0) | (4 if v2 >= threshold else 0) | (8 if v3 >= threshold else 0)
			if mask == 0 or mask == 15:
				continue
			var x0 := -half_ext + float(gx) * step
			var y0 := -half_ext + float(gy) * step
			var p_top := Vector2(x0 + step * clampf((threshold - v0) / (v1 - v0 + 1e-6), 0.05, 0.95), y0)
			var p_right := Vector2(x0 + step, y0 + step * clampf((threshold - v1) / (v2 - v1 + 1e-6), 0.05, 0.95))
			var p_bot := Vector2(x0 + step * clampf((threshold - v3) / (v2 - v3 + 1e-6), 0.05, 0.95), y0 + step)
			var p_left := Vector2(x0, y0 + step * clampf((threshold - v0) / (v3 - v0 + 1e-6), 0.05, 0.95))

			match mask:
				1, 14: segs.append([p_left, p_top])
				2, 13: segs.append([p_top, p_right])
				3, 12: segs.append([p_left, p_right])
				4, 11: segs.append([p_right, p_bot])
				5:
					segs.append([p_left, p_top])
					segs.append([p_right, p_bot])
				6, 9: segs.append([p_top, p_bot])
				7, 8: segs.append([p_left, p_bot])
				10:
					segs.append([p_top, p_right])
					segs.append([p_left, p_bot])

	if segs.size() < 4:
		return PackedVector2Array()

	# Stitch segments into longest closed contour loop
	var used: Array[bool] = []
	used.resize(segs.size())
	used.fill(false)
	var best_loop: Array[Vector2] = []

	for start_i in range(segs.size()):
		if used[start_i]:
			continue
		used[start_i] = true
		var loop: Array[Vector2] = [segs[start_i][0], segs[start_i][1]]
		var growing := true
		while growing:
			growing = false
			var tail := loop[loop.size() - 1]
			var best_j := -1
			var best_d := 2.5
			var flip := false
			for j in range(segs.size()):
				if used[j]:
					continue
				var d0 := tail.distance_to(segs[j][0])
				if d0 < best_d:
					best_d = d0
					best_j = j
					flip = false
				var d1 := tail.distance_to(segs[j][1])
				if d1 < best_d:
					best_d = d1
					best_j = j
					flip = true
			if best_j >= 0:
				used[best_j] = true
				loop.append(segs[best_j][0] if flip else segs[best_j][1])
				growing = true
		if loop.size() > best_loop.size():
			best_loop = loop

	if best_loop.size() < 6:
		return PackedVector2Array()

	# Two quick passes of Chaikin corner smoothing for silky-smooth organic lake edges!
	var pts := best_loop
	for _pass in range(2):
		var sm: Array[Vector2] = []
		var n := pts.size()
		for i in range(n):
			var a := pts[i]
			var b := pts[(i + 1) % n]
			sm.append(a.lerp(b, 0.25))
			sm.append(a.lerp(b, 0.75))
		pts = sm

	# Downsample cleanly to ~42 vertices for fast 60fps CanvasItem drawing!
	var out := PackedVector2Array()
	var stride := maxi(1, int(floor(float(pts.size()) / 42.0)))
	for i in range(0, pts.size(), stride):
		out.append(pts[i])
	return out

func _generate_rock_shape() -> void:
	var count := 9
	_rock_pts.clear()
	_rock_hi_pts.clear()
	_moss_pts.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_seed_val * 1000.0) + 17
	for i in range(count):
		var a := float(i) * TAU / float(count)
		var r := radius * rng.randf_range(0.84, 1.08)
		var pt := Vector2(cos(a) * r, sin(a) * r * 0.86)
		_rock_pts.append(pt)
		_rock_hi_pts.append(pt * 0.68 + Vector2(-radius * 0.14, -radius * 0.16))
	for i in range(5):
		var a := -2.2 + float(i) * 0.45
		var r := radius * rng.randf_range(0.6, 0.85)
		_moss_pts.append(Vector2(cos(a) * r, sin(a) * r * 0.72) + Vector2(-radius * 0.08, -radius * 0.1))

func _build_tree_canopy() -> void:
	_canopy_node = TreeCanopyDrawer.new()
	_canopy_node.canopy_radius = canopy_radius
	_canopy_node.seed_val = _seed_val
	_canopy_node.z_index = 40
	add_child(_canopy_node)

func _draw() -> void:
	if kind == Kind.ROCK:
		draw_circle(Vector2(4.0, 6.0), radius * 1.04, Color(0.05, 0.12, 0.06, 0.34))
		if _rock_tex != null:
			var sz := radius * 2.35
			draw_set_transform(Vector2.ZERO, _rot_angle, Vector2.ONE)
			draw_texture_rect(_rock_tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, Color.WHITE)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif _rock_pts.size() >= 3:
			draw_colored_polygon(_rock_pts, Color(0.46, 0.48, 0.50))
			draw_colored_polygon(_rock_hi_pts, Color(0.64, 0.66, 0.68))
	elif kind == Kind.POND:
		_draw_organic_lake()
	else:
		draw_circle(Vector2(10.0, 14.0), canopy_radius * 0.86, Color(0.04, 0.11, 0.05, 0.28))
		for i in range(5):
			var a := float(i) * TAU / 5.0 + _seed_val
			var tip := Vector2(cos(a), sin(a)) * (radius * 1.32)
			draw_line(Vector2.ZERO, tip, Color(0.38, 0.24, 0.13), 5.5, false)
		draw_circle(Vector2.ZERO, radius, Color(0.42, 0.26, 0.14))
		draw_circle(Vector2(-radius * 0.18, -radius * 0.18), radius * 0.62, Color(0.54, 0.36, 0.20))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 20, Color(0.24, 0.14, 0.07), 2.2, false)

func _draw_organic_lake() -> void:
	# STATIC LAKE BASE: Drawn ONCE per lake — ZERO per-frame polygon re-triangulation!
	if _pond_water_poly.size() < 4:
		return

	# 1. Soft recessed grassy-sand natural shoreline apron
	if _pond_bank_poly.size() >= 4:
		draw_set_transform(Vector2(0.0, 4.0), 0.0, Vector2.ONE)
		draw_colored_polygon(_pond_bank_poly, Color(0.14, 0.30, 0.12, 0.34))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_colored_polygon(_pond_bank_poly, Color(0.76, 0.72, 0.50, 0.90))
		var bank_closed := _pond_bank_poly.duplicate()
		bank_closed.append(_pond_bank_poly[0])
		draw_polyline(bank_closed, Color(0.36, 0.42, 0.22, 0.58), 2.6, true)

	# 2. Shallow crystal-turquoise water basin + mid & deep sapphire-teal depth contours
	draw_colored_polygon(_pond_water_poly, Color(0.22, 0.78, 0.84))
	if _pond_mid_poly.size() >= 4:
		draw_colored_polygon(_pond_mid_poly, Color(0.13, 0.62, 0.82))
	if _pond_deep_poly.size() >= 4:
		draw_colored_polygon(_pond_deep_poly, Color(0.08, 0.48, 0.74, 0.85))

	# 3. Tiny emerging mossy reef boulder on Cove Lakes
	if not _pond_reef.is_empty():
		var rp: Vector2 = _pond_reef["pos"]
		var rr: float = float(_pond_reef["r"])
		draw_circle(rp + Vector2(2.0, 3.0), rr * 1.02, Color(0.04, 0.22, 0.30, 0.38))
		draw_circle(rp, rr, Color(0.54, 0.56, 0.54))
		draw_circle(rp + Vector2(-rr * 0.2, -rr * 0.22), rr * 0.58, Color(0.70, 0.72, 0.68))
		draw_circle(rp + Vector2(-rr * 0.22, -rr * 0.28), rr * 0.34, Color(0.32, 0.66, 0.26))

	# 4. Natural Notched Lily Pad Clusters + Lotus Blossoms (static crisp leaves)
	for pad in _pond_pads:
		var pp: Vector2 = pad["pos"]
		var pr: float = float(pad["r"])
		var notch: float = float(pad["notch"])
		var pad_pts := PackedVector2Array([pp])
		var steps := 12
		for i in range(steps + 1):
			var a := notch + 0.30 + (TAU - 0.60) * (float(i) / float(steps))
			pad_pts.append(pp + Vector2(cos(a), sin(a)) * pr)
		draw_set_transform(Vector2(1.8, 2.8), 0.0, Vector2.ONE)
		draw_colored_polygon(pad_pts, Color(0.04, 0.22, 0.30, 0.34))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_colored_polygon(pad_pts, Color(0.20, 0.70, 0.28))
		draw_polyline(pad_pts, Color(0.11, 0.44, 0.16), 1.6, true)
		for vi in range(3):
			var va := notch + 1.0 + float(vi) * 1.65
			draw_line(pp, pp + Vector2(cos(va), sin(va)) * (pr * 0.76), Color(0.42, 0.86, 0.40, 0.65), 1.2, true)
		if bool(pad["has_lotus"]):
			var fl_col := Color(1.0, 0.56, 0.78) if bool(pad["lotus_pink"]) else Color(1.0, 0.96, 0.98)
			for k in range(6):
				var pa := float(k) * (TAU / 6.0) + notch
				draw_circle(pp + Vector2(cos(pa), sin(pa)) * (pr * 0.34), pr * 0.23, fl_col)
			draw_circle(pp, pr * 0.19, Color(1.0, 0.88, 0.24))

	# 5. Scattered Natural River Pebbles along shoreline
	for pb in _pond_pebbles:
		draw_set_transform(Vector2(pb["pos"]), float(pb["rot"]), Vector2(1.0, float(pb["ry"]) / maxf(float(pb["rx"]), 1.0)))
		draw_circle(Vector2(0.8, 1.4), float(pb["rx"]), Color(0.12, 0.20, 0.10, 0.32))
		draw_circle(Vector2.ZERO, float(pb["rx"]), Color(pb["col"]))
		draw_circle(Vector2(-float(pb["rx"]) * 0.24, -float(pb["rx"]) * 0.24), float(pb["rx"]) * 0.38, Color(1.0, 0.99, 0.94, 0.42))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 6. Rustic Wooden Fishing Pier / Dock
	if not _pond_dock.is_empty():
		var orig: Vector2 = _pond_dock["origin"]
		var dir: Vector2 = _pond_dock["dir"]
		var dlen: float = float(_pond_dock["len"])
		var dw: float = float(_pond_dock["w"])
		draw_set_transform(orig, dir.angle(), Vector2.ONE)
		draw_rect(Rect2(2.0, -dw * 0.5 + 4.0, dlen, dw), Color(0.04, 0.20, 0.28, 0.36))
		var planks := 5
		var p_step := dlen / float(planks)
		for pi in range(planks):
			var shade := 0.92 + 0.08 * float((pi * 3) % 2)
			draw_rect(Rect2(float(pi) * p_step + 1.0, -dw * 0.5, p_step - 2.0, dw), Color(0.68 * shade, 0.46 * shade, 0.24 * shade))
			draw_rect(Rect2(float(pi) * p_step + 1.0, -dw * 0.5, p_step - 2.0, dw), Color(0.36, 0.22, 0.09), false, 1.4)
		for post in [Vector2(4.0, -dw * 0.46), Vector2(4.0, dw * 0.46), Vector2(dlen - 4.0, -dw * 0.46), Vector2(dlen - 4.0, dw * 0.46)]:
			draw_circle(post, 3.8, Color(0.32, 0.18, 0.08))
			draw_circle(post, 2.4, Color(0.74, 0.52, 0.28))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func draw_lake_dynamic_overlay(drawer: CanvasItem) -> void:
	# ULTRA-LIGHTWEIGHT DYNAMIC LAYER (~12Hz, culled when off-screen!): Koi + Shimmers + Swaying Reeds!
	var t := Time.get_ticks_msec() * 0.001 + _seed_val
	if _pond_water_poly.size() >= 4:
		var foam_scale := 0.955 + 0.022 * sin(t * 2.1)
		var foam_pts := PackedVector2Array()
		for p in _pond_water_poly:
			foam_pts.append(p * foam_scale)
		foam_pts.append(foam_pts[0])
		drawer.draw_polyline(foam_pts, Color(0.86, 0.99, 1.0, 0.38 + 0.14 * sin(t * 2.1)), 2.2, false)

	for sh in _pond_shimmers:
		var sp: Vector2 = sh["pos"]
		var sw: float = float(sh["w"])
		var ph: float = float(sh["phase"])
		var sx := sp.x + sin(t * 1.1 + ph) * 4.5
		var alpha := 0.22 + 0.18 * sin(t * 2.4 + ph)
		drawer.draw_line(Vector2(sx - sw * 0.5, sp.y), Vector2(sx + sw * 0.5, sp.y), Color(0.88, 0.99, 1.0, alpha), 2.2, false)

	for k in _pond_koi:
		var kc: Vector2 = k["center"]
		var rx: float = float(k["orbit_rx"])
		var ry: float = float(k["orbit_ry"])
		var spd: float = float(k["speed"])
		var ph: float = float(k["phase"])
		var rot: float = float(k["rot"])
		var sz: float = float(k["size"])
		var col: Color = k["col"]

		var ang := t * spd + ph
		var local_p := Vector2(cos(ang) * rx, sin(ang) * ry).rotated(rot)
		var next_p := Vector2(cos(ang + 0.08 * signf(spd)) * rx, sin(ang + 0.08 * signf(spd)) * ry).rotated(rot)
		var fpos := kc + local_p
		var heading := (next_p - local_p).angle()
		var wag := sin(t * 8.5 + ph) * 0.38

		drawer.draw_set_transform(fpos, heading, Vector2.ONE)
		var tail_tip := Vector2(-sz * 1.35, sin(wag) * sz * 0.55)
		drawer.draw_colored_polygon(PackedVector2Array([
			Vector2(-sz * 0.45, 0.0),
			tail_tip + Vector2(0.0, -sz * 0.34),
			tail_tip + Vector2(0.0, sz * 0.34),
		]), Color(col.r, col.g, col.b, 0.85))
		drawer.draw_set_transform(fpos, heading, Vector2(1.35, 0.62))
		drawer.draw_circle(Vector2.ZERO, sz * 0.55, Color(col.r, col.g, col.b, 0.92))
		drawer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	for rd in _pond_reeds:
		var rp: Vector2 = rd["pos"]
		var rlen: float = float(rd["len"])
		var ang: float = float(rd["ang"]) + sin(t * 2.2 + float(rd["phase"])) * 0.16
		var tip := rp + Vector2(cos(ang), sin(ang)) * rlen
		drawer.draw_line(rp, tip, Color(0.18, 0.54, 0.18), 2.6, false)
		if bool(rd["cattail"]):
			drawer.draw_line(rp.lerp(tip, 0.65), rp.lerp(tip, 0.96), Color(0.46, 0.24, 0.10), 5.0, false)


class LakeAnimOverlay extends Node2D:
	var owner_lake: Node2D = null

	func _draw() -> void:
		if owner_lake != null and owner_lake.has_method("draw_lake_dynamic_overlay"):
			owner_lake.call("draw_lake_dynamic_overlay", self)


class TreeCanopyDrawer extends Node2D:
	var canopy_radius: float = 54.0
	var seed_val: float = 0.0
	var _tex: Texture2D = null

	func _ready() -> void:
		_tex = load("res://assets/sprites/tree_canopy.png")

	func _draw() -> void:
		if _tex != null:
			var sz := canopy_radius * 2.15
			draw_set_transform(Vector2(0.0, -8.0), fmod(seed_val, TAU), Vector2.ONE)
			draw_texture_rect(_tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, Color.WHITE)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_circle(Vector2(0.0, -8.0), canopy_radius * 0.8, Color(0.18, 0.52, 0.20))
