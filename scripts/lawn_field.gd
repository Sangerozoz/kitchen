extends Node2D
class_name LawnField

signal chunk_created(chunk_coord: Vector2i, chunk_rect: Rect2)

const CELL_SIZE := 16.0
const CHUNK_CELLS := 40
const CHUNK_PX := float(CHUNK_CELLS) * CELL_SIZE # 640x640 px per seamless chunk!

var yard_theme: int = 0
var mowed_cells: int = 0

var _shader: Shader
var _fever_strength: float = 0.0
var _chunks: Dictionary = {} # Vector2i -> Dictionary (mowed, special, img, tex, rect, mat, dirty)
var _dirty_chunks: Dictionary = {}
var _active_center: Vector2i = Vector2i(999999, 999999)
var _tex_upload_accum: float = 0.0
var _chunk_container: Node2D

func _ready() -> void:
	z_index = 0
	_shader = load("res://shaders/lawn.gdshader")
	_chunk_container = Node2D.new()
	add_child(_chunk_container)

func reset_infinite_world(theme_id: int, focus_pos: Vector2 = Vector2.ZERO, emit_chunk_events: bool = true) -> void:
	yard_theme = clampi(theme_id, 0, 4)
	mowed_cells = 0
	_fever_strength = 0.0
	_active_center = Vector2i(999999, 999999)
	for ch_raw in _chunks.values():
		var ch: Dictionary = ch_raw
		var tr: TextureRect = ch.get("rect", null)
		if is_instance_valid(tr):
			tr.queue_free()
	_chunks.clear()
	_dirty_chunks.clear()
	update_focus(focus_pos, emit_chunk_events)

func set_fever_strength(val: float) -> void:
	if absf(val - _fever_strength) < 0.005:
		return
	_fever_strength = val
	for ch_raw in _chunks.values():
		var ch: Dictionary = ch_raw
		var tr: TextureRect = ch.get("rect", null)
		if is_instance_valid(tr) and tr.visible:
			var mat: ShaderMaterial = ch.get("mat", null)
			if mat != null:
				mat.set_shader_parameter("fever_strength", val)

func world_to_chunk(world_pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(world_pos.x / CHUNK_PX)), int(floor(world_pos.y / CHUNK_PX)))

func get_chunk_rect(cc: Vector2i) -> Rect2:
	return Rect2(Vector2(float(cc.x) * CHUNK_PX, float(cc.y) * CHUNK_PX), Vector2(CHUNK_PX, CHUNK_PX))

## Streams a 3x3 grid (1920x1920px) of seamless chunks around the mower — TRUE zero-boundary infinite world!
func update_focus(world_pos: Vector2, emit_chunk_events: bool = true) -> void:
	var center_cc := world_to_chunk(world_pos)
	if center_cc == _active_center and not _chunks.is_empty():
		return
	_active_center = center_cc

	# Ensure 3x3 active chunks exist & are visible
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var cc := Vector2i(center_cc.x + dx, center_cc.y + dy)
			var created := false
			if not _chunks.has(cc):
				_create_chunk(cc)
				created = true
			var ch: Dictionary = _chunks[cc]
			var tr: TextureRect = ch["rect"]
			if not tr.visible:
				tr.visible = true
				var mat: ShaderMaterial = ch["mat"]
				mat.set_shader_parameter("fever_strength", _fever_strength)
			if created and emit_chunk_events:
				chunk_created.emit(cc, get_chunk_rect(cc))

	# Hide chunks > 2 away and FREE distant chunks > 3 away so WebGL VRAM & CPU stay strictly bounded!
	var to_free: Array[Vector2i] = []
	for cc_key in _chunks.keys():
		var cc: Vector2i = cc_key
		var dist := maxi(absi(cc.x - center_cc.x), absi(cc.y - center_cc.y))
		if dist > 3:
			to_free.append(cc)
		elif dist > 2:
			var tr: TextureRect = _chunks[cc]["rect"]
			if tr.visible:
				tr.visible = false
	for cc in to_free:
		var ch: Dictionary = _chunks[cc]
		var tr: TextureRect = ch.get("rect", null)
		if is_instance_valid(tr):
			tr.queue_free()
		_chunks.erase(cc)
		_dirty_chunks.erase(cc)

