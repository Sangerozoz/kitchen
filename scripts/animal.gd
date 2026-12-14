extends CharacterBody2D
class_name LawnAnimal

enum AnimalType { SHEEP, DOG, PIG }

signal interfered_with_mower(animal: LawnAnimal, kind: AnimalType, push_dir: Vector2)
signal spawned_mud(pos: Vector2)
signal boss_regrow_step(pos: Vector2, rad: float)
signal boss_rampage_step(pos: Vector2, rad: float)
signal boss_tail_windup(pos: Vector2, dir: Vector2)
signal boss_tail_swipe(pos: Vector2, dir: Vector2, rad: float, half_angle: float)
signal boss_ambush_leap(pos: Vector2)
signal boss_departed(animal: LawnAnimal, survived_unhit: bool)
signal stampede_graze_step(pos: Vector2, rad: float)
signal golden_sheep_sheared(animal: LawnAnimal, pos: Vector2)

var animal_type: AnimalType = AnimalType.SHEEP
var bounds: Rect2 = Rect2(60, 60, 900, 1400)
var mower_ref: Node2D = null
var preview_mode: bool = false
var is_giant_boss: bool = false
var is_stampede: bool = false
var is_golden_sheep: bool = false
var stampede_dir: Vector2 = Vector2.RIGHT
var _special_life: float = 15.0
var _special_max_life: float = 15.0
var _boss_regrow_accum: float = 0.0
var _boss_hit_player: bool = false
var _boss_phase: String = "chase" # chase, tail_windup, tail_recover
var _boss_phase_timer: float = 0.0
var _boss_tail_triggers: Array[float] = []
var _boss_tail_dir: Vector2 = Vector2.RIGHT
var _boss_tail_fx_timer: float = 0.0
var _boss_recover_punished: bool = false
var _golden_sheared: bool = false
var _graze_accum: float = 0.0

const BOSS_TAIL_RADIUS := 228.0
const BOSS_TAIL_HALF_ANGLE := 1.02 # ~117 deg sweeping shockwave fan!
const BOSS_TAIL_WINDUP_DUR := 1.0
const BOSS_TAIL_RECOVER_DUR := 1.15

var _state: String = "wander" # wander, pause, chase, flee
var _state_timer: float = 2.0
var _move_dir: Vector2 = Vector2.RIGHT
var _facing: float = 0.0
var _walk_cycle: float = 0.0
var _hit_cooldown: float = 0.0
var _mud_timer: float = 2.4
var _alert_timer: float = 0.0
var _body_radius: float = 19.0
var _redraw_accum: float = 0.0
var _knock_vel: Vector2 = Vector2.ZERO
var _knock_spin: float = 0.0
var _sprite_tex: Texture2D = null

func setup(a_type: AnimalType, pos: Vector2, play_bounds: Rect2, mower: Node2D) -> void:
	animal_type = a_type
	position = pos
	bounds = play_bounds.grow(-34.0)
	mower_ref = mower
	_move_dir = Vector2.from_angle(randf() * TAU)
	_facing = _move_dir.angle()
	_state_timer = randf_range(1.2, 3.0)
	_mud_timer = randf_range(2.2, 3.8)
	match animal_type:
		AnimalType.SHEEP:
			_body_radius = 20.0
		AnimalType.DOG:
			_body_radius = 16.0
		AnimalType.PIG:
			_body_radius = 18.0

func setup_giant_boss(pos: Vector2, mower: Node2D, dur: float = 15.0) -> void:
	animal_type = AnimalType.DOG
	is_giant_boss = true
	position = pos
	bounds = Rect2(-9e6, -9e6, 18e6, 18e6)
	mower_ref = mower
	_body_radius = 54.0
	_special_life = dur
	_special_max_life = dur
	_boss_regrow_accum = 0.0
	_boss_hit_player = false
	_boss_phase = "chase"
	_boss_phase_timer = 0.0
	_boss_tail_fx_timer = 0.0
	_boss_recover_punished = false
	# Trigger Tail-Whip EXACTLY 2 times during the 15s rampage (~4.6s and ~9.8s elapsed)!
	_boss_tail_triggers = [dur * 0.69, dur * 0.35]
	_alert_timer = dur
	_move_dir = (mower.global_position - pos).normalized() if is_instance_valid(mower) else Vector2.RIGHT
	_boss_tail_dir = _move_dir
	_facing = _move_dir.angle()

