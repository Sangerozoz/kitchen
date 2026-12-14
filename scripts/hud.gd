extends CanvasLayer
class_name GameHUD

signal start_requested()
signal infinite_start_requested()
signal roguelite_choice_picked(upgrade_id: String)
signal roguelite_reroll_requested()
signal roguelite_take_all_requested()
signal extend_time_ad_requested()
signal extend_time_skip_requested()
signal start_ad_requested()
signal double_coins_ad_requested()
signal garage_requested()
signal signin_requested()
signal leaderboard_requested()
signal level_prev_requested()
signal level_next_requested()
signal restart_requested()
signal home_requested()
signal pause_requested()
signal resume_requested()
signal mute_toggled()
signal star_landed(star_idx: int)

var joystick: ThumbJoystick
var garage: GarageOverlay
var social: SocialOverlays

var _cute_font: Font
var _ui_font: Font

var _top_hud: TopHudWidget
var _buff_stack: VBoxContainer
var _fever_pill: BuffPillWidget
var _boost_pill: BuffPillWidget
var _shield_pill: BuffPillWidget
var _whirlwind_pill: BuffPillWidget
var _status_pill: StatusComicPill

var _hint_panel: PanelContainer
var _minimap: MinimapWidget
var _sound_btn: SoundToggleButton
var _pause_btn: PauseToggleButton
var _pause_overlay: Control
var _rogue_overlay: Control
var _rogue_title_lbl: Label
var _rogue_cards_box: HBoxContainer
var _rogue_reroll_btn: Button
var _rogue_take_all_btn: Button
var _extend_overlay: Control
var _extend_desc_lbl: Label
var _extend_ad_btn: Button
var _rogue_icon_cache: Dictionary = {}
var _skill_rack: ActiveSkillRack
var _stampede_warn: StampedeWarningOverlay

var _title_overlay: Control
var _title_logo: TextureRect
var _title_start_btn: GlossyStartButton
var _title_start_art: Texture2D
var _title_garage_btn: SideIconButton
var _title_ad_btn: SideIconButton
var _title_signin_btn: SideIconButton
var _title_rank_btn: SideIconButton
var _title_best_badge: CrownScoreBadge
var _title_coin_pill: PanelContainer
var _title_coin_lbl: Label
var _title_prev_btn: Button
var _title_next_btn: Button
var _title_level_lbl: Label
var _title_fade_tween: Tween

var _safe_containers: Array[Control] = []
var _last_vp_size: Vector2 = Vector2.ZERO
var _last_pause_vis: bool = false
var _excl_dirty: bool = true
var _safe_top: float = 18.0
var _safe_bottom: float = 24.0
var _safe_left: float = 0.0
var _safe_right: float = 0.0

var _gameover_overlay: Control
var _go_card: GameOverCardWidget
var _go_double_coins_btn: RewardAdButton
var _go_garage_btn: GarageEntryButton
var _go_retry_btn: GlossyStartButton
var _go_home_btn: RoundBackButton
var _toast_banner: ToastBanner

var _tex_grass: Texture2D
var _tex_flower: Texture2D
var _tex_crown: Texture2D
var _tex_clock: Texture2D
var _tex_star_gold: Texture2D
var _tex_star_empty: Texture2D
var _tex_harvest_title: Texture2D
var _tex_coin: Texture2D
var _tex_boost_orb: Texture2D
var _tex_skill_shield: Texture2D
var _tex_skill_whirlwind: Texture2D

func _ready() -> void:
	layer = 20
	_load_assets()
	_build_ui()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()
	call_deferred("_apply_safe_area")

func _load_assets() -> void:
	var cf: FontFile = load("res://assets/fonts/cute_font.ttf")
	var uf: FontFile = load("res://assets/fonts/ui_font.ttf")
	if cf != null and uf != null:
		cf.fallbacks = [uf]
	_cute_font = cf if cf != null else uf
	_ui_font = uf if uf != null else cf

	_tex_grass = load("res://assets/ui/icon_grass.png")
	_tex_flower = load("res://assets/ui/icon_flower.png")
	_tex_crown = load("res://assets/ui/icon_crown.png")
	_tex_clock = load("res://assets/ui/icon_clock.png")
	_tex_star_gold = load("res://assets/ui/star_gold.png")
	_tex_star_empty = load("res://assets/ui/star_empty.png")
	_tex_harvest_title = load("res://assets/ui/harvest_title.png")
	_tex_coin = load("res://assets/sprites/icon_coin.png")
	_tex_boost_orb = load("res://assets/sprites/pickup_boost.png")
	_tex_skill_shield = load("res://assets/sprites/skill_shield.png")
	_tex_skill_whirlwind = load("res://assets/sprites/skill_whirlwind.png")

func _make_safe_container(parent: Control) -> Control:
	var box := Control.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	_safe_containers.append(box)
	return box

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Virtual joystick layer (full edge-to-edge touch area, top HUD + mute excluded)
	joystick = ThumbJoystick.new()
	root.add_child(joystick)

	var hud_safe := _make_safe_container(root)

	# --- SLEEK CARTOON TOP HUD BAR (safe below notch / Dynamic Island!) ---
	_top_hud = TopHudWidget.new()
	_top_hud.cute_font = _cute_font
	_top_hud.tex_grass = _tex_grass
	_top_hud.tex_clock = _tex_clock
	_top_hud.tex_star = _tex_star_gold
	_top_hud.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_hud.offset_top = 6.0
	_top_hud.offset_bottom = 78.0
	_top_hud.offset_left = 8.0
	_top_hud.offset_right = -8.0
	hud_safe.add_child(_top_hud)

	# --- COMPACT CARTOON BUFF & FEEDBACK STACK ---
	_buff_stack = VBoxContainer.new()
	_buff_stack.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_buff_stack.offset_top = 86.0
	_buff_stack.offset_bottom = 240.0
	_buff_stack.offset_left = -98.0
	_buff_stack.offset_right = 98.0
	_buff_stack.add_theme_constant_override("separation", 6)
	_buff_stack.alignment = BoxContainer.ALIGNMENT_BEGIN
	_buff_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_safe.add_child(_buff_stack)

	_fever_pill = BuffPillWidget.new()
	_fever_pill.setup_style(BuffPillWidget.Style.FEVER, _cute_font, _tex_flower)
	_fever_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_fever_pill.visible = false
	_buff_stack.add_child(_fever_pill)

	_boost_pill = BuffPillWidget.new()
	_boost_pill.setup_style(BuffPillWidget.Style.RAINBOW_BOOST, _cute_font, _tex_boost_orb)
	_boost_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_boost_pill.visible = false
	_buff_stack.add_child(_boost_pill)

	_shield_pill = BuffPillWidget.new()
	_shield_pill.setup_style(BuffPillWidget.Style.SHIELD, _cute_font, _tex_skill_shield)
	_shield_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_shield_pill.visible = false
	_buff_stack.add_child(_shield_pill)

	_whirlwind_pill = BuffPillWidget.new()
	_whirlwind_pill.setup_style(BuffPillWidget.Style.WHIRLWIND, _cute_font, _tex_skill_whirlwind)
	_whirlwind_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_whirlwind_pill.visible = false
	_buff_stack.add_child(_whirlwind_pill)

	_status_pill = StatusComicPill.new()
	_status_pill.cute_font = _cute_font
	_status_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_status_pill.visible = false
	_buff_stack.add_child(_status_pill)

	# Top-left minimap hidden per design (clean full-screen view!)
	_minimap = MinimapWidget.new()
	_minimap.cute_font = _cute_font
	_minimap.visible = false
	hud_safe.add_child(_minimap)

	# --- LEFT-SIDE ACTIVE ROGUELITE SKILL RACK (Permanent Lv.X + Timed countdowns!) ---
	_skill_rack = ActiveSkillRack.new()
	_skill_rack.cute_font = _cute_font
	_skill_rack.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_skill_rack.offset_left = 10.0
	_skill_rack.offset_top = 92.0
	_skill_rack.offset_right = 166.0
	_skill_rack.offset_bottom = 600.0
	_skill_rack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_rack.visible = false
	hud_safe.add_child(_skill_rack)

	# --- ULTRA-COMPACT TOUCH HINT PILL (well above bottom safe margin) ---
	_hint_panel = _make_pill_panel(Color(0.99, 0.96, 0.85, 0.90), Color(0.38, 0.22, 0.08, 0.92), 10)
	_hint_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint_panel.offset_left = -84.0
	_hint_panel.offset_right = 84.0
	_hint_panel.offset_top = -182.0
	_hint_panel.offset_bottom = -138.0
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_safe.add_child(_hint_panel)

	var hint_lbl := _make_label("拖动割草", 22, Color(0.30, 0.17, 0.05), HORIZONTAL_ALIGNMENT_CENTER, true)
	hint_lbl.add_theme_constant_override("outline_size", 0)
	_hint_panel.add_child(hint_lbl)

	_build_title_overlay(root)
	_build_gameover_overlay(root)

	# Sound & Pause utility column (Pause only visible during active gameplay)
	var sound_safe := _make_safe_container(root)
	_sound_btn = SoundToggleButton.new()
	_sound_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_sound_btn.offset_left = -84.0
	_sound_btn.offset_right = -12.0
	_sound_btn.offset_top = 8.0
	_sound_btn.offset_bottom = 80.0
	_sound_btn.pressed.connect(func() -> void: mute_toggled.emit())
	sound_safe.add_child(_sound_btn)

	_pause_btn = PauseToggleButton.new()
	_pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_btn.offset_left = -84.0
	_pause_btn.offset_right = -12.0
	_pause_btn.offset_top = 168.0
	_pause_btn.offset_bottom = 240.0
	_pause_btn.visible = false
	_pause_btn.pressed.connect(func() -> void: pause_requested.emit())
	sound_safe.add_child(_pause_btn)

	_stampede_warn = StampedeWarningOverlay.new()
	_stampede_warn.cute_font = _cute_font
	_stampede_warn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stampede_warn.visible = false
	root.add_child(_stampede_warn)

	_build_pause_overlay(root)
	_build_roguelite_overlay(root)

	# Fullscreen Garage modal sits cleanly above sound button
	garage = GarageOverlay.new()
	garage.cute_font = _cute_font
	root.add_child(garage)

	# 7-Day Sign-In & Leaderboard Overlays
	social = SocialOverlays.new()
	social.cute_font = _cute_font
	root.add_child(social)

	# Topmost toast banner stays visible even over Garage modal!
	var toast_safe := _make_safe_container(root)
	_toast_banner = ToastBanner.new()
	_toast_banner.cute_font = _cute_font
	_toast_banner.anchor_left = 0.08
	_toast_banner.anchor_right = 0.92
	_toast_banner.anchor_top = 0.64
	_toast_banner.anchor_bottom = 0.64
	_toast_banner.offset_top = -24.0
	_toast_banner.offset_bottom = 24.0
	_toast_banner.visible = false
	toast_safe.add_child(_toast_banner)

	set_playing_ui_visible(false)

func _compute_safe_insets() -> Dictionary:
	var vp := get_viewport()
	if vp == null:
		return {"top": 18.0, "bottom": 24.0, "left": 0.0, "right": 0.0}
	var vp_size := vp.get_visible_rect().size
	if vp_size.x <= 1.0 or vp_size.y <= 1.0:
		return {"top": 18.0, "bottom": 24.0, "left": 0.0, "right": 0.0}

	var aspect := vp_size.y / vp_size.x
	var is_tall_phone := aspect >= 1.85
	var is_touch_mobile := false

	var rep_top := 0.0
	var rep_bottom := 0.0
	var rep_left := 0.0
	var rep_right := 0.0

	if OS.has_feature("web"):
		var raw = JavaScriptBridge.eval("window.__getSafeAreaInsets ? window.__getSafeAreaInsets() : ''")
		if raw is String and raw != "":
			var parts := (raw as String).split(",")
			if parts.size() >= 7:
				var css_t := parts[0].to_float()
				var css_b := parts[1].to_float()
				var css_l := parts[2].to_float()
				var css_r := parts[3].to_float()
				var inner_w := parts[4].to_float()
				var inner_h := parts[5].to_float()
				is_touch_mobile = parts[6].to_int() == 1
				if inner_h > 1.0 and inner_w > 1.0:
					var sy := vp_size.y / inner_h
					var sx := vp_size.x / inner_w
					rep_top = css_t * sy
					rep_bottom = css_b * sy
					rep_left = css_l * sx
					rep_right = css_r * sx
	elif OS.has_feature("ios") or OS.has_feature("android"):
		is_touch_mobile = true
		var win_size := Vector2(DisplayServer.window_get_size())
		var safe_rect := DisplayServer.get_display_safe_area()
		if win_size.x > 1.0 and win_size.y > 1.0 and safe_rect.size.x > 0 and safe_rect.size.y > 0:
			var sx := vp_size.x / win_size.x
			var sy := vp_size.y / win_size.y
			rep_top = maxf(0.0, float(safe_rect.position.y) * sy)
			rep_bottom = maxf(0.0, (win_size.y - float(safe_rect.end.y)) * sy)
			rep_left = maxf(0.0, float(safe_rect.position.x) * sx)
			rep_right = maxf(0.0, (win_size.x - float(safe_rect.end.x)) * sx)

	# Reserve clearance below BOTH notch/Dynamic Island AND TapTap mini-app top-right capsule (··· | ◯)
	var min_top := 128.0 if is_tall_phone else (104.0 if is_touch_mobile else 16.0)
	var min_bottom := 48.0 if is_tall_phone else (34.0 if is_touch_mobile else 22.0)
	var capsule_pad := 62.0 if (is_tall_phone or is_touch_mobile) else 8.0
	var final_top := maxf(rep_top + (capsule_pad if rep_top > 0.0 else 0.0), min_top)
	var final_bottom := maxf(rep_bottom + (8.0 if rep_bottom > 0.0 else 0.0), min_bottom)

	return {
		"top": clampf(final_top, 16.0, vp_size.y * 0.19),
		"bottom": clampf(final_bottom, 20.0, vp_size.y * 0.12),
		"left": clampf(rep_left, 0.0, vp_size.x * 0.08),
		"right": clampf(rep_right, 0.0, vp_size.x * 0.08),
	}

func _apply_safe_area() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	_last_vp_size = vp.get_visible_rect().size
	var insets := _compute_safe_insets()
	_safe_top = float(insets["top"])
	_safe_bottom = float(insets["bottom"])
	_safe_left = float(insets["left"])
	_safe_right = float(insets["right"])

	for box in _safe_containers:
		if is_instance_valid(box):
			box.offset_top = _safe_top
			box.offset_bottom = -_safe_bottom
			box.offset_left = _safe_left
			box.offset_right = -_safe_right

	if joystick != null:
		joystick.top_exclude_y = _safe_top + 78.0
		joystick.bottom_safe_margin = _safe_bottom
	if garage != null:
		garage.set_safe_insets(_safe_top, _safe_bottom, _safe_left, _safe_right)

func _update_sound_btn_pos(in_gameplay: bool) -> void:
	if _sound_btn == null:
		return
	if in_gameplay:
		# Crisp 72x72 button cleanly below score pill
		_sound_btn.offset_top = 86.0
		_sound_btn.offset_bottom = 158.0
	else:
		# Clean top-right corner of safe area (below mini-app capsule) on Title & GameOver screens
		_sound_btn.offset_top = 8.0
		_sound_btn.offset_bottom = 80.0

func _process(_delta: float) -> void:
	var vp := get_viewport()
	if vp != null:
		var cur_sz := vp.get_visible_rect().size
		if cur_sz != _last_vp_size:
			_apply_safe_area()
			_excl_dirty = true
	var p_vis := _pause_btn != null and _pause_btn.visible
	if p_vis != _last_pause_vis:
		_last_pause_vis = p_vis
		_excl_dirty = true
	if _excl_dirty and _sound_btn != null and joystick != null:
		_excl_dirty = false
		var excl := _sound_btn.get_global_rect()
		if p_vis:
			excl = excl.merge(_pause_btn.get_global_rect())
		joystick.excluded_rect = excl.grow(10.0)

func set_muted_visual(muted: bool) -> void:
	if _sound_btn != null:
		_sound_btn.is_muted = muted
		_sound_btn.queue_redraw()