func _create_chunk(cc: Vector2i) -> void:
	var count := CHUNK_CELLS * CHUNK_CELLS
	var mowed_arr := PackedByteArray()
	mowed_arr.resize(count)
	mowed_arr.fill(0)
	var spec_arr := PackedByteArray()
	spec_arr.resize(count)
	spec_arr.fill(0)

	var img := Image.create(CHUNK_CELLS, CHUNK_CELLS, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 1.0))
	var tex := ImageTexture.create_from_image(img)

	var origin := Vector2(float(cc.x) * CHUNK_PX, float(cc.y) * CHUNK_PX)
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("grid_size", Vector2(CHUNK_CELLS, CHUNK_CELLS))
	mat.set_shader_parameter("field_size", Vector2(CHUNK_PX, CHUNK_PX))
	mat.set_shader_parameter("world_origin", origin)
	mat.set_shader_parameter("yard_theme", yard_theme)
	mat.set_shader_parameter("fever_strength", _fever_strength)

	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.position = origin
	tr.size = Vector2(CHUNK_PX, CHUNK_PX)
	tr.texture = tex
	tr.material = mat
	_chunk_container.add_child(tr)

	_chunks[cc] = {
		"mowed": mowed_arr,
		"special": spec_arr,
		"img": img,
		"tex": tex,
		"rect": tr,
		"mat": mat,
		"dirty": false,
	}

func _get_or_create_chunk(cc: Vector2i) -> Dictionary:
	if not _chunks.has(cc):
		_create_chunk(cc)
		var dist := maxi(absi(cc.x - _active_center.x), absi(cc.y - _active_center.y))
		if dist > 2:
			(_chunks[cc]["rect"] as TextureRect).visible = false
	return _chunks[cc]

func _write_chunk_pixel(ch: Dictionary, lx: int, ly: int) -> void:
	var idx := ly * CHUNK_CELLS + lx
	var m: int = (ch["mowed"] as PackedByteArray)[idx]
	var sp: int = (ch["special"] as PackedByteArray)[idx]
	var r_val := 1.0 if m == 1 else 0.0
	var g_val := 0.5 if sp == 1 else (1.0 if sp == 2 else 0.0)
	var b_val := 1.0 if m == 2 else 0.0
	(ch["img"] as Image).set_pixel(lx, ly, Color(r_val, g_val, b_val, 1.0))

func mow_circle(world_pos: Vector2, radius: float) -> Dictionary:
	var min_gx := int(floor((world_pos.x - radius) / CELL_SIZE))
	var max_gx := int(ceil((world_pos.x + radius) / CELL_SIZE))
	var min_gy := int(floor((world_pos.y - radius) / CELL_SIZE))
	var max_gy := int(ceil((world_pos.y + radius) / CELL_SIZE))
	var r2 := radius * radius
	var cut_normal := 0
	var cut_special := 0

	var min_cx := int(floor(float(min_gx) / float(CHUNK_CELLS)))
	var max_cx := int(floor(float(max_gx) / float(CHUNK_CELLS)))
	var min_cy := int(floor(float(min_gy) / float(CHUNK_CELLS)))
	var max_cy := int(floor(float(max_gy) / float(CHUNK_CELLS)))

	for cy in range(min_cy, max_cy + 1):
		for cx in range(min_cx, max_cx + 1):
			var cc := Vector2i(cx, cy)
			if not _chunks.has(cc):
				continue
			var ch: Dictionary = _chunks[cc]
			var mowed_arr: PackedByteArray = ch["mowed"]
			var spec_arr: PackedByteArray = ch["special"]
			var c_gx0 := cx * CHUNK_CELLS
			var c_gy0 := cy * CHUNK_CELLS
			var x0 := maxi(min_gx - c_gx0, 0)
			var x1 := mini(max_gx - c_gx0, CHUNK_CELLS - 1)
			var y0 := maxi(min_gy - c_gy0, 0)
			var y1 := mini(max_gy - c_gy0, CHUNK_CELLS - 1)
			var changed := false
			for ly in range(y0, y1 + 1):
				var wy := (float(c_gy0 + ly) + 0.5) * CELL_SIZE
				var dy := wy - world_pos.y
				var dy2 := dy * dy
				var row_off := ly * CHUNK_CELLS
				for lx in range(x0, x1 + 1):
					var idx := row_off + lx
					if mowed_arr[idx] != 0:
						continue
					var wx := (float(c_gx0 + lx) + 0.5) * CELL_SIZE
					var dx := wx - world_pos.x
					if dx * dx + dy2 <= r2:
						mowed_arr[idx] = 1
						mowed_cells += 1
						if spec_arr[idx] > 0:
							cut_special += 1
							spec_arr[idx] = 0
						else:
							cut_normal += 1
						_write_chunk_pixel(ch, lx, ly)
						changed = true
			if changed:
				ch["dirty"] = true
				_dirty_chunks[cc] = true
	return {"normal": cut_normal, "special": cut_special}

