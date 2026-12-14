extends CharacterBody2D
class_name Lawnmower

signal hit_rock(pos: Vector2)
signal rock_shattered(rock: Node2D)
signal boost_started()

@export var max_speed: float = 165.0
@export var boost_speed: float = 228.0
@export var cut_radius: float = 34.0
@export var boost_cut_radius: float = 50.0

var mower_id: String = "classic"
var trail_skin: String = "default"
var blade_skin: String = "default"
var turn_mult: float = 1.0
var debuff_mult: float = 1.0
var immune_mud: bool = false
var immune_dizzy: bool = false
var immune_rock: bool = false

# Exclusive Mower Skills
var has_shield: bool = false
var shield_dur: float = 4.0
var shield_cd: float = 10.0
var shield_timer: float = 0.0
var _shield_cd_timer: float = 0.0

var has_smash: bool = false
var smash_periodic: bool = false
var smash_dur: float = 3.5
var smash_cd: float = 12.0
var smash_timer: float = 0.0
var _smash_cd_timer: float = 0.0
var smash_max_rock_rad: float = 0.0
var smash_animals: bool = false

var has_whirlwind: bool = false
var whirlwind_dur: float = 3.5
var whirlwind_cd: float = 10.0
var whirlwind_timer: float = 0.0
var _whirlwind_cd_timer: float = 0.0

var control_enabled: bool = false
var unbounded_mode: bool = true
var play_bounds: Rect2 = Rect2(0, 0, 1024, 1536)

# In-run Roguelite stackable traits (10-level orbiting blades + 10-level chassis armor!)
var orbit_blade_lv: int = 0
var orbit_blade_count: int = 0
var orbit_blade_cut_radius: float = 22.0
var _orbit_angle: float = 0.0
var armor_stacks: int = 0
var _tex_orbit_blade: Texture2D = null

# In-run Roguelite TIMED max-power burst buffs (expire cleanly when timer hits 0!)
var temp_overdrive_timer: float = 0.0
var temp_overdrive_max: float = 12.0
var temp_whirlwind_timer: float = 0.0
var temp_whirlwind_max: float = 15.0
var temp_whirlwind_lv: int = 0
var temp_shield_timer: float = 0.0
var temp_shield_max: float = 16.0
var temp_shield_lv: int = 0
var temp_smash_timer: float = 0.0
var temp_smash_max: float = 16.0
var temp_smash_lv: int = 0
var blackhole_vfx_active: bool = false

var joystick_input: Vector2 = Vector2.ZERO

# Power-up turbo boost timer (activated by picking up BoostPickup on the lawn)
var boost_timer: float = 0.0
var is_boosting: bool = false

# Status effects from rocks & animals
var rock_stun_timer: float = 0.0
var dizzy_timer: float = 0.0
var mud_slip_timer: float = 0.0
var animal_grace_timer: float = 0.0
var fever_active: bool = false

var facing_angle: float = -PI * 0.5
var _blade_angle: float = 0.0
var _engine_jiggle: float = 0.0
var _rock_hit_cooldown: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _prev_phys_pos: Vector2 = Vector2.ZERO

# Lightweight procedural particles (grass clippings, sparks, mud drops, sparkles)
var _particles: Array[Dictionary] = []

# Active Vehicle Signature Ultimate VFX (Blade Waves, Lightning Chains, Magma Shockwaves, Starfall!)
var _ult_waves: Array[Dictionary] = [] # {origin, r, max_r, life, max_life, col, is_blade}
var _ult_bolts: Array[Dictionary] = [] # {pts: PackedVector2Array, life, max_life, col}
var _ult_stars: Array[Dictionary] = [] # {pos, trail: PackedVector2Array, col, life, max_life}

# Smooth world-space rainbow ribbon trail during Turbo Boost!
var _rainbow_trail: Array[Dictionary] = []
var _cosmetic_trail: Array[Dictionary] = []
var _cosmetic_trail_emitting := false
var _cosmetic_slash_left := 0.0
var _cosmetic_slash_angle := 0.0
const BladeSpinFX = preload("res://scripts/blade_spin_fx.gd")
const TRAIL_PALETTES := {
	"sakura": [Color("ee5baf"), Color("ff8fc7"), Color("fff3fa"), Color("ffd6eb")],
	"flame": [Color("e83936"), Color("ff670e"), Color("fff3b0"), Color("ffd628")],
	"cyber": [Color("946bff"), Color("3194ff"), Color("edffff"), Color("2ee0ff")],
	"galaxy": [Color("7033be"), Color("dd74ff"), Color("bcabff"), Color("4debff"), Color("5076fa")],
	"gold_ribbon": [Color("c87612"), Color("ffd124"), Color("fff6bd"), Color("f39821")],
}
var _trail_sample_dist: float = 0.0
var _last_trail_pos: Vector2 = Vector2.ZERO
var _mower_textures: Dictionary = {}

const RAINBOW_BANDS := [
	Color(1.00, 0.24, 0.32), # Red
	Color(1.00, 0.58, 0.12), # Orange
	Color(1.00, 0.90, 0.18), # Yellow
	Color(0.30, 0.88, 0.38), # Green
	Color(0.20, 0.82, 1.00), # Cyan-Blue
	Color(0.68, 0.38, 1.00), # Violet
]

func _ready() -> void:
	collision_layer = 1
	collision_mask = 2 # Rocks & Trees
	z_index = 25

	for m_id in ["classic", "volt", "crusher", "cyclone", "rainbow", "frost"]:
		var tex: Texture2D = load("res://assets/sprites/mower_%s.png" % m_id)
		if tex != null:
			_mower_textures[m_id] = tex
	_mower_textures["rainbow"] = preload("res://assets/sprites/mower_rainbow_gameplay.png")
	_tex_orbit_blade = load("res://assets/sprites/icon_blade.png")

	var col := CollisionShape2D.new()
	var shape := CircleShape2D.new()
	shape.radius = 20.0
	col.shape = shape
	add_child(col)