func is_boss_recovering() -> bool:
	return is_giant_boss and _boss_phase == "tail_recover" and not _boss_recover_punished

func mark_boss_punished() -> void:
	_boss_recover_punished = true

func mark_boss_hit_player() -> void:
	_boss_hit_player = true

func setup_stampede_sheep(pos: Vector2, dir: Vector2, mower: Node2D, golden: bool = false) -> void:
	animal_type = AnimalType.SHEEP
	is_stampede = true
	is_golden_sheep = golden
	_golden_sheared = false
	stampede_dir = dir.normalized()
	position = pos
	bounds = Rect2(-9e6, -9e6, 18e6, 18e6)
	mower_ref = mower
	_body_radius = 35.0 if golden else 26.0
	_special_life = 4.6 if not golden else 5.4
	_special_max_life = _special_life
	_graze_accum = randf() * 0.14
	_move_dir = stampede_dir
	_facing = _move_dir.angle()

func _ready() -> void:
	collision_layer = 4
	collision_mask = 0 if (is_giant_boss or is_stampede) else 2 # Special events thunder cleanly across!
	z_index = 28 if is_giant_boss else 22
	add_to_group("animals")

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = _body_radius * 0.82
	col.shape = shape
	add_child(col)

	match animal_type:
		AnimalType.SHEEP:
			_sprite_tex = load("res://assets/sprites/animal_sheep.png")
		AnimalType.DOG:
			_sprite_tex = load("res://assets/sprites/animal_dog.png")
		AnimalType.PIG:
			_sprite_tex = load("res://assets/sprites/animal_pig.png")

func knock_flying(dir: Vector2) -> void:
	_hit_cooldown = 3.0
	_state = "flee"
	_state_timer = 2.4
	var d := dir.normalized() if dir.length() > 0.05 else Vector2.from_angle(randf() * TAU)
	_move_dir = d
	_knock_vel = d * 460.0
	_knock_spin = 16.0

