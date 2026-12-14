extends Node2D
class_name BoostPickup

signal collected(pickup: BoostPickup)
signal expired(pickup: BoostPickup)

const RAINBOW_COLS := [
	Color(1.0, 0.28, 0.32),
	Color(1.0, 0.62, 0.14),
	Color(1.0, 0.90, 0.20),
	Color(0.32, 0.88, 0.40),
	Color(0.24, 0.84, 1.0),
	Color(0.70, 0.42, 1.0),
]

var collect_radius: float = 34.0
var lifetime: float = 18.0
var age: float = 0.0
var is_collected: bool = false
var lifetime_paused: bool = false

# Optional Skill Prop / Loot mode (map skill props, level-up air-drops & Giant Boss Dog drops!)
var skill_id: String = ""
var skill_title: String = ""
var skill_rarity: String = "common"
var skill_accent: Color = Color(1.0, 0.78, 0.16)
var skill_icon_tex: Texture2D = null
var label_font: Font = null
var collect_grace: float = 0.0
var is_boss_drop: bool = false

var _launch_vel: Vector2 = Vector2.ZERO
var _arc_t: float = 1.0
var _phase: float = 0.0
var _pop_scale: float = 0.0
var _redraw_accum: float = 0.0
var _orb_tex: Texture2D = null
var _name_panel: PanelContainer = null
var _is_web: bool = false

func setup(pos: Vector2, dur: float = 18.0) -> void:
	position = pos
	lifetime = dur
	_phase = randf() * TAU

func setup_map_skill(pos: Vector2, p_skill_id: String, p_title: String, p_accent: Color, p_rarity: String, p_icon: Texture2D, p_font: Font) -> void:
	position = pos
	skill_id = p_skill_id
	skill_title = p_title
	skill_rarity = p_rarity
	skill_accent = p_accent
	skill_icon_tex = p_icon
	label_font = p_font
	_launch_vel = Vector2.ZERO
	_arc_t = 1.0
	collect_grace = 0.0
	is_boss_drop = false
	collect_radius = 40.0
	lifetime = 999.0
	lifetime_paused = true
	_phase = randf() * TAU

func setup_skill_drop(pos: Vector2, p_skill_id: String, p_title: String, p_accent: Color, p_icon: Texture2D, p_font: Font, launch_vel: Vector2, dur: float = 22.0, p_rarity: String = "common", p_is_boss_drop: bool = true) -> void:
	position = pos
	skill_id = p_skill_id
	skill_title = p_title
	skill_rarity = p_rarity
	skill_accent = p_accent
	skill_icon_tex = p_icon
	label_font = p_font
	_launch_vel = launch_vel
	_arc_t = 0.0
	collect_grace = 0.42 if p_is_boss_drop else 0.34
	is_boss_drop = p_is_boss_drop
	collect_radius = 40.0
	lifetime = dur
	lifetime_paused = false
	_phase = randf() * TAU

func _ready() -> void:
	_is_web = OS.has_feature("web")
	z_index = 10 if skill_id != "" else 9
	_orb_tex = load("res://assets/sprites/pickup_boost.png")
	if skill_id != "" and skill_title != "":
		var is_leg := (skill_rarity == "legendary")
		var pnl := PanelContainer.new()
		pnl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.10, 0.08, 0.06, 0.84)
		sb.border_color = Color(skill_accent.r, skill_accent.g, skill_accent.b, 0.95)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 7
		sb.content_margin_right = 7
		sb.content_margin_top = 1
		sb.content_margin_bottom = 1
		pnl.add_theme_stylebox_override("panel", sb)
		var lbl := Label.new()
		lbl.text = skill_title
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if label_font != null:
			lbl.add_theme_font_override("font", label_font)
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72) if is_leg else Color(1.0, 0.98, 0.90))
		lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02))
		lbl.add_theme_constant_override("outline_size", 3)
		pnl.add_child(lbl)
		pnl.position = Vector2(-48.0, 28.0)
		pnl.size = Vector2(96.0, 24.0)
		add_child(pnl)
		_name_panel = pnl