func mark_obstacle_circle(world_pos: Vector2, radius: float) -> void:
	var min_gx := int(floor((world_pos.x - radius) / CELL_SIZE))
	var max_gx := int(ceil((world_pos.x + radius) / CELL_SIZE))
	var min_gy := int(floor((world_pos.y - radius) / CELL_SIZE))
	var max_gy := int(ceil((world_pos.y + radius) / CELL_SIZE))
	var r2 := radius * radius
	var min_cx := int(floor(float(min_gx) / float(CHUNK_CELLS)))
	var max_cx := int(floor(float(max_gx) / float(CHUNK_CELLS)))
	var min_cy := int(floor(float(min_gy) / float(CHUNK_CELLS)))
	var max_cy := int(floor(float(max_gy) / float(CHUNK_CELLS)))

	for cy in range(min_cy, max_cy + 1):
		for cx in range(min_cx, max_cx + 1):
			var cc := Vector2i(cx, cy)
			if not _chunks.has(cc):
				continue
			var ch: Dictionary = _chunks[cc]
			var mowed_arr: PackedByteArray = ch["mowed"]
			var spec_arr: PackedByteArray = ch["special"]
			var c_gx0 := cx * CHUNK_CELLS
			var c_gy0 := cy * CHUNK_CELLS
			var x0 := maxi(min_gx - c_gx0, 0)
			var x1 := mini(max_gx - c_gx0, CHUNK_CELLS - 1)
			var y0 := maxi(min_gy - c_gy0, 0)
			var y1 := mini(max_gy - c_gy0, CHUNK_CELLS - 1)
			var changed := false
			for ly in range(y0, y1 + 1):
				var wy := (float(c_gy0 + ly) + 0.5) * CELL_SIZE
				for lx in range(x0, x1 + 1):
					var wx := (float(c_gx0 + lx) + 0.5) * CELL_SIZE
					if Vector2(wx, wy).distance_squared_to(world_pos) <= r2:
						var idx := ly * CHUNK_CELLS + lx
						if mowed_arr[idx] != 2:
							mowed_arr[idx] = 2
							spec_arr[idx] = 0
							_write_chunk_pixel(ch, lx, ly)
							changed = true
			if changed:
				ch["dirty"] = true
				_dirty_chunks[cc] = true