func _physics_process(delta: float) -> void:
	_hit_cooldown = maxf(0.0, _hit_cooldown - delta)
	_alert_timer = maxf(0.0, _alert_timer - delta)
	_state_timer -= delta

	var dist_to_mower := 9999.0
	var to_mower := Vector2.ZERO
	if is_instance_valid(mower_ref):
		to_mower = mower_ref.global_position - global_position
		dist_to_mower = to_mower.length()

	var speed := 0.0
	if _knock_vel.length() > 15.0:
		velocity = _knock_vel
		_knock_vel = _knock_vel.lerp(Vector2.ZERO, minf(delta * 4.5, 1.0))
		_facing += _knock_spin * delta
		_knock_spin = lerpf(_knock_spin, 0.0, minf(delta * 3.5, 1.0))
		move_and_slide()
		if position.x < bounds.position.x:
			position.x = bounds.position.x
			_knock_vel.x = absf(_knock_vel.x) * 0.5
		elif position.x > bounds.end.x:
			position.x = bounds.end.x
			_knock_vel.x = -absf(_knock_vel.x) * 0.5
		if position.y < bounds.position.y:
			position.y = bounds.position.y
			_knock_vel.y = absf(_knock_vel.y) * 0.5
		elif position.y > bounds.end.y:
			position.y = bounds.end.y
			_knock_vel.y = -absf(_knock_vel.y) * 0.5
		queue_redraw()
		return

	if is_giant_boss:
		_special_life -= delta
		if _boss_tail_fx_timer > 0.0:
			_boss_tail_fx_timer = maxf(0.0, _boss_tail_fx_timer - delta)
		if _special_life <= 0.0:
			boss_departed.emit(self, not _boss_hit_player)
			queue_free()
			return

		# Continuous heavy rampage footprint: strips grass & smashes trees/rocks/pickups!
		_boss_regrow_accum += delta
		if _boss_regrow_accum >= 0.09:
			_boss_regrow_accum = 0.0
			boss_rampage_step.emit(global_position, _body_radius * 1.32)

		# Live mower speed so Boss ALWAYS keeps relentless pressure (never gets left behind!)
		var m_spd := 220.0
		var m_vel := Vector2.ZERO
		if is_instance_valid(mower_ref):
			if mower_ref is CharacterBody2D:
				m_vel = (mower_ref as CharacterBody2D).velocity
			var m_max = mower_ref.get("max_speed")
			m_spd = maxf(m_vel.length(), float(m_max) if m_max != null else 220.0)

		# State Machine: chase -> tail_lunge (close gap!) -> tail_windup (1.0s) -> tail_swipe -> tail_recover (1.15s) -> chase
		if _boss_phase == "chase":
			# Anti-flee Ambush Leap: if player boosts way off-screen, Boss leaps ahead to cut them off!
			if dist_to_mower > 720.0 and is_instance_valid(mower_ref):
				var cut_dir := m_vel.normalized() if m_vel.length() > 40.0 else Vector2.from_angle(randf() * TAU)
				var flank_ang := randf_range(-0.55, 0.55)
				global_position = mower_ref.global_position + cut_dir.rotated(flank_ang) * 320.0
				reset_physics_interpolation()
				to_mower = mower_ref.global_position - global_position
				dist_to_mower = to_mower.length()
				_move_dir = to_mower.normalized()
				_facing = _move_dir.angle()
				boss_ambush_leap.emit(global_position)

			if not _boss_tail_triggers.is_empty() and _special_life <= _boss_tail_triggers[0]:
				_boss_tail_triggers.pop_front()
				_boss_recover_punished = false
				if dist_to_mower > 165.0:
					# First burst-lunge right into the player's face before swinging tail!
					_boss_phase = "tail_lunge"
					_boss_phase_timer = 0.65
					_move_dir = to_mower.normalized() if dist_to_mower > 4.0 else _move_dir
					_facing = _move_dir.angle()
					speed = maxf(520.0, m_spd * 1.65)
				else:
					_boss_phase = "tail_windup"
					_boss_phase_timer = BOSS_TAIL_WINDUP_DUR
					_boss_tail_dir = to_mower.normalized() if dist_to_mower > 4.0 else _move_dir
					_move_dir = _boss_tail_dir
					_facing = _boss_tail_dir.angle()
					boss_tail_windup.emit(global_position, _boss_tail_dir)
					speed = 18.0
			else:
				if dist_to_mower > 8.0:
					# Slight lead prediction so straight-line fleeing gets cut off!
					var aim_pos := mower_ref.global_position + m_vel * clampf(dist_to_mower / 900.0, 0.0, 0.35) if is_instance_valid(mower_ref) else global_position
					var aim_dir := (aim_pos - global_position).normalized()
					_move_dir = _move_dir.lerp(aim_dir, minf(delta * 6.5, 1.0)).normalized()
				# Dynamic rubber-banding speed: NEVER lets the player casually ignore it!
				if dist_to_mower > 420.0:
					speed = maxf(460.0, m_spd * 1.55)
				elif dist_to_mower > 240.0:
					speed = maxf(325.0, m_spd * 1.24)
				else:
					speed = maxf(245.0, m_spd * 1.05)
		elif _boss_phase == "tail_lunge":
			_boss_phase_timer -= delta
			if dist_to_mower > 4.0:
				_move_dir = _move_dir.lerp(to_mower.normalized(), minf(delta * 10.0, 1.0)).normalized()
				_facing = _move_dir.angle()
			speed = maxf(540.0, m_spd * 1.70)
			if dist_to_mower <= 165.0 or _boss_phase_timer <= 0.0:
				_boss_phase = "tail_windup"
				_boss_phase_timer = BOSS_TAIL_WINDUP_DUR
				_boss_tail_dir = to_mower.normalized() if dist_to_mower > 4.0 else _move_dir
				_move_dir = _boss_tail_dir
				_facing = _boss_tail_dir.angle()
				boss_tail_windup.emit(global_position, _boss_tail_dir)
				speed = 18.0
		elif _boss_phase == "tail_windup":
			_boss_phase_timer -= delta
			# Slight early tracking during first 35% of windup so player must actually move out!
			if _boss_phase_timer > BOSS_TAIL_WINDUP_DUR * 0.65 and dist_to_mower > 8.0:
				_boss_tail_dir = _boss_tail_dir.lerp(to_mower.normalized(), minf(delta * 3.2, 1.0)).normalized()
				_facing = _boss_tail_dir.angle()
			speed = 12.0
			if _boss_phase_timer <= 0.0:
				_boss_tail_fx_timer = 0.42
				boss_tail_swipe.emit(global_position, _boss_tail_dir, BOSS_TAIL_RADIUS, BOSS_TAIL_HALF_ANGLE)
				_boss_phase = "tail_recover"
				_boss_phase_timer = BOSS_TAIL_RECOVER_DUR
				_facing = _boss_tail_dir.angle() + 1.15
		elif _boss_phase == "tail_recover":
			_boss_phase_timer -= delta
			speed = 46.0
			if dist_to_mower > 8.0:
				_move_dir = _move_dir.lerp(to_mower.normalized(), minf(delta * 1.5, 1.0)).normalized()
			if _boss_phase_timer <= 0.0:
				_boss_phase = "chase"
	elif is_stampede:
		_special_life -= delta
		if _special_life <= 0.0:
			queue_free()
			return
		_move_dir = stampede_dir
		speed = 335.0 if not is_golden_sheep else (290.0 if not _golden_sheared else 390.0)
		# Stampede sheep graze/strip wide grass swath & trample flowers along their unstoppable charge!
		_graze_accum += delta
		if _graze_accum >= 0.13:
			_graze_accum = 0.0
			stampede_graze_step.emit(global_position, _body_radius * 1.35)
		# Golden Sheep high-reward shearing check (generous radius so daring dives feel awesome!)
		if is_golden_sheep and not _golden_sheared and is_instance_valid(mower_ref):
			if dist_to_mower < _body_radius + 42.0:
				_golden_sheared = true
				_hit_cooldown = 3.0
				golden_sheep_sheared.emit(self, global_position)
	elif preview_mode:
		speed = _update_peaceful_wander(dist_to_mower, to_mower)
	else:
		match animal_type:
			AnimalType.SHEEP:
				speed = _update_sheep(delta, dist_to_mower, to_mower)
			AnimalType.DOG:
				speed = _update_dog(delta, dist_to_mower, to_mower)
			AnimalType.PIG:
				speed = _update_pig(delta, dist_to_mower, to_mower)

	velocity = _move_dir * speed
	if speed > 4.0:
		_facing = lerp_angle(_facing, _move_dir.angle(), minf(delta * 9.0, 1.0))
		_walk_cycle += delta * (speed * 0.11)

	move_and_slide()

	# Bounce smoothly off obstacles or fence bounds
	if get_slide_collision_count() > 0:
		var n := get_slide_collision(0).get_normal()
		_move_dir = _move_dir.bounce(n).normalized()
	if position.x < bounds.position.x:
		position.x = bounds.position.x
		_move_dir.x = absf(_move_dir.x)
	elif position.x > bounds.end.x:
		position.x = bounds.end.x
		_move_dir.x = -absf(_move_dir.x)
	if position.y < bounds.position.y:
		position.y = bounds.position.y
		_move_dir.y = absf(_move_dir.y)
	elif position.y > bounds.end.y:
		position.y = bounds.end.y
		_move_dir.y = -absf(_move_dir.y)

	# Check mower bump interference (disabled during Home screen peaceful preview)
	if not preview_mode and _hit_cooldown <= 0.0 and is_instance_valid(mower_ref):
		var contact_dist := _body_radius + (24.0 if is_giant_boss else 20.0)
		if dist_to_mower < contact_dist:
			if is_golden_sheep:
				# Golden sheep rewards the player instead of hurting them!
				pass
			else:
				_hit_cooldown = 1.4 if is_giant_boss else (0.75 if is_stampede else 2.0)
				var push_dir := to_mower.normalized() if dist_to_mower > 0.1 else Vector2.RIGHT
				if is_stampede:
					push_dir = (stampede_dir * 0.78 + push_dir * 0.22).normalized()
				interfered_with_mower.emit(self, animal_type, push_dir)
				if not is_giant_boss and not is_stampede:
					_state = "flee"
					_state_timer = 1.6
					_move_dir = (-push_dir).rotated(randf_range(-0.5, 0.5)).normalized()

	_redraw_accum += delta
	if dist_to_mower > 680.0 and not is_giant_boss:
		return
	var redraw_step := 0.033 if is_giant_boss else (0.066 if OS.has_feature("web") else (0.05 if is_stampede else 0.033))
	if _redraw_accum >= redraw_step:
		_redraw_accum = 0.0
		queue_redraw()

