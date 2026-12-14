extends Node2D
class_name LawnField

signal chunk_created(chunk_coord: Vector2i, chunk_rect: Rect2)

const CELL_SIZE := 16.0
const CHUNK_CELLS := 40
const CHUNK_PX := float(CHUNK_CELLS) * CELL_SIZE # 640x640 px per seamless chunk!
const MEADOW_CARD_SHADER := preload("res://shaders/meadow_cards.gdshader")
const MEADOW_CARD_MASK := preload("res://assets/sprites/meadow_card_mask.png")
const WEB_MEADOW_TEXTURE := preload("res://assets/sprites/meadow_web_tile.png")

const MEADOW_CARD_GRID := 44
const REWARD_SHRUB_SHADER := preload("res://shaders/reward_shrubs.gdshader")

var yard_theme: int = 0
var mowed_cells: int = 0

var _shader: Shader
var _fever_strength: float = 0.0
var _chunks: Dictionary = {} # Vector2i -> Dictionary (mowed, special, img, tex, rect, mat, dirty)
var _dirty_chunks: Dictionary = {}
var _pending_chunks: Array[Vector2i] = []
var _pending_emit_events: bool = true
var _active_center: Vector2i = Vector2i(999999, 999999)
var _tex_upload_accum: float = 0.0
var _chunk_container: Node2D
var _meadow_card_mesh: ArrayMesh
var _meadow_batches: Dictionary = {}
var _reward_shrub_mesh: QuadMesh

func _ready() -> void:
	z_index = 0
	_shader = load("res://shaders/lawn.gdshader")
	_chunk_container = Node2D.new()
	add_child(_chunk_container)

func _free_chunk_resources(ch: Dictionary) -> void:
	var tr: TextureRect = ch.get("rect", null)
	if is_instance_valid(tr):
		var shrubs := tr.get_node_or_null("RewardShrubs") as MultiMeshInstance2D
		if is_instance_valid(shrubs):
			shrubs.multimesh = null
			shrubs.material = null
		var cards := tr.get_node_or_null("GrassCards") as MultiMeshInstance2D
		if is_instance_valid(cards):
			cards.multimesh = null
			cards.material = null
		tr.texture = null
		tr.material = null
		tr.queue_free()
	ch.clear()

func reset_infinite_world(theme_id: int, focus_pos: Vector2 = Vector2.ZERO, emit_chunk_events: bool = true) -> void:
	yard_theme = clampi(theme_id, 0, 4)
	mowed_cells = 0
	_fever_strength = 0.0
	_active_center = Vector2i(999999, 999999)
	for ch_raw in _chunks.values():
		_free_chunk_resources(ch_raw as Dictionary)
	_chunks.clear()
	_dirty_chunks.clear()
	_pending_chunks.clear()
	update_focus(focus_pos, emit_chunk_events, true)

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

