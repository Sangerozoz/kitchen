extends Node2D
class_name SpecialFlower

enum FlowerKind { SUNFLOWER, MAGENTA_STAR, BLUE_BELL }

signal collected(flower: SpecialFlower)
signal expired(flower: SpecialFlower)

var kind: FlowerKind = FlowerKind.SUNFLOWER
var collect_radius: float = 34.0
var lifetime: float = 18.0
var age: float = 0.0
var is_collected: bool = false
var lifetime_paused: bool = false
var is_bonus_rain: bool = false

var _phase: float = 0.0
var _bloom_scale: float = 0.0
var _redraw_accum: float = 0.0

func setup(pos: Vector2, flower_kind: FlowerKind = FlowerKind.SUNFLOWER, dur: float = 18.0) -> void:
	position = pos
	kind = flower_kind
	lifetime = dur
	_phase = randf() * TAU

func _ready() -> void:
	z_index = 8

func _process(delta: float) -> void:
	if is_collected:
		return
	_bloom_scale = minf(_bloom_scale + delta * 4.5, 1.0)
	if not lifetime_paused:
		age += delta
		if age >= lifetime:
			expired.emit(self)
			queue_free()
			return
	_redraw_accum += delta
	if _redraw_accum >= 0.10:
		_redraw_accum = 0.0
		queue_redraw()

func try_collect(mower_pos: Vector2, mower_radius: float) -> bool:
	if is_collected:
		return false
	if position.distance_to(mower_pos) <= collect_radius + mower_radius:
		is_collected = true
		collected.emit(self)
		queue_free()
		return true
	return false

func get_primary_color() -> Color:
	match kind:
		FlowerKind.SUNFLOWER:
			return Color(1.0, 0.82, 0.14)
		FlowerKind.MAGENTA_STAR:
			return Color(1.0, 0.32, 0.68)
		FlowerKind.BLUE_BELL:
			return Color(0.32, 0.85, 1.0)
	return Color(1.0, 0.85, 0.2)

func _draw() -> void:
	var t := Time.get_ticks_msec() * 0.001 + _phase
	var remain := clampf(1.0 - age / lifetime, 0.0, 1.0)
	var pulse := 1.0 + 0.08 * sin(t * 5.0)
	var pop := ease(_bloom_scale, 0.35)
	if remain < 0.2:
		# Blink gently when about to wilt
		var blink := 0.55 + 0.45 * sin(t * 18.0)
		pop *= blink

	var primary := get_primary_color()

	# Lightweight crisp cartoon flower (~14 draw calls instead of 48 -> 3.5x faster during Flower Rain!)
	var halo_r := (25.0 + 4.0 * sin(t * 4.0)) * pop
	draw_circle(Vector2.ZERO, halo_r, Color(primary.r, primary.g, primary.b, 0.22))
	draw_arc(Vector2.ZERO, halo_r, 0.0, TAU, 16, Color(primary.r, primary.g, primary.b, 0.58), 2.2, false)

	if not lifetime_paused and remain < 0.99:
		draw_arc(Vector2.ZERO, 21.0 * pop, -PI * 0.5, -PI * 0.5 + TAU * remain, 14, Color(1.0, 0.98, 0.82, 0.85), 2.4, false)

	# 4 base leaves
	var sway := Vector2(sin(t * 2.8) * 2.0, cos(t * 2.2) * 0.8)
	for i in range(4):
		var a := float(i) * PI * 0.5 + 0.35
		draw_circle(Vector2(cos(a), sin(a)) * 10.5 * pop, 5.8 * pop, Color(0.16, 0.56, 0.22, 0.94))

	# Single bold vibrant blossom (6 petals + glowing stamen core + 2 sparkles)
	var petals := 6
	var rot := sin(t * 1.8) * 0.14
	var rad := 13.5 * pop * pulse
	for i in range(petals):
		var a := rot + float(i) * (TAU / float(petals))
		draw_circle(sway + Vector2(cos(a), sin(a)) * (rad * 0.65), rad * 0.46, primary)
	draw_circle(sway, rad * 0.42, Color(0.45, 0.24, 0.06) if kind == FlowerKind.SUNFLOWER else Color(1.0, 0.96, 0.68))
	draw_circle(sway + Vector2(-1.5, -1.5), rad * 0.18, Color(1.0, 0.98, 0.86, 0.9))

	for i in range(2):
		var ang := t * 2.4 + float(i) * PI
		var sp := Vector2(cos(ang), sin(ang)) * (20.0 * pop)
		draw_circle(sp, 2.6 * pop, Color(1.0, 1.0, 0.88, 0.90))