func _update_peaceful_wander(dist: float, to_mower: Vector2) -> float:
	_alert_timer = 0.0
	# Gently curve away from the parked mower so animals stroll around it peacefully
	if dist < 115.0 and dist > 0.1:
		var away := (-to_mower).normalized()
		var tangent := away.rotated(0.55)
		_move_dir = _move_dir.lerp(tangent, 0.16).normalized()
		_state = "wander"
		return 64.0
	if _state == "pause":
		if _state_timer <= 0.0:
			_state = "wander"
			_move_dir = Vector2.from_angle(randf() * TAU)
			_state_timer = randf_range(2.0, 3.8)
		return 0.0
	if _state_timer <= 0.0:
		if randf() < 0.30:
			_state = "pause"
			_state_timer = randf_range(1.0, 2.2)
		else:
			_move_dir = _move_dir.rotated(randf_range(-1.3, 1.3)).normalized()
			_state_timer = randf_range(1.8, 3.4)
	match animal_type:
		AnimalType.DOG:
			return 78.0
		AnimalType.PIG:
			return 64.0
		_:
			return 54.0

func _update_sheep(_delta: float, _dist: float, _to_mower: Vector2) -> float:
	if _state == "flee":
		if _state_timer <= 0.0:
			_state = "wander"
			_state_timer = randf_range(2.0, 3.6)
		return 145.0
	if _state == "pause":
		if _state_timer <= 0.0:
			_state = "wander"
			_move_dir = Vector2.from_angle(randf() * TAU)
			_state_timer = randf_range(2.0, 4.0)
		return 0.0
	# wander
	if _state_timer <= 0.0:
		if randf() < 0.42:
			_state = "pause"
			_state_timer = randf_range(1.2, 2.5)
		else:
			_move_dir = _move_dir.rotated(randf_range(-1.4, 1.4)).normalized()
			_state_timer = randf_range(1.8, 3.2)
	return 62.0