## Streams a 3x3 grid (1920x1920px) of seamless chunks around the mower — time-sliced on Web to avoid frame spikes!
func update_focus(world_pos: Vector2, emit_chunk_events: bool = true, immediate_all: bool = false) -> void:
	var center_cc := world_to_chunk(world_pos)
	if center_cc == _active_center and not _chunks.is_empty():
		return
	_active_center = center_cc
	_pending_emit_events = emit_chunk_events
	var time_slice := OS.has_feature("web") and not immediate_all

	# Ensure center chunk ALWAYS exists immediately; queue outer missing neighbors 1-per-frame on Web!
	if not _chunks.has(center_cc):
		_create_chunk(center_cc)
		if emit_chunk_events:
			chunk_created.emit(center_cc, get_chunk_rect(center_cc))

	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var cc := Vector2i(center_cc.x + dx, center_cc.y + dy)
			if not _chunks.has(cc):
				if time_slice:
					if not (cc in _pending_chunks):
						_pending_chunks.append(cc)
					continue
				_create_chunk(cc)
				var ch_new: Dictionary = _chunks[cc]
				(ch_new["rect"] as TextureRect).visible = true
				(ch_new["mat"] as ShaderMaterial).set_shader_parameter("fever_strength", _fever_strength)
				if emit_chunk_events:
					chunk_created.emit(cc, get_chunk_rect(cc))
			else:
				var ch: Dictionary = _chunks[cc]
				var tr: TextureRect = ch["rect"]
				if not tr.visible:
					tr.visible = true
					var mat: ShaderMaterial = ch["mat"]
					mat.set_shader_parameter("fever_strength", _fever_strength)

	# Drop queued chunks that fell outside the active 3x3 window
	for i in range(_pending_chunks.size() - 1, -1, -1):
		var pcc: Vector2i = _pending_chunks[i]
		if maxi(absi(pcc.x - center_cc.x), absi(pcc.y - center_cc.y)) > 1:
			_pending_chunks.remove_at(i)

	# Keep a 3x3 render window and strictly bound cached chunks (max 5x5 on Web so iOS WKWebView VRAM stays low!).
	var evict_dist := 2 if OS.has_feature("web") else 3
	var to_free: Array[Vector2i] = []
	for cc_key in _chunks.keys():
		var cc: Vector2i = cc_key
		var dist := maxi(absi(cc.x - center_cc.x), absi(cc.y - center_cc.y))
		if dist > evict_dist:
			to_free.append(cc)
		elif dist > 1:
			var tr: TextureRect = _chunks[cc]["rect"]
			if tr.visible:
				tr.visible = false
	for cc in to_free:
		_free_chunk_resources(_chunks[cc] as Dictionary)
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
	var is_web := OS.has_feature("web")
	var use_web_meadow := yard_theme == 0 and is_web
	var use_meadow_cards := yard_theme == 0 and not use_web_meadow
	mat.shader = _shader
	mat.set_shader_parameter("grid_size", Vector2(CHUNK_CELLS, CHUNK_CELLS))
	mat.set_shader_parameter("field_size", Vector2(CHUNK_PX, CHUNK_PX))
	mat.set_shader_parameter("world_origin", origin)
	mat.set_shader_parameter("yard_theme", yard_theme)
	mat.set_shader_parameter("fever_strength", _fever_strength)
	mat.set_shader_parameter("meadow_cards", use_meadow_cards)
	mat.set_shader_parameter("meadow_web", use_web_meadow)
	mat.set_shader_parameter("web_fast", is_web)
	if use_web_meadow:
		mat.set_shader_parameter("meadow_web_tile", WEB_MEADOW_TEXTURE)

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
	if use_meadow_cards:
		tr.add_child(_create_meadow_cards(cc, origin, tex))

	_chunks[cc] = {
		"mowed": mowed_arr,
		"special": spec_arr,
		"img": img,
		"tex": tex,
		"rect": tr,
		"mat": mat,
		"dirty": false,
		"reward_layout_dirty": false,
	}

func _refresh_reward_shrubs(ch: Dictionary) -> void:
	# On Web (Android Mali / iOS Metal ANGLE), 2x reward patches render directly inside lawn.gdshader
	# to eliminate Vertex Texture Fetch, atan() fragment math, and 4x MultiMesh transparent overdraw!
	if OS.has_feature("web"):
		return
	var shrub_positions := PackedInt32Array()
	var special: PackedByteArray = ch["special"]
	for i in range(special.size()):
		if special[i] != 0:
			shrub_positions.append(i)
	var tile: TextureRect = ch["rect"]
	var layer := tile.get_node_or_null("RewardShrubs") as MultiMeshInstance2D
	if shrub_positions.is_empty():
		if layer != null:
			layer.visible = false
		return
	if layer == null:
		if _reward_shrub_mesh == null:
			_reward_shrub_mesh = QuadMesh.new()
			_reward_shrub_mesh.size = Vector2(25.0, 31.0)
		var material := ShaderMaterial.new()
		material.shader = REWARD_SHRUB_SHADER
		material.set_shader_parameter("lawn_state", ch["tex"])
		layer = MultiMeshInstance2D.new()
		layer.name = "RewardShrubs"
		layer.z_index = 2
		layer.material = material
		tile.add_child(layer)
	layer.visible = true
	var batch := layer.multimesh
	if batch == null:
		batch = MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_2D
		batch.use_custom_data = true
		batch.mesh = _reward_shrub_mesh
		layer.multimesh = batch
	batch.instance_count = shrub_positions.size()
	var rng := RandomNumberGenerator.new()
	var origin := Vector2i(tile.position / CHUNK_PX)
	for instance in range(shrub_positions.size()):
		var i := shrub_positions[instance]
		@warning_ignore("integer_division")
		var cell := Vector2(i % CHUNK_CELLS, i / CHUNK_CELLS) + Vector2(0.5, 0.5)
		rng.seed = i + origin.x * 7919 + origin.y * 104729 + 1759
		var root := cell * CELL_SIZE + Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-3.0, 3.0))
		var size := Vector2(rng.randf_range(0.78, 1.05), rng.randf_range(0.77, 1.10))
		batch.set_instance_transform_2d(instance, Transform2D(0.0, size, 0.0, root))
		var uv := cell / float(CHUNK_CELLS)
		batch.set_instance_custom_data(instance, Color(uv.x, uv.y, rng.randf(), rng.randf()))