func _build_title_overlay(root: Control) -> void:
	# Transparent Live-Map Home Lobby (shows the real breathing lawn map behind floating HUD!)
	_title_overlay = Control.new()
	_title_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_title_overlay)

	# Subtle top/bottom vignette + swipe left/right on middle map window to switch levels!
	var map_frame := HomeMapSwipeOverlay.new()
	map_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_frame.swiped.connect(func(dir: int) -> void:
		if dir > 0:
			level_next_requested.emit()
		else:
			level_prev_requested.emit()
	)
	_title_overlay.add_child(map_frame)

	var title_safe := _make_safe_container(_title_overlay)

	# Top-left Coin Wallet Pill (crisp & generous for mobile readability!)
	_title_coin_pill = _make_pill_panel(Color(1.0, 0.92, 0.44, 0.96), Color(0.42, 0.22, 0.04, 0.95), 10)
	_title_coin_pill.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_title_coin_pill.offset_left = 12.0
	_title_coin_pill.offset_right = 186.0
	_title_coin_pill.offset_top = 10.0
	_title_coin_pill.offset_bottom = 66.0
	title_safe.add_child(_title_coin_pill)
	var coin_row := HBoxContainer.new()
	coin_row.alignment = BoxContainer.ALIGNMENT_CENTER
	coin_row.add_theme_constant_override("separation", 8)
	_title_coin_pill.add_child(coin_row)
	if _tex_coin != null:
		var coin_ic := TextureRect.new()
		coin_ic.texture = _tex_coin
		coin_ic.custom_minimum_size = Vector2(36.0, 36.0)
		coin_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin_row.add_child(coin_ic)
	_title_coin_lbl = _make_label("0", 26, Color(0.30, 0.14, 0.02), HORIZONTAL_ALIGNMENT_CENTER, true)
	_title_coin_lbl.add_theme_constant_override("outline_size", 0)
	coin_row.add_child(_title_coin_lbl)

	# Compact Crown High-Score Badge tucked cleanly in top center when best_score > 0
	_title_best_badge = CrownScoreBadge.new()
	_title_best_badge.cute_font = _cute_font
	_title_best_badge.tex_crown = _tex_crown
	_title_best_badge.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title_best_badge.offset_left = -64.0
	_title_best_badge.offset_right = 64.0
	_title_best_badge.offset_top = 12.0
	_title_best_badge.offset_bottom = 54.0
	_title_best_badge.visible = false
	title_safe.add_child(_title_best_badge)

	# Crisp Title Logo neatly tucked in upper area so the LIVE MAP shines in the center!
	_title_logo = TextureRect.new()
	_title_logo.anchor_left = 0.13
	_title_logo.anchor_right = 0.87
	_title_logo.anchor_top = 0.072
	_title_logo.anchor_bottom = 0.245
	_title_logo.offset_left = 0.0
	_title_logo.offset_right = 0.0
	_title_logo.offset_top = 0.0
	_title_logo.offset_bottom = 0.0
	_title_logo.texture = load("res://assets/ui/title_logo.png")
	_title_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title_logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_title_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_safe.add_child(_title_logo)

	# Single-map clean home screen: hide legacy multi-map arrows & "阳光大草原" banner
	_title_prev_btn = _make_level_arrow_btn("<")
	_title_prev_btn.visible = false
	title_safe.add_child(_title_prev_btn)

	_title_next_btn = _make_level_arrow_btn(">")
	_title_next_btn.visible = false
	title_safe.add_child(_title_next_btn)

	# Right-Side Compact Vertical Column: [签到] -> [排行] -> [开局冲刺]
	var right_col := VBoxContainer.new()
	right_col.anchor_left = 0.972
	right_col.anchor_right = 0.972
	right_col.anchor_top = 0.238
	right_col.anchor_bottom = 0.238
	right_col.offset_left = -96.0
	right_col.offset_right = 0.0
	right_col.offset_top = 0.0
	right_col.offset_bottom = 360.0
	right_col.add_theme_constant_override("separation", 12)
	title_safe.add_child(right_col)

	_title_signin_btn = SideIconButton.new()
	_title_signin_btn.label_text = "签到"
	_title_signin_btn.cute_font = _cute_font
	_title_signin_btn.icon_tex = _tex_coin
	_title_signin_btn.bg_col = Color(0.96, 0.36, 0.56)
	_title_signin_btn.lip_col = Color(0.64, 0.14, 0.32)
	_title_signin_btn.custom_minimum_size = Vector2(96.0, 112.0)
	_title_signin_btn.pressed.connect(func() -> void: signin_requested.emit())
	right_col.add_child(_title_signin_btn)

	_title_rank_btn = SideIconButton.new()
	_title_rank_btn.label_text = "排行"
	_title_rank_btn.cute_font = _cute_font
	_title_rank_btn.icon_tex = _tex_crown
	_title_rank_btn.bg_col = Color(0.98, 0.68, 0.14)
	_title_rank_btn.lip_col = Color(0.68, 0.36, 0.04)
	_title_rank_btn.custom_minimum_size = Vector2(96.0, 112.0)
	_title_rank_btn.pressed.connect(func() -> void: leaderboard_requested.emit())
	right_col.add_child(_title_rank_btn)

	_title_ad_btn = SideIconButton.new()
	_title_ad_btn.label_text = "开局冲刺"
	_title_ad_btn.cute_font = _cute_font
	_title_ad_btn.icon_tex = _tex_boost_orb
	_title_ad_btn.bg_col = Color(0.18, 0.76, 0.34)
	_title_ad_btn.lip_col = Color(0.07, 0.46, 0.16)
	_title_ad_btn.show_play_badge = true
	_title_ad_btn.custom_minimum_size = Vector2(96.0, 112.0)
	_title_ad_btn.pressed.connect(func() -> void: start_ad_requested.emit())
	right_col.add_child(_title_ad_btn)

	# Left-Side Hero Garage Button (pixel-perfect horizontal alignment with "开局冲刺" at bottom of right_col!)
	_title_garage_btn = SideIconButton.new()
	_title_garage_btn.label_text = "车库"
	_title_garage_btn.cute_font = _cute_font
	_title_garage_btn.icon_tex = load("res://assets/sprites/showcase_classic.png")
	_title_garage_btn.bg_col = Color(0.20, 0.62, 0.96)
	_title_garage_btn.lip_col = Color(0.08, 0.36, 0.68)
	_title_garage_btn.anchor_left = 0.028
	_title_garage_btn.anchor_right = 0.028
	_title_garage_btn.anchor_top = 0.238
	_title_garage_btn.anchor_bottom = 0.238
	_title_garage_btn.offset_left = 0.0
	_title_garage_btn.offset_right = 96.0
	_title_garage_btn.offset_top = 248.0
	_title_garage_btn.offset_bottom = 360.0
	_title_garage_btn.pressed.connect(func() -> void: garage_requested.emit())
	title_safe.add_child(_title_garage_btn)

	# Sole Primary Glossy Start Button ("开始割草" -> 90s True-Infinite Roguelite!)
	_title_start_art = load("res://assets/ui/start_btn_text.png")
	_title_start_btn = GlossyStartButton.new()
	_title_start_btn.text = "开始割草"
	_title_start_btn.art_texture = _title_start_art
	_title_start_btn.cute_font = _cute_font
	_title_start_btn.anchor_left = 0.11
	_title_start_btn.anchor_right = 0.89
	_title_start_btn.anchor_top = 0.785
	_title_start_btn.anchor_bottom = 0.890
	_title_start_btn.offset_left = 0.0
	_title_start_btn.offset_right = 0.0
	_title_start_btn.offset_top = 0.0
	_title_start_btn.offset_bottom = 0.0
	_title_start_btn.pressed.connect(func() -> void: start_requested.emit())
	title_safe.add_child(_title_start_btn)

func _make_level_arrow_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if _cute_font != null:
		b.add_theme_font_override("font", _cute_font)
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", Color(0.24, 0.44, 0.10))
	b.add_theme_color_override("font_hover_color", Color(0.20, 0.38, 0.08))
	b.add_theme_color_override("font_pressed_color", Color(0.18, 0.34, 0.06))
	b.add_theme_color_override("font_disabled_color", Color(0.65, 0.64, 0.56))
	var n := StyleBoxFlat.new()
	n.bg_color = Color(1.0, 0.97, 0.86, 0.94)
	n.border_color = Color(0.28, 0.54, 0.14)
	n.border_width_left = 3
	n.border_width_right = 3
	n.border_width_top = 3
	n.border_width_bottom = 5
	n.set_corner_radius_all(24)
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = Color(1.0, 0.99, 0.92, 0.98)
	var p := n.duplicate() as StyleBoxFlat
	p.border_width_bottom = 3
	var d := n.duplicate() as StyleBoxFlat
	d.bg_color = Color(0.90, 0.90, 0.84, 0.55)
	d.border_color = Color(0.62, 0.64, 0.54, 0.55)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", d)
	return b

func set_title_level_info(_level_title: String, is_unlocked: bool, _can_prev: bool, _can_next: bool) -> void:
	if _title_prev_btn != null:
		_title_prev_btn.visible = false
	if _title_next_btn != null:
		_title_next_btn.visible = false
	if _title_start_btn != null:
		if is_unlocked:
			_title_start_btn.art_texture = _title_start_art
			_title_start_btn.text = "开始割草"
			_title_start_btn.modulate = Color.WHITE
		else:
			_title_start_btn.art_texture = null
			_title_start_btn.text = "暂未解锁"
			_title_start_btn.modulate = Color(0.78, 0.78, 0.78, 0.92)
		_title_start_btn.queue_redraw()

func _build_gameover_overlay(root: Control) -> void:
	_gameover_overlay = ColorRect.new()
	_gameover_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gameover_overlay.color = Color(0.08, 0.20, 0.06, 0.56)
	_gameover_overlay.visible = false
	root.add_child(_gameover_overlay)

	var go_safe := _make_safe_container(_gameover_overlay)

	# Clean, Airy Cartoon Settlement Card inside safe area!
	_go_card = GameOverCardWidget.new()
	_go_card.cute_font = _cute_font
	_go_card.harvest_title_tex = _tex_harvest_title
	_go_card.star_gold_tex = _tex_star_gold
	_go_card.star_empty_tex = _tex_star_empty
	_go_card.tex_grass = _tex_grass
	_go_card.tex_flower = _tex_flower
	_go_card.tex_crown = _tex_crown
	_go_card.tex_coin = _tex_coin
	_go_card.star_landed.connect(func(idx: int) -> void: star_landed.emit(idx))
	_go_card.anchor_left = 0.08
	_go_card.anchor_right = 0.92
	_go_card.anchor_top = 0.075
	_go_card.anchor_bottom = 0.685
	_go_card.offset_left = 0.0
	_go_card.offset_right = 0.0
	_go_card.offset_top = 0.0
	_go_card.offset_bottom = 0.0
	go_safe.add_child(_go_card)

	# Sole High-Intent Settlement Rewarded Video Button: Double Round Coins (2x)!
	_go_double_coins_btn = RewardAdButton.new()
	_go_double_coins_btn.text = "看视频 · 金币×2"
	_go_double_coins_btn.cute_font = _cute_font
	_go_double_coins_btn.font_size_override = 24
	_go_double_coins_btn.anchor_left = 0.10
	_go_double_coins_btn.anchor_right = 0.90
	_go_double_coins_btn.anchor_top = 0.716
	_go_double_coins_btn.anchor_bottom = 0.806
	_go_double_coins_btn.offset_left = 0.0
	_go_double_coins_btn.offset_right = 0.0
	_go_double_coins_btn.offset_top = 0.0
	_go_double_coins_btn.offset_bottom = 0.0
	_go_double_coins_btn.pressed.connect(func() -> void: double_coins_ad_requested.emit())
	go_safe.add_child(_go_double_coins_btn)

	# Clean Floating Action Row: Back | Garage Upgrade | Retry
	_go_home_btn = RoundBackButton.new()
	_go_home_btn.anchor_left = 0.08
	_go_home_btn.anchor_right = 0.22
	_go_home_btn.anchor_top = 0.834
	_go_home_btn.anchor_bottom = 0.926
	_go_home_btn.offset_left = 0.0
	_go_home_btn.offset_right = 0.0
	_go_home_btn.offset_top = 0.0
	_go_home_btn.offset_bottom = 0.0
	_go_home_btn.pressed.connect(func() -> void: home_requested.emit())
	go_safe.add_child(_go_home_btn)

	_go_garage_btn = GarageEntryButton.new()
	_go_garage_btn.text = "车库"
	_go_garage_btn.cute_font = _cute_font
	_go_garage_btn.font_size_override = 22
	_go_garage_btn.anchor_left = 0.25
	_go_garage_btn.anchor_right = 0.49
	_go_garage_btn.anchor_top = 0.834
	_go_garage_btn.anchor_bottom = 0.926
	_go_garage_btn.offset_left = 0.0
	_go_garage_btn.offset_right = 0.0
	_go_garage_btn.offset_top = 0.0
	_go_garage_btn.offset_bottom = 0.0
	_go_garage_btn.pressed.connect(func() -> void: garage_requested.emit())
	go_safe.add_child(_go_garage_btn)

	_go_retry_btn = GlossyStartButton.new()
	_go_retry_btn.text = "再来一局"
	_go_retry_btn.cute_font = _cute_font
	_go_retry_btn.font_size_override = 30
	_go_retry_btn.anchor_left = 0.52
	_go_retry_btn.anchor_right = 0.92
	_go_retry_btn.anchor_top = 0.832
	_go_retry_btn.anchor_bottom = 0.928
	_go_retry_btn.offset_left = 0.0
	_go_retry_btn.offset_right = 0.0
	_go_retry_btn.offset_top = 0.0
	_go_retry_btn.offset_bottom = 0.0
	_go_retry_btn.pressed.connect(func() -> void: restart_requested.emit())
	go_safe.add_child(_go_retry_btn)