func _process(delta: float) -> void:
	if is_collected:
		return
	var prev_pop := _pop_scale
	_pop_scale = minf(_pop_scale + delta * 4.5, 1.0)
	if collect_grace > 0.0:
		collect_grace = maxf(0.0, collect_grace - delta)
	var moved := (_pop_scale != prev_pop)
	if _launch_vel.length_squared() > 4.0:
		position += _launch_vel * delta
		_launch_vel = _launch_vel.lerp(Vector2.ZERO, minf(delta * 4.8, 1.0))
		moved = true
	if _arc_t < 1.0:
		_arc_t = minf(_arc_t + delta * 2.35, 1.0)
		moved = true
	if not lifetime_paused:
		age += delta
		if age >= lifetime:
			expired.emit(self)
			queue_free()
			return
	_redraw_accum += delta
	var step := 0.13 if _is_web else 0.07
	if moved or _redraw_accum >= step:
		_redraw_accum = 0.0
		if _name_panel != null:
			var hop_y := -sin(_arc_t * PI) * 48.0 if _arc_t < 1.0 else 0.0
			_name_panel.position.y = 28.0 + hop_y
			_name_panel.visible = _pop_scale > 0.35
		queue_redraw()

func try_collect(mower_pos: Vector2, mower_radius: float) -> bool:
	if is_collected or collect_grace > 0.0:
		return false
	if position.distance_to(mower_pos) <= collect_radius + mower_radius:
		is_collected = true
		collected.emit(self)
		queue_free()
		return true
	return false

func _draw() -> void:
	var t := Time.get_ticks_msec() * 0.001 + _phase
	var remain := clampf(1.0 - age / lifetime, 0.0, 1.0)
	var pop := ease(_pop_scale, 0.35)
	if remain < 0.2:
		pop *= (0.55 + 0.45 * sin(t * 18.0))

	if skill_id != "":
		_draw_skill_loot(t, remain, pop)
		return

	var bob := Vector2(0.0, sin(t * 4.4) * 3.8) * pop
	var pulse := 1.0 + 0.07 * sin(t * 6.0)

	# Ground shadow
	draw_circle(Vector2(0.0, 14.0) * pop, 20.0 * pop, Color(0.06, 0.16, 0.04, 0.30))

	if _orb_tex != null:
		var halo_r := (30.0 + 3.5 * sin(t * 5.0)) * pop
		draw_circle(bob, halo_r, Color(1.0, 0.96, 0.72, 0.16))
		var sz := 54.0 * pop * pulse
		draw_texture_rect(_orb_tex, Rect2(bob.x - sz * 0.5, bob.y - sz * 0.5, sz, sz), false, Color.WHITE)
		for i in range(4):
			var ang := t * 3.0 + float(i) * (TAU / 4.0)
			var sp := bob + Vector2(cos(ang), sin(ang)) * 27.0 * pop
			draw_circle(sp, 3.0 * pop, RAINBOW_COLS[(i * 2) % RAINBOW_COLS.size()])
		return

	# Spinning segmented rainbow aura ring!
	var halo_r := (27.0 + 3.5 * sin(t * 5.0)) * pop
	draw_circle(Vector2.ZERO, halo_r, Color(1.0, 0.96, 0.72, 0.18))
	var seg_arc := TAU / float(RAINBOW_COLS.size())
	for i in range(RAINBOW_COLS.size()):
		var a0 := t * 2.2 + float(i) * seg_arc
		var a1 := a0 + seg_arc * 0.85
		draw_arc(Vector2.ZERO, halo_r, a0, a1, 6, Color(RAINBOW_COLS[i].r, RAINBOW_COLS[i].g, RAINBOW_COLS[i].b, 0.88), 3.4, false)

	# Remaining lifetime ring
	draw_arc(
		Vector2.ZERO,
		22.0 * pop,
		-PI * 0.5,
		-PI * 0.5 + TAU * remain,
		20,
		Color(1.0, 0.98, 0.86, 0.92),
		2.6,
		false
	)

	# Glossy cartoon candy orb with thick warm chocolate outline (matches Start Screen!)
	var badge_r := 18.0 * pop * pulse
	draw_circle(bob, badge_r + 2.4, Color(0.32, 0.16, 0.03))
	draw_circle(bob, badge_r, Color(1.0, 0.56, 0.08))
	draw_circle(bob + Vector2(0.0, -1.5 * pop), badge_r * 0.84, Color(1.0, 0.78, 0.16))
	# Cute white jelly shine highlight on top-left
	draw_circle(bob + Vector2(-badge_r * 0.36, -badge_r * 0.38), badge_r * 0.24, Color(1.0, 1.0, 0.94, 0.82))

	# Bold cartoon lightning bolt inside badge
	var s := pop * pulse
	var bolt := PackedVector2Array([
		bob + Vector2(2.2, -11.5) * s,
		bob + Vector2(-7.2, 1.2) * s,
		bob + Vector2(-0.8, 1.2) * s,
		bob + Vector2(-3.2, 11.5) * s,
		bob + Vector2(7.6, -1.8) * s,
		bob + Vector2(1.2, -1.8) * s,
	])
	draw_colored_polygon(bolt, Color(1.0, 1.0, 0.94))

	# Orbiting rainbow mini stars
	for i in range(4):
		var ang := t * 3.0 + float(i) * (TAU / 4.0)
		var sp := Vector2(cos(ang), sin(ang)) * 24.0 * pop
		draw_circle(sp, 2.8 * pop, RAINBOW_COLS[(i * 2) % RAINBOW_COLS.size()])