func _create_meadow_cards(cc: Vector2i, origin: Vector2, state: ImageTexture) -> MultiMeshInstance2D:
	var pattern := posmod(cc.x, 2) + posmod(cc.y, 2) * 2
	if not _meadow_batches.has(pattern):
		_meadow_batches[pattern] = _build_meadow_batch(pattern)
	var material := ShaderMaterial.new()
	material.shader = MEADOW_CARD_SHADER
	material.set_shader_parameter("blade_mask", MEADOW_CARD_MASK)
	material.set_shader_parameter("lawn_state", state)
	material.set_shader_parameter("chunk_origin", origin)
	material.set_shader_parameter("chunk_size", CHUNK_PX)
	var layer := MultiMeshInstance2D.new()
	layer.name = "GrassCards"
	layer.z_index = 1
	layer.multimesh = _meadow_batches[pattern]
	layer.material = material
	return layer

func _build_meadow_batch(pattern: int) -> MultiMesh:
	if _meadow_card_mesh == null:
		var vertices := PackedVector2Array()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		for row in range(3):
			var v := float(row) / 2.0
			vertices.append(Vector2(-10.0, (v - 1.0) * 19.0))
			vertices.append(Vector2(10.0, (v - 1.0) * 19.0))
			uvs.append(Vector2(0.0, v))
			uvs.append(Vector2(1.0, v))
			if row > 0:
				var i := (row - 1) * 2
				indices.append_array(PackedInt32Array([i, i + 1, i + 2, i + 1, i + 3, i + 2]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		_meadow_card_mesh = ArrayMesh.new()
		_meadow_card_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_2D
	batch.use_custom_data = true
	batch.mesh = _meadow_card_mesh
	batch.instance_count = MEADOW_CARD_GRID * MEADOW_CARD_GRID
	var rng := RandomNumberGenerator.new()
	rng.seed = 4179 + pattern * 7919
	var spacing := CHUNK_PX / float(MEADOW_CARD_GRID)
	for row in range(MEADOW_CARD_GRID):
		for column in range(MEADOW_CARD_GRID):
			var root := Vector2(column + rng.randf_range(0.13, 0.87), row + rng.randf_range(0.13, 0.87)) * spacing
			var i := row * MEADOW_CARD_GRID + column
			var size := Vector2(rng.randf_range(0.79, 1.19), rng.randf_range(0.63, 1.13))
			batch.set_instance_transform_2d(i, Transform2D(rng.randf_range(-0.19, 0.19), size, 0.0, root))
			var uv := root / CHUNK_PX
			batch.set_instance_custom_data(i, Color(uv.x, uv.y, rng.randf(), rng.randf()))

	return batch

func _get_or_create_chunk(cc: Vector2i) -> Dictionary:
	if not _chunks.has(cc):
		_create_chunk(cc)
		var dist := maxi(absi(cc.x - _active_center.x), absi(cc.y - _active_center.y))
		if dist > 1:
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
				ch["reward_layout_dirty"] = true
				_dirty_chunks[cc] = true
	return painted

func get_mowed_sq_meters() -> float:
	return float(mowed_cells) * 0.08

func _process(delta: float) -> void:
	# Time-slice pending chunk creations (max 1 per frame on Web!) so crossing chunk borders never stutters!
	if not _pending_chunks.is_empty():
		var next_cc: Vector2i = _pending_chunks.pop_front()
		if not _chunks.has(next_cc) and maxi(absi(next_cc.x - _active_center.x), absi(next_cc.y - _active_center.y)) <= 1:
			_create_chunk(next_cc)
			var ch_new: Dictionary = _chunks[next_cc]
			(ch_new["rect"] as TextureRect).visible = true
			(ch_new["mat"] as ShaderMaterial).set_shader_parameter("fever_strength", _fever_strength)
			if _pending_emit_events:
				chunk_created.emit(next_cc, get_chunk_rect(next_cc))

	_tex_upload_accum += delta
	var upload_step := 0.06 if OS.has_feature("web") else 0.045
	if _tex_upload_accum < upload_step:
		return
	_tex_upload_accum = 0.0
	if _dirty_chunks.is_empty():
		return
	for cc in _dirty_chunks.keys():
		if _chunks.has(cc):
			var ch: Dictionary = _chunks[cc]
			(ch["tex"] as ImageTexture).update(ch["img"] as Image)
			if ch["reward_layout_dirty"]:
				_refresh_reward_shrubs(ch)
				ch["reward_layout_dirty"] = false
			ch["dirty"] = false
	_dirty_chunks.clear()