func _update_dog(_delta: float, dist: float, to_mower: Vector2) -> float:
	if _state == "flee":
		if _state_timer <= 0.0:
			_state = "wander"
			_state_timer = randf_range(1.5, 2.6)
		return 175.0
	# Playful dog spots mower within 205px and chases!
	if _hit_cooldown <= 0.0 and dist < 205.0:
		if _state != "chase":
			_state = "chase"
			_alert_timer = 0.75
		_move_dir = _move_dir.lerp(to_mower.normalized(), 0.12).normalized()
		return 152.0
	if _state == "chase" and dist >= 245.0:
		_state = "wander"
		_state_timer = randf_range(1.6, 2.8)
	if _state_timer <= 0.0:
		_move_dir = Vector2.from_angle(randf() * TAU)
		_state_timer = randf_range(1.4, 2.8)
	return 95.0

func _update_pig(delta: float, _dist: float, _to_mower: Vector2) -> float:
	_mud_timer -= delta
	if _mud_timer <= 0.0:
		_mud_timer = randf_range(2.8, 4.4)
		spawned_mud.emit(global_position)
	if _state == "flee":
		if _state_timer <= 0.0:
			_state = "wander"
			_state_timer = randf_range(2.0, 3.2)
		return 150.0
	if _state_timer <= 0.0:
		_move_dir = _move_dir.rotated(randf_range(-1.6, 1.6)).normalized()
		_state_timer = randf_range(1.6, 3.2)
	return 80.0

func get_minimap_color() -> Color:
	match animal_type:
		AnimalType.SHEEP:
			return Color(0.98, 0.98, 0.96)
		AnimalType.DOG:
			return Color(1.0, 0.56, 0.18)
		AnimalType.PIG:
			return Color(1.0, 0.56, 0.72)
	return Color.WHITE