func _build_pause_overlay(root: Control) -> void:
	_pause_overlay = ColorRect.new()
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.color = Color(0.05, 0.14, 0.04, 0.68)
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_overlay.visible = false
	root.add_child(_pause_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(400.0, 0.0)
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(1.0, 0.97, 0.88)
	csb.border_color = Color(0.24, 0.56, 0.14)
	csb.set_border_width_all(6)
	csb.set_corner_radius_all(30)
	csb.shadow_color = Color(0.04, 0.12, 0.02, 0.38)
	csb.shadow_size = 14
	csb.content_margin_left = 26
	csb.content_margin_right = 26
	csb.content_margin_top = 26
	csb.content_margin_bottom = 26
	card.add_theme_stylebox_override("panel", csb)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	card.add_child(vb)

	var title := _make_label("游戏暂停", 34, Color(0.28, 0.14, 0.03), HORIZONTAL_ALIGNMENT_CENTER, true)
	title.add_theme_constant_override("outline_size", 0)
	vb.add_child(title)

	var resume_btn := _make_pause_btn("继续割草", Color(0.20, 0.76, 0.30), Color(0.08, 0.46, 0.16), Color.WHITE)
	resume_btn.pressed.connect(func() -> void: resume_requested.emit())
	vb.add_child(resume_btn)

	var restart_btn := _make_pause_btn("重新开始", Color(1.0, 0.74, 0.14), Color(0.76, 0.40, 0.02), Color(0.28, 0.14, 0.02))
	restart_btn.pressed.connect(func() -> void: restart_requested.emit())
	vb.add_child(restart_btn)

	var exit_btn := _make_pause_btn("退出到首页", Color(0.95, 0.40, 0.30), Color(0.62, 0.14, 0.10), Color.WHITE)
	exit_btn.pressed.connect(func() -> void: home_requested.emit())
	vb.add_child(exit_btn)

func _make_pause_btn(txt: String, bg: Color, border: Color, font_col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(0.0, 68.0)
	if _cute_font != null:
		b.add_theme_font_override("font", _cute_font)
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", font_col)
	b.add_theme_color_override("font_hover_color", font_col)
	b.add_theme_color_override("font_pressed_color", font_col)
	var n := StyleBoxFlat.new()
	n.bg_color = bg
	n.border_color = border
	n.border_width_left = 3
	n.border_width_right = 3
	n.border_width_top = 3
	n.border_width_bottom = 6
	n.set_corner_radius_all(26)
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = bg.lightened(0.08)
	var p := n.duplicate() as StyleBoxFlat
	p.bg_color = bg.darkened(0.08)
	p.border_width_bottom = 3
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	return b

func get_skill_icon(icon_key: String) -> Texture2D:
	return _rogue_icon_cache.get(icon_key, null) as Texture2D

func get_cute_font() -> Font:
	return _cute_font

func _build_roguelite_overlay(root: Control) -> void:
	_rogue_icon_cache = {
		"blade": load("res://assets/sprites/icon_blade.png"),
		"orbit": load("res://assets/sprites/skill_whirlwind.png"),
		"speed": load("res://assets/sprites/icon_speed.png"),
		"armor": load("res://assets/sprites/icon_power.png"),
		"exp": load("res://assets/ui/icon_grass.png"),
		"coin": load("res://assets/sprites/icon_coin.png"),
		"magnet": load("res://assets/sprites/skill_speed.png"),
		"rainbow_rate": load("res://assets/sprites/pickup_boost.png"),
		"flower_rate": load("res://assets/ui/icon_flower.png"),
		"overdrive": load("res://assets/sprites/icon_speed.png"),
		"giant_storm": load("res://assets/sprites/skill_whirlwind.png"),
		"invincible": load("res://assets/sprites/skill_shield.png"),
		"blackhole": load("res://assets/sprites/skill_speed.png"),
		"golden_fever": load("res://assets/sprites/pickup_boost.png"),
		"flower_rain": load("res://assets/ui/icon_flower.png"),
		"meadow": load("res://assets/ui/icon_flower.png"),
		"whirlwind": load("res://assets/sprites/skill_whirlwind.png"),
		"shield": load("res://assets/sprites/skill_shield.png"),
		"smash": load("res://assets/sprites/skill_smash.png"),
		"super_fever": load("res://assets/sprites/pickup_boost.png"),
		"power": load("res://assets/sprites/icon_power.png"),
	}
	if _skill_rack != null:
		_skill_rack.icon_cache = _rogue_icon_cache

	_rogue_overlay = ColorRect.new()
	_rogue_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rogue_overlay.color = Color(0.05, 0.08, 0.12, 0.78)
	_rogue_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_rogue_overlay.visible = false
	root.add_child(_rogue_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rogue_overlay.add_child(center)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 22)
	center.add_child(vb)

	# Bold golden outlined header floating cleanly above the 3 horizontal cards!
	_rogue_title_lbl = _make_label("升级奖励", 44, Color(1.0, 0.92, 0.42), HORIZONTAL_ALIGNMENT_CENTER, true)
	_rogue_title_lbl.add_theme_color_override("font_outline_color", Color(0.28, 0.12, 0.02))
	_rogue_title_lbl.add_theme_constant_override("outline_size", 10)
	_rogue_title_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	_rogue_title_lbl.add_theme_constant_override("shadow_offset_y", 4)
	vb.add_child(_rogue_title_lbl)

	# Horizontal row of 3 tall, spacious mobile-legible collectible cards!
	_rogue_cards_box = HBoxContainer.new()
	_rogue_cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_rogue_cards_box.add_theme_constant_override("separation", 10)
	vb.add_child(_rogue_cards_box)

	var reroll_row := HBoxContainer.new()
	reroll_row.alignment = BoxContainer.ALIGNMENT_CENTER
	reroll_row.add_theme_constant_override("separation", 16)
	vb.add_child(reroll_row)

	_rogue_reroll_btn = _make_pause_btn("免费刷新 (1)", Color(0.18, 0.72, 0.32), Color(0.10, 0.46, 0.18), Color.WHITE)
	_rogue_reroll_btn.custom_minimum_size = Vector2(246.0, 68.0)
	_rogue_reroll_btn.add_theme_font_size_override("font_size", 23)
	_rogue_reroll_btn.pressed.connect(func() -> void: roguelite_reroll_requested.emit())
	reroll_row.add_child(_rogue_reroll_btn)

	_rogue_take_all_btn = _make_pause_btn("看视频·全都要!", Color(0.96, 0.68, 0.08), Color(0.66, 0.36, 0.02), Color(0.28, 0.12, 0.02))
	_rogue_take_all_btn.custom_minimum_size = Vector2(246.0, 68.0)
	_rogue_take_all_btn.add_theme_font_size_override("font_size", 23)
	_rogue_take_all_btn.pressed.connect(func() -> void: roguelite_take_all_requested.emit())
	reroll_row.add_child(_rogue_take_all_btn)

	# --- 90s END-OF-RUN "+30s KEEP ALL MAX SKILLS" REWARDED VIDEO PROMPT ---
	_extend_overlay = ColorRect.new()
	_extend_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_extend_overlay.color = Color(0.05, 0.08, 0.14, 0.78)
	_extend_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_extend_overlay.visible = false
	root.add_child(_extend_overlay)

	var ext_center := CenterContainer.new()
	ext_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_extend_overlay.add_child(ext_center)

	var ext_panel := PanelContainer.new()
	ext_panel.custom_minimum_size = Vector2(440.0, 0.0)
	var ep_sb := StyleBoxFlat.new()
	ep_sb.bg_color = Color(1.0, 0.98, 0.90)
	ep_sb.border_color = Color(0.96, 0.68, 0.08)
	ep_sb.set_border_width_all(6)
	ep_sb.set_corner_radius_all(30)
	ep_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	ep_sb.shadow_size = 18
	ep_sb.content_margin_left = 26
	ep_sb.content_margin_right = 26
	ep_sb.content_margin_top = 28
	ep_sb.content_margin_bottom = 24
	ext_panel.add_theme_stylebox_override("panel", ep_sb)
	ext_center.add_child(ext_panel)

	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 16)
	ext_panel.add_child(ev)

	var ext_title := _make_label("神装刚成型!", 36, Color(0.88, 0.44, 0.02), HORIZONTAL_ALIGNMENT_CENTER, true)
	ext_title.add_theme_constant_override("outline_size", 0)
	ev.add_child(ext_title)

	_extend_desc_lbl = _make_label("保留全部技能再爽割 30 秒!", 22, Color(0.32, 0.20, 0.08), HORIZONTAL_ALIGNMENT_CENTER, true)
	_extend_desc_lbl.add_theme_constant_override("outline_size", 0)
	_extend_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ev.add_child(_extend_desc_lbl)

	_extend_ad_btn = _make_pause_btn("看视频 · 续时 +30秒", Color(0.18, 0.76, 0.34), Color(0.08, 0.46, 0.16), Color.WHITE)
	_extend_ad_btn.custom_minimum_size = Vector2(0.0, 68.0)
	_extend_ad_btn.add_theme_font_size_override("font_size", 25)
	_extend_ad_btn.pressed.connect(func() -> void: extend_time_ad_requested.emit())
	ev.add_child(_extend_ad_btn)

	var skip_btn := _make_pause_btn("直接结算", Color(0.92, 0.88, 0.78), Color(0.68, 0.60, 0.48), Color(0.38, 0.28, 0.16))
	skip_btn.custom_minimum_size = Vector2(0.0, 56.0)
	skip_btn.add_theme_font_size_override("font_size", 21)
	skip_btn.pressed.connect(func() -> void: extend_time_skip_requested.emit())
	ev.add_child(skip_btn)

func show_extend_time_prompt(cur_score: int, run_lv: int) -> void:
	if _extend_overlay == null:
		return
	_extend_desc_lbl.text = "当前 %d 分 · Lv.%d\n保留全部满级技能 + 送5秒彩虹冲刺\n再爽割 30 秒冲击新纪录!" % [cur_score, run_lv]
	if _extend_ad_btn != null:
		_extend_ad_btn.disabled = false
		_extend_ad_btn.text = "看视频 · 续时 +30秒"
	_extend_overlay.visible = true
	if joystick != null:
		joystick.enabled = false

func hide_extend_time_prompt() -> void:
	if _extend_overlay != null:
		_extend_overlay.visible = false

func style_take_all_btn(take_all_left: int) -> void:
	if _rogue_take_all_btn == null:
		return
	_rogue_take_all_btn.visible = take_all_left > 0
	_rogue_take_all_btn.disabled = false
	_rogue_take_all_btn.text = "看视频·全都要!"

func style_reroll_btn(free_left: int, ad_left: int) -> void:
	if _rogue_reroll_btn == null:
		return
	var bg := Color(0.18, 0.72, 0.32)
	var border := Color(0.10, 0.46, 0.18)
	if free_left > 0:
		_rogue_reroll_btn.disabled = false
		_rogue_reroll_btn.text = "免费刷新 (%d)" % free_left
	elif ad_left > 0:
		_rogue_reroll_btn.disabled = false
		_rogue_reroll_btn.text = "看视频刷新 (%d)" % ad_left
		bg = Color(0.95, 0.56, 0.12)
		border = Color(0.62, 0.30, 0.04)
	else:
		_rogue_reroll_btn.disabled = true
		_rogue_reroll_btn.text = "本局刷新已用完"
		bg = Color(0.62, 0.62, 0.64)
		border = Color(0.42, 0.42, 0.44)
	var n := StyleBoxFlat.new()
	n.bg_color = bg
	n.border_color = border
	n.border_width_left = 3
	n.border_width_right = 3
	n.border_width_top = 3
	n.border_width_bottom = 5
	n.set_corner_radius_all(22)
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = bg.lightened(0.08)
	var p := n.duplicate() as StyleBoxFlat
	p.bg_color = bg.darkened(0.08)
	p.border_width_bottom = 3
	_rogue_reroll_btn.add_theme_stylebox_override("normal", n)
	_rogue_reroll_btn.add_theme_stylebox_override("hover", h)
	_rogue_reroll_btn.add_theme_stylebox_override("pressed", p)
	_rogue_reroll_btn.add_theme_stylebox_override("disabled", n)

func show_roguelite_choices(_run_lv: int, choices: Array[Dictionary], free_rerolls: int = 1, ad_rerolls: int = 3, take_all_left: int = 1) -> void:
	if _rogue_overlay == null:
		return
	_rogue_title_lbl.text = "升级奖励"
	style_reroll_btn(free_rerolls, ad_rerolls)
	style_take_all_btn(take_all_left)
	for ch in _rogue_cards_box.get_children():
		ch.queue_free()

	for item in choices:
		var uid: String = String(item.get("id", "blade"))
		var title_s: String = String(item.get("title", "强化"))
		var desc_s: String = String(item.get("desc", ""))
		var ic_key: String = String(item.get("icon", "blade"))
		var tag_s: String = String(item.get("tag", "永久技能"))
		var is_timed: bool = bool(item.get("is_timed", false))
		var is_new: bool = bool(item.get("is_new", true))
		var next_lv: int = int(item.get("next_lv", 1))
		var rarity: String = String(item.get("rarity", "common"))
		var accent: Color = item.get("accent", Color(0.24, 0.72, 0.32))

		# 4-tier Rarity visual palette (普通 / 稀有 / 史诗 / ★传说)
		var rar_text := "普通"
		var rar_col := Color(0.22, 0.68, 0.36)
		var card_bg := Color(0.97, 0.94, 0.85)
		var border_col := rar_col
		var sh_col := Color(0.0, 0.0, 0.0, 0.38)
		var sh_sz := 10
		match rarity:
			"rare":
				rar_text = "稀有"
				rar_col = Color(0.16, 0.56, 0.98)
				card_bg = Color(0.91, 0.96, 1.0)
				border_col = rar_col
				sh_col = Color(0.10, 0.42, 0.92, 0.35)
			"epic":
				rar_text = "史诗"
				rar_col = Color(0.64, 0.28, 0.98)
				card_bg = Color(0.95, 0.91, 1.0)
				border_col = rar_col
				sh_col = Color(0.54, 0.20, 0.95, 0.45)
				sh_sz = 13
			"legendary":
				rar_text = "★传说"
				rar_col = Color(0.95, 0.64, 0.04)
				card_bg = Color(1.0, 0.96, 0.80)
				border_col = Color(0.98, 0.74, 0.08)
				sh_col = Color(1.0, 0.78, 0.14, 0.62)
				sh_sz = 16

		var card_btn := Button.new()
		card_btn.focus_mode = Control.FOCUS_NONE
		card_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card_btn.custom_minimum_size = Vector2(166.0, 356.0)
		var csb := StyleBoxFlat.new()
		csb.bg_color = card_bg
		csb.border_color = border_col
		csb.border_width_left = 4 if rarity == "legendary" else 3
		csb.border_width_right = 4 if rarity == "legendary" else 3
		csb.border_width_top = 4 if rarity == "legendary" else 3
		csb.border_width_bottom = 8 if rarity == "legendary" else 6
		csb.set_corner_radius_all(22)
		csb.shadow_color = sh_col
		csb.shadow_size = sh_sz
		var ch_sb := csb.duplicate() as StyleBoxFlat
		ch_sb.bg_color = card_bg.lightened(0.05)
		var cp_sb := csb.duplicate() as StyleBoxFlat
		cp_sb.border_width_bottom = 3
		card_btn.add_theme_stylebox_override("normal", csb)
		card_btn.add_theme_stylebox_override("hover", ch_sb)
		card_btn.add_theme_stylebox_override("pressed", cp_sb)

		# Inner vertical stack: Rarity Strip -> Title -> Icon Medallion -> Level/Time Tag -> Description Box
		var col := VBoxContainer.new()
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		col.offset_left = 8.0
		col.offset_right = -8.0
		col.offset_top = 9.0
		col.offset_bottom = -11.0
		col.add_theme_constant_override("separation", 6)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_btn.add_child(col)

		# 0. Top Rarity Pill Centered at Crown of Card (普通 / 稀有 / 史诗 / ★传说)
		var rar_row := HBoxContainer.new()
		rar_row.alignment = BoxContainer.ALIGNMENT_CENTER
		rar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(rar_row)

		var rar_panel := PanelContainer.new()
		rar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rsb := StyleBoxFlat.new()
		rsb.bg_color = rar_col
		rsb.set_corner_radius_all(10)
		rsb.content_margin_left = 11
		rsb.content_margin_right = 11
		rsb.content_margin_top = 2
		rsb.content_margin_bottom = 2
		rar_panel.add_theme_stylebox_override("panel", rsb)
		var rar_lbl := _make_label(rar_text, 16, Color(1.0, 0.99, 0.94), HORIZONTAL_ALIGNMENT_CENTER, true)
		rar_lbl.add_theme_constant_override("outline_size", 0)
		rar_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rar_panel.add_child(rar_lbl)
		rar_row.add_child(rar_panel)

		# 1. Skill Name Header
		var tl := _make_label(title_s, 22, Color(0.46, 0.22, 0.02) if rarity == "legendary" else Color(0.24, 0.12, 0.02), HORIZONTAL_ALIGNMENT_CENTER, true)
		tl.add_theme_color_override("font_outline_color", Color(1.0, 0.99, 0.92))
		tl.add_theme_constant_override("outline_size", 3)
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(tl)

		# 2. Center Glossy Circular Icon Medallion (with top-left "新" or "限时" corner badge!)
		var icon_stage := Control.new()
		icon_stage.custom_minimum_size = Vector2(148.0, 98.0)
		icon_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(icon_stage)

		var medal := PanelContainer.new()
		medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		medal.set_anchors_preset(Control.PRESET_CENTER)
		medal.offset_left = -45.0
		medal.offset_right = 45.0
		medal.offset_top = -45.0
		medal.offset_bottom = 45.0
		var msb := StyleBoxFlat.new()
		msb.bg_color = Color(0.20, 0.14, 0.04) if rarity == "legendary" else (Color(0.14, 0.20, 0.28) if is_timed else Color(0.99, 0.97, 0.90))
		msb.border_color = border_col if rarity == "legendary" or rarity == "epic" else Color(0.24, 0.12, 0.04)
		msb.set_border_width_all(4)
		msb.set_corner_radius_all(45)
		msb.content_margin_left = 8
		msb.content_margin_right = 8
		msb.content_margin_top = 8
		msb.content_margin_bottom = 8
		medal.add_theme_stylebox_override("panel", msb)
		icon_stage.add_child(medal)

		var ic := TextureRect.new()
		ic.texture = _rogue_icon_cache.get(ic_key, _tex_coin)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		medal.add_child(ic)

		# Corner "新" badge for brand-new permanent skills, or "限时" for timed!
		if is_new and not is_timed:
			var new_lbl := _make_label("新", 18, Color(0.18, 0.78, 0.34), HORIZONTAL_ALIGNMENT_LEFT, true)
			new_lbl.add_theme_color_override("font_outline_color", Color(1.0, 1.0, 1.0))
			new_lbl.add_theme_constant_override("outline_size", 4)
			new_lbl.position = Vector2(2.0, -2.0)
			new_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon_stage.add_child(new_lbl)
		elif is_timed:
			var t_lbl := _make_label("限时", 16, rar_col, HORIZONTAL_ALIGNMENT_LEFT, true)
			t_lbl.add_theme_color_override("font_outline_color", Color(1.0, 1.0, 1.0))
			t_lbl.add_theme_constant_override("outline_size", 3)
			t_lbl.position = Vector2(1.0, -1.0)
			t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon_stage.add_child(t_lbl)

		# 3. Sub-Icon Level / Duration Pill (e.g., "等级2 ↑" / "永久技能" / "限时 5秒")
		var pill_row := HBoxContainer.new()
		pill_row.alignment = BoxContainer.ALIGNMENT_CENTER
		pill_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(pill_row)

		var tag_panel := PanelContainer.new()
		tag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tsb := StyleBoxFlat.new()
		var is_upgrade_lv := (not is_timed and next_lv >= 2)
		tsb.bg_color = Color(0.95, 0.62, 0.08) if is_upgrade_lv else rar_col
		tsb.set_corner_radius_all(12)
		tsb.content_margin_left = 10
		tsb.content_margin_right = 10
		tsb.content_margin_top = 3
		tsb.content_margin_bottom = 3
		tag_panel.add_theme_stylebox_override("panel", tsb)
		var tag_lbl := _make_label(tag_s, 16, Color(1.0, 0.99, 0.94), HORIZONTAL_ALIGNMENT_CENTER, true)
		tag_lbl.add_theme_constant_override("outline_size", 0)
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_panel.add_child(tag_lbl)
		pill_row.add_child(tag_panel)

		# 4. Lower Clean Description Box (centered beneath icon!)
		var desc_panel := PanelContainer.new()
		desc_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dsb := StyleBoxFlat.new()
		dsb.bg_color = Color(1.0, 0.99, 0.95, 0.96)
		dsb.set_corner_radius_all(14)
		dsb.content_margin_left = 7
		dsb.content_margin_right = 7
		dsb.content_margin_top = 6
		dsb.content_margin_bottom = 6
		desc_panel.add_theme_stylebox_override("panel", dsb)
		col.add_child(desc_panel)

		var dl := _make_label(desc_s, 18, Color(0.30, 0.18, 0.06), HORIZONTAL_ALIGNMENT_CENTER, true)
		dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dl.add_theme_constant_override("outline_size", 0)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		desc_panel.add_child(dl)

		card_btn.pressed.connect(func() -> void: roguelite_choice_picked.emit(uid))
		_rogue_cards_box.add_child(card_btn)

	_rogue_overlay.visible = true
	if joystick != null:
		joystick.enabled = false

func update_active_skills(items: Array[Dictionary]) -> void:
	if _skill_rack != null:
		_skill_rack.set_skills(items)

func hide_roguelite_choices() -> void:
	if _rogue_overlay != null:
		_rogue_overlay.visible = false
	if _extend_overlay != null:
		_extend_overlay.visible = false
	if joystick != null:
		joystick.enabled = _top_hud.visible and (_pause_overlay == null or not _pause_overlay.visible)

func set_playing_ui_visible(vis: bool) -> void:
	_top_hud.visible = vis
	if _minimap != null:
		_minimap.visible = false
	if _skill_rack != null:
		_skill_rack.visible = vis
	_hint_panel.visible = vis
	if _pause_btn != null:
		_pause_btn.visible = vis
	joystick.enabled = vis
	_update_sound_btn_pos(vis)
	if not vis:
		_fever_pill.visible = false
		_boost_pill.visible = false
		_shield_pill.visible = false
		_whirlwind_pill.visible = false
		_status_pill.visible = false
		if _stampede_warn != null:
			_stampede_warn.visible = false

func set_pause_overlay_visible(vis: bool) -> void:
	if _pause_overlay != null:
		_pause_overlay.visible = vis
	if joystick != null:
		joystick.enabled = not vis and _top_hud.visible

func update_wallet_ui(coins: int, has_affordable: bool) -> void:
	if _title_coin_lbl != null:
		_title_coin_lbl.text = "%d" % coins
	if _title_garage_btn != null:
		_title_garage_btn.show_red_dot = has_affordable
		_title_garage_btn.queue_redraw()
	if _go_garage_btn != null:
		_go_garage_btn.show_red_dot = has_affordable
		_go_garage_btn.queue_redraw()

func set_signin_red_dot(can_claim: bool) -> void:
	if _title_signin_btn != null:
		_title_signin_btn.show_red_dot = can_claim
		_title_signin_btn.queue_redraw()

func show_title(best_score: int, coins: int = 0, has_affordable: bool = false) -> void:
	if _title_fade_tween != null and _title_fade_tween.is_valid():
		_title_fade_tween.kill()
	_title_best_badge.set_score(best_score)
	_title_best_badge.visible = false
	update_wallet_ui(coins, has_affordable)
	_title_overlay.modulate.a = 1.0
	_title_overlay.visible = true
	if _title_start_btn != null:
		_title_start_btn.play_appear()
	if garage != null:
		garage.visible = false
	if social != null:
		social.hide_all()
	if _pause_overlay != null:
		_pause_overlay.visible = false
	if _rogue_overlay != null:
		_rogue_overlay.visible = false
	if _extend_overlay != null:
		_extend_overlay.visible = false
	if _pause_btn != null:
		_pause_btn.visible = false
	_gameover_overlay.visible = false
	_top_hud.visible = false
	_minimap.visible = false
	if _skill_rack != null:
		_skill_rack.visible = false
		_skill_rack.set_skills([])
	_hint_panel.visible = false
	_fever_pill.visible = false
	_boost_pill.visible = false
	_shield_pill.visible = false
	_whirlwind_pill.visible = false
	_status_pill.visible = false
	_update_sound_btn_pos(false)
	joystick.has_moved_once = false
	joystick.show_idle_ring = false
	joystick.enabled = false

func show_playing(from_home_drag: bool = false) -> void:
	if _title_fade_tween != null and _title_fade_tween.is_valid():
		_title_fade_tween.kill()
	_title_overlay.visible = false
	_title_overlay.modulate.a = 1.0
	_gameover_overlay.visible = false
	if garage != null:
		garage.visible = false
	if social != null:
		social.hide_all()
	if _pause_overlay != null:
		_pause_overlay.visible = false
	_top_hud.visible = true
	if _minimap != null:
		_minimap.visible = false
	if _skill_rack != null:
		_skill_rack.visible = true
	if _pause_btn != null:
		_pause_btn.visible = true
	_hint_panel.visible = not from_home_drag
	_update_sound_btn_pos(true)
	joystick.show_idle_ring = not from_home_drag
	if not from_home_drag:
		joystick.has_moved_once = false
	joystick.enabled = true

func show_gameover(score: int, area_ratio: float, sq_m: float, special_cells: int, flowers_count: int, best_score: int, is_new_record: bool, earned_coins: int = 0, yards_cleared: int = 0, total_coins: int = 0, has_affordable: bool = false, is_victory: bool = false, stage_level: int = 1, has_next_level: bool = false, time_left_bonus: float = 0.0, is_infinite_mode: bool = false, build_title: String = "", build_skills: Array[Dictionary] = []) -> void:
	set_playing_ui_visible(false)
	if _rogue_overlay != null:
		_rogue_overlay.visible = false
	if _extend_overlay != null:
		_extend_overlay.visible = false
	_title_overlay.visible = false
	_gameover_overlay.visible = true
	_go_card.icon_cache = _rogue_icon_cache
	_go_card.set_results(score, area_ratio, sq_m, special_cells, flowers_count, best_score, is_new_record, yards_cleared, earned_coins, is_victory, stage_level, time_left_bonus, is_infinite_mode, build_title, build_skills)
	update_wallet_ui(total_coins, has_affordable)
	if _go_retry_btn != null:
		if is_infinite_mode:
			_go_retry_btn.text = "再来一局"
		elif is_victory and has_next_level:
			_go_retry_btn.text = "下一关"
		elif is_victory:
			_go_retry_btn.text = "再玩一次"
		else:
			_go_retry_btn.text = "再试一次"
		_go_retry_btn.queue_redraw()
	if _go_double_coins_btn != null:
		_go_double_coins_btn.visible = earned_coins > 0
		_go_double_coins_btn.disabled = false
		_go_double_coins_btn.set_loading(false)
		_go_double_coins_btn.text = "看视频 · 金币×2"
		_go_double_coins_btn.queue_redraw()

func mark_double_coins_claimed(total_earned_after_double: int) -> void:
	if _go_card != null:
		_go_card.set_earned_coins(total_earned_after_double)
	if _go_double_coins_btn != null:
		_go_double_coins_btn.set_loading(false)
		_go_double_coins_btn.disabled = true
		_go_double_coins_btn.text = "已领取双倍金币!"
		_go_double_coins_btn.queue_redraw()

func set_ad_buttons_loading(loading: bool) -> void:
	if _title_ad_btn != null:
		_title_ad_btn.set_loading(loading)
	if _go_double_coins_btn != null and not _go_double_coins_btn.disabled:
		_go_double_coins_btn.set_loading(loading)
	if garage != null:
		garage.set_ad_loading(loading)
	if social != null:
		social.set_ad_loading(loading)
	if _rogue_reroll_btn != null and loading:
		_rogue_reroll_btn.disabled = true
		_rogue_reroll_btn.text = "加载视频..."
	if _rogue_take_all_btn != null and loading and _rogue_take_all_btn.visible:
		_rogue_take_all_btn.disabled = true
		_rogue_take_all_btn.text = "加载视频..."
	if _extend_ad_btn != null and loading and _extend_overlay != null and _extend_overlay.visible:
		_extend_ad_btn.disabled = true
		_extend_ad_btn.text = "加载视频..."

func set_double_coins_unlock_hint(hint: String) -> void:
	if _go_double_coins_btn != null and not _go_double_coins_btn.disabled:
		_go_double_coins_btn.text = hint if hint != "" else "看视频 · 金币×2"
		_go_double_coins_btn.queue_redraw()

func show_toast(msg: String, is_positive: bool = false) -> void:
	if _toast_banner != null:
		_toast_banner.show_message(msg, is_positive)

func show_stampede_warning(dir_x: float, dur: float = 1.45) -> void:
	if _stampede_warn != null:
		_stampede_warn.trigger(dir_x, dur)

func hide_stampede_warning() -> void:
	if _stampede_warn != null:
		_stampede_warn.visible = false

func update_hud(
	time_left: float,
	area_ratio: float,
	score: int,
	fever_time: float,
	fever_max: float,
	boost_time: float,
	boost_max: float,
	status_code: String,
	shield_time: float = 0.0,
	shield_max: float = 4.0,
	whirlwind_time: float = 0.0,
	whirlwind_max: float = 4.0,
	whirlwind_label: String = "旋风",
	custom_left_text: String = ""
) -> void:
	_top_hud.set_values(area_ratio, time_left, score, fever_time > 0.0, custom_left_text)

	if fever_time > 0.0:
		_fever_pill.visible = true
		_fever_pill.set_progress("2×  %.1fs" % fever_time, clampf(fever_time / maxf(fever_max, 0.1), 0.0, 1.0))
	else:
		_fever_pill.visible = false

	if boost_time > 0.0:
		_boost_pill.visible = true
		_boost_pill.set_progress("%.1fs" % boost_time, clampf(boost_time / maxf(boost_max, 0.1), 0.0, 1.0))
	else:
		_boost_pill.visible = false

	if shield_time > 0.0:
		_shield_pill.visible = true
		_shield_pill.set_progress("护盾 %.1fs" % shield_time, clampf(shield_time / maxf(shield_max, 0.1), 0.0, 1.0))
	else:
		_shield_pill.visible = false

	if whirlwind_time > 0.0:
		_whirlwind_pill.visible = true
		_whirlwind_pill.set_progress("%s %.1fs" % [whirlwind_label, whirlwind_time], clampf(whirlwind_time / maxf(whirlwind_max, 0.1), 0.0, 1.0))
	else:
		_whirlwind_pill.visible = false

	if status_code != "":
		_status_pill.visible = true
		_status_pill.set_status(status_code)
	else:
		_status_pill.visible = false

	if joystick.has_moved_once:
		_hint_panel.visible = false

func hide_touch_hint() -> void:
	if _hint_panel != null:
		_hint_panel.visible = false

func update_minimap(tex: Texture2D, field_size: Vector2, mower_pos: Vector2, mower_angle: float, flowers: Array, boosts: Array, animals: Array, yard_level: int = 1) -> void:
	_minimap.set_data(tex, field_size, mower_pos, mower_angle, flowers, boosts, animals, yard_level)

func _make_pill_panel(bg: Color, border: Color, pad: int = 10) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(20)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.65
	sb.content_margin_bottom = pad * 0.65
	p.add_theme_stylebox_override("panel", sb)
	return p

func _make_label(txt: String, sz: int, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, use_cute: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = align
	if use_cute and _cute_font != null:
		l.add_theme_font_override("font", _cute_font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.14, 0.06, 0.85))
	l.add_theme_constant_override("outline_size", 3)
	return l


# ==============================================================================
# SLEEK CARTOON TOP HUD STRIP (Compact 58px glossy cream & sunshine pills!)
# ==============================================================================
class TopHudWidget extends Control:
	var cute_font: Font = null
	var tex_grass: Texture2D = null
	var tex_clock: Texture2D = null
	var tex_star: Texture2D = null
	var _area: float = 0.0
	var _time_left: float = 60.0
	var _score: int = 0
	var _fever: bool = false
	var _score_pop: float = 0.0
	var _last_score: int = 0
	var _last_drawn_secs: int = -1
	var _last_drawn_area_milli: int = -1
	var _last_drawn_score: int = -1
	var _last_drawn_fever: bool = false
	var _custom_left_text: String = ""
	var _last_drawn_custom_left: String = ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_values(area_ratio: float, time_left: float, score: int, fever_active: bool, custom_left_text: String = "") -> void:
		if score > _last_score:
			_score_pop = 1.0
		_last_score = score
		_area = clampf(area_ratio, 0.0, 1.0)
		_time_left = maxf(time_left, 0.0)
		_score = score
		_fever = fever_active
		_custom_left_text = custom_left_text
		var secs := int(ceil(_time_left))
		var area_milli := int(round(_area * 1000.0))
		if secs != _last_drawn_secs or area_milli != _last_drawn_area_milli or _score != _last_drawn_score or _fever != _last_drawn_fever or _custom_left_text != _last_drawn_custom_left:
			_last_drawn_secs = secs
			_last_drawn_area_milli = area_milli
			_last_drawn_score = _score
			_last_drawn_fever = _fever
			_last_drawn_custom_left = _custom_left_text
			queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var need := false
		if _score_pop > 0.01:
			_score_pop = maxf(0.0, _score_pop - delta * 5.0)
			need = true
		if _time_left <= 10.0 or _fever:
			need = true
		if need:
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 120.0 or h < 30.0:
			return

		var t := Time.get_ticks_msec() * 0.001
		var font := cute_font if cute_font != null else ThemeDB.fallback_font
		var gap := 8.0
		var center_w := clampf(w * 0.27, 130.0, 148.0)
		var side_w := (w - center_w - gap * 2.0) * 0.5
		var pill_h := 58.0
		var py := (h - pill_h) * 0.5

		# 1. LEFT PILL: Mowed Area / Level + Crisp Mipmapped Grass Icon + Integrated Green Progress Bar
		var left_rect := Rect2(0.0, py, side_w, pill_h)
		_draw_glossy_pill(left_rect, Color(0.99, 0.97, 0.87, 0.95), Color(0.28, 0.56, 0.14), Color(0.22, 0.44, 0.10))
		if tex_grass != null:
			draw_texture_rect(tex_grass, Rect2(left_rect.position.x + 8.0, left_rect.position.y + 4.0, 40.0, 40.0), false)
		var area_str := _custom_left_text if _custom_left_text != "" else ("%.1f%%" % (_area * 100.0))
		_draw_outlined_text(font, area_str, Vector2(left_rect.position.x + 44.0, left_rect.position.y + 34.0), left_rect.size.x - 52.0, 25, Color(0.18, 0.46, 0.12), Color(1.0, 0.99, 0.92, 0.85))
		# Slim progress bar inside lower rim of left pill (turns golden when nearing 100% clear!)
		var bar_r := Rect2(left_rect.position.x + 16.0, left_rect.end.y - 12.0, left_rect.size.x - 32.0, 7.0)
		_draw_capsule(bar_r, 3.5, Color(0.84, 0.88, 0.72))
		if _area > 0.005:
			var fill_w := maxf(7.0, bar_r.size.x * _area)
			var bar_col := Color(1.0, 0.74, 0.12) if _area >= 0.85 else Color(0.36, 0.82, 0.20)
			_draw_capsule(Rect2(bar_r.position.x, bar_r.position.y, fill_w, bar_r.size.y), 3.5, bar_col)

		# 2. CENTER BADGE: Sunny Golden Clock Capsule + Crisp Mipmapped Clock Icon!
		var secs := int(ceil(_time_left))
		var urgent := secs <= 10 and _time_left > 0.0
		var center_h := 64.0
		var cy := (h - center_h) * 0.5
		var wobble_x := sin(t * 28.0) * 2.2 if urgent else 0.0
		var center_rect := Rect2(side_w + gap + wobble_x, cy, center_w, center_h)
		var c_bg := Color(1.0, 0.36, 0.28) if urgent else Color(1.0, 0.78, 0.16)
		var c_lip := Color(0.72, 0.14, 0.12) if urgent else Color(0.80, 0.44, 0.04)
		var c_border := Color(0.46, 0.08, 0.08) if urgent else Color(0.40, 0.21, 0.04)
		_draw_glossy_pill(center_rect, c_bg, c_border, c_lip)
		if tex_clock != null:
			draw_texture_rect(tex_clock, Rect2(center_rect.position.x + 8.0, center_rect.get_center().y - 21.0, 42.0, 42.0), false)
		var time_col := Color(1.0, 0.98, 0.90) if urgent else Color(0.28, 0.14, 0.03)
		var time_out := Color(0.45, 0.08, 0.06) if urgent else Color(1.0, 0.96, 0.74, 0.8)
		_draw_outlined_text(font, "%ds" % secs, Vector2(center_rect.position.x + 48.0, center_rect.get_center().y + 10.5), center_rect.size.x - 54.0, 30, time_col, time_out)

		# 3. RIGHT PILL: Score + Crisp Mipmapped Star Icon + Popping 2x Stamp!
		var right_rect := Rect2(side_w + center_w + gap * 2.0, py, side_w, pill_h)
		var r_border := Color(0.92, 0.52, 0.04) if _fever else Color(0.46, 0.27, 0.06)
		var r_lip := Color(0.86, 0.44, 0.02) if _fever else Color(0.78, 0.56, 0.18)
		_draw_glossy_pill(right_rect, Color(0.99, 0.96, 0.85, 0.95), r_border, r_lip)
		var star_sz := 40.0 * (1.0 + _score_pop * 0.16)
		if tex_star != null:
			var sc := Vector2(right_rect.position.x + 28.0, right_rect.get_center().y - 1.0)
			draw_texture_rect(tex_star, Rect2(sc.x - star_sz * 0.5, sc.y - star_sz * 0.5, star_sz, star_sz), false)
		var score_sz := int(26 + _score_pop * 3.0)
		_draw_outlined_text(font, "%d" % _score, Vector2(right_rect.position.x + 46.0, right_rect.get_center().y + 9.5), right_rect.size.x - 54.0, score_sz, Color(0.32, 0.16, 0.03), Color(1.0, 0.96, 0.78, 0.85))

		# Cute bouncing 2x stamp badge on right pill when double reward is active!
		if _fever:
			var bp := 1.0 + 0.08 * sin(t * 9.0)
			var bpos := Vector2(right_rect.end.x - 14.0, right_rect.position.y + 4.0)
			draw_circle(bpos, 16.5 * bp, Color(0.38, 0.18, 0.03), true, -1.0, true)
			draw_circle(bpos, 14.0 * bp, Color(1.0, 0.36, 0.54), true, -1.0, true)
			draw_string(font, bpos + Vector2(-13.0, 6.5), "2×", HORIZONTAL_ALIGNMENT_CENTER, 26.0, 17, Color(1.0, 0.98, 0.72))

	func _draw_glossy_pill(rect: Rect2, fill_col: Color, border_col: Color, lip_col: Color) -> void:
		var r := rect.size.y * 0.5
		# Soft shadow
		_draw_capsule(Rect2(rect.position.x + 2.0, rect.position.y + 5.0, rect.size.x - 4.0, rect.size.y), r, Color(0.06, 0.16, 0.04, 0.24))
		# 3D bottom lip
		_draw_capsule(Rect2(rect.position.x, rect.position.y + 3.0, rect.size.x, rect.size.y), r, lip_col)
		# Main capsule body
		_draw_capsule(rect, r, fill_col)
		# Upper glossy shine
		_draw_capsule(Rect2(rect.position.x + r * 0.45, rect.position.y + 3.0, rect.size.x - r * 0.9, rect.size.y * 0.26), rect.size.y * 0.13, Color(1.0, 1.0, 0.96, 0.48))
		# Crisp cartoon border
		_draw_capsule_outline(rect, r, border_col, 2.6)

	func _draw_outlined_text(font: Font, txt: String, pos: Vector2, max_w: float, sz: int, col: Color, glow_col: Color) -> void:
		draw_string(font, pos + Vector2(0.0, 1.5), txt, HORIZONTAL_ALIGNMENT_CENTER, max_w, sz, glow_col)
		draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_CENTER, max_w, sz, col)

	func _draw_leaf_icon(c: Vector2, r: float) -> void:
		var pts := PackedVector2Array([
			c + Vector2(-r * 0.85, r * 0.55),
			c + Vector2(-r * 0.25, -r * 0.95),
			c + Vector2(r * 0.95, -r * 0.55),
			c + Vector2(r * 0.35, r * 0.85),
		])
		draw_colored_polygon(pts, Color(0.32, 0.80, 0.18))
		var out := pts.duplicate()
		out.append(pts[0])
		draw_polyline(out, Color(0.16, 0.38, 0.08), 2.0, true)
		draw_line(c + Vector2(-r * 0.55, r * 0.35), c + Vector2(r * 0.55, -r * 0.35), Color(0.76, 0.98, 0.52), 1.8, true)

	func _draw_clock_icon(c: Vector2, r: float, urgent: bool) -> void:
		var rim := Color(0.46, 0.08, 0.08) if urgent else Color(0.38, 0.20, 0.04)
		draw_circle(c, r + 1.8, rim)
		draw_circle(c, r, Color(1.0, 0.98, 0.90))
		draw_line(c, c + Vector2(0.0, -r * 0.58), rim, 2.2, true)
		draw_line(c, c + Vector2(r * 0.48, r * 0.16), Color(0.92, 0.26, 0.18), 2.0, true)
		draw_circle(c, 1.8, rim)

	func _draw_star_icon(c: Vector2, r: float, fill_col: Color, rim_col: Color) -> void:
		var pts := PackedVector2Array()
		for i in range(10):
			var a := -PI * 0.5 + float(i) * (TAU / 10.0)
			var rad := r if i % 2 == 0 else r * 0.48
			pts.append(c + Vector2(cos(a), sin(a)) * rad)
		draw_colored_polygon(pts, fill_col)
		var out := pts.duplicate()
		out.append(pts[0])
		draw_polyline(out, rim_col, 2.0, true)

	func _draw_capsule(rect: Rect2, radius: float, col: Color) -> void:
		var r := minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_circle(lc, r, col, true, -1.0, true)
		draw_circle(rc, r, col, true, -1.0, true)
		if rc.x > lc.x:
			draw_rect(Rect2(lc.x, rect.position.y, rc.x - lc.x, rect.size.y), col)

	func _draw_capsule_outline(rect: Rect2, radius: float, col: Color, width: float) -> void:
		var r := minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_arc(lc, r, PI * 0.5, PI * 1.5, 16, col, width, true)
		draw_arc(rc, r, -PI * 0.5, PI * 0.5, 16, col, width, true)
		draw_line(Vector2(lc.x, rect.position.y), Vector2(rc.x, rect.position.y), col, width, true)
		draw_line(Vector2(lc.x, rect.end.y), Vector2(rc.x, rect.end.y), col, width, true)