func clear_obstacle_cells(world_pos: Vector2, radius: float) -> void:
	var min_gx := int(floor((world_pos.x - radius) / CELL_SIZE))
	var max_gx := int(ceil((world_pos.x + radius) / CELL_SIZE))
	var min_gy := int(floor((world_pos.y - radius) / CELL_SIZE))
	var max_gy := int(ceil((world_pos.y + radius) / CELL_SIZE))
	var r2 := radius * radius
	var min_cx := int(floor(float(min_gx) / float(CHUNK_CELLS)))
	var max_cx := int(floor(float(max_gx) / float(CHUNK_CELLS)))
	var min_cy := int(floor(float(min_gy) / float(CHUNK_CELLS)))
	var max_cy := int(floor(float(max_gy) / float(CHUNK_CELLS)))

	for cy in range(min_cy, max_cy + 1):
		for cx in range(min_cx, max_cx + 1):
			var cc := Vector2i(cx, cy)
			if not _chunks.has(cc):
				continue
			var ch: Dictionary = _chunks[cc]
			var mowed_arr: PackedByteArray = ch["mowed"]
			var spec_arr: PackedByteArray = ch["special"]
			var c_gx0 := cx * CHUNK_CELLS
			var c_gy0 := cy * CHUNK_CELLS
			var x0 := maxi(min_gx - c_gx0, 0)
			var x1 := mini(max_gx - c_gx0, CHUNK_CELLS - 1)
			var y0 := maxi(min_gy - c_gy0, 0)
			var y1 := mini(max_gy - c_gy0, CHUNK_CELLS - 1)
			var changed := false
			for ly in range(y0, y1 + 1):
				var wy := (float(c_gy0 + ly) + 0.5) * CELL_SIZE
				for lx in range(x0, x1 + 1):
					var wx := (float(c_gx0 + lx) + 0.5) * CELL_SIZE
					if Vector2(wx, wy).distance_squared_to(world_pos) <= r2:
						var idx := ly * CHUNK_CELLS + lx
						if mowed_arr[idx] == 2:
							mowed_arr[idx] = 1
							spec_arr[idx] = 0
							mowed_cells += 1
							_write_chunk_pixel(ch, lx, ly)
							changed = true
			if changed:
				ch["dirty"] = true
				_dirty_chunks[cc] = true

func snap_clear_around_point(world_pos: Vector2, radius: float) -> Dictionary:
	return mow_circle(world_pos, radius)

## Used by Giant Boss Dog & Stampede Sheep to strip uncut grass bare (NO score/EXP for player!)
func destroy_grass_circle(world_pos: Vector2, radius: float) -> void:
	var min_gx := int(floor((world_pos.x - radius) / CELL_SIZE))
	var max_gx := int(ceil((world_pos.x + radius) / CELL_SIZE))
	var min_gy := int(floor((world_pos.y - radius) / CELL_SIZE))
	var max_gy := int(ceil((world_pos.y + radius) / CELL_SIZE))
	var r2 := radius * radius
	var min_cx := int(floor(float(min_gx) / float(CHUNK_CELLS)))
	var max_cx := int(floor(float(max_gx) / float(CHUNK_CELLS)))
	var min_cy := int(floor(float(min_gy) / float(CHUNK_CELLS)))
	var max_cy := int(floor(float(max_gy) / float(CHUNK_CELLS)))

	for cy in range(min_cy, max_cy + 1):
		for cx in range(min_cx, max_cx + 1):
			var cc := Vector2i(cx, cy)
			if not _chunks.has(cc):
				continue
			var ch: Dictionary = _chunks[cc]
			var mowed_arr: PackedByteArray = ch["mowed"]
			var spec_arr: PackedByteArray = ch["special"]
			var c_gx0 := cx * CHUNK_CELLS
			var c_gy0 := cy * CHUNK_CELLS
			var x0 := maxi(min_gx - c_gx0, 0)
			var x1 := mini(max_gx - c_gx0, CHUNK_CELLS - 1)
			var y0 := maxi(min_gy - c_gy0, 0)
			var y1 := mini(max_gy - c_gy0, CHUNK_CELLS - 1)
			var changed := false
			for ly in range(y0, y1 + 1):
				var wy := (float(c_gy0 + ly) + 0.5) * CELL_SIZE
				var dy := wy - world_pos.y
				var dy2 := dy * dy
				var row_off := ly * CHUNK_CELLS
				for lx in range(x0, x1 + 1):
					var idx := row_off + lx
					if mowed_arr[idx] != 0:
						continue
					var wx := (float(c_gx0 + lx) + 0.5) * CELL_SIZE
					var dx := wx - world_pos.x
					if dx * dx + dy2 <= r2:
						mowed_arr[idx] = 1
						spec_arr[idx] = 0
						_write_chunk_pixel(ch, lx, ly)
						changed = true
			if changed:
				ch["dirty"] = true
				_dirty_chunks[cc] = true