func _draw_skill_loot(t: float, remain: float, pop: float) -> void:
	var is_leg := (skill_rarity == "legendary")
	var is_epic := (skill_rarity == "epic")
	var aa := not _is_web
	var hop_y := -sin(_arc_t * PI) * 48.0 if _arc_t < 1.0 else 0.0
	var bob := Vector2(0.0, hop_y + sin(t * 5.0) * 4.2) * pop
	var pulse := 1.0 + (0.10 if is_leg else 0.075) * sin(t * (7.5 if is_leg else 6.0))

	# Ground shadow (shrinks while hopping in the air)
	var sh_scale := clampf(1.0 + hop_y * 0.008, 0.52, 1.0)
	draw_circle(Vector2(0.0, 20.0) * pop, (26.0 if is_leg else 24.0) * pop * sh_scale, Color(0.06, 0.14, 0.04, 0.36))

	# Outer glowing rarity aura + rotating energy arcs (extra bright for Epic/Legendary!)
	var halo_r := ((42.0 if is_leg else (38.0 if is_epic else 35.0)) + 4.0 * sin(t * 5.5)) * pop
	draw_circle(bob, halo_r, Color(skill_accent.r, skill_accent.g, skill_accent.b, 0.30 if is_leg else 0.22), true, -1.0, aa)
	draw_circle(bob, halo_r * 0.78, Color(1.0, 0.98, 0.84, 0.24 if is_leg else 0.18), true, -1.0, aa)
	var arc_cnt := 6 if is_leg else 4
	var arc_step := TAU / float(arc_cnt)
	for i in range(arc_cnt):
		var a0 := t * (3.2 if is_leg else 2.5) + float(i) * arc_step
		draw_arc(bob, halo_r, a0, a0 + arc_step * 0.62, 8, Color(skill_accent.r, skill_accent.g, skill_accent.b, 0.94), 4.0 if is_leg else 3.4, aa)

	# Remaining lifetime ring (for timed drops) or solid crisp rim (for map-placed props)
	if not lifetime_paused:
		draw_arc(bob, 28.5 * pop, -PI * 0.5, -PI * 0.5 + TAU * remain, 18, Color(1.0, 0.96, 0.72, 0.92), 3.0, aa)
	else:
		draw_arc(bob, 28.5 * pop, 0.0, TAU, 18, Color(1.0, 0.96, 0.76, 0.68), 2.4, aa)

	# Glossy circular skill medal
	var badge_r := (26.5 if is_leg else 24.5) * pop * pulse
	draw_circle(bob, badge_r + 3.0, Color(0.14, 0.09, 0.04, 0.92), true, -1.0, aa)
	draw_circle(bob, badge_r, skill_accent, true, -1.0, aa)
	draw_circle(bob + Vector2(0.0, -2.0 * pop), badge_r * 0.84, skill_accent.lightened(0.24), true, -1.0, aa)
	draw_circle(bob + Vector2(-badge_r * 0.34, -badge_r * 0.36), badge_r * 0.22, Color(1.0, 1.0, 1.0, 0.65), true, -1.0, aa)

	if skill_icon_tex != null:
		var isz := (38.0 if is_leg else 35.0) * pop * pulse
		draw_texture_rect(skill_icon_tex, Rect2(bob.x - isz * 0.5, bob.y - isz * 0.5, isz, isz), false, Color.WHITE)

	# Orbiting sparkles
	var sp_cnt := 6 if is_leg else 4
	for i in range(sp_cnt):
		var ang := t * 3.4 + float(i) * (TAU / float(sp_cnt))
		var sp := bob + Vector2(cos(ang), sin(ang)) * (36.0 if is_leg else 32.5) * pop
		var sc := Color(1.0, 0.95, 0.45) if i % 2 == 0 else skill_accent.lightened(0.45)
		draw_circle(sp, (3.8 if is_leg else 3.2) * pop, sc, true, -1.0, aa)