# ==============================================================================
# CARTOON GLOSSY BUFF PILL (2x Flower Fever & Rainbow Sprint Power-up)
# ==============================================================================
class BuffPillWidget extends Control:
	enum Style { FEVER, RAINBOW_BOOST, SHIELD, WHIRLWIND }

	const RAINBOW := [
		Color(1.0, 0.28, 0.34),
		Color(1.0, 0.62, 0.14),
		Color(1.0, 0.90, 0.20),
		Color(0.32, 0.88, 0.38),
		Color(0.22, 0.84, 1.0),
		Color(0.70, 0.42, 1.0),
	]

	var _style: Style = Style.FEVER
	var _font: Font = null
	var _icon_tex: Texture2D = null
	var _text: String = ""
	var _ratio: float = 1.0
	var _last_ratio_step: int = -1

	func setup_style(st: Style, font: Font, icon_tex: Texture2D = null) -> void:
		_style = st
		_font = font
		_icon_tex = icon_tex
		custom_minimum_size = Vector2(154.0, 36.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_progress(txt: String, ratio: float) -> void:
		var clamped := clampf(ratio, 0.0, 1.0)
		var step := int(round(clamped * 24.0))
		if txt == _text and step == _last_ratio_step:
			return
		_text = txt
		_ratio = clamped
		_last_ratio_step = step
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var r := h * 0.5
		var font := _font if _font != null else ThemeDB.fallback_font

		var bg := Color(1.0, 0.94, 0.72, 0.95)
		var border := Color(0.86, 0.42, 0.08)
		var lip := Color(0.90, 0.56, 0.10)
		var bar_col := Color(1.0, 0.62, 0.12)
		var txt_col := Color(0.46, 0.18, 0.04)
		match _style:
			Style.RAINBOW_BOOST:
				bg = Color(0.95, 0.98, 1.0, 0.95)
				border = Color(0.30, 0.18, 0.06)
				lip = Color(0.24, 0.70, 0.86)
				txt_col = Color(0.14, 0.34, 0.48)
			Style.SHIELD:
				bg = Color(0.88, 0.98, 1.0, 0.96)
				border = Color(0.08, 0.44, 0.72)
				lip = Color(0.16, 0.68, 0.92)
				bar_col = Color(0.18, 0.78, 1.0)
				txt_col = Color(0.06, 0.32, 0.54)
			Style.WHIRLWIND:
				bg = Color(0.92, 1.0, 0.92, 0.96)
				border = Color(0.14, 0.52, 0.24)
				lip = Color(0.24, 0.76, 0.38)
				bar_col = Color(0.28, 0.86, 0.42)
				txt_col = Color(0.10, 0.40, 0.16)

		# Shadow + lip + capsule body
		_draw_capsule(Rect2(2.0, 4.0, w - 4.0, h), r, Color(0.08, 0.16, 0.04, 0.24))
		_draw_capsule(Rect2(0.0, 2.5, w, h), r, lip)
		_draw_capsule(Rect2(0.0, 0.0, w, h), r, bg)

		# Glossy progress fill along bottom half
		var bar_r := Rect2(16.0, h - 9.0, w - 32.0, 5.5)
		_draw_capsule(bar_r, 2.75, Color(0.86, 0.82, 0.70, 0.7))
		var fw := maxf(6.0, bar_r.size.x * _ratio)
		if _style == Style.RAINBOW_BOOST:
			# Mini rainbow segmented progress bar!
			var seg_w := fw / float(RAINBOW.size())
			for i in range(RAINBOW.size()):
				var sx := bar_r.position.x + float(i) * seg_w
				draw_rect(Rect2(sx, bar_r.position.y, seg_w + 0.5, bar_r.size.y), RAINBOW[i])
		else:
			_draw_capsule(Rect2(bar_r.position.x, bar_r.position.y, fw, bar_r.size.y), 2.75, bar_col)

		# Crisp icon on left
		var ic := Vector2(20.0, h * 0.44)
		if _icon_tex != null:
			draw_texture_rect(_icon_tex, Rect2(ic.x - 13.0, ic.y - 13.0, 26.0, 26.0), false)
		else:
			var bolt := PackedVector2Array([
				ic + Vector2(1.5, -8.5),
				ic + Vector2(-5.5, 1.0),
				ic + Vector2(-0.5, 1.0),
				ic + Vector2(-2.5, 8.5),
				ic + Vector2(6.0, -1.2),
				ic + Vector2(1.0, -1.2),
			])
			draw_colored_polygon(bolt, Color(1.0, 0.56, 0.08))

		# Text (ultra concise: "2× 3.3s" / "护盾 4.2s" / "旋风 3.8s")
		draw_string(font, Vector2(34.0, 22.0), _text, HORIZONTAL_ALIGNMENT_CENTER, w - 46.0, 18, txt_col)
		_draw_capsule_outline(Rect2(0.0, 0.0, w, h), r, border, 2.4)

	func _draw_capsule(rect: Rect2, radius: float, col: Color) -> void:
		var r := minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_circle(lc, r, col, true, -1.0, true)
		draw_circle(rc, r, col, true, -1.0, true)
		if rc.x > lc.x:
			draw_rect(Rect2(lc.x, rect.position.y, rc.x - lc.x, rect.size.y), col)

	func _draw_capsule_outline(rect: Rect2, radius: float, col: Color, width: float) -> void:
		var r := minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_arc(lc, r, PI * 0.5, PI * 1.5, 16, col, width, true)
		draw_arc(rc, r, -PI * 0.5, PI * 0.5, 16, col, width, true)
		draw_line(Vector2(lc.x, rect.position.y), Vector2(rc.x, rect.position.y), col, width, true)
		draw_line(Vector2(lc.x, rect.end.y), Vector2(rc.x, rect.end.y), col, width, true)


# ==============================================================================
# CUTE CARTOON INTERFERENCE FEEDBACK BUBBLE (Rock / Dog / Mud)
# ==============================================================================
class StatusComicPill extends Control:
	var cute_font: Font = null
	var _code: String = ""

	func _ready() -> void:
		custom_minimum_size = Vector2(114.0, 34.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_status(code: String) -> void:
		if code == _code:
			return
		_code = code
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var r := h * 0.5
		var font := cute_font if cute_font != null else ThemeDB.fallback_font

		var msg := ""
		var bg := Color(1.0, 0.92, 0.86, 0.94)
		var border := Color(0.66, 0.24, 0.14)
		var ic_col := Color(0.95, 0.42, 0.22)
		match _code:
			"rock":
				msg = "减速"
				bg = Color(0.96, 0.94, 0.88, 0.95)
				border = Color(0.42, 0.38, 0.34)
				ic_col = Color(0.54, 0.56, 0.58)
			"dizzy":
				msg = "眩晕"
				bg = Color(1.0, 0.94, 0.80, 0.95)
				border = Color(0.76, 0.36, 0.08)
				ic_col = Color(1.0, 0.68, 0.12)
			"mud":
				msg = "打滑"
				bg = Color(0.96, 0.89, 0.80, 0.95)
				border = Color(0.46, 0.28, 0.14)
				ic_col = Color(0.48, 0.30, 0.16)

		_draw_capsule(Rect2(2.0, 3.5, w - 4.0, h), r, Color(0.08, 0.12, 0.04, 0.22))
		_draw_capsule(Rect2(0.0, 0.0, w, h), r, bg)
		# Distinct mini vector icon per status!
		var ic := Vector2(21.0, h * 0.5)
		if _code == "dizzy":
			var pts := PackedVector2Array()
			for i in range(10):
				var a := -PI * 0.5 + float(i) * (TAU / 10.0)
				pts.append(ic + Vector2(cos(a), sin(a)) * (9.0 if i % 2 == 0 else 4.2))
			draw_colored_polygon(pts, ic_col)
		elif _code == "mud":
			draw_circle(ic, 7.5, ic_col)
			draw_circle(ic + Vector2(-6.0, 4.0), 3.6, ic_col)
			draw_circle(ic + Vector2(6.5, -3.5), 3.2, ic_col)
		else:
			draw_colored_polygon(PackedVector2Array([
				ic + Vector2(-8, 4), ic + Vector2(-5, -6), ic + Vector2(4, -7), ic + Vector2(9, 2), ic + Vector2(3, 7)
			]), ic_col)
		draw_string(font, Vector2(34.0, h * 0.5 + 7.0), msg, HORIZONTAL_ALIGNMENT_CENTER, w - 44.0, 19, border)
		_draw_capsule_outline(Rect2(0.0, 0.0, w, h), r, border, 2.4)

	func _draw_capsule(rect: Rect2, radius: float, col: Color) -> void:
		var r := minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_circle(lc, r, col, true, -1.0, true)
		draw_circle(rc, r, col, true, -1.0, true)
		if rc.x > lc.x:
			draw_rect(Rect2(lc.x, rect.position.y, rc.x - lc.x, rect.size.y), col)

	func _draw_capsule_outline(rect: Rect2, radius: float, col: Color, width: float) -> void:
		var r := minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_arc(lc, r, PI * 0.5, PI * 1.5, 16, col, width, true)
		draw_arc(rc, r, -PI * 0.5, PI * 0.5, 16, col, width, true)
		draw_line(Vector2(lc.x, rect.position.y), Vector2(rc.x, rect.position.y), col, width, true)
		draw_line(Vector2(lc.x, rect.end.y), Vector2(rc.x, rect.end.y), col, width, true)


# ==============================================================================
# SUNNY CARTOON SETTLEMENT CARD (Matches《来割草 不烧心》Art Style!)
# ==============================================================================
class GameOverCardWidget extends Control:
	signal star_landed(star_idx: int)

	var cute_font: Font = null
	var harvest_title_tex: Texture2D = null
	var star_gold_tex: Texture2D = null
	var star_empty_tex: Texture2D = null
	var tex_grass: Texture2D = null
	var tex_flower: Texture2D = null
	var tex_crown: Texture2D = null
	var tex_coin: Texture2D = null
	var icon_cache: Dictionary = {}

	var _score: int = 0
	var _area_ratio: float = 0.0
	var _sq_m: float = 0.0
	var _special_cells: int = 0
	var _flowers: int = 0
	var _best_score: int = 0
	var _is_new_record: bool = false
	var _yards_cleared: int = 0
	var _earned_coins: int = 0
	var _is_victory: bool = false
	var _is_infinite_mode: bool = false
	var _stage_level: int = 1
	var _stars: int = 2
	var _build_title: String = ""
	var _build_skills: Array[Dictionary] = []
	var _rank_label: String = "B"
	var _rank_bg: Color = Color(0.24, 0.72, 0.36)
	var _rank_rim: Color = Color(0.12, 0.44, 0.20)
	var _rank_impacted: bool = false
	var _rank_ring_t: float = -1.0

	var _anim_elapsed: float = 0.0
	var _star_impacted: Array[bool] = [false, false, false]
	var _star_ring_t: Array[float] = [-1.0, -1.0, -1.0]
	var _sparkles: Array[Dictionary] = []

	func set_earned_coins(val: int) -> void:
		_earned_coins = val
		queue_redraw()

	func set_results(score: int, area_ratio: float, sq_m: float, special_cells: int, flowers_count: int, best_score: int, is_new_record: bool, yards_cleared: int = 0, earned_coins: int = 0, is_victory: bool = false, stage_level: int = 1, time_left_bonus: float = 0.0, is_infinite_mode: bool = false, build_title: String = "", build_skills: Array[Dictionary] = []) -> void:
		_score = score
		_area_ratio = area_ratio
		_sq_m = sq_m
		_special_cells = special_cells
		_flowers = flowers_count
		_best_score = best_score
		_is_new_record = is_new_record
		_yards_cleared = yards_cleared
		_earned_coins = earned_coins
		_is_victory = is_victory
		_is_infinite_mode = is_infinite_mode
		_stage_level = stage_level
		_build_title = build_title
		_build_skills = build_skills.duplicate()
		_anim_elapsed = 0.0
		_star_impacted = [false, false, false]
		_star_ring_t = [-1.0, -1.0, -1.0]
		_rank_impacted = false
		_rank_ring_t = -1.0
		_sparkles.clear()

		# Compute Roguelite Rank Stamp (B / A / S / SS / SSS)
		if score >= 80000:
			_rank_label = "SSS"
			_rank_bg = Color(0.98, 0.26, 0.34)
			_rank_rim = Color(1.0, 0.84, 0.14)
		elif score >= 45000:
			_rank_label = "SS"
			_rank_bg = Color(0.98, 0.58, 0.08)
			_rank_rim = Color(1.0, 0.90, 0.24)
		elif score >= 20000:
			_rank_label = "S"
			_rank_bg = Color(0.62, 0.26, 0.96)
			_rank_rim = Color(0.92, 0.72, 1.0)
		elif score >= 8000:
			_rank_label = "A"
			_rank_bg = Color(0.16, 0.58, 0.98)
			_rank_rim = Color(0.68, 0.90, 1.0)
		else:
			_rank_label = "B"
			_rank_bg = Color(0.24, 0.72, 0.36)
			_rank_rim = Color(0.74, 0.98, 0.62)

		var pct := area_ratio * 100.0
		if _is_infinite_mode:
			_stars = 3 if score >= 20000 else (2 if score >= 8000 else 1)
		elif _is_victory:
			_stars = 3 if time_left_bonus >= 15.0 else 2
		elif pct >= 70.0:
			_stars = 2
		else:
			_stars = 1
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_anim_elapsed += delta

		var cx := size.x * 0.5
		if _is_infinite_mode:
			if not _rank_impacted and _anim_elapsed >= 0.36:
				_rank_impacted = true
				_rank_ring_t = 0.0
				star_landed.emit(2 if _rank_label in ["S", "SS", "SSS"] else 1)
				_spawn_star_burst(Vector2(size.x * 0.23, size.y * 0.24), 22 if _rank_label in ["SS", "SSS"] else 15)
			if _rank_ring_t >= 0.0:
				_rank_ring_t += delta * 2.2
				if _rank_ring_t >= 1.0:
					_rank_ring_t = -1.0
		else:
			var star_y := size.y * 0.255
			var star_offsets: Array[Vector2] = [Vector2(-92.0, 12.0), Vector2(0.0, -10.0), Vector2(92.0, 12.0)]
			for i in range(_stars):
				var start_delay := 0.22 + float(i) * 0.36
				var impact_time := start_delay + 0.16
				if not _star_impacted[i] and _anim_elapsed >= impact_time:
					_star_impacted[i] = true
					_star_ring_t[i] = 0.0
					star_landed.emit(i)
					_spawn_star_burst(Vector2(cx, star_y) + star_offsets[i], 14 if i < 2 else 20)

			for i in range(3):
				if _star_ring_t[i] >= 0.0:
					_star_ring_t[i] += delta * 2.4
					if _star_ring_t[i] >= 1.0:
						_star_ring_t[i] = -1.0

		var idx := _sparkles.size() - 1
		while idx >= 0:
			var sp: Dictionary = _sparkles[idx]
			sp["life"] = float(sp["life"]) - delta
			if float(sp["life"]) <= 0.0:
				_sparkles.remove_at(idx)
			else:
				sp["pos"] = Vector2(sp["pos"]) + Vector2(sp["vel"]) * delta
				sp["vel"] = Vector2(sp["vel"]) * maxf(0.0, 1.0 - delta * 3.8) + Vector2(0.0, 95.0 * delta)
			idx -= 1

		queue_redraw()

	func _spawn_star_burst(origin: Vector2, count: int) -> void:
		var cols := [Color(1.0, 0.92, 0.28), Color(1.0, 0.68, 0.12), Color(1.0, 1.0, 0.90), Color(1.0, 0.48, 0.66)]
		for k in range(count):
			var a := (TAU / float(count)) * float(k) + randf_range(-0.2, 0.2)
			var spd := randf_range(75.0, 195.0)
			_sparkles.append({
				"pos": origin,
				"vel": Vector2(cos(a), sin(a)) * spd + Vector2(0.0, -35.0),
				"col": cols[k % cols.size()],
				"size": randf_range(3.5, 7.2),
				"life": randf_range(0.45, 0.78),
				"max_life": 0.78,
			})

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 100.0 or h < 100.0:
			return

		var font := cute_font if cute_font != null else ThemeDB.fallback_font
		var cx := w * 0.5
		var t := Time.get_ticks_msec() * 0.001

		# 1. Soft ground shadow behind cartoon parchment panel
		_draw_rounded_rect(Rect2(6.0, 26.0, w - 12.0, h - 20.0), 30.0, Color(0.05, 0.14, 0.03, 0.36))

		# 2. Outer leafy-green 3D cartoon frame + warm wood lip
		_draw_rounded_rect(Rect2(0.0, 22.0, w, h - 22.0), 30.0, Color(0.24, 0.50, 0.10))
		_draw_rounded_rect(Rect2(0.0, 16.0, w, h - 22.0), 30.0, Color(0.40, 0.78, 0.18))
		_draw_rounded_rect_outline(Rect2(0.0, 16.0, w, h - 22.0), 30.0, Color(0.18, 0.36, 0.06), 4.0)

		# 3. Warm cream inner parchment panel
		var inner := Rect2(11.0, 27.0, w - 22.0, h - 44.0)
		_draw_rounded_rect(inner, 22.0, Color(1.0, 0.97, 0.87))
		_draw_rounded_rect_outline(inner, 22.0, Color(0.92, 0.82, 0.58), 2.5)

		# 4. Top Glossy Sunshine-Orange Ribbon Header with AI "割草大丰收" art lettering!
		var rib_w := w * 0.74
		var rib_h := 60.0
		var rib_r := Rect2(cx - rib_w * 0.5, -10.0, rib_w, rib_h)
		draw_colored_polygon(PackedVector2Array([
			Vector2(rib_r.position.x - 18.0, rib_r.position.y + 10.0),
			Vector2(rib_r.position.x + 14.0, rib_r.position.y + 10.0),
			Vector2(rib_r.position.x + 14.0, rib_r.end.y - 2.0),
			Vector2(rib_r.position.x - 18.0, rib_r.end.y - 2.0),
			Vector2(rib_r.position.x - 6.0, rib_r.get_center().y + 4.0),
		]), Color(0.84, 0.44, 0.04))
		draw_colored_polygon(PackedVector2Array([
			Vector2(rib_r.end.x + 18.0, rib_r.position.y + 10.0),
			Vector2(rib_r.end.x - 14.0, rib_r.position.y + 10.0),
			Vector2(rib_r.end.x - 14.0, rib_r.end.y - 2.0),
			Vector2(rib_r.end.x + 18.0, rib_r.end.y - 2.0),
			Vector2(rib_r.end.x + 6.0, rib_r.get_center().y + 4.0),
		]), Color(0.84, 0.44, 0.04))
		_draw_rounded_rect(Rect2(rib_r.position.x, rib_r.position.y + 4.0, rib_w, rib_h), 30.0, Color(0.80, 0.40, 0.02))
		_draw_rounded_rect(rib_r, 30.0, Color(1.0, 0.72, 0.12))
		_draw_rounded_rect(Rect2(rib_r.position.x + 10.0, rib_r.position.y + 4.0, rib_w - 20.0, rib_h * 0.34), 12.0, Color(1.0, 0.96, 0.72, 0.55))
		_draw_rounded_rect_outline(rib_r, 30.0, Color(0.38, 0.18, 0.03), 3.4)

		var rib_txt := "割草大丰收" if _is_infinite_mode else (("第%d关 通关!" % _stage_level) if _is_victory else "差一点过关")
		draw_string_outline(font, Vector2(rib_r.position.x, rib_r.position.y + 42.0), rib_txt, HORIZONTAL_ALIGNMENT_CENTER, rib_w, 30, 5, Color(1.0, 0.96, 0.74, 0.7))
		draw_string(font, Vector2(rib_r.position.x, rib_r.position.y + 42.0), rib_txt, HORIZONTAL_ALIGNMENT_CENTER, rib_w, 30, Color(0.28, 0.13, 0.02))

		# 5 & 6. Infinite Roguelite Rating (Rank Stamp + Score + Build Title + Acquired Skill Wall!) vs Classic Stars
		var count_t := ease(clampf(_anim_elapsed / 0.85, 0.0, 1.0), 0.3)
		var shown_score := int(round(float(_score) * count_t))
		var score_str := "%d" % shown_score

		if _is_infinite_mode:
			# --- A. Bold Slam-In Rank Medallion (B / A / S / SS / SSS) on Left ---
			var rank_c := Vector2(w * 0.23, h * 0.24)
			var base_r := 46.0
			if _rank_ring_t >= 0.0:
				var ring_r := base_r * (0.7 + 0.95 * ease(_rank_ring_t, 0.35))
				var ring_a := clampf(1.0 - _rank_ring_t, 0.0, 1.0)
				draw_arc(rank_c, ring_r, 0.0, TAU, 36, Color(_rank_rim.r, _rank_rim.g, _rank_rim.b, ring_a * 0.90), 5.0 * ring_a, true)

			var r_lt := _anim_elapsed - 0.18
			if r_lt > 0.0:
				var r_scale := 1.0
				var r_rot := -0.08
				if r_lt < 0.18:
					var p := r_lt / 0.18
					r_scale = lerpf(2.35, 0.86, p * p)
					r_rot = lerpf(-0.36, -0.04, p)
				elif r_lt < 0.34:
					var p := (r_lt - 0.18) / 0.16
					r_scale = lerpf(0.86, 1.12, ease(p, 0.4))
					r_rot = lerpf(-0.04, -0.09, p)
				elif r_lt < 0.48:
					var p := (r_lt - 0.34) / 0.14
					r_scale = lerpf(1.12, 1.0, p)
					r_rot = lerpf(-0.09, -0.07, p)
				else:
					r_scale = 1.0 + 0.028 * sin(t * 4.2)
					r_rot = -0.07 + 0.02 * sin(t * 2.8)

				draw_set_transform(rank_c, r_rot, Vector2(r_scale, r_scale))
				# Warm drop shadow + outer metallic rim + glossy inner emblem
				draw_circle(Vector2(0.0, 5.0), base_r + 4.0, Color(0.24, 0.12, 0.02, 0.28))
				draw_circle(Vector2.ZERO, base_r + 5.0, Color(0.28, 0.14, 0.04))
				draw_circle(Vector2.ZERO, base_r + 1.5, _rank_rim)
				draw_circle(Vector2.ZERO, base_r - 5.5, _rank_bg)
				draw_arc(Vector2.ZERO, base_r - 1.5, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.42), 2.0, true)
				draw_circle(Vector2(-10.0, -16.0), 11.0, Color(1.0, 1.0, 1.0, 0.24))
				var rk_fs := 32 if _rank_label.length() >= 3 else (38 if _rank_label.length() == 2 else 46)
				draw_string_outline(font, Vector2(-base_r, rk_fs * 0.36), _rank_label, HORIZONTAL_ALIGNMENT_CENTER, base_r * 2.0, rk_fs, 6, Color(0.24, 0.08, 0.02))
				draw_string(font, Vector2(-base_r, rk_fs * 0.36), _rank_label, HORIZONTAL_ALIGNMENT_CENTER, base_r * 2.0, rk_fs, Color(1.0, 0.99, 0.92))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

			# --- B. Right Column: Big Score + NEW! Badge + Build Archetype Pill ---
			var right_x := w * 0.39
			var right_w := w * 0.56
			var score_y := h * 0.245
			var sc_fs := 48 if score_str.length() <= 5 else (42 if score_str.length() == 6 else 36)
			draw_string(font, Vector2(right_x, score_y + 3.0), score_str, HORIZONTAL_ALIGNMENT_CENTER, right_w, sc_fs, Color(0.42, 0.18, 0.02, 0.22))
			draw_string(font, Vector2(right_x, score_y), score_str, HORIZONTAL_ALIGNMENT_CENTER, right_w, sc_fs, Color(0.96, 0.46, 0.04))

			# Subtitle: NEW! badge or best score hint
			if _is_new_record and _anim_elapsed >= 0.55:
				var np := 1.0 + 0.04 * sin(t * 7.0)
				var nr_w := 98.0 * np
				var nr_r := Rect2(right_x + (right_w - nr_w) * 0.5, score_y + 10.0, nr_w, 24.0)
				_draw_rounded_rect(nr_r, 12.0, Color(1.0, 0.34, 0.30))
				_draw_rounded_rect_outline(nr_r, 12.0, Color(0.48, 0.10, 0.08), 2.0)
				draw_string(font, Vector2(nr_r.position.x, nr_r.position.y + 17.5), "刷新纪录!", HORIZONTAL_ALIGNMENT_CENTER, nr_w, 14, Color(1.0, 0.98, 0.86))
			else:
				var best_str := "历史最高 %d" % _best_score
				draw_string(font, Vector2(right_x, score_y + 26.0), best_str, HORIZONTAL_ALIGNMENT_CENTER, right_w, 15, Color(0.56, 0.38, 0.18))

			# Build Archetype Title Pill centered across full card width
			var title_str := _build_title if not _build_title.is_empty() else ("【割草新秀 · Lv.%d】" % _stage_level)
			var bp_w := w - 54.0
			var bp_r := Rect2(27.0, h * 0.355, bp_w, 34.0)
			_draw_rounded_rect(bp_r, 17.0, Color(0.96, 0.86, 0.62))
			_draw_rounded_rect_outline(bp_r, 17.0, Color(0.84, 0.62, 0.24), 2.0)
			draw_string(font, Vector2(bp_r.position.x, bp_r.position.y + 24.0), title_str, HORIZONTAL_ALIGNMENT_CENTER, bp_w, 18, Color(0.42, 0.18, 0.03))

			# --- C. Acquired Skill Build Wall (Top 6 Skills with Lv.X badges!) ---
			var wall_r := Rect2(24.0, h * 0.435, w - 48.0, h * 0.18)
			_draw_rounded_rect(wall_r, 18.0, Color(0.96, 0.90, 0.76))
			_draw_rounded_rect_outline(wall_r, 18.0, Color(0.88, 0.78, 0.56), 2.0)
			draw_string(font, Vector2(wall_r.position.x, wall_r.position.y + 20.0), "本局流派技能", HORIZONTAL_ALIGNMENT_CENTER, wall_r.size.x, 14, Color(0.52, 0.34, 0.14))

			if _build_skills.is_empty():
				draw_string(font, Vector2(wall_r.position.x, wall_r.position.y + wall_r.size.y * 0.66), "割草热身中 · 下局冲刺更高评级!", HORIZONTAL_ALIGNMENT_CENTER, wall_r.size.x, 16, Color(0.62, 0.48, 0.28))
			else:
				var shown_n := mini(_build_skills.size(), 6)
				var slot_sz := 48.0
				var gap_x := minf(12.0, (wall_r.size.x - 24.0 - float(shown_n) * slot_sz) / float(maxi(shown_n - 1, 1)))
				var row_w := float(shown_n) * slot_sz + float(maxi(shown_n - 1, 0)) * gap_x
				var sx0 := wall_r.get_center().x - row_w * 0.5
				var sy := wall_r.position.y + 28.0
				for si in range(shown_n):
					var sk: Dictionary = _build_skills[si]
					var s_acc: Color = sk.get("accent", Color(0.24, 0.70, 0.36))
					var s_lv: int = int(sk.get("level", 1))
					var s_key: String = String(sk.get("icon", "blade"))
					var sc := Vector2(sx0 + float(si) * (slot_sz + gap_x) + slot_sz * 0.5, sy + slot_sz * 0.5)
					draw_circle(sc + Vector2(0.0, 2.0), slot_sz * 0.48, Color(0.30, 0.18, 0.06, 0.22))
					draw_circle(sc, slot_sz * 0.48, s_acc)
					draw_circle(sc, slot_sz * 0.41, Color(1.0, 0.99, 0.94))
					var s_tex: Texture2D = icon_cache.get(s_key, null)
					if s_tex != null:
						var ic_s := slot_sz * 0.68
						draw_texture_rect(s_tex, Rect2(sc.x - ic_s * 0.5, sc.y - ic_s * 0.5, ic_s, ic_s), false)
					# Compact Lv.X badge tucked below circle
					var lv_r := Rect2(sc.x - 20.0, sc.y + slot_sz * 0.30, 40.0, 17.0)
					_draw_rounded_rect(lv_r, 8.5, s_acc.darkened(0.12))
					draw_string(font, Vector2(lv_r.position.x, lv_r.position.y + 13.0), "Lv.%d" % s_lv, HORIZONTAL_ALIGNMENT_CENTER, lv_r.size.x, 11, Color.WHITE)
		else:
			# Classic 3-Star Layout (kept for non-infinite compatibility)
			var star_y := h * 0.255
			var star_offsets: Array[Vector2] = [Vector2(-92.0, 12.0), Vector2(0.0, -10.0), Vector2(92.0, 12.0)]
			var star_sizes: Array[float] = [84.0, 108.0, 84.0]
			var star_tilts: Array[float] = [-0.15, 0.0, 0.15]

			for i in range(3):
				var sc_pos: Vector2 = Vector2(cx, star_y) + star_offsets[i]
				var base_sz: float = star_sizes[i]
				var tilt: float = star_tilts[i]

				if star_empty_tex != null:
					draw_set_transform(sc_pos, tilt, Vector2.ONE)
					draw_texture_rect(star_empty_tex, Rect2(-base_sz * 0.5, -base_sz * 0.5, base_sz, base_sz), false, Color.WHITE)
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

				if _star_ring_t[i] >= 0.0:
					var rt: float = _star_ring_t[i]
					var ring_r := base_sz * (0.35 + 0.55 * ease(rt, 0.35))
					var ring_a := clampf(1.0 - rt, 0.0, 1.0)
					draw_arc(sc_pos, ring_r, 0.0, TAU, 32, Color(1.0, 0.86, 0.20, ring_a * 0.85), 4.5 * ring_a, true)

				if i < _stars and star_gold_tex != null:
					var delay := 0.22 + float(i) * 0.36
					var lt := _anim_elapsed - delay
					if lt > 0.0:
						var star_scale := 1.0
						var star_alpha := 1.0
						var extra_rot := 0.0
						if lt < 0.16:
							var p := lt / 0.16
							star_scale = lerpf(2.45, 0.85, p * p)
							star_alpha = clampf(p * 2.5, 0.0, 1.0)
							extra_rot = lerpf(-0.42, 0.06, p)
						elif lt < 0.30:
							var p := (lt - 0.16) / 0.14
							star_scale = lerpf(0.85, 1.14, ease(p, 0.4))
							extra_rot = lerpf(0.06, -0.03, p)
						elif lt < 0.44:
							var p := (lt - 0.30) / 0.14
							star_scale = lerpf(1.14, 1.0, p)
							extra_rot = lerpf(-0.03, 0.0, p)
						else:
							star_scale = 1.0 + 0.025 * sin(t * 3.8 + float(i) * 1.1)

						var draw_sz := base_sz * star_scale
						draw_set_transform(sc_pos + Vector2(0.0, 4.0), tilt + extra_rot, Vector2.ONE)
						draw_texture_rect(star_gold_tex, Rect2(-draw_sz * 0.5, -draw_sz * 0.5, draw_sz, draw_sz), false, Color(0.32, 0.18, 0.02, 0.20 * star_alpha))
						draw_set_transform(sc_pos, tilt + extra_rot, Vector2.ONE)
						draw_texture_rect(star_gold_tex, Rect2(-draw_sz * 0.5, -draw_sz * 0.5, draw_sz, draw_sz), false, Color(1.0, 1.0, 1.0, star_alpha))
						draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

			var score_y := h * 0.485
			draw_string(font, Vector2(0.0, score_y + 20.0), score_str, HORIZONTAL_ALIGNMENT_CENTER, w, 62, Color(0.42, 0.18, 0.02, 0.22))
			draw_string(font, Vector2(0.0, score_y + 17.0), score_str, HORIZONTAL_ALIGNMENT_CENTER, w, 62, Color(0.96, 0.46, 0.04))

			if _is_new_record and _anim_elapsed >= 0.65:
				var np := 1.0 + 0.05 * sin(t * 7.0)
				var nr_w := 86.0 * np
				var nr_r := Rect2(cx - nr_w * 0.5, score_y + 26.0, nr_w, 26.0)
				_draw_rounded_rect(nr_r, 13.0, Color(1.0, 0.36, 0.32))
				_draw_rounded_rect_outline(nr_r, 13.0, Color(0.48, 0.10, 0.08), 2.2)
				draw_string(font, Vector2(nr_r.position.x, nr_r.position.y + 19.0), "NEW!", HORIZONTAL_ALIGNMENT_CENTER, nr_w, 16, Color(1.0, 0.98, 0.84))

		for sp in _sparkles:
			var a := clampf(float(sp["life"]) / float(sp["max_life"]), 0.0, 1.0)
			var c: Color = sp["col"]
			c.a = a
			draw_circle(sp["pos"], float(sp["size"]) * (0.35 + 0.65 * a), c)

		# 7. Three Clean, Airy Square Peach-Cream Reward Tiles
		var tile_gap := 14.0
		var pad_x := 28.0
		var tile_w := (w - pad_x * 2.0 - tile_gap * 2.0) / 3.0
		var tile_h := tile_w * 1.06
		var tile_y := h * 0.652

		var left_val := ("Lv.%d" % _stage_level) if _is_infinite_mode else (("清%d关" % _yards_cleared) if _yards_cleared > 0 else ("%.0f%%" % (_area_ratio * 100.0)))
		var tiles := [
			{"tex": tex_grass, "val": left_val, "col": Color(0.20, 0.56, 0.12)},
			{"tex": tex_flower, "val": "×%d" % _flowers, "col": Color(0.88, 0.22, 0.50)},
			{"tex": tex_coin if tex_coin != null else tex_crown, "val": "+%d" % _earned_coins, "col": Color(0.76, 0.38, 0.04)},
		]

		for i in range(3):
			var tx := pad_x + float(i) * (tile_w + tile_gap)
			var tr := Rect2(tx, tile_y, tile_w, tile_h)
			# Soft peach-beige tile card matching Image 2
			_draw_rounded_rect(Rect2(tr.position.x, tr.position.y + 3.0, tr.size.x, tr.size.y), 20.0, Color(0.88, 0.76, 0.58))
			_draw_rounded_rect(tr, 20.0, Color(0.98, 0.91, 0.78))
			_draw_rounded_rect_outline(tr, 20.0, Color(0.92, 0.80, 0.60), 2.0)

			var ic_tex: Texture2D = tiles[i]["tex"]
			if ic_tex != null:
				var ic_sz := tile_w * 0.62
				var ix := tr.get_center().x - ic_sz * 0.5
				var iy := tr.position.y + tile_h * 0.09
				draw_texture_rect(ic_tex, Rect2(ix, iy, ic_sz, ic_sz), false)

			# Crisp plump rounded value cleanly tucked at bottom of tile!
			var val_str: String = tiles[i]["val"]
			var val_col: Color = tiles[i]["col"]
			var v_sz := 23 if val_str.length() <= 4 else 19
			var vy := tr.end.y - 10.0
			draw_string(font, Vector2(tr.position.x, vy + 1.5), val_str, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, v_sz, Color(1.0, 0.98, 0.90))
			draw_string(font, Vector2(tr.position.x, vy), val_str, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, v_sz, val_col)

	func _draw_rounded_rect(rect: Rect2, radius: float, col: Color) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.set_corner_radius_all(int(radius))
		draw_style_box(sb, rect)

	func _draw_rounded_rect_outline(rect: Rect2, radius: float, col: Color, width: float) -> void:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = col
		sb.set_border_width_all(int(ceil(width)))
		sb.set_corner_radius_all(int(radius))
		draw_style_box(sb, rect)


# ==============================================================================
# START SCREEN GOLDEN CROWN HIGH-SCORE BADGE (Icon + Number, Zero Words!)
# ==============================================================================
class CrownScoreBadge extends Control:
	var cute_font: Font = null
	var tex_crown: Texture2D = null
	var _score: int = 0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_score(val: int) -> void:
		_score = val
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40.0 or h < 20.0:
			return
		var r := h * 0.5
		var font := cute_font if cute_font != null else ThemeDB.fallback_font

		# Soft shadow + green pill with warm golden border
		_draw_capsule(Rect2(2.0, 4.0, w - 4.0, h), r, Color(0.06, 0.16, 0.03, 0.30))
		_draw_capsule(Rect2(0.0, 0.0, w, h), r, Color(0.11, 0.28, 0.08, 0.86))
		_draw_capsule_outline(Rect2(0.0, 0.0, w, h), r, Color(1.0, 0.88, 0.36, 0.95), 3.0)

		# Real glossy AI golden crown icon on left!
		if tex_crown != null:
			var ic_sz := h * 0.78
			draw_texture_rect(tex_crown, Rect2(14.0, (h - ic_sz) * 0.5 - 1.0, ic_sz, ic_sz), false)

		# Big crisp plump rounded score number
		var txt := "%d" % _score
		draw_string(font, Vector2(56.0, h * 0.5 + 11.0), txt, HORIZONTAL_ALIGNMENT_CENTER, w - 72.0, 30, Color(1.0, 0.96, 0.72))

	func _draw_capsule(rect: Rect2, radius: float, col: Color) -> void:
		var r := minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_circle(lc, r, col, true, -1.0, true)
		draw_circle(rc, r, col, true, -1.0, true)
		if rc.x > lc.x:
			draw_rect(Rect2(lc.x, rect.position.y, rc.x - lc.x, rect.size.y), col)

	func _draw_capsule_outline(rect: Rect2, radius: float, col: Color, width: float) -> void:
		var r := minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_arc(lc, r, PI * 0.5, PI * 1.5, 16, col, width, true)
		draw_arc(rc, r, -PI * 0.5, PI * 0.5, 16, col, width, true)
		draw_line(Vector2(lc.x, rect.position.y), Vector2(rc.x, rect.position.y), col, width, true)
		draw_line(Vector2(lc.x, rect.end.y), Vector2(rc.x, rect.end.y), col, width, true)


# ==============================================================================
# GLOSSY CIRCULAR BACK / HOME BUTTON (Matches Reference Image 3 & 4!)
# ==============================================================================
class RoundBackButton extends Button:
	var _press_anim: float = 0.0

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", empty)
		add_theme_stylebox_override("hover", empty)
		add_theme_stylebox_override("pressed", empty)
		add_theme_stylebox_override("focus", empty)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var target := 1.0 if is_pressed() else 0.0
		var nv := lerpf(_press_anim, target, minf(delta * 18.0, 1.0))
		if absf(nv - _press_anim) > 0.002:
			_press_anim = nv
			queue_redraw()

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.44
		var c := Vector2(size.x * 0.5, size.y * 0.5 - 2.0 + _press_anim * 3.5)
		# Soft shadow + 3D deep sky-blue lip
		draw_circle(c + Vector2(0.0, 7.0 - _press_anim * 2.5), r, Color(0.06, 0.16, 0.08, 0.30))
		draw_circle(c + Vector2(0.0, 4.5 - _press_anim * 3.0), r, Color(0.08, 0.44, 0.78))
		# Glossy sky-blue circle body
		draw_circle(c, r, Color(0.22, 0.72, 0.98))
		draw_circle(c + Vector2(0.0, -r * 0.14), r * 0.80, Color(0.42, 0.84, 1.0))
		draw_arc(c, r, 0.0, TAU, 32, Color(0.10, 0.40, 0.70), 2.8, true)
		# Jelly shine highlight on upper-left
		draw_circle(c + Vector2(-r * 0.38, -r * 0.38), r * 0.22, Color(1.0, 1.0, 1.0, 0.78))
		# Clean chunky white back arrow icon
		var s := r * 0.48
		var arrow := PackedVector2Array([
			c + Vector2(-s, 0.0),
			c + Vector2(-s * 0.05, -s * 0.82),
			c + Vector2(-s * 0.05, -s * 0.34),
			c + Vector2(s * 0.95, -s * 0.34),
			c + Vector2(s * 0.95, s * 0.34),
			c + Vector2(-s * 0.05, s * 0.34),
			c + Vector2(-s * 0.05, s * 0.82),
		])
		draw_colored_polygon(arrow, Color(1.0, 1.0, 0.96))


# ==============================================================================
# CARTOON MINIMAP (Warm wooden frame matching game aesthetic!)
# ==============================================================================
class MinimapWidget extends Control:
	var cute_font: Font = null
	var _tex: Texture2D = null
	var _field_size: Vector2 = Vector2(608, 832)
	var _mower_pos: Vector2 = Vector2.ZERO
	var _mower_angle: float = 0.0
	var _flowers: Array = []
	var _boosts: Array = []
	var _animals: Array = []
	var _yard_level: int = 1

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_data(tex: Texture2D, fsize: Vector2, mpos: Vector2, mang: float, flowers: Array, boosts: Array, animals: Array, yard_level: int = 1) -> void:
		_tex = tex
		_field_size = fsize
		_mower_pos = mpos
		_mower_angle = mang
		_flowers = flowers
		_boosts = boosts
		_animals = animals
		_yard_level = yard_level
		queue_redraw()

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		# Warm wooden frame + shadow
		draw_rect(rect.grow(5.5), Color(0.22, 0.13, 0.04, 0.90))
		draw_rect(rect.grow(3.0), Color(0.96, 0.84, 0.54, 0.95))
		if _tex != null:
			draw_texture_rect(_tex, rect, false)

		var sx := size.x / maxf(_field_size.x, 1.0)
		var sy := size.y / maxf(_field_size.y, 1.0)

		for a in _animals:
			if is_instance_valid(a):
				var p := Vector2(a.global_position.x * sx, a.global_position.y * sy)
				draw_circle(p, 2.6, a.get_minimap_color())

		var pulse := 3.2 + 1.2 * sin(Time.get_ticks_msec() * 0.01)
		for fl in _flowers:
			if is_instance_valid(fl):
				var p := Vector2(fl.global_position.x * sx, fl.global_position.y * sy)
				draw_circle(p, pulse, Color(1.0, 0.92, 0.22, 0.95))

		for bp in _boosts:
			if is_instance_valid(bp):
				var p := Vector2(bp.global_position.x * sx, bp.global_position.y * sy)
				draw_circle(p, pulse, Color(0.28, 0.92, 1.0, 0.98))

		var mp := Vector2(_mower_pos.x * sx, _mower_pos.y * sy)
		draw_circle(mp, 4.6, Color(1.0, 0.22, 0.18))
		draw_arc(mp, 4.8, 0.0, TAU, 16, Color.WHITE, 1.5, false)
		var tip := mp + Vector2.from_angle(_mower_angle) * 6.5
		draw_line(mp, tip, Color.WHITE, 1.8, false)

		draw_rect(rect, Color(0.36, 0.20, 0.05, 0.95), false, 2.0)

		# Compact yard level tag tucked cleanly below the wooden frame
		var badge_w := size.x + 4.0
		var badge_h := 22.0
		var br := Rect2(-2.0, size.y + 7.0, badge_w, badge_h)
		draw_rect(br, Color(0.26, 0.15, 0.05, 0.92))
		draw_rect(br, Color(0.96, 0.84, 0.54, 0.95), false, 1.8)
		var font := cute_font if cute_font != null else ThemeDB.fallback_font
		var map_tag := "无限地图" if _yard_level <= 0 else ("第%d关" % _yard_level)
		draw_string(font, Vector2(br.position.x, br.position.y + 16.5), map_tag, HORIZONTAL_ALIGNMENT_CENTER, br.size.x, 15, Color(1.0, 0.96, 0.80))


# ==============================================================================
# GLOSSY JELLY CAPSULE BUTTON (Supports either AI art texture or cute font text!)
# ==============================================================================
class GlossyStartButton extends Button:
	var art_texture: Texture2D = null
	var cute_font: Font = null
	var font_size_override: int = 38
	var _press_anim: float = 0.0
	var _appear_t: float = 0.0

	func play_appear() -> void:
		_appear_t = 0.0

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", empty)
		add_theme_stylebox_override("hover", empty)
		add_theme_stylebox_override("pressed", empty)
		add_theme_stylebox_override("focus", empty)
		add_theme_color_override("font_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))

	var _redraw_accum: float = 0.0

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var prev_a := _appear_t
		_appear_t = minf(1.0, _appear_t + delta * 3.8)
		var target := 1.0 if is_pressed() else 0.0
		var prev_p := _press_anim
		_press_anim = lerpf(_press_anim, target, minf(delta * 18.0, 1.0))
		_redraw_accum += delta
		var step := 0.05 if OS.has_feature("web") else 0.025
		if _appear_t != prev_a or absf(_press_anim - prev_p) > 0.002 or _redraw_accum >= step:
			_redraw_accum = 0.0
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 10.0 or h < 10.0:
			return

		var t := Time.get_ticks_msec() * 0.001
		var pop_in := 1.0
		if _appear_t < 1.0:
			if _appear_t < 0.65:
				pop_in = lerpf(0.72, 1.06, ease(_appear_t / 0.65, 0.35))
			else:
				pop_in = lerpf(1.06, 1.0, (_appear_t - 0.65) / 0.35)
		var breathe := pop_in * (1.0 + 0.012 * sin(t * 3.0) * (1.0 - _press_anim))
		var cx := w * 0.5
		var cy := h * 0.5
		var bw := w * breathe
		var bh := (h - 8.0) * breathe
		var x0 := cx - bw * 0.5
		var y0 := cy - bh * 0.5 - 3.0 + _press_anim * 4.0
		var r := bh * 0.5

		# Soft drop shadow
		_draw_capsule(Rect2(x0 + 10.0, y0 + 9.0 - _press_anim * 3.0, bw - 20.0, bh - 2.0), r - 1.0, Color(0.18, 0.34, 0.04, 0.30))
		# 3D bottom lip
		var lip_offset := 5.5 - _press_anim * 3.5
		_draw_capsule(Rect2(x0, y0 + lip_offset, bw, bh), r, Color(0.84, 0.44, 0.02))
		# Warm orange-gold jelly body
		_draw_capsule(Rect2(x0, y0, bw, bh), r, Color(1.0, 0.62, 0.02))
		_draw_capsule(Rect2(x0 + 2.0, y0 + 1.5, bw - 4.0, bh * 0.82), r * 0.86, Color(1.0, 0.76, 0.10))
		_draw_capsule(Rect2(x0 + 4.0, y0 + 2.5, bw - 8.0, bh * 0.56), r * 0.64, Color(1.0, 0.88, 0.28))
		_draw_capsule_outline(Rect2(x0, y0, bw, bh), r, Color(0.92, 0.54, 0.05, 0.65), 2.2)

		# Top glossy sheen & left jelly highlights
		_draw_capsule(Rect2(x0 + r * 0.55, y0 + 4.0, bw - r * 1.1, bh * 0.18), bh * 0.09, Color(1.0, 0.99, 0.84, 0.58))
		draw_set_transform(Vector2(x0 + r * 0.58, y0 + r * 0.42), -0.42, Vector2(1.45, 0.62))
		draw_circle(Vector2.ZERO, r * 0.26, Color(1.0, 1.0, 0.95, 0.86))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_circle(Vector2(x0 + r * 0.30, y0 + r * 0.76), r * 0.09, Color(1.0, 1.0, 0.95, 0.78))
		draw_set_transform(Vector2(x0 + bw - r * 0.55, y0 + r * 0.42), 0.42, Vector2(1.2, 0.5))
		draw_circle(Vector2.ZERO, r * 0.20, Color(1.0, 0.99, 0.86, 0.45))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Either AI glossy art lettering OR cute_font text
		if art_texture != null:
			var tex_sz := art_texture.get_size()
			var max_tw := bw * 0.62
			var max_th := bh * 0.64
			var s := minf(max_tw / maxf(tex_sz.x, 1.0), max_th / maxf(tex_sz.y, 1.0))
			var tw := tex_sz.x * s
			var th := tex_sz.y * s
			var tx := cx - tw * 0.5
			var ty := y0 + (bh - th) * 0.5 - 1.0
			draw_texture_rect(art_texture, Rect2(tx, ty + 2.0, tw, th), false, Color(1.0, 0.96, 0.64, 0.35))
			draw_texture_rect(art_texture, Rect2(tx, ty, tw, th), false, Color.WHITE)
		else:
			var font := cute_font if cute_font != null else ThemeDB.fallback_font
			var ty := y0 + bh * 0.5 + float(font_size_override) * 0.34
			draw_string(font, Vector2(x0, ty + 2.0), text, HORIZONTAL_ALIGNMENT_CENTER, bw, font_size_override, Color(1.0, 0.96, 0.68, 0.65))
			draw_string(font, Vector2(x0, ty), text, HORIZONTAL_ALIGNMENT_CENTER, bw, font_size_override, Color(0.26, 0.13, 0.02))

	func _draw_capsule(rect: Rect2, radius: float, col: Color) -> void:
		var r := minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_circle(lc, r, col, true, -1.0, true)
		draw_circle(rc, r, col, true, -1.0, true)
		if rc.x > lc.x:
			draw_rect(Rect2(lc.x, rect.position.y, rc.x - lc.x, rect.size.y), col)

	func _draw_capsule_outline(rect: Rect2, radius: float, col: Color, width: float) -> void:
		var r := minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_arc(lc, r, PI * 0.5, PI * 1.5, 20, col, width, true)
		draw_arc(rc, r, -PI * 0.5, PI * 0.5, 20, col, width, true)
		draw_line(Vector2(lc.x, rect.position.y), Vector2(rc.x, rect.position.y), col, width, true)
		draw_line(Vector2(lc.x, rect.end.y), Vector2(rc.x, rect.end.y), col, width, true)

class HomeDragCue extends Control:
	var cute_font: Font

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	var _redraw_accum: float = 0.0

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_redraw_accum += delta
		if _redraw_accum >= 0.04:
			_redraw_accum = 0.0
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 20.0 or h < 20.0:
			return
		var t := Time.get_ticks_msec() * 0.001
		var cx := w * 0.5
		var ring_y := h * 0.42
		var track_rx := 52.0
		var ring_r := 32.0

		# Soft figure-8 / horizontal glide path showing "drag to steer"
		var glide := sin(t * 2.5)
		var knob_pos := Vector2(cx + glide * track_rx, ring_y + sin(t * 5.0) * 6.5)

		# Subtle dotted arc track
		for i in range(9):
			var u := -1.0 + float(i) * 0.25
			var px := cx + u * track_rx
			var py := ring_y + sin(u * PI) * 5.0
			draw_circle(Vector2(px, py), 3.4, Color(1.0, 0.98, 0.86, 0.42))

		# Outer pulsing joystick halo
		var pulse := 1.0 + 0.06 * sin(t * 4.2)
		draw_circle(Vector2(cx, ring_y), ring_r * pulse, Color(0.10, 0.22, 0.06, 0.22))
		draw_arc(Vector2(cx, ring_y), ring_r * pulse, 0.0, TAU, 36, Color(1.0, 0.98, 0.88, 0.65), 3.0, true)

		# Gliding glossy golden thumb knob
		draw_circle(knob_pos + Vector2(0.0, 4.0), 22.0, Color(0.12, 0.24, 0.04, 0.30))
		draw_circle(knob_pos, 22.0, Color(0.36, 0.19, 0.04))
		draw_circle(knob_pos, 18.8, Color(1.0, 0.72, 0.10))
		draw_circle(knob_pos + Vector2(0.0, -2.0), 14.5, Color(1.0, 0.88, 0.30))
		draw_circle(knob_pos + Vector2(-5.0, -6.0), 4.6, Color(1.0, 1.0, 0.94, 0.86))

		# Ultra-concise cartoon pill label underneath: "拖动开始"
		var pill_w := 134.0
		var pill_h := 34.0
		var px0 := cx - pill_w * 0.5
		var py0 := ring_y + 44.0
		var pr := pill_h * 0.5
		_draw_pill(Rect2(px0, py0 + 3.0, pill_w, pill_h), pr, Color(0.10, 0.24, 0.05, 0.28))
		_draw_pill(Rect2(px0, py0, pill_w, pill_h), pr, Color(1.0, 0.97, 0.86, 0.94))
		_draw_pill_outline(Rect2(px0, py0, pill_w, pill_h), pr, Color(0.38, 0.22, 0.06, 0.92), 2.8)
		var font := cute_font if cute_font != null else ThemeDB.fallback_font
		draw_string(font, Vector2(px0, py0 + pill_h * 0.5 + 7.5), "拖动开始", HORIZONTAL_ALIGNMENT_CENTER, pill_w, 20, Color(0.30, 0.16, 0.04))

	func _draw_pill(rect: Rect2, r: float, col: Color) -> void:
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_circle(lc, r, col)
		draw_circle(rc, r, col)
		if rc.x > lc.x:
			draw_rect(Rect2(lc.x, rect.position.y, rc.x - lc.x, rect.size.y), col)

	func _draw_pill_outline(rect: Rect2, r: float, col: Color, width: float) -> void:
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_arc(lc, r, PI * 0.5, PI * 1.5, 16, col, width, true)
		draw_arc(rc, r, -PI * 0.5, PI * 0.5, 16, col, width, true)
		draw_line(Vector2(lc.x, rect.position.y), Vector2(rc.x, rect.position.y), col, width, true)
		draw_line(Vector2(lc.x, rect.end.y), Vector2(rc.x, rect.end.y), col, width, true)

class SoundToggleButton extends Button:
	var is_muted: bool = false
	var _press_anim: float = 0.0

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", empty)
		add_theme_stylebox_override("hover", empty)
		add_theme_stylebox_override("pressed", empty)
		add_theme_stylebox_override("focus", empty)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var target := 1.0 if is_pressed() else 0.0
		var next_val := lerpf(_press_anim, target, minf(delta * 18.0, 1.0))
		if absf(next_val - _press_anim) > 0.002:
			_press_anim = next_val
			queue_redraw()

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5 - 2.0
		if r < 6.0:
			return
		var s := r / 23.0
		var c := size * 0.5 + Vector2(0.0, _press_anim * 2.5)
		# Crisp antialiased cartoon cream-gold badge
		draw_circle(c + Vector2(0.0, 4.0 - _press_anim * 2.0), r, Color(0.14, 0.28, 0.05, 0.34), true, -1.0, true)
		draw_circle(c, r, Color(0.36, 0.20, 0.05), true, -1.0, true)
		draw_circle(c, r - 3.0 * s, Color(1.0, 0.96, 0.84) if not is_muted else Color(0.88, 0.86, 0.80), true, -1.0, true)
		draw_circle(c + Vector2(-r * 0.30, -r * 0.32), r * 0.20, Color(1.0, 1.0, 0.96, 0.72), true, -1.0, true)

		var ink := Color(0.32, 0.17, 0.04) if not is_muted else Color(0.55, 0.45, 0.38)
		# Bold scaled speaker cone
		var cone := PackedVector2Array([
			c + Vector2(-10.5, -4.8) * s,
			c + Vector2(-4.6, -4.8) * s,
			c + Vector2(2.6, -10.5) * s,
			c + Vector2(2.6, 10.5) * s,
			c + Vector2(-4.6, 4.8) * s,
			c + Vector2(-10.5, 4.8) * s,
		])
		draw_colored_polygon(cone, ink)
		if is_muted:
			draw_line(c + Vector2(5.5, -5.8) * s, c + Vector2(13.0, 5.8) * s, Color(0.88, 0.24, 0.20), 3.4 * s, true)
			draw_line(c + Vector2(13.0, -5.8) * s, c + Vector2(5.5, 5.8) * s, Color(0.88, 0.24, 0.20), 3.4 * s, true)
		else:
			draw_arc(c + Vector2(3.6, 0.0) * s, 6.8 * s, -0.72, 0.72, 16, Color(0.24, 0.66, 0.16), 3.0 * s, true)
			draw_arc(c + Vector2(3.6, 0.0) * s, 11.2 * s, -0.78, 0.78, 18, Color(0.24, 0.66, 0.16), 2.8 * s, true)


# ==============================================================================
# GLOSSY REWARDED VIDEO AD BUTTON (Fresh Meadow-Emerald Pill + Video Play Badge)
# ==============================================================================
class RewardAdButton extends Button:
	var cute_font: Font = null
	var font_size_override: int = 24
	var _press_anim: float = 0.0
	var _is_loading: bool = false

	func set_loading(loading: bool) -> void:
		_is_loading = loading
		disabled = loading
		queue_redraw()

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", empty)
		add_theme_stylebox_override("hover", empty)
		add_theme_stylebox_override("pressed", empty)
		add_theme_stylebox_override("disabled", empty)
		add_theme_stylebox_override("focus", empty)
		add_theme_color_override("font_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_disabled_color", Color(0, 0, 0, 0))

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var target := 1.0 if (is_pressed() and not disabled) else 0.0
		var next_val := lerpf(_press_anim, target, minf(delta * 18.0, 1.0))
		if absf(next_val - _press_anim) > 0.002:
			_press_anim = next_val
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40.0 or h < 20.0:
			return

		var bw := w
		var bh := h - 6.0
		var x0 := 0.0
		var y0 := 1.0 + _press_anim * 3.5
		var r := bh * 0.5

		# Soft drop shadow + 3D deep emerald lip
		_draw_capsule(Rect2(x0 + 8.0, y0 + 7.5 - _press_anim * 2.5, bw - 16.0, bh - 2.0), r - 1.0, Color(0.05, 0.20, 0.08, 0.30))
		var lip_offset := 4.8 - _press_anim * 3.0
		var lip_col := Color(0.07, 0.42, 0.20) if not _is_loading else Color(0.28, 0.38, 0.32)
		var base_col := Color(0.11, 0.66, 0.32) if not _is_loading else Color(0.42, 0.56, 0.46)
		var mid_col := Color(0.18, 0.78, 0.40) if not _is_loading else Color(0.48, 0.62, 0.52)
		var top_col := Color(0.32, 0.88, 0.52) if not _is_loading else Color(0.56, 0.68, 0.60)
		_draw_capsule(Rect2(x0, y0 + lip_offset, bw, bh), r, lip_col)
		_draw_capsule(Rect2(x0, y0, bw, bh), r, base_col)
		_draw_capsule(Rect2(x0 + 2.0, y0 + 1.5, bw - 4.0, bh * 0.80), r * 0.86, mid_col)
		_draw_capsule(Rect2(x0 + 4.0, y0 + 2.5, bw - 8.0, bh * 0.52), r * 0.62, top_col)
		_draw_capsule_outline(Rect2(x0, y0, bw, bh), r, Color(0.06, 0.36, 0.16, 0.85), 2.4)

		# Glossy top highlight
		_draw_capsule(Rect2(x0 + r * 0.55, y0 + 3.5, bw - r * 1.1, bh * 0.16), bh * 0.08, Color(0.92, 1.0, 0.94, 0.45))

		# Clean circular glossy video-play badge on the left
		var badge_rad := clampf(bh * 0.34, 14.0, 20.0)
		var bc := Vector2(x0 + clampf(r * 0.78, 22.0, 32.0) + badge_rad * 0.35, y0 + bh * 0.5)
		draw_circle(bc + Vector2(0.0, 1.8), badge_rad + 1.4, Color(0.06, 0.34, 0.14, 0.45))
		draw_circle(bc, badge_rad, Color(1.0, 0.97, 0.84))
		draw_arc(bc, badge_rad, 0.0, TAU, 24, Color(0.08, 0.44, 0.18, 0.70), 1.8, false)
		# Crisp play triangle inside video badge
		var ts := badge_rad * 0.48
		var tc := bc + Vector2(1.4, 0.0)
		var tri := PackedVector2Array([
			tc + Vector2(-ts * 0.72, -ts),
			tc + Vector2(-ts * 0.72, ts),
			tc + Vector2(ts * 1.05, 0.0),
		])
		draw_colored_polygon(tri, Color(0.09, 0.56, 0.24))

		# Crisp outlined label clearly stating reward rule
		var font := cute_font if cute_font != null else ThemeDB.fallback_font
		var label_txt := "广告加载中..." if _is_loading else text
		var text_left := bc.x + badge_rad + 8.0
		var text_w := bw - text_left - 16.0
		var fsz := int(clampf(float(font_size_override), 16.0, bh * 0.44))
		var ty := y0 + bh * 0.5 + float(fsz) * 0.35
		draw_string(font, Vector2(text_left, ty + 2.0), label_txt, HORIZONTAL_ALIGNMENT_CENTER, text_w, fsz, Color(0.05, 0.28, 0.12, 0.85))
		draw_string(font, Vector2(text_left, ty), label_txt, HORIZONTAL_ALIGNMENT_CENTER, text_w, fsz, Color(1.0, 0.99, 0.92))

	func _draw_capsule(rect: Rect2, radius: float, col: Color) -> void:
		var r := minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_circle(lc, r, col, true, -1.0, true)
		draw_circle(rc, r, col, true, -1.0, true)
		if rc.x > lc.x:
			draw_rect(Rect2(lc.x, rect.position.y, rc.x - lc.x, rect.size.y), col)

	func _draw_capsule_outline(rect: Rect2, radius: float, col: Color, width: float) -> void:
		var r := minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_arc(lc, r, PI * 0.5, PI * 1.5, 16, col, width, false)
		draw_arc(rc, r, -PI * 0.5, PI * 0.5, 16, col, width, false)
		draw_line(Vector2(lc.x, rect.position.y), Vector2(rc.x, rect.position.y), col, width, false)
		draw_line(Vector2(lc.x, rect.end.y), Vector2(rc.x, rect.end.y), col, width, false)


# ==============================================================================
# LIGHTWEIGHT NON-BLOCKING TOAST BANNER (Ad status & reward confirmation)
# ==============================================================================
class ToastBanner extends Control:
	var cute_font: Font = null
	var _msg: String = ""
	var _is_positive: bool = false
	var _timer: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_message(msg: String, is_positive: bool = false) -> void:
		_msg = msg
		_is_positive = is_positive
		_timer = 2.4
		modulate.a = 1.0
		visible = true
		queue_redraw()

	func _process(delta: float) -> void:
		if not visible:
			return
		_timer -= delta
		if _timer <= 0.0:
			visible = false
			return
		if _timer < 0.45:
			modulate.a = clampf(_timer / 0.45, 0.0, 1.0)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40.0 or h < 20.0 or _msg == "":
			return
		var r := h * 0.5
		var bg := Color(0.10, 0.52, 0.22, 0.94) if _is_positive else Color(0.24, 0.16, 0.07, 0.92)
		var border := Color(0.94, 0.98, 0.72, 0.95) if _is_positive else Color(1.0, 0.84, 0.42, 0.92)
		var lc := Vector2(r, h * 0.5)
		var rc := Vector2(w - r, h * 0.5)
		draw_circle(lc + Vector2(0.0, 3.0), r, Color(0.0, 0.0, 0.0, 0.24))
		draw_circle(rc + Vector2(0.0, 3.0), r, Color(0.0, 0.0, 0.0, 0.24))
		if rc.x > lc.x:
			draw_rect(Rect2(lc.x, 3.0, rc.x - lc.x, h), Color(0.0, 0.0, 0.0, 0.24))
		draw_circle(lc, r, bg)
		draw_circle(rc, r, bg)
		if rc.x > lc.x:
			draw_rect(Rect2(lc.x, 0.0, rc.x - lc.x, h), bg)
		draw_arc(lc, r, PI * 0.5, PI * 1.5, 14, border, 2.5, false)
		draw_arc(rc, r, -PI * 0.5, PI * 0.5, 14, border, 2.5, false)
		draw_line(Vector2(lc.x, 0.0), Vector2(rc.x, 0.0), border, 2.5, false)
		draw_line(Vector2(lc.x, h), Vector2(rc.x, h), border, 2.5, false)
		var font := cute_font if cute_font != null else ThemeDB.fallback_font
		draw_string(font, Vector2(14.0, h * 0.5 + 7.5), _msg, HORIZONTAL_ALIGNMENT_CENTER, w - 28.0, 20, Color(1.0, 0.99, 0.92))


# ==============================================================================
# GLOSSY SKY-BLUE GARAGE UPGRADE ENTRY BUTTON (with optional pulsing red dot!)
# ==============================================================================
class GarageEntryButton extends Button:
	var cute_font: Font = null
	var font_size_override: int = 21
	var show_red_dot: bool = false
	var _press_anim: float = 0.0

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", empty)
		add_theme_stylebox_override("hover", empty)
		add_theme_stylebox_override("pressed", empty)
		add_theme_stylebox_override("disabled", empty)
		add_theme_stylebox_override("focus", empty)
		add_theme_color_override("font_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_hover_color", Color(0, 0, 0, 0))
		add_theme_color_override("font_pressed_color", Color(0, 0, 0, 0))

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var target := 1.0 if is_pressed() else 0.0
		var next_val := lerpf(_press_anim, target, minf(delta * 18.0, 1.0))
		if absf(next_val - _press_anim) > 0.002 or show_red_dot:
			_press_anim = next_val
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40.0 or h < 20.0:
			return
		var bw := w
		var bh := h - 6.0
		var y0 := 1.0 + _press_anim * 3.5
		var r := bh * 0.5

		_draw_capsule(Rect2(8.0, y0 + 7.5 - _press_anim * 2.5, bw - 16.0, bh - 2.0), r - 1.0, Color(0.05, 0.14, 0.26, 0.30))
		_draw_capsule(Rect2(0.0, y0 + 4.8 - _press_anim * 3.0, bw, bh), r, Color(0.08, 0.36, 0.68))
		_draw_capsule(Rect2(0.0, y0, bw, bh), r, Color(0.16, 0.58, 0.94))
		_draw_capsule(Rect2(2.0, y0 + 1.5, bw - 4.0, bh * 0.78), r * 0.86, Color(0.28, 0.70, 0.98))
		_draw_capsule(Rect2(4.0, y0 + 2.5, bw - 8.0, bh * 0.48), r * 0.62, Color(0.46, 0.82, 1.0))
		_draw_capsule_outline(Rect2(0.0, y0, bw, bh), r, Color(0.06, 0.28, 0.56, 0.90), 2.4)

		var font := cute_font if cute_font != null else ThemeDB.fallback_font
		var fsz := int(clampf(float(font_size_override), 16.0, bh * 0.44))
		var ty := y0 + bh * 0.5 + float(fsz) * 0.35
		draw_string(font, Vector2(0.0, ty + 2.0), text, HORIZONTAL_ALIGNMENT_CENTER, bw, fsz, Color(0.05, 0.22, 0.46, 0.85))
		draw_string(font, Vector2(0.0, ty), text, HORIZONTAL_ALIGNMENT_CENTER, bw, fsz, Color(1.0, 0.99, 0.94))

		if show_red_dot:
			var pulse := 1.0 + 0.14 * sin(Time.get_ticks_msec() * 0.008)
			var dp := Vector2(bw - 10.0, y0 + 6.0)
			draw_circle(dp, 9.5 * pulse, Color(1.0, 0.98, 0.92))
			draw_circle(dp, 7.2 * pulse, Color(0.98, 0.22, 0.18))

	func _draw_capsule(rect: Rect2, radius: float, col: Color) -> void:
		var r := minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_circle(lc, r, col, true, -1.0, true)
		draw_circle(rc, r, col, true, -1.0, true)
		if rc.x > lc.x:
			draw_rect(Rect2(lc.x, rect.position.y, rc.x - lc.x, rect.size.y), col)

	func _draw_capsule_outline(rect: Rect2, radius: float, col: Color, width: float) -> void:
		var r := minf(radius, minf(rect.size.x * 0.5, rect.size.y * 0.5))
		var lc := Vector2(rect.position.x + r, rect.position.y + rect.size.y * 0.5)
		var rc := Vector2(rect.end.x - r, rect.position.y + rect.size.y * 0.5)
		draw_arc(lc, r, PI * 0.5, PI * 1.5, 16, col, width, false)
		draw_arc(rc, r, -PI * 0.5, PI * 0.5, 16, col, width, false)
		draw_line(Vector2(lc.x, rect.position.y), Vector2(rc.x, rect.position.y), col, width, false)
		draw_line(Vector2(lc.x, rect.end.y), Vector2(rc.x, rect.end.y), col, width, false)


class PauseToggleButton extends Button:
	var _press_anim: float = 0.0

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", empty)
		add_theme_stylebox_override("hover", empty)
		add_theme_stylebox_override("pressed", empty)
		add_theme_stylebox_override("focus", empty)

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var target := 1.0 if is_pressed() else 0.0
		var next_val := lerpf(_press_anim, target, minf(delta * 18.0, 1.0))
		if absf(next_val - _press_anim) > 0.002:
			_press_anim = next_val
			queue_redraw()

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5 - 2.0
		if r < 6.0:
			return
		var s := r / 23.0
		var c := size * 0.5 + Vector2(0.0, _press_anim * 2.5)
		# Crisp antialiased cream-gold cartoon round button
		draw_circle(c + Vector2(0.0, 4.0 - _press_anim * 2.0), r, Color(0.14, 0.28, 0.05, 0.34), true, -1.0, true)
		draw_circle(c, r, Color(0.36, 0.20, 0.05), true, -1.0, true)
		draw_circle(c, r - 3.0 * s, Color(1.0, 0.96, 0.84), true, -1.0, true)
		draw_circle(c + Vector2(-r * 0.30, -r * 0.32), r * 0.20, Color(1.0, 1.0, 0.96, 0.72), true, -1.0, true)

		var ink := Color(0.32, 0.17, 0.04)
		var bar_r := 3.0 * s
		var half_h := 6.2 * s
		for bx in [c.x - 4.8 * s, c.x + 4.8 * s]:
			draw_circle(Vector2(bx, c.y - half_h), bar_r, ink, true, -1.0, true)
			draw_circle(Vector2(bx, c.y + half_h), bar_r, ink, true, -1.0, true)
			draw_rect(Rect2(bx - bar_r, c.y - half_h, bar_r * 2.0, half_h * 2.0), ink)


class HomeMapSwipeOverlay extends Control:
	signal swiped(dir: int)

	var _dragging: bool = false
	var _start_x: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_dragging = true
					_start_x = mb.position.x
				elif _dragging:
					_end_drag(mb.position.x)
		elif event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed:
				_dragging = true
				_start_x = st.position.x
			elif _dragging:
				_end_drag(st.position.x)

	func _end_drag(end_x: float) -> void:
		var dx := end_x - _start_x
		_dragging = false
		if absf(dx) >= 44.0:
			swiped.emit(1 if dx < 0.0 else -1)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40.0 or h < 40.0:
			return
		# Subtle soft top & bottom gradient framing so Logo & Buttons pop crisply over the LIVE MAP!
		var top_hi := Color(0.08, 0.24, 0.06, 0.42)
		var clear := Color(0.08, 0.24, 0.06, 0.0)
		var bot_hi := Color(0.06, 0.20, 0.05, 0.56)
		draw_polygon(
			PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.26), Vector2(0, h * 0.26)]),
			PackedColorArray([top_hi, top_hi, clear, clear])
		)
		draw_polygon(
			PackedVector2Array([Vector2(0, h * 0.64), Vector2(w, h * 0.64), Vector2(w, h), Vector2(0, h)]),
			PackedColorArray([clear, clear, bot_hi, bot_hi])
		)