## Used by Giant Boss Dog's Tail-Whip Shockwave to strip an entire fan sector bare!
func destroy_grass_sector(origin: Vector2, dir: Vector2, radius: float, half_angle: float) -> void:
	var fwd := dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	var cos_lim := cos(half_angle)
	var min_gx := int(floor((origin.x - radius) / CELL_SIZE))
	var max_gx := int(ceil((origin.x + radius) / CELL_SIZE))
	var min_gy := int(floor((origin.y - radius) / CELL_SIZE))
	var max_gy := int(ceil((origin.y + radius) / CELL_SIZE))
	var r2 := radius * radius
	var min_cx := int(floor(float(min_gx) / float(CHUNK_CELLS)))
	var max_cx := int(floor(float(max_gx) / float(CHUNK_CELLS)))
	var min_cy := int(floor(float(min_gy) / float(CHUNK_CELLS)))
	var max_cy := int(floor(float(max_gy) / float(CHUNK_CELLS)))

	for cy in range(min_cy, max_cy + 1):
		for cx in range(min_cx, max_cx + 1):
			var cc := Vector2i(cx, cy)
			if not _chunks.has(cc):
				continue
			var ch: Dictionary = _chunks[cc]
			var mowed_arr: PackedByteArray = ch["mowed"]
			var spec_arr: PackedByteArray = ch["special"]
			var c_gx0 := cx * CHUNK_CELLS
			var c_gy0 := cy * CHUNK_CELLS
			var x0 := maxi(min_gx - c_gx0, 0)
			var x1 := mini(max_gx - c_gx0, CHUNK_CELLS - 1)
			var y0 := maxi(min_gy - c_gy0, 0)
			var y1 := mini(max_gy - c_gy0, CHUNK_CELLS - 1)
			var changed := false
			for ly in range(y0, y1 + 1):
				var wy := (float(c_gy0 + ly) + 0.5) * CELL_SIZE
				var dy := wy - origin.y
				var dy2 := dy * dy
				var row_off := ly * CHUNK_CELLS
				for lx in range(x0, x1 + 1):
					var idx := row_off + lx
					if mowed_arr[idx] != 0:
						continue
					var wx := (float(c_gx0 + lx) + 0.5) * CELL_SIZE
					var dx := wx - origin.x
					var d2 := dx * dx + dy2
					if d2 <= r2:
						if d2 < 256.0 or ((dx * fwd.x + dy * fwd.y) / sqrt(d2)) >= cos_lim:
							mowed_arr[idx] = 1
							spec_arr[idx] = 0
							_write_chunk_pixel(ch, lx, ly)
							changed = true
			if changed:
				ch["dirty"] = true
				_dirty_chunks[cc] = true

## Used by Giant Boss Dog to stomp mowed grass back into tall untamed turf!
func regrow_circle(world_pos: Vector2, radius: float) -> void:
	var min_gx := int(floor((world_pos.x - radius) / CELL_SIZE))
	var max_gx := int(ceil((world_pos.x + radius) / CELL_SIZE))
	var min_gy := int(floor((world_pos.y - radius) / CELL_SIZE))
	var max_gy := int(ceil((world_pos.y + radius) / CELL_SIZE))
	var r2 := radius * radius
	var min_cx := int(floor(float(min_gx) / float(CHUNK_CELLS)))
	var max_cx := int(floor(float(max_gx) / float(CHUNK_CELLS)))
	var min_cy := int(floor(float(min_gy) / float(CHUNK_CELLS)))
	var max_cy := int(floor(float(max_gy) / float(CHUNK_CELLS)))

	for cy in range(min_cy, max_cy + 1):
		for cx in range(min_cx, max_cx + 1):
			var cc := Vector2i(cx, cy)
			if not _chunks.has(cc):
				continue
			var ch: Dictionary = _chunks[cc]
			var mowed_arr: PackedByteArray = ch["mowed"]
			var c_gx0 := cx * CHUNK_CELLS
			var c_gy0 := cy * CHUNK_CELLS
			var x0 := maxi(min_gx - c_gx0, 0)
			var x1 := mini(max_gx - c_gx0, CHUNK_CELLS - 1)
			var y0 := maxi(min_gy - c_gy0, 0)
			var y1 := mini(max_gy - c_gy0, CHUNK_CELLS - 1)
			var changed := false
			for ly in range(y0, y1 + 1):
				var wy := (float(c_gy0 + ly) + 0.5) * CELL_SIZE
				for lx in range(x0, x1 + 1):
					var wx := (float(c_gx0 + lx) + 0.5) * CELL_SIZE
					if Vector2(wx, wy).distance_squared_to(world_pos) <= r2:
						var idx := ly * CHUNK_CELLS + lx
						if mowed_arr[idx] == 1:
							mowed_arr[idx] = 0
							_write_chunk_pixel(ch, lx, ly)
							changed = true
			if changed:
				ch["dirty"] = true
				_dirty_chunks[cc] = true