func apply_loadout(stats: Dictionary) -> void:
	mower_id = String(stats.get("mower_id", "classic"))
	trail_skin = String(stats.get("trail_skin", "default"))
	blade_skin = String(stats.get("blade_skin", "default"))
	cut_radius = float(stats.get("cut_radius", 34.0))
	boost_cut_radius = float(stats.get("boost_cut_radius", 50.0))
	max_speed = float(stats.get("max_speed", 250.0))
	boost_speed = float(stats.get("boost_speed", 385.0))
	turn_mult = float(stats.get("turn_mult", 1.0))
	debuff_mult = float(stats.get("debuff_mult", 1.0))
	immune_mud = bool(stats.get("immune_mud", false))
	immune_dizzy = bool(stats.get("immune_dizzy", false))
	immune_rock = bool(stats.get("immune_rock", false))

	has_shield = bool(stats.get("has_shield", false))
	shield_dur = float(stats.get("shield_dur", 4.0))
	shield_cd = float(stats.get("shield_cd", 10.0))
	shield_timer = shield_dur if has_shield else 0.0
	_shield_cd_timer = 0.0

	has_smash = bool(stats.get("has_smash", false))
	smash_periodic = bool(stats.get("smash_periodic", false))
	smash_dur = float(stats.get("smash_dur", 3.5))
	smash_cd = float(stats.get("smash_cd", 12.0))
	smash_timer = smash_dur if (has_smash and smash_periodic) else 0.0
	_smash_cd_timer = 0.0
	smash_max_rock_rad = float(stats.get("smash_max_rock_rad", 0.0))
	smash_animals = bool(stats.get("smash_animals", false))

	has_whirlwind = bool(stats.get("has_whirlwind", false))
	whirlwind_dur = float(stats.get("whirlwind_dur", 3.5))
	whirlwind_cd = float(stats.get("whirlwind_cd", 10.0))
	whirlwind_timer = whirlwind_dur if has_whirlwind else 0.0
	_whirlwind_cd_timer = 0.0
	queue_redraw()

func is_overdrive_active() -> bool:
	return temp_overdrive_timer > 0.0

func is_shield_active() -> bool:
	return shield_timer > 0.0 or temp_shield_timer > 0.0

func is_whirlwind_active() -> bool:
	return whirlwind_timer > 0.0 or temp_whirlwind_timer > 0.0

## Heavy Armor / Smash is ONLY active during its timed window (NEVER permanently passive!)
func is_smash_active() -> bool:
	if temp_smash_timer > 0.0:
		return true
	if not has_smash:
		return false
	if smash_periodic:
		return smash_timer > 0.0
	return is_boosting or whirlwind_timer > 0.0

func reset_state(start_pos: Vector2, bounds: Rect2) -> void:
	position = start_pos
	_prev_phys_pos = start_pos
	reset_physics_interpolation()
	play_bounds = bounds.grow(-24.0)
	velocity = Vector2.ZERO
	_knockback_vel = Vector2.ZERO
	facing_angle = -PI * 0.5
	orbit_blade_lv = 0
	orbit_blade_count = 0
	orbit_blade_cut_radius = 22.0
	_orbit_angle = 0.0
	armor_stacks = 0
	temp_overdrive_timer = 0.0
	temp_overdrive_max = 12.0
	temp_whirlwind_timer = 0.0
	temp_whirlwind_max = 15.0
	temp_whirlwind_lv = 0
	temp_shield_timer = 0.0
	temp_shield_max = 16.0
	temp_shield_lv = 0
	temp_smash_timer = 0.0
	temp_smash_max = 16.0
	temp_smash_lv = 0
	blackhole_vfx_active = false
	boost_timer = 0.0
	is_boosting = false
	rock_stun_timer = 0.0
	dizzy_timer = 0.0
	mud_slip_timer = 0.0
	animal_grace_timer = 0.0
	fever_active = false
	_rock_hit_cooldown = 0.0
	if has_shield:
		shield_timer = shield_dur
		_shield_cd_timer = 0.0
	if has_smash and smash_periodic:
		smash_timer = smash_dur
		_smash_cd_timer = 0.0
	else:
		smash_timer = 0.0
		_smash_cd_timer = 0.0
	if has_whirlwind:
		whirlwind_timer = whirlwind_dur
		_whirlwind_cd_timer = 0.0
	_particles.clear()
	_ult_waves.clear()
	_ult_bolts.clear()
	_ult_stars.clear()
	_rainbow_trail.clear()
	_cosmetic_trail.clear()
	_cosmetic_trail_emitting = false
	_cosmetic_slash_left = 0.0
	_last_trail_pos = start_pos
	queue_redraw()

func get_visual_position() -> Vector2:
	var f := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	return _prev_phys_pos.lerp(global_position, f)

func get_active_cut_radius() -> float:
	var base_r := boost_cut_radius if (is_boosting or is_overdrive_active()) else cut_radius
	if rock_stun_timer > 0.0 and not is_boosting and not is_overdrive_active():
		base_r *= 0.65
	if temp_whirlwind_timer > 0.0:
		# Max-power Giant Storm preview: instantly jumps to huge full-screen storm radius!
		base_r = maxf(base_r, maxf(152.0, minf(cut_radius * 1.95, 195.0)))
	elif whirlwind_timer > 0.0:
		base_r = maxf(base_r, minf(cut_radius * 1.65, 185.0))
	return base_r

func activate_temp_overdrive(dur: float = 12.0) -> void:
	temp_overdrive_timer = minf(temp_overdrive_timer + dur, 24.0)
	temp_overdrive_max = maxf(dur, temp_overdrive_timer)
	activate_boost(temp_overdrive_timer, 24.0)

func activate_temp_whirlwind(dur: float = 15.0) -> void:
	temp_whirlwind_lv = mini(temp_whirlwind_lv + 1, 4)
	temp_whirlwind_timer = minf(temp_whirlwind_timer + dur, 30.0)
	temp_whirlwind_max = maxf(dur, temp_whirlwind_timer)
	spawn_burst(global_position, 18, Color(1.0, 0.90, 0.28), 195.0)

func activate_temp_invincible(dur: float = 16.0) -> void:
	temp_shield_lv = mini(temp_shield_lv + 1, 4)
	temp_smash_lv = mini(temp_smash_lv + 1, 4)
	smash_max_rock_rad = maxf(smash_max_rock_rad, 99.0)
	temp_shield_timer = minf(temp_shield_timer + dur, 30.0)
	temp_shield_max = maxf(dur, temp_shield_timer)
	temp_smash_timer = temp_shield_timer
	temp_smash_max = temp_shield_max
	spawn_burst(global_position, 18, Color(0.32, 0.90, 1.0), 190.0)
	spawn_burst(global_position, 14, Color(1.0, 0.56, 0.14), 175.0)

func upgrade_orbit_blade() -> void:
	orbit_blade_lv = mini(orbit_blade_lv + 1, 10)
	orbit_blade_count = mini((orbit_blade_lv + 1) / 2, 5)
	var size_steps := orbit_blade_lv / 2
	orbit_blade_cut_radius = 22.0 + float(size_steps) * 4.0