class SideIconButton extends Button:
	var cute_font: Font = null
	var icon_tex: Texture2D = null
	var label_text: String = ""
	var bg_col: Color = Color(0.20, 0.62, 0.96)
	var lip_col: Color = Color(0.08, 0.36, 0.68)
	var show_red_dot: bool = false
	var show_play_badge: bool = false
	var _loading: bool = false
	var _press_anim: float = 0.0

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", empty)
		add_theme_stylebox_override("hover", empty)
		add_theme_stylebox_override("pressed", empty)
		add_theme_stylebox_override("disabled", empty)
		add_theme_stylebox_override("focus", empty)

	func set_loading(v: bool) -> void:
		_loading = v
		disabled = v
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var target := 1.0 if is_pressed() else 0.0
		var next_val := lerpf(_press_anim, target, minf(delta * 18.0, 1.0))
		if absf(next_val - _press_anim) > 0.002 or show_red_dot:
			_press_anim = next_val
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 30.0 or h < 30.0:
			return
		var r := minf(w * 0.43, 39.0)
		var c := Vector2(w * 0.5, r + 4.0 + _press_anim * 3.0)

		# Smooth antialiased ground shadow + 3D lip + glossy cartoon icon circle
		draw_circle(c + Vector2(0.0, 7.0 - _press_anim * 2.0), r, Color(0.05, 0.16, 0.04, 0.34), true, -1.0, true)
		draw_circle(c + Vector2(0.0, 4.5 - _press_anim * 2.5), r, lip_col, true, -1.0, true)
		draw_circle(c, r, Color(1.0, 0.98, 0.90), true, -1.0, true)
		draw_circle(c, r - 3.6, bg_col, true, -1.0, true)
		# Glossy upper sheen
		draw_circle(c + Vector2(-r * 0.24, -r * 0.26), r * 0.26, Color(1.0, 1.0, 1.0, 0.28), true, -1.0, true)

		if icon_tex != null:
			var isz := r * 1.46
			draw_texture_rect(icon_tex, Rect2(c.x - isz * 0.5, c.y - isz * 0.5, isz, isz), false)

		# Mini video play triangle badge for Rewarded Video ("开局冲刺")
		if show_play_badge:
			var bp := c + Vector2(r * 0.62, r * 0.58)
			draw_circle(bp, 14.5, Color(0.08, 0.36, 0.12), true, -1.0, true)
			draw_circle(bp, 12.2, Color(1.0, 0.94, 0.38), true, -1.0, true)
			var tri := PackedVector2Array([
				bp + Vector2(-3.8, -5.8),
				bp + Vector2(-3.8, 5.8),
				bp + Vector2(6.4, 0.0),
			])
			draw_colored_polygon(tri, Color(0.14, 0.52, 0.16))

		# Pulsing red notification dot for affordable Garage upgrade/buy
		if show_red_dot:
			var pulse := 1.0 + 0.14 * sin(Time.get_ticks_msec() * 0.008)
			var dp := c + Vector2(r * 0.68, -r * 0.66)
			draw_circle(dp, 10.5 * pulse, Color(1.0, 0.98, 0.92), true, -1.0, true)
			draw_circle(dp, 8.0 * pulse, Color(0.98, 0.22, 0.18), true, -1.0, true)

		# Crisp bold label directly below the circle icon
		var font := cute_font if cute_font != null else ThemeDB.fallback_font
		var txt := "加载..." if _loading else label_text
		var ly := c.y + r + 23.0
		draw_string_outline(font, Vector2(0.0, ly), txt, HORIZONTAL_ALIGNMENT_CENTER, w, 20, 5, Color(0.12, 0.22, 0.05, 0.94))
		draw_string(font, Vector2(0.0, ly), txt, HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color(1.0, 0.99, 0.92))