func _draw() -> void:
	var hop := absf(sin(_walk_cycle)) * 3.8 if velocity.length() > 8.0 else 0.0
	var squash := 1.0 + 0.07 * sin(_walk_cycle * 2.0) if velocity.length() > 8.0 else 1.0
	# Soft shadow (+ fierce pulsing danger aura & Tail-Whip telegraph for Giant Boss Dog!)
	var now_s := Time.get_ticks_msec() * 0.001
	if is_giant_boss:
		# 1. Tail-Whip Telegraph Danger Fan (clear 1.0s warning before devastating sweep!)
		if _boss_phase == "tail_windup":
			var prog := clampf(1.0 - _boss_phase_timer / BOSS_TAIL_WINDUP_DUR, 0.0, 1.0)
			var base_a := _boss_tail_dir.angle()
			var a0 := base_a - BOSS_TAIL_HALF_ANGLE
			var a1 := base_a + BOSS_TAIL_HALF_ANGLE
			var fan_pts := PackedVector2Array([Vector2.ZERO])
			var fill_pts := PackedVector2Array([Vector2.ZERO])
			var fill_r := BOSS_TAIL_RADIUS * prog
			var segs := 18
			for i in range(segs + 1):
				var a := lerpf(a0, a1, float(i) / float(segs))
				var v := Vector2(cos(a), sin(a))
				fan_pts.append(v * BOSS_TAIL_RADIUS)
				fill_pts.append(v * fill_r)
			draw_colored_polygon(fan_pts, Color(1.0, 0.14, 0.08, 0.22))
			draw_colored_polygon(fill_pts, Color(1.0, 0.26, 0.06, 0.34 + 0.18 * prog))
			draw_arc(Vector2.ZERO, BOSS_TAIL_RADIUS, a0, a1, segs, Color(1.0, 0.22, 0.12, 0.94), 4.5, true)
			draw_line(Vector2.ZERO, Vector2(cos(a0), sin(a0)) * BOSS_TAIL_RADIUS, Color(1.0, 0.22, 0.12, 0.90), 3.6, true)
			draw_line(Vector2.ZERO, Vector2(cos(a1), sin(a1)) * BOSS_TAIL_RADIUS, Color(1.0, 0.22, 0.12, 0.90), 3.6, true)

		# 2. Active Fiery Tail-Whip Shockwave Crescent Burst!
		if _boss_tail_fx_timer > 0.0:
			var fx_u := 1.0 - (_boss_tail_fx_timer / 0.42)
			var base_a := _boss_tail_dir.angle()
			var a0 := base_a - BOSS_TAIL_HALF_ANGLE
			var a1 := base_a + BOSS_TAIL_HALF_ANGLE
			var wave_r := lerpf(_body_radius * 0.9, BOSS_TAIL_RADIUS * 1.06, ease(fx_u, 0.45))
			var alpha := (1.0 - fx_u) * 0.95
			draw_arc(Vector2.ZERO, wave_r, a0, a1, 22, Color(1.0, 0.36, 0.06, alpha), 28.0 * (1.0 - fx_u * 0.55), true)
			draw_arc(Vector2.ZERO, wave_r * 0.90, a0, a1, 20, Color(1.0, 0.88, 0.32, alpha), 12.0 * (1.0 - fx_u * 0.5), true)

		var pulse := 1.0 + 0.11 * sin(now_s * (26.0 if _boss_phase == "tail_windup" else 14.0))
		var aura_col := Color(1.0, 0.78, 0.14, 0.28) if _boss_phase == "tail_recover" else Color(1.0, 0.14, 0.10, 0.26)
		var ring_col := Color(1.0, 0.86, 0.22, 0.92) if _boss_phase == "tail_recover" else Color(1.0, 0.28, 0.14, 0.92)
		draw_circle(Vector2.ZERO, _body_radius * 1.38 * pulse, aura_col, true, -1.0, true)
		draw_arc(Vector2.ZERO, _body_radius * 1.38 * pulse, 0.0, TAU, 32, ring_col, 4.5, true)
	elif is_stampede:
		# Thick stampede dust plume behind charging sheep
		draw_circle(-_move_dir * 26.0, 18.0, Color(0.94, 0.88, 0.72, 0.56), true, -1.0, true)
		draw_circle(-_move_dir * 42.0, 11.0, Color(0.94, 0.88, 0.72, 0.34), true, -1.0, true)
		if is_golden_sheep and not _golden_sheared:
			var gp := 1.0 + 0.16 * sin(now_s * 12.0)
			# Radiant golden beacon ring so Golden Sheep stands out unmistakably in the avalanche!
			draw_circle(Vector2.ZERO, _body_radius * 1.85 * gp, Color(1.0, 0.86, 0.14, 0.34), true, -1.0, true)
			draw_arc(Vector2.ZERO, _body_radius * 1.82 * gp, 0.0, TAU, 28, Color(1.0, 0.94, 0.28, 0.98), 5.0, true)
	draw_circle(Vector2(2.5, 6.5), _body_radius * 1.02, Color(0.05, 0.12, 0.05, 0.30))

	if _sprite_tex != null:
		var sz := _body_radius * 2.75
		var tint := Color.WHITE
		if is_giant_boss:
			if _boss_phase == "tail_windup":
				tint = Color(1.0, 0.48, 0.38)
			elif _boss_phase == "tail_recover":
				tint = Color(1.0, 0.92, 0.66)
			else:
				tint = Color(1.0, 0.76, 0.70)
		elif is_golden_sheep and not _golden_sheared:
			tint = Color(1.0, 0.88, 0.26)
		elif is_golden_sheep and _golden_sheared:
			tint = Color(1.0, 0.86, 0.92)
		var draw_scale := Vector2(1.0 / squash, squash)
		if is_giant_boss and _boss_phase == "tail_windup":
			var shake_x := sin(now_s * 60.0) * 3.5
			draw_set_transform(Vector2(shake_x, -hop), _facing + PI * 0.5, draw_scale * 1.08)
		else:
			draw_set_transform(Vector2(0.0, -hop), _facing + PI * 0.5, draw_scale)
		draw_texture_rect(_sprite_tex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Boss overhead 15s countdown bar & status indicator
		if is_giant_boss:
			var bw := 88.0
			var bh := 10.0
			var bx0 := -bw * 0.5
			var by0 := -_body_radius - 26.0
			var ratio := clampf(_special_life / maxf(_special_max_life, 1.0), 0.0, 1.0)
			draw_rect(Rect2(bx0 - 2.0, by0 - 2.0, bw + 4.0, bh + 4.0), Color(0.22, 0.06, 0.04, 0.92))
			draw_rect(Rect2(bx0, by0, bw, bh), Color(0.38, 0.14, 0.12, 0.88))
			var fill_col := Color(1.0, 0.82, 0.18) if _boss_phase == "tail_recover" else Color(1.0, 0.26, 0.16)
			draw_rect(Rect2(bx0, by0, bw * ratio, bh), fill_col)
		elif is_golden_sheep and not _golden_sheared:
			# Floating shimmering star above Golden Sheep!
			var sy := -_body_radius - 18.0 + sin(now_s * 8.0) * 4.0
			draw_circle(Vector2(0.0, sy), 9.0, Color(1.0, 0.92, 0.24), true, -1.0, true)
			draw_circle(Vector2(0.0, sy), 5.0, Color(1.0, 1.0, 0.92), true, -1.0, true)
		elif _alert_timer > 0.0:
			var bx := Vector2(0.0, -_body_radius - 16.0)
			draw_circle(bx, 9.5, Color(1.0, 0.24, 0.20), true, -1.0, true)
			draw_arc(bx, 9.5, 0.0, TAU, 14, Color.WHITE, 1.8, true)
			draw_rect(Rect2(bx.x - 1.8, bx.y - 5.5, 3.6, 6.5), Color.WHITE)
			draw_circle(bx + Vector2(0.0, 4.2), 2.0, Color.WHITE, true, -1.0, true)
		return

	draw_set_transform(Vector2(0.0, -hop), _facing, Vector2.ONE)
	match animal_type:
		AnimalType.SHEEP:
			_draw_sheep()
		AnimalType.DOG:
			_draw_dog()
		AnimalType.PIG:
			_draw_pig()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Alert exclamation mark when dog starts chasing!
	if _alert_timer > 0.0:
		var badge_pos := Vector2(0.0, -30.0 - hop)
		draw_circle(badge_pos, 9.5, Color(1.0, 0.30, 0.22))
		draw_line(badge_pos + Vector2(0, -5), badge_pos + Vector2(0, 1), Color.WHITE, 2.6, true)
		draw_circle(badge_pos + Vector2(0, 4.5), 1.6, Color.WHITE)

func _draw_sheep() -> void:
	# Fluffy white wool puffs
	var wool_col := Color(0.97, 0.96, 0.93)
	var shade_col := Color(0.84, 0.83, 0.80)
	draw_circle(Vector2(-10, 0), 10.5, shade_col)
	draw_circle(Vector2(-5, -9), 9.5, wool_col)
	draw_circle(Vector2(-5, 9), 9.5, wool_col)
	draw_circle(Vector2(4, -8), 9.0, wool_col)
	draw_circle(Vector2(4, 8), 9.0, wool_col)
	draw_circle(Vector2(-2, 0), 13.0, wool_col)
	# Dark face & ears pointing right (+X)
	draw_circle(Vector2(14, 0), 7.5, Color(0.22, 0.20, 0.22))
	draw_circle(Vector2(11, -7.5), 3.6, Color(0.22, 0.20, 0.22))
	draw_circle(Vector2(11, 7.5), 3.6, Color(0.22, 0.20, 0.22))
	# Cute wool tuft on head
	draw_circle(Vector2(10, 0), 4.5, wool_col)
	# Eyes
	draw_circle(Vector2(16.5, -2.8), 1.7, Color.WHITE)
	draw_circle(Vector2(16.5, 2.8), 1.7, Color.WHITE)
	draw_circle(Vector2(17.2, -2.8), 0.9, Color.BLACK)
	draw_circle(Vector2(17.2, 2.8), 0.9, Color.BLACK)

func _draw_dog() -> void:
	var fur := Color(0.92, 0.56, 0.20)
	var cream := Color(0.98, 0.90, 0.74)
	var wag := sin(Time.get_ticks_msec() * 0.022) * 5.0
	# Wagging tail
	draw_line(Vector2(-12, 0), Vector2(-21, wag), fur, 4.2, true)
	# Body
	draw_circle(Vector2(-4, 0), 11.0, fur)
	draw_circle(Vector2(3, 0), 10.0, fur)
	draw_circle(Vector2(2, 0), 6.5, cream)
	# Collar
	draw_line(Vector2(7, -8), Vector2(7, 8), Color(0.92, 0.20, 0.24), 3.2, true)
	# Head
	draw_circle(Vector2(12, 0), 8.5, fur)
	draw_circle(Vector2(15, 0), 5.2, cream)
	# Pointy Shiba ears
	draw_colored_polygon(PackedVector2Array([Vector2(7, -6), Vector2(12, -13), Vector2(14, -6)]), fur.darkened(0.1))
	draw_colored_polygon(PackedVector2Array([Vector2(7, 6), Vector2(12, 13), Vector2(14, 6)]), fur.darkened(0.1))
	# Nose & eyes
	draw_circle(Vector2(20, 0), 2.3, Color(0.14, 0.10, 0.10))
	draw_circle(Vector2(14.5, -3.5), 1.6, Color(0.12, 0.10, 0.10))
	draw_circle(Vector2(14.5, 3.5), 1.6, Color(0.12, 0.10, 0.10))

func _draw_pig() -> void:
	var pink := Color(0.98, 0.64, 0.74)
	var snout := Color(0.94, 0.48, 0.62)
	var mud := Color(0.42, 0.28, 0.16, 0.85)
	# Curly tail
	draw_arc(Vector2(-16, 0), 3.5, 0.0, TAU * 0.85, 10, snout, 2.2, true)
	# Plump body
	draw_circle(Vector2(-3, 0), 13.0, pink)
	draw_circle(Vector2(5, 0), 10.5, pink)
	# Mud spots on its back!
	draw_circle(Vector2(-6, -4), 4.5, mud)
	draw_circle(Vector2(-1, 5), 3.8, mud)
	draw_circle(Vector2(-10, 3), 2.8, mud)
	# Ears
	draw_circle(Vector2(8, -9.5), 4.5, snout)
	draw_circle(Vector2(8, 9.5), 4.5, snout)
	# Snout
	draw_circle(Vector2(16, 0), 5.2, snout)
	draw_circle(Vector2(17.5, -1.8), 1.1, Color(0.35, 0.15, 0.20))
	draw_circle(Vector2(17.5, 1.8), 1.1, Color(0.35, 0.15, 0.20))
	# Eyes
	draw_circle(Vector2(11.5, -4.0), 1.6, Color(0.14, 0.10, 0.12))
	draw_circle(Vector2(11.5, 4.0), 1.6, Color(0.14, 0.10, 0.12))