func get_orbit_radius() -> float:
	return get_active_cut_radius() + 36.0 + float(orbit_blade_lv / 2) * 3.0

func get_orbit_blade_positions() -> Array[Vector2]:
	var pts: Array[Vector2] = []
	if orbit_blade_count <= 0:
		return pts
	var r := get_orbit_radius()
	for i in range(orbit_blade_count):
		var a := _orbit_angle + float(i) * (TAU / float(orbit_blade_count))
		pts.append(global_position + Vector2(cos(a), sin(a)) * r)
	return pts

func add_armor_stack() -> void:
	armor_stacks = mini(armor_stacks + 1, 10)
	debuff_mult = maxf(0.0, 1.0 - float(armor_stacks) * 0.10)
	if armor_stacks >= 10:
		immune_mud = true
		immune_dizzy = true
		immune_rock = true

func activate_boost(duration: float = 5.0, max_stack: float = 10.0) -> void:
	boost_timer = minf(boost_timer + duration, maxf(max_stack, duration))
	is_boosting = true
	boost_started.emit()
	_last_trail_pos = global_position
	for i in range(RAINBOW_BANDS.size()):
		spawn_burst(global_position, 3, RAINBOW_BANDS[i], 190.0)

func apply_sheep_bump(push_dir: Vector2) -> bool:
	if animal_grace_timer > 0.0:
		return false
	if is_shield_active():
		spawn_burst(global_position, 8, Color(0.32, 0.86, 1.0), 150.0)
		animal_grace_timer = 0.8
		return false
	_knockback_vel = push_dir.normalized() * (440.0 * (0.45 + 0.55 * debuff_mult))
	animal_grace_timer = 1.6
	spawn_burst(global_position, 10, Color(0.98, 0.98, 0.94), 140.0)
	return true

func apply_stampede_shove(herd_dir: Vector2) -> bool:
	if animal_grace_timer > 0.0:
		return false
	if is_shield_active():
		spawn_burst(global_position, 14, Color(0.32, 0.90, 1.0), 190.0)
		animal_grace_timer = 0.65
		return false
	_knockback_vel = herd_dir.normalized() * (620.0 * (0.58 + 0.42 * debuff_mult))
	rock_stun_timer = maxf(rock_stun_timer, 1.35 * (0.48 + 0.52 * debuff_mult))
	animal_grace_timer = 0.68
	spawn_burst(global_position, 20, Color(0.99, 0.97, 0.90), 220.0)
	return true

func apply_giant_boss_hit(push_dir: Vector2, is_tail_swipe: bool = false) -> bool:
	if is_shield_active():
		spawn_burst(global_position, 18, Color(0.32, 0.92, 1.0), 210.0)
		animal_grace_timer = 1.0
		return false
	var force := 780.0 if is_tail_swipe else 640.0
	_knockback_vel = push_dir.normalized() * force
	# Heavy engine-stall slowdown + massive launch (distinct from regular little dog dizzy!)
	rock_stun_timer = maxf(rock_stun_timer, 1.95 if is_tail_swipe else 1.50)
	animal_grace_timer = 1.45
	spawn_burst(global_position, 22, Color(1.0, 0.28, 0.16), 230.0)
	return true

func apply_dog_dizzy(push_dir: Vector2) -> bool:
	if animal_grace_timer > 0.0:
		return false
	if is_shield_active() or immune_dizzy:
		spawn_burst(global_position, 8, Color(0.32, 0.86, 1.0), 150.0)
		animal_grace_timer = 1.0
		return false
	dizzy_timer = maxf(0.35, 1.85 * debuff_mult)
	_knockback_vel = push_dir.normalized() * (210.0 * debuff_mult)
	animal_grace_timer = 2.6
	spawn_burst(global_position, 12, Color(1.0, 0.85, 0.2), 130.0)
	return true

func apply_mud_slip() -> bool:
	if mud_slip_timer > 0.35:
		return false
	if is_shield_active() or immune_mud:
		return false
	mud_slip_timer = maxf(0.30, 1.75 * debuff_mult)
	spawn_burst(global_position, 10, Color(0.45, 0.30, 0.16), 120.0)
	return true

func spawn_cut_particles(is_special: bool, count: int) -> void:
	if _particles.size() >= 24:
		return
	var n := mini(count, mini(3, 24 - _particles.size()))
	var chute_dir := Vector2.from_angle(facing_angle + PI * 0.58)
	var origin := global_position + chute_dir * 16.0
	for _i in range(n):
		var col := Color(0.28, 0.72, 0.24)
		if is_special:
			col = Color(1.0, 0.86, 0.18) if randf() < 0.6 else Color(1.0, 0.42, 0.74)
		elif fever_active:
			col = Color(0.68, 0.92, 0.26)
		var v := chute_dir.rotated(randf_range(-0.55, 0.55)) * randf_range(75.0, 175.0)
		_particles.append({
			"pos": origin + Vector2(randf_range(-6, 6), randf_range(-6, 6)),
			"vel": v,
			"col": col,
			"size": randf_range(3.0, 5.8) if is_special else randf_range(2.6, 4.5),
			"life": randf_range(0.26, 0.48),
			"max_life": 0.48,
		})

func trigger_blade_wave_vfx(world_origin: Vector2, max_r: float, col: Color = Color(0.28, 1.0, 0.56)) -> void:
	_ult_waves.append({
		"origin": world_origin, "r": 32.0, "max_r": max_r,
		"life": 0.62, "max_life": 0.62, "col": col, "is_blade": true,
	})

func trigger_magma_wave_vfx(world_origin: Vector2, max_r: float) -> void:
	_ult_waves.append({
		"origin": world_origin, "r": 26.0, "max_r": max_r,
		"life": 0.55, "max_life": 0.55, "col": Color(1.0, 0.44, 0.10), "is_blade": false,
	})
	spawn_burst(world_origin, 20, Color(1.0, 0.62, 0.14), 230.0)

func trigger_lightning_vfx(world_origin: Vector2, targets: Array[Vector2]) -> void:
	for tgt in targets:
		var pts := PackedVector2Array()
		var segs := 6
		for si in range(segs + 1):
			var frac := float(si) / float(segs)
			var p := world_origin.lerp(tgt, frac)
			if si > 0 and si < segs:
				var perp := (tgt - world_origin).normalized().rotated(PI * 0.5)
				p += perp * randf_range(-16.0, 16.0)
			pts.append(p)
		_ult_bolts.append({
			"pts": pts, "target": tgt, "life": 0.42, "max_life": 0.42,
			"col": Color(0.32, 0.90, 1.0),
		})
		spawn_burst(tgt, 8, Color(0.50, 0.94, 1.0), 145.0)