class ActiveSkillRack extends Control:
	var cute_font: Font
	var icon_cache: Dictionary = {}
	var _skills: Array[Dictionary] = []
	var _sh_sb: StyleBoxFlat
	var _bg_sb: StyleBoxFlat
	var _pill_sb: StyleBoxFlat

	func _ready() -> void:
		_sh_sb = StyleBoxFlat.new()
		_sh_sb.set_corner_radius_all(16)
		_bg_sb = StyleBoxFlat.new()
		_bg_sb.set_border_width_all(3)
		_bg_sb.set_corner_radius_all(16)
		_pill_sb = StyleBoxFlat.new()
		_pill_sb.border_color = Color(1.0, 0.98, 0.92)
		_pill_sb.set_border_width_all(2)
		_pill_sb.set_corner_radius_all(9)

	func set_skills(items: Array[Dictionary]) -> void:
		_skills = items
		queue_redraw()

	func _draw() -> void:
		if _skills.is_empty():
			return
		if _sh_sb == null:
			_ready()
		var font := cute_font if cute_font != null else ThemeDB.fallback_font
		var sz := 64.0
		var gap := 10.0
		var max_per_col := 6
		var t_now := Time.get_ticks_msec() * 0.001

		for i in range(_skills.size()):
			var item: Dictionary = _skills[i]
			var col_idx := i / max_per_col
			var row_idx := i % max_per_col
			var pos := Vector2(float(col_idx) * (sz + 10.0), float(row_idx) * (sz + gap))
			var rect := Rect2(pos, Vector2(sz, sz))
			var accent: Color = item.get("accent", Color(0.22, 0.72, 0.32))
			var is_timed: bool = bool(item.get("is_timed", false))
			var ic_key: String = String(item.get("icon", "blade"))
			var tex: Texture2D = icon_cache.get(ic_key, null)

			# Blink gently when a timed buff has < 4s left
			var alpha := 1.0
			if is_timed:
				var tl := float(item.get("time_left", 0.0))
				if tl < 4.0:
					alpha = 0.62 + 0.38 * sin(t_now * 16.0)

			# Drop shadow (reused StyleBoxFlat — ZERO per-frame allocation!)
			_sh_sb.bg_color = Color(0.04, 0.12, 0.04, 0.34 * alpha)
			draw_style_box(_sh_sb, Rect2(pos + Vector2(0.0, 4.0), Vector2(sz, sz)))

			# Main glossy badge background + colored border
			_bg_sb.bg_color = Color(0.10, 0.16, 0.24, 0.88 * alpha) if is_timed else Color(0.99, 0.96, 0.87, 0.94)
			_bg_sb.border_color = Color(accent.r, accent.g, accent.b, alpha)
			draw_style_box(_bg_sb, rect)

			# Crisp mipmapped icon centered
			if tex != null:
				var isz := 38.0 if is_timed else 44.0
				var iy := pos.y + (4.0 if is_timed else 6.0)
				var ix := pos.x + (sz - isz) * 0.5
				draw_texture_rect(tex, Rect2(ix, iy, isz, isz), false, Color(1.0, 1.0, 1.0, alpha))

			if is_timed:
				# Draining countdown bar + live remaining seconds
				var tl := maxf(0.0, float(item.get("time_left", 0.0)))
				var tm := maxf(0.1, float(item.get("time_max", 1.0)))
				var ratio := clampf(tl / tm, 0.0, 1.0)
				var bar_rect := Rect2(pos.x + 6.0, pos.y + sz - 11.0, sz - 12.0, 6.0)
				draw_rect(bar_rect, Color(0.0, 0.0, 0.0, 0.55 * alpha), true)
				draw_rect(Rect2(bar_rect.position, Vector2(bar_rect.size.x * ratio, bar_rect.size.y)), Color(accent.r, accent.g, accent.b, alpha), true)

				var sec_txt := ("%ds" % int(ceil(tl))) if tl >= 5.0 else ("%.1fs" % tl)
				var ty := pos.y + sz - 14.0
				draw_string_outline(font, Vector2(pos.x, ty), sec_txt, HORIZONTAL_ALIGNMENT_CENTER, sz, 16, 4, Color(0.05, 0.08, 0.14, 0.95 * alpha))
				draw_string(font, Vector2(pos.x, ty), sec_txt, HORIZONTAL_ALIGNMENT_CENTER, sz, 16, Color(1.0, 0.98, 0.88, alpha))
			else:
				# Large crisp permanent skill level badge (Lv.1 / Lv.2 ... / MAX)
				var lv := int(item.get("level", 1))
				var max_lv := int(item.get("max_level", 5))
				var is_max := lv >= max_lv
				var lbl_txt := "MAX" if is_max else ("Lv.%d" % lv)
				var pill_w := 50.0
				var pill_h := 22.0
				var pill_pos := Vector2(pos.x + sz - pill_w + 5.0, pos.y + sz - pill_h + 4.0)
				_pill_sb.bg_color = Color(0.95, 0.64, 0.08) if is_max else accent
				draw_style_box(_pill_sb, Rect2(pill_pos, Vector2(pill_w, pill_h)))
				draw_string_outline(font, Vector2(pill_pos.x, pill_pos.y + 16.5), lbl_txt, HORIZONTAL_ALIGNMENT_CENTER, pill_w, 15, 3, Color(0.10, 0.14, 0.08, 0.85))
				draw_string(font, Vector2(pill_pos.x, pill_pos.y + 16.5), lbl_txt, HORIZONTAL_ALIGNMENT_CENTER, pill_w, 15, Color(1.0, 0.99, 0.94))