func spawn_special_patch(center: Vector2, radius_px: float, is_flower_turf: bool = false) -> int:
	var min_gx := int(floor((center.x - radius_px * 1.2) / CELL_SIZE))
	var max_gx := int(ceil((center.x + radius_px * 1.2) / CELL_SIZE))
	var min_gy := int(floor((center.y - radius_px * 1.2) / CELL_SIZE))
	var max_gy := int(ceil((center.y + radius_px * 1.2) / CELL_SIZE))
	var r2 := radius_px * radius_px
	var spec_val := 2 if is_flower_turf else 1
	var painted := 0
	var phase := randf() * TAU

	var min_cx := int(floor(float(min_gx) / float(CHUNK_CELLS)))
	var max_cx := int(floor(float(max_gx) / float(CHUNK_CELLS)))
	var min_cy := int(floor(float(min_gy) / float(CHUNK_CELLS)))
	var max_cy := int(floor(float(max_gy) / float(CHUNK_CELLS)))

	for cy in range(min_cy, max_cy + 1):
		for cx in range(min_cx, max_cx + 1):
			var cc := Vector2i(cx, cy)
			if not _chunks.has(cc):
				continue
			var ch: Dictionary = _chunks[cc]
			var mowed_arr: PackedByteArray = ch["mowed"]
			var spec_arr: PackedByteArray = ch["special"]
			var c_gx0 := cx * CHUNK_CELLS
			var c_gy0 := cy * CHUNK_CELLS
			var x0 := maxi(min_gx - c_gx0, 0)
			var x1 := mini(max_gx - c_gx0, CHUNK_CELLS - 1)
			var y0 := maxi(min_gy - c_gy0, 0)
			var y1 := mini(max_gy - c_gy0, CHUNK_CELLS - 1)
			var changed := false
			for ly in range(y0, y1 + 1):
				var wy := (float(c_gy0 + ly) + 0.5) * CELL_SIZE
				for lx in range(x0, x1 + 1):
					var wx := (float(c_gx0 + lx) + 0.5) * CELL_SIZE
					var dv := Vector2(wx, wy) - center
					var ang := dv.angle()
					var lobe := 1.0 + 0.14 * sin(ang * 3.0 + phase) + 0.08 * cos(ang * 2.0 - phase * 1.3)
					if dv.length_squared() <= r2 * lobe * lobe:
						var idx := ly * CHUNK_CELLS + lx
						if mowed_arr[idx] == 0:
							spec_arr[idx] = spec_val
							_write_chunk_pixel(ch, lx, ly)
							painted += 1
							changed = true
			if changed:
				ch["dirty"] = true
				_dirty_chunks[cc] = true
	return painted

func get_mowed_sq_meters() -> float:
	return float(mowed_cells) * 0.08

func _process(delta: float) -> void:
	_tex_upload_accum += delta
	if _tex_upload_accum < 0.045:
		return
	_tex_upload_accum = 0.0
	if _dirty_chunks.is_empty():
		return
	for cc in _dirty_chunks.keys():
		if _chunks.has(cc):
			var ch: Dictionary = _chunks[cc]
			(ch["tex"] as ImageTexture).update(ch["img"] as Image)
			ch["dirty"] = false
	_dirty_chunks.clear()