func trigger_starfall_vfx(world_origin: Vector2, end_pos: Vector2, col: Color) -> void:
	_ult_stars.append({
		"start": world_origin, "end": end_pos, "col": col,
		"life": 0.55, "max_life": 0.55,
	})

func trigger_frost_nova_vfx(world_origin: Vector2, max_r: float, shard_ends: Array[Vector2]) -> void:
	_ult_waves.append({
		"origin": world_origin, "r": 28.0, "max_r": max_r,
		"life": 0.56, "max_life": 0.56, "col": Color(0.28, 0.94, 1.0), "is_blade": true,
	})
	_ult_waves.append({
		"origin": world_origin, "r": 18.0, "max_r": max_r * 0.78,
		"life": 0.44, "max_life": 0.44, "col": Color(0.88, 0.98, 1.0), "is_blade": false,
	})
	for si in range(shard_ends.size()):
		var col := Color(0.32, 0.96, 1.0) if si % 2 == 0 else Color(0.86, 0.98, 1.0)
		_ult_stars.append({
			"start": world_origin, "end": shard_ends[si], "col": col,
			"life": 0.52, "max_life": 0.52,
		})
	spawn_burst(world_origin, 18, Color(0.42, 0.96, 1.0), 235.0)

func spawn_burst(world_pos: Vector2, count: int, col: Color, spd: float = 150.0) -> void:
	var max_p := 64 if OS.has_feature("web") else 120
	var capped_n := mini(count, 16 if OS.has_feature("web") else count)
	if _particles.size() + capped_n > max_p:
		var drop := mini(_particles.size(), _particles.size() + capped_n - max_p)
		for _d in range(drop):
			_particles.pop_front()
	for _i in range(capped_n):
		var a := randf() * TAU
		var v := Vector2(cos(a), sin(a)) * randf_range(spd * 0.35, spd)
		_particles.append({
			"pos": world_pos,
			"vel": v,
			"col": col.lightened(randf_range(-0.1, 0.2)),
			"size": randf_range(3.2, 6.2),
			"life": randf_range(0.32, 0.58),
			"max_life": 0.58,
		})

func get_status_label() -> String:
	if rock_stun_timer > 0.0:
		return "rock"
	if dizzy_timer > 0.0:
		return "dizzy"
	if mud_slip_timer > 0.0:
		return "mud"
	return ""