# ==============================================================================
# DRAMATIC SCREEN-EDGE STAMPEDE WARNING OVERLAY (Impossible to miss!)
# ==============================================================================
class StampedeWarningOverlay extends Control:
	var cute_font: Font = null
	var _dir_x: float = 1.0
	var _timer: float = 0.0
	var _max_dur: float = 1.45

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func trigger(dir_x: float, dur: float = 1.45) -> void:
		_dir_x = 1.0 if dir_x >= 0.0 else -1.0
		_timer = dur
		_max_dur = maxf(dur, 0.1)
		visible = true
		queue_redraw()

	func _process(delta: float) -> void:
		if not visible:
			return
		_timer -= delta
		if _timer <= 0.0:
			visible = false
			return
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 100.0 or h < 100.0:
			return
		var t := Time.get_ticks_msec() * 0.001
		var flash := 0.55 + 0.45 * sin(t * 22.0)
		var fade := clampf(_timer / 0.25, 0.0, 1.0)
		var alpha := flash * fade

		# 1. Flashing amber-red danger gradient strip along the incoming screen edge!
		var strip_w := 68.0
		var is_left := _dir_x > 0.0
		var x0 := 0.0 if is_left else (w - strip_w)
		var c_edge := Color(1.0, 0.22, 0.08, 0.62 * alpha)
		var c_clear := Color(1.0, 0.48, 0.08, 0.0)
		var pts := PackedVector2Array([
			Vector2(x0, 0.0), Vector2(x0 + strip_w, 0.0),
			Vector2(x0 + strip_w, h), Vector2(x0, h),
		])
		var cols := PackedColorArray([c_edge, c_clear, c_clear, c_edge]) if is_left else PackedColorArray([c_clear, c_edge, c_edge, c_clear])
		draw_polygon(pts, cols)

		# 2. Animated directional warning arrows marching along the incoming edge!
		var march := fposmod(t * 72.0, 26.0)
		var ax := (24.0 + march) if is_left else (w - 24.0 - march)
		var rows := 6
		for i in range(rows):
			var ay := h * (0.18 + float(i) * 0.125)
			var tri := PackedVector2Array([
				Vector2(ax + _dir_x * 16.0, ay),
				Vector2(ax - _dir_x * 10.0, ay - 14.0),
				Vector2(ax - _dir_x * 10.0, ay + 14.0),
			])
			draw_colored_polygon(tri, Color(1.0, 0.90, 0.18, 0.95 * alpha))

		# 3. Bold flashing warning banner across upper-middle screen!
		var font := cute_font if cute_font != null else ThemeDB.fallback_font
		var bw := minf(w - 36.0, 440.0)
		var bh := 66.0
		var bx := (w - bw) * 0.5
		var by := h * 0.22
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.76, 0.14, 0.06, 0.92 * fade)
		sb.border_color = Color(1.0, 0.88, 0.22, 0.98 * fade)
		sb.set_border_width_all(4)
		sb.set_corner_radius_all(22)
		draw_style_box(sb, Rect2(bx, by, bw, bh))
		var dir_txt := "左侧" if is_left else "右侧"
		var msg := "羊群大暴走从%s冲来！" % dir_txt
		draw_string_outline(font, Vector2(bx, by + 42.0), msg, HORIZONTAL_ALIGNMENT_CENTER, bw, 25, 5, Color(0.24, 0.04, 0.02, 0.95 * fade))
		draw_string(font, Vector2(bx, by + 42.0), msg, HORIZONTAL_ALIGNMENT_CENTER, bw, 25, Color(1.0, 0.96, 0.72, fade))