func _physics_process(delta: float) -> void:
	_rock_hit_cooldown = maxf(0.0, _rock_hit_cooldown - delta)
	rock_stun_timer = maxf(0.0, rock_stun_timer - delta)
	dizzy_timer = maxf(0.0, dizzy_timer - delta)
	mud_slip_timer = maxf(0.0, mud_slip_timer - delta)
	animal_grace_timer = maxf(0.0, animal_grace_timer - delta)

	_update_particles(delta)
	_update_ult_vfx(delta)
	_update_rainbow_trail(delta)
	_update_cosmetic_trail(delta)
	_cosmetic_slash_left = maxf(0.0, _cosmetic_slash_left - delta)

	if not control_enabled:
		velocity = velocity.lerp(Vector2.ZERO, minf(delta * 8.0, 1.0))
		_blade_angle += delta * 6.0
		queue_redraw()
		return

	# Combine mobile joystick + keyboard input seamlessly
	var kb := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var raw_input := joystick_input if joystick_input.length() > 0.05 else kb
	if raw_input.length() > 1.0:
		raw_input = raw_input.normalized()

	# Dizzy steering interference from playful Dog!
	var steer_input := raw_input
	if dizzy_timer > 0.0 and steer_input.length() > 0.05:
		var wobble := PI * 0.72 + sin(Time.get_ticks_msec() * 0.015) * 0.55
		steer_input = steer_input.rotated(wobble)

	# Power-up turbo boost timer
	if boost_timer > 0.0:
		boost_timer = maxf(0.0, boost_timer - delta)
	is_boosting = boost_timer > 0.0

	# Temporary timed roguelite skills (vanish cleanly when timer expires!)
	if temp_overdrive_timer > 0.0:
		temp_overdrive_timer = maxf(0.0, temp_overdrive_timer - delta)
		is_boosting = true
	if temp_whirlwind_timer > 0.0:
		temp_whirlwind_timer = maxf(0.0, temp_whirlwind_timer - delta)
		if temp_whirlwind_timer <= 0.0:
			temp_whirlwind_lv = 0
	if temp_shield_timer > 0.0:
		temp_shield_timer = maxf(0.0, temp_shield_timer - delta)
		if temp_shield_timer <= 0.0:
			temp_shield_lv = 0
	if temp_smash_timer > 0.0:
		temp_smash_timer = maxf(0.0, temp_smash_timer - delta)
		if temp_smash_timer <= 0.0:
			temp_smash_lv = 0

	# Mower-bound periodic Shield skill
	if has_shield:
		if shield_timer > 0.0:
			shield_timer = maxf(0.0, shield_timer - delta)
			if shield_timer <= 0.0:
				_shield_cd_timer = shield_cd
		else:
			_shield_cd_timer -= delta
			if _shield_cd_timer <= 0.0:
				shield_timer = shield_dur
				spawn_burst(global_position, 10, Color(0.32, 0.88, 1.0), 145.0)

	# Mower-bound periodic Heavy Armor / Smash skill (Crusher!)
	if has_smash and smash_periodic:
		if smash_timer > 0.0:
			smash_timer = maxf(0.0, smash_timer - delta)
			if smash_timer <= 0.0:
				_smash_cd_timer = smash_cd
		else:
			_smash_cd_timer -= delta
			if _smash_cd_timer <= 0.0:
				smash_timer = smash_dur
				spawn_burst(global_position, 12, Color(1.0, 0.54, 0.14), 160.0)

	# Mower-bound periodic Whirlwind Blade Aura skill
	if has_whirlwind:
		if whirlwind_timer > 0.0:
			whirlwind_timer = maxf(0.0, whirlwind_timer - delta)
			if whirlwind_timer <= 0.0:
				_whirlwind_cd_timer = whirlwind_cd
		else:
			_whirlwind_cd_timer -= delta
			if _whirlwind_cd_timer <= 0.0:
				whirlwind_timer = whirlwind_dur
				spawn_burst(global_position, 12, Color(1.0, 0.90, 0.28), 165.0)

	# Speed & traction calculation
	var target_max := maxf(boost_speed, 420.0) if is_overdrive_active() else (boost_speed if is_boosting else max_speed)
	if fever_active:
		target_max *= 1.06
	if rock_stun_timer > 0.0 and not is_overdrive_active():
		target_max *= 0.42
	elif mud_slip_timer > 0.0 and not is_overdrive_active():
		target_max *= 0.78

	# Smooth mower heading FIRST so auto-forward turbo boost always follows player steering cleanly!
	if steer_input.length() > 0.06:
		var turn_speed := (7.5 if mud_slip_timer > 0.0 else 17.5) * turn_mult
		facing_angle = lerp_angle(facing_angle, steer_input.angle(), minf(delta * turn_speed, 1.0))
	elif not is_boosting and velocity.length() > 25.0:
		facing_angle = lerp_angle(facing_angle, velocity.angle(), minf(delta * 7.0 * turn_mult, 1.0))

	# Turbo Boost auto-cruises forward at full speed while player simply steers direction!
	var drive_vec := Vector2.from_angle(facing_angle) if is_boosting else steer_input
	var target_vel := drive_vec * target_max
	# Mud makes mower drift/slide with low grip; ultra-snappy response on dry turf!
	var accel_rate := 3.2 if mud_slip_timer > 0.0 else (16.5 if drive_vec.length() > 0.05 else 17.5)
	velocity = velocity.lerp(target_vel, minf(delta * accel_rate, 1.0))

	# Blend knockback impulse
	if _knockback_vel.length() > 5.0:
		velocity += _knockback_vel * delta * 8.5
		_knockback_vel = _knockback_vel.lerp(Vector2.ZERO, minf(delta * 9.5, 1.0))
	else:
		_knockback_vel = Vector2.ZERO

	_prev_phys_pos = global_position
	move_and_slide()

	if not unbounded_mode:
		# Clamp neatly inside wooden fence (only for bounded yards)
		var hit_x := false
		var hit_y := false
		if position.x < play_bounds.position.x:
			position.x = play_bounds.position.x
			hit_x = true
		elif position.x > play_bounds.end.x:
			position.x = play_bounds.end.x
			hit_x = true
		if position.y < play_bounds.position.y:
			position.y = play_bounds.position.y
			hit_y = true
		elif position.y > play_bounds.end.y:
			position.y = play_bounds.end.y
			hit_y = true
		if is_boosting and steer_input.length() <= 0.08 and (hit_x or hit_y):
			var fwd := Vector2.from_angle(facing_angle)
			if hit_x:
				fwd.x = -fwd.x
			if hit_y:
				fwd.y = -fwd.y
			facing_angle = fwd.angle()

	if orbit_blade_count > 0:
		var orbit_spd := 3.8 + float(orbit_blade_lv) * 0.42
		_orbit_angle = fmod(_orbit_angle + delta * orbit_spd, TAU)

	# Rock collision: shatter ONLY when Heavy Armor / Smash window is active!
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		if collider != null and collider.is_in_group("rocks"):
			if is_smash_active() and collider is LawnObstacle:
				var rock_obs := collider as LawnObstacle
				if not rock_obs.is_shattered and rock_obs.radius <= smash_max_rock_rad:
					spawn_burst(rock_obs.global_position, 14, Color(0.68, 0.70, 0.72), 200.0)
					spawn_burst(rock_obs.global_position, 8, Color(1.0, 0.86, 0.22), 165.0)
					rock_shattered.emit(rock_obs)
					break
			if _rock_hit_cooldown <= 0.0 and (velocity.length() > 75.0 or steer_input.length() > 0.25):
				if is_shield_active() or immune_rock:
					_rock_hit_cooldown = 0.45
					spawn_burst(col.get_position(), 6, Color(0.36, 0.88, 1.0), 120.0)
					break
				_rock_hit_cooldown = 0.65
				rock_stun_timer = maxf(0.10, 0.42 * debuff_mult)
				var n := col.get_normal()
				_knockback_vel = n * (290.0 * debuff_mult)
				spawn_burst(col.get_position(), 11, Color(1.0, 0.85, 0.35), 165.0)
				hit_rock.emit(col.get_position())
				break

	# Visual animations
	var blade_spd := 28.0 if is_boosting else (18.0 if rock_stun_timer <= 0.0 else 4.0)
	_blade_angle += delta * blade_spd
	_engine_jiggle += delta * (34.0 if is_boosting else 24.0)

	# Rainbow sparkle confetti trailing behind mower during boost!
	if is_boosting:
		var back_dir := -Vector2.from_angle(facing_angle)
		var side_dir := Vector2(-back_dir.y, back_dir.x)
		var tail_pos := global_position + back_dir * 20.0
		if _rainbow_trail.is_empty() or tail_pos.distance_to(_last_trail_pos) >= 12.0:
			_rainbow_trail.append({
				"pos": tail_pos,
				"side": side_dir,
				"age": 0.0,
				"max_age": 0.58,
			})
			_last_trail_pos = tail_pos
			if _rainbow_trail.size() > 28:
				_rainbow_trail.pop_front()
		if velocity.length() > 30.0 and _particles.size() < 40 and randf() < 0.55:
			var band_col: Color = RAINBOW_BANDS[randi() % RAINBOW_BANDS.size()]
			var lateral := randf_range(-26.0, 26.0)
			_particles.append({
				"pos": tail_pos + side_dir * lateral,
				"vel": back_dir * randf_range(45.0, 115.0) + side_dir * randf_range(-28.0, 28.0),
				"col": band_col.lightened(0.2),
				"size": randf_range(3.2, 5.8),
				"life": randf_range(0.28, 0.48),
				"max_life": 0.48,
			})
	elif mud_slip_timer > 0.0 and velocity.length() > 35.0 and randf() < 0.45:
		var back := global_position - Vector2.from_angle(facing_angle) * 16.0
		_particles.append({
			"pos": back + Vector2(randf_range(-8, 8), randf_range(-8, 8)),
			"vel": -velocity.normalized() * randf_range(30.0, 70.0),
			"col": Color(0.42, 0.28, 0.14),
			"size": randf_range(3.0, 5.2),
			"life": 0.35,
			"max_life": 0.35,
		})
	elif trail_skin != "default" and velocity.length() > 35.0 and _particles.size() < 46 and randf() < 0.58:
		var back_d := -Vector2.from_angle(facing_angle)
		var side_d := back_d.rotated(PI * 0.5)
		var tail_p := global_position + back_d * 18.0 + side_d * randf_range(-16.0, 16.0)
		var skin_def: Dictionary = ProgressManager.TRAIL_DEFS.get(trail_skin, {})
		var c1: Color = skin_def.get("col1", Color(1.0, 0.6, 0.8))
		var c2: Color = skin_def.get("col2", Color(1.0, 0.9, 0.95))
		var p_col := c1 if randf() < 0.55 else c2
		_particles.append({
			"pos": tail_p,
			"vel": back_d * randf_range(35.0, 95.0) + side_d * randf_range(-30.0, 30.0),
			"col": p_col,
			"size": randf_range(3.4, 6.2),
			"life": randf_range(0.32, 0.55),
			"max_life": 0.55,
		})

	queue_redraw()

func _update_particles(delta: float) -> void:
	var i := _particles.size() - 1
	while i >= 0:
		var p: Dictionary = _particles[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			_particles.remove_at(i)
		else:
			p["pos"] = Vector2(p["pos"]) + Vector2(p["vel"]) * delta
			p["vel"] = Vector2(p["vel"]) * maxf(0.0, 1.0 - delta * 4.5)
		i -= 1

func _update_ult_vfx(delta: float) -> void:
	for i in range(_ult_waves.size() - 1, -1, -1):
		var w: Dictionary = _ult_waves[i]
		w["life"] = float(w["life"]) - delta
		if float(w["life"]) <= 0.0:
			_ult_waves.remove_at(i)
		else:
			var prog := 1.0 - float(w["life"]) / float(w["max_life"])
			w["r"] = lerpf(32.0, float(w["max_r"]), ease(prog, 0.45))
	for i in range(_ult_bolts.size() - 1, -1, -1):
		var b: Dictionary = _ult_bolts[i]
		b["life"] = float(b["life"]) - delta
		if float(b["life"]) <= 0.0:
			_ult_bolts.remove_at(i)
	for i in range(_ult_stars.size() - 1, -1, -1):
		var s: Dictionary = _ult_stars[i]
		s["life"] = float(s["life"]) - delta
		if float(s["life"]) <= 0.0:
			_ult_stars.remove_at(i)

func _update_rainbow_trail(delta: float) -> void:
	var i := _rainbow_trail.size() - 1
	while i >= 0:
		var pt: Dictionary = _rainbow_trail[i]
		pt["age"] = float(pt["age"]) + delta
		if float(pt["age"]) >= float(pt["max_age"]):
			_rainbow_trail.remove_at(i)
		i -= 1

func _draw_rainbow_trail() -> void:
	if _rainbow_trail.size() < 2:
		return
	var num_bands := RAINBOW_BANDS.size()
	var total_half_w := 27.0
	var band_w := (total_half_w * 2.0) / float(num_bands)

	for i in range(_rainbow_trail.size() - 1):
		var a: Dictionary = _rainbow_trail[i]
		var b: Dictionary = _rainbow_trail[i + 1]
		var p0: Vector2 = Vector2(a["pos"]) - global_position
		var p1: Vector2 = Vector2(b["pos"]) - global_position
		var seg_len := p0.distance_to(p1)
		if seg_len < 0.5 or seg_len > 90.0:
			continue
		var s0: Vector2 = a["side"]
		var s1: Vector2 = b["side"]
		var life0 := clampf(1.0 - float(a["age"]) / float(a["max_age"]), 0.0, 1.0)
		var life1 := clampf(1.0 - float(b["age"]) / float(b["max_age"]), 0.0, 1.0)
		var taper0 := 0.35 + 0.65 * life0
		var taper1 := 0.35 + 0.65 * life1
		var alpha := minf(life0, life1) * 0.88
		if alpha <= 0.02:
			continue

		var draw_w := band_w * ((taper0 + taper1) * 0.5) + 1.6
		for k in range(num_bands):
			var center_off := -total_half_w + (float(k) + 0.5) * band_w
			var q0 := p0 + s0 * (center_off * taper0)
			var q1 := p1 + s1 * (center_off * taper1)
			var c: Color = RAINBOW_BANDS[k]
			c.a = alpha
			draw_line(q0, q1, c, draw_w, false)

func _update_cosmetic_trail(delta: float) -> void:
	if is_boosting:
		_cosmetic_trail.clear()
		_cosmetic_trail_emitting = false
		return
	for i in range(_cosmetic_trail.size() - 1, -1, -1):
		_cosmetic_trail[i]["age"] += delta
		if float(_cosmetic_trail[i]["age"]) >= 0.57:
			_cosmetic_trail.remove_at(i)
	if not control_enabled or velocity.length() < 35.0 or mud_slip_timer > 0.0 or not TRAIL_PALETTES.has(trail_skin):
		_cosmetic_trail_emitting = false
		return
	var forward := Vector2.from_angle(facing_angle)
	var tail := global_position - forward * 23.0
	if not _cosmetic_trail_emitting or _cosmetic_trail.is_empty() or tail.distance_to(_cosmetic_trail.back()["pos"]) >= 7.0:
		_cosmetic_trail.append({"pos": tail, "age": 0.0, "side": forward.orthogonal(), "connected": _cosmetic_trail_emitting})
		_cosmetic_trail_emitting = true
		if _cosmetic_trail.size() > 26:
			_cosmetic_trail.pop_front()

func _draw_cosmetic_trail() -> void:
	var palette: Array = TRAIL_PALETTES.get(trail_skin, [])
	if palette.is_empty():
		return
	for i in range(_cosmetic_trail.size() - 1):
		var older := _cosmetic_trail[i]
		var newer := _cosmetic_trail[i + 1]
		if not newer["connected"]:
			continue
		var from := Vector2(older["pos"]) - global_position
		var to := Vector2(newer["pos"]) - global_position
		if from.distance_squared_to(to) > 2304.0:
			continue
		var old_life := 1.0 - float(older["age"]) / 0.57
		var new_life := 1.0 - float(newer["age"]) / 0.57
		var old_side := Vector2(older["side"]) * (30.0 * old_life)
		var new_side := Vector2(newer["side"]) * (30.0 * new_life)
		for band in range(palette.size()):
			var low := float(band) / palette.size() - 0.5
			var high := float(band + 1) / palette.size() - 0.5
			var ink: Color = palette[band]
			var segment_from := from + old_side * (low + high) * 0.5
			var segment_to := to + new_side * (low + high) * 0.5
			var width := maxf(1.0, 15.0 * (old_life + new_life) / palette.size())
			draw_line(segment_from, segment_to, Color(ink, old_life * 0.88), width, true)

func show_cosmetic_cut() -> void:
	if _cosmetic_slash_left > 0.0 or is_boosting or is_whirlwind_active():
		return
	_cosmetic_slash_left = BladeSpinFX.DURATION
	_cosmetic_slash_angle = facing_angle

func _cosmetic_spin_angle(phase: float) -> float:
	return BladeSpinFX.spin_angle(_cosmetic_slash_angle, phase)

func _draw_cosmetic_cut(radius: float) -> void:
	if _cosmetic_slash_left <= 0.0 or is_boosting or is_whirlwind_active():
		return
	var phase := 1.0 - _cosmetic_slash_left / BladeSpinFX.DURATION
	BladeSpinFX.draw_spin(self, blade_skin, radius, _cosmetic_spin_angle(phase), phase)

func _draw() -> void:
	# Rainbow ribbon trail behind mower (drawn beneath mower & particles)
	_draw_rainbow_trail()
	_draw_cosmetic_trail()

	# World-space particles drawn relative to mower position
	for p in _particles:
		var local_p: Vector2 = Vector2(p["pos"]) - global_position
		var a := clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		var c: Color = p["col"]
		c.a = a
		draw_circle(local_p, float(p["size"]) * (0.4 + 0.6 * a), c)

	# 2x Fever golden aura ring
	if fever_active:
		var pulse := 1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.012)
		var r := get_active_cut_radius() * pulse
		draw_circle(Vector2.ZERO, r, Color(1.0, 0.85, 0.16, 0.16))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color(1.0, 0.90, 0.24, 0.78), 2.8, false)

	# Subtle mower blade cutting sweep circle + multi-layered skill VFX!
	var cut_r := get_active_cut_radius()
	var t_now := Time.get_ticks_msec() * 0.001
	var ww_active := is_whirlwind_active()
	if ww_active:
		var wt := t_now * 12.0
		draw_circle(Vector2.ZERO, cut_r, Color(1.0, 0.90, 0.22, 0.16))
		draw_circle(Vector2.ZERO, cut_r * 0.68, Color(1.0, 0.96, 0.55, 0.12))
		for wi in range(4):
			var wa := wt + float(wi) * (PI * 0.5)
			draw_arc(Vector2.ZERO, cut_r, wa, wa + 1.05, 10, Color(1.0, 0.92, 0.26, 0.92), 5.0, false)
			draw_arc(Vector2.ZERO, cut_r * 0.84, wa + 0.25, wa + 1.10, 8, Color(1.0, 0.99, 0.78, 0.72), 2.8, false)
			draw_arc(Vector2.ZERO, cut_r * 0.62, -wa * 1.35, -wa * 1.35 + 0.95, 8, Color(0.55, 1.0, 0.68, 0.68), 3.0, false)
	if is_boosting:
		var t_ms := t_now * 4.2
		var bp := 1.0 + 0.05 * sin(t_ms * 3.5)
		draw_circle(Vector2.ZERO, cut_r * bp, Color(1.0, 0.96, 0.72, 0.14))
		var seg := TAU / float(RAINBOW_BANDS.size())
		for bi in range(RAINBOW_BANDS.size()):
			var a0 := t_ms + float(bi) * seg
			draw_arc(Vector2.ZERO, cut_r * bp, a0, a0 + seg * 0.92, 6, Color(RAINBOW_BANDS[bi].r, RAINBOW_BANDS[bi].g, RAINBOW_BANDS[bi].b, 0.90), 3.8, false)


	# Ground shadow beneath mower
	draw_circle(Vector2(3.0, 7.0), 26.0, Color(0.04, 0.10, 0.04, 0.34))

	# Mower body transform (facing_angle = 0 points +X; sprites face UP so rotate by +PI/2)
	var vib := Vector2(sin(_engine_jiggle) * 0.65, cos(_engine_jiggle * 1.3) * 0.65) if control_enabled else Vector2.ZERO
	draw_set_transform(vib, facing_angle, Vector2.ONE)

	# Spinning metallic blades peeking out beneath deck (tinted by equipped Blade Aura Skin!)
	var blade_col := Color(1.0, 0.94, 0.40, 0.80) if ww_active else Color(0.88, 0.95, 0.98, 0.55)
	if not ww_active and blade_skin != "default":
		var bd: Dictionary = ProgressManager.BLADE_DEFS.get(blade_skin, {})
		var bc: Color = bd.get("col1", Color(0.24, 0.96, 0.56))
		blade_col = Color(bc.r, bc.g, bc.b, 0.88)
	var b1 := Vector2(cos(_blade_angle), sin(_blade_angle)) * (cut_r * 0.86)
	var b2 := Vector2(cos(_blade_angle + PI * 0.5), sin(_blade_angle + PI * 0.5)) * (cut_r * 0.86)
	draw_line(-b1, b1, blade_col, 3.4, false)
	draw_line(-b2, b2, blade_col, 2.4, false)

	# Fiery heavy-armor ring & front ram sparks ONLY when Smash window is active!
	if is_smash_active():
		var glow_a := 0.55 + 0.30 * sin(t_now * 14.0)
		draw_circle(Vector2.ZERO, 34.0, Color(1.0, 0.48, 0.10, 0.16))
		draw_arc(Vector2.ZERO, 35.0, 0.0, TAU, 24, Color(1.0, 0.56, 0.14, glow_a), 3.4, false)
		draw_arc(Vector2(22.0, 0.0), 18.0, -0.95, 0.95, 10, Color(1.0, 0.78, 0.22, glow_a), 4.2, false)

	# Draw glossy studio-quality 3D-cartoon illustrated mower sprite!
	var sprite_tex: Texture2D = _mower_textures.get(mower_id, null)
	if sprite_tex != null:
		var sprite_sz := clampf(66.0 + (cut_radius - 34.0) * 0.44, 66.0, 88.0)
		var tint := Color.WHITE
		if rock_stun_timer > 0.0 and fmod(t_now * 20.0, 1.0) > 0.5:
			tint = Color(1.0, 0.72, 0.68)
		elif is_boosting:
			tint = Color(1.05, 1.02, 0.96)
		draw_set_transform(vib, facing_angle + PI * 0.5, Vector2.ONE)
		draw_texture_rect(sprite_tex, Rect2(-sprite_sz * 0.5, -sprite_sz * 0.5, sprite_sz, sprite_sz), false, tint)
	else:
		draw_rect(Rect2(-15.0, -16.0, 32.0, 32.0), Color(0.92, 0.22, 0.18))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	_draw_cosmetic_cut(cut_r)

	# Active Hexagonal Energy Shield Bubble (Volt mower or Timed Shield skill!)
	if is_shield_active():
		var sp := 1.0 + 0.04 * sin(t_now * 10.0)
		var sr := 37.0 * sp
		draw_circle(Vector2.ZERO, sr, Color(0.18, 0.80, 1.0, 0.20))
		var hex := PackedVector2Array()
		for hi in range(7):
			var ha := t_now * 1.4 + float(hi) * (TAU / 6.0)
			hex.append(Vector2(cos(ha), sin(ha)) * sr)
		draw_polyline(hex, Color(0.55, 0.96, 1.0, 0.92), 3.2, false)
		draw_arc(Vector2.ZERO, sr * 0.82, -t_now * 2.6, -t_now * 2.6 + 2.4, 12, Color(0.88, 1.0, 1.0, 0.75), 2.4, false)

	# Dizzy stars orbiting overhead when dog interferes!
	if dizzy_timer > 0.0:
		var t := Time.get_ticks_msec() * 0.008
		for i in range(3):
			var a := t + float(i) * (TAU / 3.0)
			var sp := Vector2(cos(a) * 20.0, -32.0 + sin(a) * 7.0)
			draw_circle(sp, 4.6, Color(1.0, 0.90, 0.18))
			draw_circle(sp, 2.2, Color.WHITE)

	# Mud splash ring when slipping!
	if mud_slip_timer > 0.0:
		draw_arc(Vector2.ZERO, 28.0, 0.0, TAU, 24, Color(0.45, 0.29, 0.15, 0.75), 3.5, true)

	# Orbiting Roguelite Spinning Saw-Blades ("环绕飞刃" — scales count & size across 10 levels!)
	if orbit_blade_count > 0:
		var orb_r := get_orbit_radius()
		var blade_draw_sz := clampf(32.0 + float(orbit_blade_lv / 2) * 4.0, 32.0, 52.0)
		draw_arc(Vector2.ZERO, orb_r, 0.0, TAU, 36, Color(0.55, 1.0, 0.65, 0.22), 2.0, false)
		for bi in range(orbit_blade_count):
			var ba := _orbit_angle + float(bi) * (TAU / float(orbit_blade_count))
			var bp := Vector2(cos(ba), sin(ba)) * orb_r
			draw_arc(Vector2.ZERO, orb_r, ba - 0.45, ba, 8, Color(0.75, 1.0, 0.72, 0.58), 5.2, false)
			draw_set_transform(bp, _blade_angle * 1.5, Vector2.ONE)
			if _tex_orbit_blade != null:
				draw_texture_rect(_tex_orbit_blade, Rect2(-blade_draw_sz * 0.5, -blade_draw_sz * 0.5, blade_draw_sz, blade_draw_sz), false)
			else:
				draw_circle(Vector2.ZERO, blade_draw_sz * 0.44, Color(0.24, 0.88, 0.36))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Active Battle-Mower Ultimate VFX (Expanding Blade Waves, Magma Rings, Lightning Chains, Starfall!)
	for w in _ult_waves:
		var orig: Vector2 = Vector2(w["origin"]) - global_position
		var r: float = float(w["r"])
		var a := clampf(float(w["life"]) / float(w["max_life"]), 0.0, 1.0)
		var col: Color = w["col"]
		if bool(w["is_blade"]):
			# Expanding Jade-Gold Crescent Sword-Qi Blade Wave!
			draw_arc(orig, r, 0.0, TAU, 40, Color(col.r, col.g, col.b, a * 0.48), 10.0, false)
			var spin := (1.0 - a) * 5.2
			for wi in range(4):
				var wa := spin + float(wi) * (PI * 0.5)
				draw_arc(orig, r, wa, wa + 1.08, 12, Color(col.r, col.g, col.b, a * 0.96), 7.5, false)
				draw_arc(orig, r - 6.0, wa + 0.12, wa + 0.96, 10, Color(1.0, 0.96, 0.56, a * 0.85), 3.6, false)
		else:
			# Fiery Magma Shockwave Ring!
			draw_circle(orig, r, Color(1.0, 0.42, 0.08, a * 0.16))
			draw_arc(orig, r, 0.0, TAU, 36, Color(1.0, 0.46, 0.10, a * 0.92), 9.0, false)
			draw_arc(orig, maxf(8.0, r - 8.0), 0.0, TAU, 32, Color(1.0, 0.88, 0.28, a * 0.78), 4.0, false)

	for b in _ult_bolts:
		var a := clampf(float(b["life"]) / float(b["max_life"]), 0.0, 1.0)
		var pts_w: PackedVector2Array = b["pts"]
		var local_pts := PackedVector2Array()
		for p in pts_w:
			local_pts.append(p - global_position)
		if local_pts.size() >= 2:
			draw_polyline(local_pts, Color(0.24, 0.82, 1.0, a * 0.65), 8.5, false)
			draw_polyline(local_pts, Color(0.92, 0.99, 1.0, a * 0.98), 3.2, false)
		var lt: Vector2 = Vector2(b["target"]) - global_position
		draw_circle(lt, 24.0 * a, Color(0.32, 0.88, 1.0, a * 0.35))
		draw_arc(lt, 34.0 * (1.0 - a * 0.4), 0.0, TAU, 20, Color(0.68, 0.96, 1.0, a * 0.85), 3.0, false)

	for s in _ult_stars:
		var a := clampf(float(s["life"]) / float(s["max_life"]), 0.0, 1.0)
		var prog := 1.0 - a
		var p0: Vector2 = Vector2(s["start"]) - global_position
		var p1: Vector2 = Vector2(s["end"]) - global_position
		var cur := p0.lerp(p1, ease(prog, 0.5))
		var tail := p0.lerp(p1, maxf(0.0, ease(prog, 0.5) - 0.35))
		var col: Color = s["col"]
		draw_line(tail, cur, Color(col.r, col.g, col.b, a * 0.85), 7.0, false)
		draw_circle(cur, 11.0 * (0.6 + 0.4 * a), Color(col.r, col.g, col.b, a * 0.95))
		draw_circle(cur, 5.5 * (0.6 + 0.4 * a), Color(1.0, 1.0, 1.0, a))

	# Blackhole Super-Magnet Vortex Ring VFX ("全屏吸星")
	if blackhole_vfx_active:
		var bt := fposmod(t_now * 1.4, 1.0)
		var br := lerpf(135.0, 34.0, bt)
		draw_arc(Vector2.ZERO, br, 0.0, TAU, 32, Color(0.66, 0.38, 1.0, (1.0 - bt) * 0.78), 3.6, false)
		draw_arc(Vector2.ZERO, lerpf(135.0, 34.0, fposmod(bt + 0.5, 1.0)), 0.0, TAU, 32, Color(0.45, 0.84, 1.0, 0.42), 2.4, false)
