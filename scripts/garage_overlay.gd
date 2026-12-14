extends Control
class_name GarageOverlay

signal closed()
signal mower_buy_clicked(mower_id: String)
signal mower_equip_clicked(mower_id: String)
signal mower_upgrade_clicked(mower_id: String)
signal mower_trial_ad_clicked(mower_id: String)
signal free_coins_ad_clicked()
signal skin_buy_clicked(category: String, skin_id: String)
signal skin_equip_clicked(category: String, skin_id: String)
signal skin_ad_clicked(category: String, skin_id: String)

var cute_font: Font = null

var _progress: ProgressManager = null
var _selected_mower: String = "classic"
var _ad_loading: bool = false

var _safe_top: float = 18.0
var _safe_bottom: float = 24.0
var _safe_left: float = 0.0
var _safe_right: float = 0.0

var _safe_box: MarginContainer
var _bottom_nav_bar: PanelContainer
var _bottom_nav_sb: StyleBoxFlat
var _coins_lbl: Label
var _ad_coins_btn: VideoCoinsButton
var _title_pill_lbl: Label
var _rarity_lbl: Label
var _title_lv_lbl: Label
var _hero_stage: HeroShowcaseWidget

# Reference-style Fixed-Height Compact Icon+Value Card & Below-Car Skill Slot
var _main_tab: String = "garage" # "garage" or "wardrobe"
var _garage_page: VBoxContainer
var _wardrobe_page: VBoxContainer
var _tab_garage_btn: BottomNavTabItem
var _tab_wardrobe_btn: BottomNavTabItem

var _stat_strip: CompactStatStrip
var _skill_panel: PanelContainer
var _skill_badge: SkillCircleBadge
var _skill_desc_lbl: Label
var _action_row: HBoxContainer

var _wardrobe_preview: WardrobePreviewStage
var _skins_grid: GridContainer
var _skin_tab: String = "trail"
var _preview_trail: String = "default"
var _preview_blade: String = "default"
var _skin_tab_trail_btn: Button
var _skin_tab_blade_btn: Button

var _tex_coin: Texture2D
var _tex_mowers: Dictionary = {}
var _showcase_loaded: bool = false
var _tex_skill_icons: Dictionary = {}
var _tex_mini_icons: Dictionary = {}
var _tex_trail_icons: Dictionary = {}
var _tex_blade_icons: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_load_textures()
	_build_ui()

func _load_textures() -> void:
	_tex_coin = load("res://assets/sprites/icon_coin.png")

	var t_blade_ic: Texture2D = load("res://assets/sprites/icon_blade.png")
	var t_speed_ic: Texture2D = load("res://assets/sprites/icon_speed.png")
	var t_power_ic: Texture2D = load("res://assets/sprites/icon_power.png")
	var t_speed: Texture2D = load("res://assets/sprites/skill_speed.png")
	var t_shield: Texture2D = load("res://assets/sprites/skill_shield.png")
	var t_smash: Texture2D = load("res://assets/sprites/skill_smash.png")
	var t_whirl: Texture2D = load("res://assets/sprites/skill_whirlwind.png")

	_tex_skill_icons = {
		"classic": t_whirl,
		"volt": t_shield,
		"crusher": t_smash,
		"cyclone": t_whirl,
		"rainbow": t_whirl,
		"frost": t_shield,
	}
	_tex_mini_icons = {
		"blade": t_blade_ic if t_blade_ic != null else t_whirl,
		"speed": t_speed_ic if t_speed_ic != null else t_speed,
		"power": t_power_ic,
		"shield": t_shield,
		"smash": t_smash,
		"coin": _tex_coin,
	}
	for tid in ProgressManager.TRAIL_ORDER:
		_tex_trail_icons[tid] = load("res://assets/sprites/skin_trail_%s.png" % tid)
	for bid in ProgressManager.BLADE_ORDER:
		_tex_blade_icons[bid] = load("res://assets/sprites/skin_blade_%s.png" % bid)

func _ensure_showcase_textures_loaded() -> void:
	if _showcase_loaded:
		return
	_showcase_loaded = true
	for m_id in ["classic", "volt", "crusher", "cyclone", "rainbow", "frost"]:
		var show_tex: Texture2D = load("res://assets/sprites/showcase_%s.png" % m_id)
		_tex_mowers[m_id] = show_tex if show_tex != null else load("res://assets/sprites/mower_%s.png" % m_id)
	if _tex_mowers.has("classic"):
		_tex_skill_icons["classic"] = _tex_mowers["classic"]

func set_safe_insets(top: float, bottom: float, left: float, right: float) -> void:
	_safe_top = top
	_safe_bottom = bottom
	_safe_left = left
	_safe_right = right
	if _safe_box != null:
		_safe_box.add_theme_constant_override("margin_top", int(_safe_top) + 6)
		_safe_box.add_theme_constant_override("margin_left", int(_safe_left) + 14)
		_safe_box.add_theme_constant_override("margin_right", int(_safe_right) + 14)
	if _bottom_nav_sb != null:
		_bottom_nav_sb.content_margin_bottom = maxi(6, int(_safe_bottom * 0.55))

func open_with_progress(prog: ProgressManager, open_tab: int = 0) -> void:
	_ensure_showcase_textures_loaded()
	_progress = prog
	if _progress != null:
		_selected_mower = _progress.equipped_mower
		_preview_trail = _progress.equipped_trail
		_preview_blade = _progress.equipped_blade
	_main_tab = "wardrobe" if open_tab == 2 else "garage"
	visible = true
	refresh()

func _switch_main_tab(tab_name: String) -> void:
	if _main_tab == tab_name:
		return
	_main_tab = tab_name
	if _progress != null and _main_tab == "wardrobe":
		_preview_trail = _progress.equipped_trail
		_preview_blade = _progress.equipped_blade
	refresh()

func set_ad_loading(loading: bool) -> void:
	_ad_loading = loading
	if _ad_coins_btn != null:
		_ad_coins_btn.set_loading(loading)
	refresh()

func _cycle_selection(delta_idx: int) -> void:
	var idx := ProgressManager.MOWER_ORDER.find(_selected_mower)
	if idx < 0:
		idx = 0
	var next_idx := posmod(idx + delta_idx, ProgressManager.MOWER_ORDER.size())
	_selected_mower = String(ProgressManager.MOWER_ORDER[next_idx])
	if _hero_stage != null:
		_hero_stage.trigger_slide(delta_idx)
	refresh()

func _build_ui() -> void:
	# 1. Fullscreen studio-illustrated sunlit garden showcase background
	var bg_tex := TextureRect.new()
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex.texture = load("res://assets/ui/garage_bg.jpg")
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg_tex)

	# Lightweight floating sunlit pollen motes (NO opaque bottom bar!)
	var backdrop := SunlitMotesOverlay.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	# Fullscreen VBox: [Top Safe Content Area] + [Edge-to-Edge Full-Width Bottom Tab Bar!]
	var root_v := VBoxContainer.new()
	root_v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_v.add_theme_constant_override("separation", 0)
	add_child(root_v)

	_safe_box = MarginContainer.new()
	_safe_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_safe_box.add_theme_constant_override("margin_left", int(_safe_left) + 12)
	_safe_box.add_theme_constant_override("margin_right", int(_safe_right) + 12)
	_safe_box.add_theme_constant_override("margin_top", int(_safe_top) + 6)
	_safe_box.add_theme_constant_override("margin_bottom", 8)
	root_v.add_child(_safe_box)

	var main_v := VBoxContainer.new()
	main_v.add_theme_constant_override("separation", 8)
	_safe_box.add_child(main_v)

	# 1. TOP BAR: Left = Back Button | Right = [Coin Wallet] + [Video Icon + 领金币]
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	main_v.add_child(top_bar)

	var back_btn := BackCircleButton.new()
	back_btn.custom_minimum_size = Vector2(60, 60)
	back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_btn.pressed.connect(func() -> void:
		visible = false
		closed.emit()
	)
	top_bar.add_child(back_btn)

	var top_sp := Control.new()
	top_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(top_sp)

	var coin_pill := PanelContainer.new()
	coin_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(1.0, 0.94, 0.60, 0.96)
	csb.border_color = Color(0.42, 0.22, 0.04)
	csb.set_border_width_all(3)
	csb.set_corner_radius_all(26)
	csb.content_margin_left = 10
	csb.content_margin_right = 16
	csb.content_margin_top = 7
	csb.content_margin_bottom = 7
	coin_pill.add_theme_stylebox_override("panel", csb)
	var coin_h := HBoxContainer.new()
	coin_h.add_theme_constant_override("separation", 7)
	coin_pill.add_child(coin_h)
	if _tex_coin != null:
		var c_ic := TextureRect.new()
		c_ic.texture = _tex_coin
		c_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		c_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		c_ic.custom_minimum_size = Vector2(36, 36)
		coin_h.add_child(c_ic)
	_coins_lbl = _make_lbl("0", 25, Color(0.30, 0.14, 0.02), false)
	coin_h.add_child(_coins_lbl)
	top_bar.add_child(coin_pill)

	_ad_coins_btn = VideoCoinsButton.new()
	_ad_coins_btn.cute_font = cute_font
	_ad_coins_btn.custom_minimum_size = Vector2(204, 56)
	_ad_coins_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ad_coins_btn.pressed.connect(func() -> void: free_coins_ad_clicked.emit())
	top_bar.add_child(_ad_coins_btn)

	# ==========================================================================
	# PAGE A: GARAGE SHOWCASE (车库 Tab)
	# ==========================================================================
	_garage_page = VBoxContainer.new()
	_garage_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_garage_page.add_theme_constant_override("separation", 6)
	main_v.add_child(_garage_page)

	# 2. Capsule-Free Vertically Stacked Hero Name (Top) + Rarity & Level (Below)!
	var name_wrap := CenterContainer.new()
	_garage_page.add_child(name_wrap)

	var title_v := VBoxContainer.new()
	title_v.alignment = BoxContainer.ALIGNMENT_CENTER
	title_v.add_theme_constant_override("separation", 2)
	name_wrap.add_child(title_v)

	_title_pill_lbl = _make_lbl("经典小红车", 34, Color(1.0, 0.99, 0.94), false)
	_title_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_pill_lbl.add_theme_color_override("font_outline_color", Color(0.16, 0.34, 0.08))
	_title_pill_lbl.add_theme_constant_override("outline_size", 9)
	_title_pill_lbl.add_theme_color_override("font_shadow_color", Color(0.06, 0.18, 0.04, 0.40))
	_title_pill_lbl.add_theme_constant_override("shadow_offset_x", 0)
	_title_pill_lbl.add_theme_constant_override("shadow_offset_y", 3)
	title_v.add_child(_title_pill_lbl)

	var sub_h := HBoxContainer.new()
	sub_h.alignment = BoxContainer.ALIGNMENT_CENTER
	sub_h.add_theme_constant_override("separation", 12)
	title_v.add_child(sub_h)

	_rarity_lbl = _make_lbl("普通", 21, Color(0.90, 0.94, 0.96), false)
	_rarity_lbl.add_theme_color_override("font_outline_color", Color(0.24, 0.30, 0.36))
	_rarity_lbl.add_theme_constant_override("outline_size", 7)
	_rarity_lbl.add_theme_color_override("font_shadow_color", Color(0.08, 0.12, 0.16, 0.36))
	_rarity_lbl.add_theme_constant_override("shadow_offset_x", 0)
	_rarity_lbl.add_theme_constant_override("shadow_offset_y", 2)
	sub_h.add_child(_rarity_lbl)

	_title_lv_lbl = _make_lbl("Lv.1", 21, Color(1.0, 0.88, 0.24), false)
	_title_lv_lbl.add_theme_color_override("font_outline_color", Color(0.36, 0.18, 0.02))
	_title_lv_lbl.add_theme_constant_override("outline_size", 7)
	_title_lv_lbl.add_theme_color_override("font_shadow_color", Color(0.14, 0.08, 0.02, 0.38))
	_title_lv_lbl.add_theme_constant_override("shadow_offset_x", 0)
	_title_lv_lbl.add_theme_constant_override("shadow_offset_y", 2)
	sub_h.add_child(_title_lv_lbl)

	# 3. Swipeable 3D Hero Showcase Stage aligned dead-center on the painted stone circle!
	var hero_hbox := HBoxContainer.new()
	hero_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hero_hbox.add_theme_constant_override("separation", 4)
	_garage_page.add_child(hero_hbox)

	var prev_btn := _make_3d_btn("<", Color(1.0, 0.97, 0.86, 0.92), Color(0.32, 0.54, 0.16), Color(0.22, 0.44, 0.10), 28)
	prev_btn.custom_minimum_size = Vector2(54, 58)
	prev_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prev_btn.pressed.connect(func() -> void: _cycle_selection(-1))
	hero_hbox.add_child(prev_btn)

	_hero_stage = HeroShowcaseWidget.new()
	_hero_stage.cute_font = cute_font
	_hero_stage.tex_power = _tex_mini_icons.get("power", null)
	_hero_stage.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_hero_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hero_stage.custom_minimum_size = Vector2(0, 185)
	_hero_stage.swiped.connect(_cycle_selection)
	hero_hbox.add_child(_hero_stage)

	var next_btn := _make_3d_btn(">", Color(1.0, 0.97, 0.86, 0.92), Color(0.32, 0.54, 0.16), Color(0.22, 0.44, 0.10), 28)
	next_btn.custom_minimum_size = Vector2(54, 58)
	next_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	next_btn.pressed.connect(func() -> void: _cycle_selection(1))
	hero_hbox.add_child(next_btn)

	# 4. Fixed-Height Below-Car Skill Slot
	var under_car_slot := CenterContainer.new()
	under_car_slot.custom_minimum_size = Vector2(0, 86)
	_garage_page.add_child(under_car_slot)

	_skill_panel = PanelContainer.new()
	var sk_sb := StyleBoxFlat.new()
	sk_sb.bg_color = Color(0.10, 0.28, 0.08, 0.86)
	sk_sb.border_color = Color(1.0, 0.88, 0.42, 0.92)
	sk_sb.set_border_width_all(3)
	sk_sb.set_corner_radius_all(24)
	sk_sb.shadow_color = Color(0.02, 0.10, 0.02, 0.30)
	sk_sb.shadow_size = 6
	sk_sb.content_margin_left = 14
	sk_sb.content_margin_right = 18
	sk_sb.content_margin_top = 6
	sk_sb.content_margin_bottom = 6
	_skill_panel.add_theme_stylebox_override("panel", sk_sb)
	under_car_slot.add_child(_skill_panel)

	var skill_row := HBoxContainer.new()
	skill_row.alignment = BoxContainer.ALIGNMENT_CENTER
	skill_row.add_theme_constant_override("separation", 12)
	_skill_panel.add_child(skill_row)

	_skill_badge = SkillCircleBadge.new()
	_skill_badge.cute_font = cute_font
	_skill_badge.custom_minimum_size = Vector2(84, 78)
	skill_row.add_child(_skill_badge)

	_skill_desc_lbl = _make_lbl("", 18, Color(1.0, 0.98, 0.88), true)
	_skill_desc_lbl.custom_minimum_size = Vector2(280, 0)
	skill_row.add_child(_skill_desc_lbl)

	# 5. CARD-FREE FLOATING 3-STAT ICONS + LARGE ACTION BUTTONS
	var bottom_area := MarginContainer.new()
	bottom_area.custom_minimum_size = Vector2(0, 198)
	bottom_area.add_theme_constant_override("margin_left", 4)
	bottom_area.add_theme_constant_override("margin_right", 4)
	bottom_area.add_theme_constant_override("margin_top", 2)
	bottom_area.add_theme_constant_override("margin_bottom", 4)
	_garage_page.add_child(bottom_area)

	var card_v := VBoxContainer.new()
	card_v.add_theme_constant_override("separation", 10)
	bottom_area.add_child(card_v)

	_stat_strip = CompactStatStrip.new()
	_stat_strip.cute_font = cute_font
	_stat_strip.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_stat_strip.tex_blade = _tex_mini_icons.get("blade", null)
	_stat_strip.tex_speed = _tex_mini_icons.get("speed", null)
	_stat_strip.tex_coin = _tex_coin
	_stat_strip.custom_minimum_size = Vector2(0, 118)
	card_v.add_child(_stat_strip)

	_action_row = HBoxContainer.new()
	_action_row.add_theme_constant_override("separation", 14)
	card_v.add_child(_action_row)

	# ==========================================================================
	# PAGE B: DEDICATED COSMETIC WARDROBE TAB (装扮 Tab — Live Preview + Icon Grid!)
	# ==========================================================================
	_wardrobe_page = VBoxContainer.new()
	_wardrobe_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wardrobe_page.add_theme_constant_override("separation", 10)
	_wardrobe_page.visible = false
	main_v.add_child(_wardrobe_page)

	_wardrobe_preview = WardrobePreviewStage.new()
	_wardrobe_preview.cute_font = cute_font
	_wardrobe_preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_wardrobe_preview.custom_minimum_size = Vector2(0, 210)
	_wardrobe_page.add_child(_wardrobe_preview)

	# Category Sub-Tabs (拖尾特效 | 刀刃光效)
	var sub_tabs := HBoxContainer.new()
	sub_tabs.add_theme_constant_override("separation", 14)
	_wardrobe_page.add_child(sub_tabs)

	_skin_tab_trail_btn = _make_3d_btn("拖尾特效", Color(0.58, 0.34, 0.96), Color(0.32, 0.14, 0.64), Color.WHITE, 23)
	_skin_tab_trail_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skin_tab_trail_btn.custom_minimum_size = Vector2(0, 58)
	_skin_tab_trail_btn.pressed.connect(func() -> void:
		_skin_tab = "trail"
		_refresh_skins_list()
	)
	sub_tabs.add_child(_skin_tab_trail_btn)

	_skin_tab_blade_btn = _make_3d_btn("刀刃光效", Color(0.92, 0.88, 0.78), Color(0.62, 0.56, 0.46), Color(0.34, 0.22, 0.10), 23)
	_skin_tab_blade_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skin_tab_blade_btn.custom_minimum_size = Vector2(0, 58)
	_skin_tab_blade_btn.pressed.connect(func() -> void:
		_skin_tab = "blade"
		_refresh_skins_list()
	)
	sub_tabs.add_child(_skin_tab_blade_btn)

	# Clean 3-Column Visual Cosmetic Shop Grid with Large Glossy Icons!
	var grid_panel := PanelContainer.new()
	grid_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var gp_sb := StyleBoxFlat.new()
	gp_sb.bg_color = Color(1.0, 0.98, 0.91, 0.90)
	gp_sb.border_color = Color(0.74, 0.58, 0.96, 0.92)
	gp_sb.set_border_width_all(3)
	gp_sb.set_corner_radius_all(22)
	gp_sb.content_margin_left = 10
	gp_sb.content_margin_right = 10
	gp_sb.content_margin_top = 10
	gp_sb.content_margin_bottom = 10
	grid_panel.add_theme_stylebox_override("panel", gp_sb)
	_wardrobe_page.add_child(grid_panel)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.scroll_deadzone = 6
	grid_panel.add_child(sc)

	_skins_grid = GridContainer.new()
	_skins_grid.columns = 3
	_skins_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_skins_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	_skins_grid.add_theme_constant_override("h_separation", 8)
	_skins_grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(_skins_grid)

	# ==========================================================================
	# EDGE-TO-EDGE FULL-WIDTH BOTTOM NAVIGATION TAB BAR (Icon + Label!)
	# ==========================================================================
	_bottom_nav_bar = PanelContainer.new()
	_bottom_nav_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bottom_nav_sb = StyleBoxFlat.new()
	_bottom_nav_sb.bg_color = Color(0.08, 0.21, 0.08, 0.95)
	_bottom_nav_sb.border_color = Color(0.76, 0.94, 0.44, 0.82)
	_bottom_nav_sb.border_width_top = 3
	_bottom_nav_sb.border_width_left = 0
	_bottom_nav_sb.border_width_right = 0
	_bottom_nav_sb.border_width_bottom = 0
	_bottom_nav_sb.corner_radius_top_left = 18
	_bottom_nav_sb.corner_radius_top_right = 18
	_bottom_nav_sb.corner_radius_bottom_left = 0
	_bottom_nav_sb.corner_radius_bottom_right = 0
	_bottom_nav_sb.shadow_color = Color(0.02, 0.08, 0.02, 0.45)
	_bottom_nav_sb.shadow_size = 10
	_bottom_nav_sb.content_margin_left = 0
	_bottom_nav_sb.content_margin_right = 0
	_bottom_nav_sb.content_margin_top = 0
	_bottom_nav_sb.content_margin_bottom = maxi(6, int(_safe_bottom * 0.55))
	_bottom_nav_bar.add_theme_stylebox_override("panel", _bottom_nav_sb)
	root_v.add_child(_bottom_nav_bar)

	var dock_h := HBoxContainer.new()
	dock_h.add_theme_constant_override("separation", 0)
	_bottom_nav_bar.add_child(dock_h)

	_tab_garage_btn = BottomNavTabItem.new()
	_tab_garage_btn.cute_font = cute_font
	_tab_garage_btn.label_text = "车库"
	_tab_garage_btn.icon_tex = _tex_mowers.get("classic", null)
	_tab_garage_btn.accent_col = Color(0.46, 0.96, 0.36)
	_tab_garage_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_garage_btn.custom_minimum_size = Vector2(0, 92)
	_tab_garage_btn.pressed.connect(func() -> void: _switch_main_tab("garage"))
	dock_h.add_child(_tab_garage_btn)

	var sep_v := ColorRect.new()
	sep_v.color = Color(0.78, 0.94, 0.68, 0.22)
	sep_v.custom_minimum_size = Vector2(2.0, 56)
	sep_v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_h.add_child(sep_v)

	_tab_wardrobe_btn = BottomNavTabItem.new()
	_tab_wardrobe_btn.cute_font = cute_font
	_tab_wardrobe_btn.label_text = "装扮"
	_tab_wardrobe_btn.icon_tex = _tex_blade_icons.get("celestial", _tex_trail_icons.get("sakura", null))
	_tab_wardrobe_btn.accent_col = Color(0.84, 0.56, 1.0)
	_tab_wardrobe_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_wardrobe_btn.custom_minimum_size = Vector2(0, 92)
	_tab_wardrobe_btn.pressed.connect(func() -> void: _switch_main_tab("wardrobe"))
	dock_h.add_child(_tab_wardrobe_btn)

func _refresh_skins_list() -> void:
	if _progress == null or _skins_grid == null:
		return
	var is_trail := (_skin_tab == "trail")
	_style_btn(_skin_tab_trail_btn, "拖尾特效", Color(0.58, 0.34, 0.96) if is_trail else Color(0.92, 0.88, 0.80), Color(0.32, 0.14, 0.64) if is_trail else Color(0.64, 0.58, 0.50), Color.WHITE if is_trail else Color(0.36, 0.24, 0.12))
	_style_btn(_skin_tab_blade_btn, "刀刃光效", Color(0.58, 0.34, 0.96) if not is_trail else Color(0.92, 0.88, 0.80), Color(0.32, 0.14, 0.64) if not is_trail else Color(0.64, 0.58, 0.50), Color.WHITE if not is_trail else Color(0.36, 0.24, 0.12))

	if _wardrobe_preview != null:
		var p_name := String(ProgressManager.TRAIL_DEFS.get(_preview_trail, {}).get("name", "经典草屑")) if is_trail else String(ProgressManager.BLADE_DEFS.get(_preview_blade, {}).get("name", "原色钢刃"))
		var is_eq_preview := (_preview_trail == _progress.equipped_trail) if is_trail else (_preview_blade == _progress.equipped_blade)
		var preview_id := _preview_trail if is_trail else _preview_blade
		var status := "已装备" if is_eq_preview else ("试看" if _progress.is_skin_unlocked(_skin_tab, preview_id) else "未解锁 · 试看")
		var lbl_txt := "%s  /  %s" % [p_name, status]
		_wardrobe_preview.cute_font = cute_font
		_wardrobe_preview.setup(_tex_mowers.get("rainbow", null), _preview_trail, _preview_blade, lbl_txt, is_trail)

	for ch in _skins_grid.get_children():
		_skins_grid.remove_child(ch)
		ch.queue_free()

	var order: Array = ProgressManager.TRAIL_ORDER if is_trail else ProgressManager.BLADE_ORDER
	var defs: Dictionary = ProgressManager.TRAIL_DEFS if is_trail else ProgressManager.BLADE_DEFS
	var equipped_id := _progress.equipped_trail if is_trail else _progress.equipped_blade
	var preview_id := _preview_trail if is_trail else _preview_blade
	var ic_map: Dictionary = _tex_trail_icons if is_trail else _tex_blade_icons

	for sid_raw in order:
		var sid: String = String(sid_raw)
		var d: Dictionary = defs[sid]
		var unlocked := _progress.is_skin_unlocked(_skin_tab, sid)
		var equipped := (equipped_id == sid)
		var is_prev := (preview_id == sid)
		var u_type := String(d.get("unlock_type", "free"))
		var cost := int(d.get("cost", 0))
		var c1: Color = d.get("col1", Color.WHITE)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0.92, 0.99, 0.90) if equipped else (Color(0.96, 0.92, 1.0) if is_prev else Color(1.0, 0.97, 0.88))
		csb.border_color = Color(0.20, 0.74, 0.30) if equipped else (Color(0.58, 0.32, 0.98) if is_prev else c1.lerp(Color(0.84, 0.76, 0.60), 0.35))
		csb.set_border_width_all(4 if (equipped or is_prev) else 2)
		csb.set_corner_radius_all(18)
		csb.content_margin_left = 6
		csb.content_margin_right = 6
		csb.content_margin_top = 8
		csb.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", csb)
		_skins_grid.add_child(card)

		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 5)
		card.add_child(vb)

		# Clickable Glossy VFX Icon Button (tapping previews live on stage!)
		var ic_btn := Button.new()
		ic_btn.focus_mode = Control.FOCUS_NONE
		ic_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		ic_btn.custom_minimum_size = Vector2(86, 86)
		ic_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var empty_sb := StyleBoxEmpty.new()
		ic_btn.add_theme_stylebox_override("normal", empty_sb)
		ic_btn.add_theme_stylebox_override("hover", empty_sb)
		ic_btn.add_theme_stylebox_override("pressed", empty_sb)
		ic_btn.pressed.connect(func() -> void:
			if is_trail:
				_preview_trail = sid
			else:
				_preview_blade = sid
			_refresh_skins_list()
		)
		var ic_tex: Texture2D = ic_map.get(sid, null)
		if ic_tex != null:
			var tr := TextureRect.new()
			tr.texture = ic_tex
			tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic_btn.add_child(tr)
		vb.add_child(ic_btn)

		var nm_lbl := _make_lbl(String(d["name"]), 18, Color(0.24, 0.12, 0.02), false)
		nm_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(nm_lbl)

		var act_btn: Button
		if unlocked:
			act_btn = _make_3d_btn("使用中" if equipped else "装备", Color(0.24, 0.74, 0.32) if equipped else Color(0.20, 0.64, 0.96), Color(0.10, 0.44, 0.16) if equipped else Color(0.08, 0.36, 0.68), Color.WHITE, 17)
			act_btn.disabled = equipped
			act_btn.pressed.connect(func() -> void:
				if is_trail: _preview_trail = sid
				else: _preview_blade = sid
				skin_equip_clicked.emit(_skin_tab, sid)
			)
		elif u_type == "coins":
			var aff := _progress.coins >= cost
			act_btn = _make_3d_btn("%d金" % cost, Color(1.0, 0.74, 0.12) if aff else Color(0.84, 0.80, 0.72), Color(0.76, 0.40, 0.02) if aff else Color(0.62, 0.56, 0.48), Color(0.28, 0.13, 0.02) if aff else Color(0.46, 0.40, 0.34), 17)
			act_btn.disabled = not aff
			act_btn.pressed.connect(func() -> void:
				if is_trail: _preview_trail = sid
				else: _preview_blade = sid
				skin_buy_clicked.emit(_skin_tab, sid)
			)
		else:
			var cur_ads := _progress.get_skin_ad_progress(_skin_tab, sid)
			act_btn = _make_3d_btn("加载中" if _ad_loading else ("视频 %d/%d" % [cur_ads, cost]), Color(0.18, 0.76, 0.34), Color(0.08, 0.46, 0.16), Color.WHITE, 16)
			act_btn.disabled = _ad_loading
			act_btn.pressed.connect(func() -> void:
				if is_trail: _preview_trail = sid
				else: _preview_blade = sid
				skin_ad_clicked.emit(_skin_tab, sid)
			)
		act_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		act_btn.custom_minimum_size = Vector2(0, 46)
		vb.add_child(act_btn)

func refresh() -> void:
	if _progress == null:
		return
	_coins_lbl.text = "%d" % _progress.coins
	if _ad_coins_btn != null:
		_ad_coins_btn.set_reward_amount(_progress.get_ad_free_coins())

	var is_garage := (_main_tab == "garage")
	if _garage_page != null:
		_garage_page.visible = is_garage
	if _wardrobe_page != null:
		_wardrobe_page.visible = not is_garage
	if _tab_garage_btn != null and _tab_wardrobe_btn != null:
		_tab_garage_btn.cute_font = cute_font
		_tab_wardrobe_btn.cute_font = cute_font
		_tab_garage_btn.set_selected(is_garage)
		_tab_wardrobe_btn.set_selected(not is_garage)

	if not is_garage:
		_refresh_skins_list()
		return

	for ch in _action_row.get_children():
		ch.queue_free()

	if not ProgressManager.MOWER_DEFS.has(_selected_mower):
		_selected_mower = _progress.equipped_mower
	var m_id := _selected_mower
	var def: Dictionary = ProgressManager.MOWER_DEFS[m_id]
	var unlocked := _progress.is_mower_unlocked(m_id)
	var equipped: bool = (_progress.equipped_mower == m_id)
	var has_skill := _progress.has_mower_skill(m_id)
	var price := _progress.get_mower_price(m_id)
	var lv := _progress.get_mower_level(m_id)
	var up_cost := _progress.get_mower_upgrade_cost(m_id)
	var is_max := lv >= ProgressManager.MAX_MOWER_LEVEL

	_title_pill_lbl.text = String(def["name"])
	var r_name: String = String(def.get("rarity", "普通"))
	var r_col: Color = def.get("rarity_color", Color(0.90, 0.94, 0.96))
	var r_out: Color = def.get("rarity_outline", Color(0.24, 0.30, 0.36))
	_rarity_lbl.text = r_name
	_rarity_lbl.add_theme_color_override("font_color", r_col)
	_rarity_lbl.add_theme_color_override("font_outline_color", r_out)
	_title_lv_lbl.text = "Lv.%d" % lv
	var power_val := _progress.get_mower_power(m_id, lv)
	_hero_stage.cute_font = cute_font
	_hero_stage.setup_mower(m_id, _tex_mowers.get(m_id, null), unlocked, power_val, r_col)

	# Below-Car Skill Capsule (visible ONLY on skilled mowers; Classic stays completely clean!)
	_skill_panel.visible = has_skill
	if has_skill:
		_skill_badge.cute_font = cute_font
		_skill_badge.setup(_tex_skill_icons.get(m_id, null), String(def["skill_name"]), lv)
		_skill_desc_lbl.text = _progress.get_skill_desc(m_id)

	# Extra-Large 3-Column Icon-Over-Value Stat Strip (Blade / Speed / Coin!)
	var rows := _progress.get_mower_compare_rows(m_id)
	var cut_s := String(rows[0]["cur"]).replace("px", "") if rows.size() > 0 else "34"
	var spd_s := String(rows[1]["cur"]) if rows.size() > 1 else "165"
	var coin_s := String(rows[2]["cur"]) if rows.size() > 2 else "100%"
	var can_grow := unlocked and not is_max
	var cut_delta := "+%.1f" % (1.1 * float(def.get("cut_mult", 1.0))) if can_grow else ""
	var spd_delta := "+%d" % int(round(3.0 * float(def.get("speed_mult", 1.0)))) if can_grow else ""
	var coin_delta := "+6%" if can_grow else ""
	_stat_strip.cute_font = cute_font
	_stat_strip.set_values(lv, cut_s, spd_s, coin_s, cut_delta, spd_delta, coin_delta)

	# Bottom Action Buttons (Large & Crisp for Mobile: Use/Equip + Upgrade OR Score-Gate/Buy + Trial)
	if not unlocked:
		var stage_met := _progress.is_mower_stage_met(m_id)
		var req_score := _progress.get_mower_unlock_score(m_id)
		var afford := stage_met and _progress.coins >= price
		var buy_txt := ("购买 %d金" % price) if stage_met else ("单局%d分解锁" % req_score)
		var buy_sz := 24 if stage_met else 20
		var buy_bg := Color(1.0, 0.74, 0.12) if afford else Color(0.84, 0.80, 0.72)
		var buy_bd := Color(0.76, 0.40, 0.02) if afford else Color(0.62, 0.56, 0.48)
		var buy_fc := Color(0.28, 0.13, 0.02) if afford else Color(0.46, 0.40, 0.34)
		var buy_btn := _make_3d_btn(buy_txt, buy_bg, buy_bd, buy_fc, buy_sz)
		buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buy_btn.custom_minimum_size = Vector2(0, 68)
		buy_btn.disabled = not afford
		buy_btn.pressed.connect(func() -> void: mower_buy_clicked.emit(m_id))
		_action_row.add_child(buy_btn)

		var trial_btn := _make_3d_btn("加载中..." if _ad_loading else "看视频试驾", Color(0.18, 0.76, 0.34), Color(0.08, 0.46, 0.16), Color.WHITE, 23)
		trial_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		trial_btn.custom_minimum_size = Vector2(0, 68)
		trial_btn.disabled = _ad_loading
		trial_btn.pressed.connect(func() -> void: mower_trial_ad_clicked.emit(m_id))
		_action_row.add_child(trial_btn)
	else:
		var use_txt := "使用中" if equipped else "使用"
		var use_bg := Color(0.24, 0.72, 0.28) if equipped else Color(0.20, 0.64, 0.96)
		var use_bd := Color(0.10, 0.44, 0.14) if equipped else Color(0.08, 0.36, 0.68)
		var use_btn := _make_3d_btn(use_txt, use_bg, use_bd, Color.WHITE, 25)
		use_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		use_btn.custom_minimum_size = Vector2(0, 68)
		use_btn.disabled = equipped
		use_btn.pressed.connect(func() -> void: mower_equip_clicked.emit(m_id))
		_action_row.add_child(use_btn)

		var up_afford := not is_max and _progress.coins >= up_cost
		var up_txt := "已满级" if is_max else ("升级 %d金" % up_cost)
		var up_bg := Color(0.24, 0.74, 0.32) if is_max else (Color(1.0, 0.74, 0.12) if up_afford else Color(0.84, 0.80, 0.72))
		var up_bd := Color(0.10, 0.44, 0.16) if is_max else (Color(0.76, 0.40, 0.02) if up_afford else Color(0.62, 0.56, 0.48))
		var up_fc := Color.WHITE if is_max else (Color(0.28, 0.13, 0.02) if up_afford else Color(0.46, 0.40, 0.34))
		var up_btn := _make_3d_btn(up_txt, up_bg, up_bd, up_fc, 24)
		up_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		up_btn.custom_minimum_size = Vector2(0, 68)
		up_btn.disabled = is_max or not up_afford
		up_btn.pressed.connect(func() -> void: mower_upgrade_clicked.emit(m_id))
		_action_row.add_child(up_btn)

func _make_lbl(txt: String, sz: int, col: Color, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = txt
	if cute_font != null:
		l.add_theme_font_override("font", cute_font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _make_3d_btn(txt: String, bg: Color, border: Color, font_col: Color, sz: int = 18) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if cute_font != null:
		b.add_theme_font_override("font", cute_font)
	b.add_theme_font_size_override("font_size", sz)
	_style_btn(b, txt, bg, border, font_col)
	return b

func _style_btn(b: Button, txt: String, bg: Color, border: Color, font_col: Color) -> void:
	b.text = txt
	b.add_theme_color_override("font_color", font_col)
	b.add_theme_color_override("font_hover_color", font_col)
	b.add_theme_color_override("font_pressed_color", font_col)
	b.add_theme_color_override("font_disabled_color", font_col)
	var n := StyleBoxFlat.new()
	n.bg_color = bg
	n.border_color = border
	n.border_width_left = 3
	n.border_width_right = 3
	n.border_width_top = 3
	n.border_width_bottom = 5
	n.set_corner_radius_all(22)
	n.shadow_color = Color(0.04, 0.14, 0.02, 0.34)
	n.shadow_size = 6
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = bg.lightened(0.08)
	var p := n.duplicate() as StyleBoxFlat
	p.bg_color = bg.darkened(0.08)
	p.border_width_bottom = 3
	var d := n.duplicate() as StyleBoxFlat
	d.bg_color = bg
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", d)


# ==============================================================================
# PERFECT CIRCULAR 3D GLOSSY TOP-LEFT BACK BUTTON (NEVER SQUASHED!)
# ==============================================================================
class BackCircleButton extends Button:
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

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var target := 1.0 if is_pressed() else 0.0
		var nv := lerpf(_press_anim, target, minf(delta * 18.0, 1.0))
		if absf(nv - _press_anim) > 0.002:
			_press_anim = nv
			queue_redraw()

	func _draw() -> void:
		var side := minf(size.x, size.y)
		if side < 24.0:
			return
		var r := side * 0.5 - 2.5
		var y_off := _press_anim * 2.5
		var c := Vector2(size.x * 0.5, size.y * 0.5 - 1.5 + y_off)

		# Soft ground shadow + chunky 3D bottom rim (smooth antialiased circles)
		draw_circle(Vector2(size.x * 0.5, size.y * 0.5 + 3.5), r + 1.5, Color(0.04, 0.16, 0.32, 0.28), true, -1.0, true)
		draw_circle(c + Vector2(0.0, 3.5 - y_off * 0.6), r + 1.5, Color(0.07, 0.34, 0.66), true, -1.0, true)
		# Outer dark-blue outline + vibrant sky-blue circular face
		draw_circle(c, r + 1.5, Color(0.07, 0.34, 0.66), true, -1.0, true)
		draw_circle(c, r - 2.0, Color(0.18, 0.64, 0.98), true, -1.0, true)
		# Glossy top highlight dome
		draw_set_transform(c + Vector2(0.0, -r * 0.36), 0.0, Vector2(1.0, 0.52))
		draw_circle(Vector2.ZERO, r * 0.66, Color(0.68, 0.92, 1.0, 0.34), true, -1.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Crisp geometric white left-arrow (chevron + shaft) scaled to button size
		var sc := side / 48.0
		var a_tip := c + Vector2(-8.0, 0.0) * sc
		var a_top := c + Vector2(-0.5, -7.2) * sc
		var a_bot := c + Vector2(-0.5, 7.2) * sc
		var a_end := c + Vector2(8.2, 0.0) * sc
		var sh := Vector2(0.0, 1.8)
		var sh_col := Color(0.05, 0.26, 0.54, 0.55)
		draw_line(a_top + sh, a_tip + sh, sh_col, 4.4 * sc, true)
		draw_line(a_bot + sh, a_tip + sh, sh_col, 4.4 * sc, true)
		draw_line(a_tip + sh, a_end + sh, sh_col, 4.4 * sc, true)
		draw_line(a_top, a_tip, Color.WHITE, 4.2 * sc, true)
		draw_line(a_bot, a_tip, Color.WHITE, 4.2 * sc, true)
		draw_line(a_tip, a_end, Color.WHITE, 4.2 * sc, true)
		draw_circle(a_tip, 2.1 * sc, Color.WHITE, true, -1.0, true)
		draw_circle(a_top, 2.1 * sc, Color.WHITE, true, -1.0, true)
		draw_circle(a_bot, 2.1 * sc, Color.WHITE, true, -1.0, true)
		draw_circle(a_end, 2.1 * sc, Color.WHITE, true, -1.0, true)


# ==============================================================================
# GLOSSY TOP-RIGHT VIDEO BUTTON: [VIDEO PLAY ICON] + "领150金币"
# ==============================================================================
class VideoCoinsButton extends Button:
	var cute_font: Font = null
	var reward_amount: int = 500
	var _loading: bool = false
	var _press_anim: float = 0.0

	func set_reward_amount(val: int) -> void:
		reward_amount = val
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

	func set_loading(v: bool) -> void:
		_loading = v
		disabled = v
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var target := 1.0 if is_pressed() else 0.0
		var nv := lerpf(_press_anim, target, minf(delta * 18.0, 1.0))
		if absf(nv - _press_anim) > 0.002:
			_press_anim = nv
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40.0 or h < 20.0:
			return
		var bh := h - 4.0
		var y0 := _press_anim * 2.5
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.76, 0.34) if not _loading else Color(0.56, 0.66, 0.56)
		sb.border_color = Color(0.06, 0.44, 0.16)
		sb.border_width_left = 3
		sb.border_width_right = 3
		sb.border_width_top = 3
		sb.border_width_bottom = 5 - int(_press_anim * 2.0)
		sb.set_corner_radius_all(int(bh * 0.5))
		draw_style_box(sb, Rect2(0.0, y0, w, bh))

		# Rounded Video Player Icon on the left!
		var vx := 12.0
		var vy := y0 + bh * 0.5 - 12.0
		var vsb := StyleBoxFlat.new()
		vsb.bg_color = Color(1.0, 0.96, 0.80)
		vsb.set_corner_radius_all(8)
		draw_style_box(vsb, Rect2(vx, vy, 30.0, 24.0))
		var pc := Vector2(vx + 15.5, vy + 12.0)
		var tri := PackedVector2Array([
			pc + Vector2(-5.0, -6.5),
			pc + Vector2(-5.0, 6.5),
			pc + Vector2(6.5, 0.0),
		])
		draw_colored_polygon(tri, Color(0.12, 0.58, 0.22))

		var font := cute_font if cute_font != null else ThemeDB.fallback_font
		var txt := "加载中..." if _loading else ("领%d金币" % reward_amount)
		draw_string_outline(font, Vector2(44.0, y0 + bh * 0.5 + 8.0), txt, HORIZONTAL_ALIGNMENT_CENTER, w - 52.0, 21, 3, Color(0.04, 0.30, 0.10, 0.80))
		draw_string(font, Vector2(44.0, y0 + bh * 0.5 + 8.0), txt, HORIZONTAL_ALIGNMENT_CENTER, w - 52.0, 21, Color.WHITE)


# ==============================================================================
# REFERENCE-STYLE COMPACT ICON + VALUE HORIZONTAL STAT STRIP
# ==============================================================================
class CompactStatStrip extends Control:
	var cute_font: Font = null
	var tex_blade: Texture2D = null
	var tex_speed: Texture2D = null
	var tex_coin: Texture2D = null

	var _lv: int = 1
	var _cut: String = "34"
	var _spd: String = "165"
	var _coin: String = "100%"
	var _cut_d: String = ""
	var _spd_d: String = ""
	var _coin_d: String = ""

	func set_values(lv: int, cut_v: String, spd_v: String, coin_v: String, cut_d: String, spd_d: String, coin_d: String) -> void:
		_lv = lv
		_cut = cut_v
		_spd = spd_v
		_coin = coin_v
		_cut_d = cut_d
		_spd_d = spd_d
		_coin_d = coin_d
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 120.0 or h < 60.0:
			return
		var font := cute_font if cute_font != null else ThemeDB.fallback_font

		var seg := w / 3.0
		var ic_y := 36.0
		var ic_sz := 64.0

		var cols: Array[Dictionary] = [
			{"tex": tex_blade, "val": _cut, "delta": _cut_d},
			{"tex": tex_speed, "val": _spd, "delta": _spd_d},
			{"tex": tex_coin, "val": _coin, "delta": _coin_d},
		]
		for i in range(3):
			var col_x := seg * float(i)
			var ic_c := Vector2(col_x + seg * 0.5, ic_y)
			# Subtle floating drop shadow right below each icon on the grass!
			draw_set_transform(Vector2(ic_c.x, ic_c.y + ic_sz * 0.44), 0.0, Vector2(1.0, 0.30))
			draw_circle(Vector2.ZERO, ic_sz * 0.38, Color(0.03, 0.12, 0.02, 0.34), true, -1.0, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

			var tex: Texture2D = cols[i]["tex"]
			if tex != null:
				draw_texture_rect(tex, Rect2(ic_c.x - ic_sz * 0.5, ic_c.y - ic_sz * 0.5, ic_sz, ic_sz), false)

			var val_s: String = cols[i]["val"]
			var del_s: String = cols[i]["delta"]
			var outline_col := Color(0.08, 0.22, 0.04, 0.95)
			if del_s != "":
				draw_string_outline(font, Vector2(col_x, 93.0), val_s, HORIZONTAL_ALIGNMENT_CENTER, seg, 26, 6, outline_col)
				draw_string(font, Vector2(col_x, 93.0), val_s, HORIZONTAL_ALIGNMENT_CENTER, seg, 26, Color(1.0, 0.99, 0.94))
				draw_string_outline(font, Vector2(col_x, 114.0), del_s, HORIZONTAL_ALIGNMENT_CENTER, seg, 18, 5, outline_col)
				draw_string(font, Vector2(col_x, 114.0), del_s, HORIZONTAL_ALIGNMENT_CENTER, seg, 18, Color(0.66, 1.0, 0.40))
			else:
				draw_string_outline(font, Vector2(col_x, 99.0), val_s, HORIZONTAL_ALIGNMENT_CENTER, seg, 26, 6, outline_col)
				draw_string(font, Vector2(col_x, 99.0), val_s, HORIZONTAL_ALIGNMENT_CENTER, seg, 26, Color(1.0, 0.99, 0.94))


# ==============================================================================
# REFERENCE-STYLE CIRCULAR SKILL EMBLEM WITH BOTTOM NAME TAG
# ==============================================================================
class SkillCircleBadge extends Control:
	var cute_font: Font = null
	var _tex: Texture2D = null
	var _name: String = ""
	var _lv: int = 1

	func setup(tex: Texture2D, nm: String, lv: int) -> void:
		_tex = tex
		_name = nm
		_lv = lv
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40.0 or h < 40.0:
			return
		var font := cute_font if cute_font != null else ThemeDB.fallback_font
		var r := 30.0
		var c := Vector2(w * 0.5, r + 4.0)

		draw_circle(c + Vector2(0, 2.5), r + 3.0, Color(0.08, 0.24, 0.05, 0.24), true, -1.0, true)
		draw_circle(c, r + 2.8, Color(1.0, 0.84, 0.26), true, -1.0, true)
		draw_circle(c, r, Color(0.24, 0.56, 0.18), true, -1.0, true)
		if _tex != null:
			var sz := r * 1.92
			draw_texture_rect(_tex, Rect2(c.x - sz * 0.5, c.y - sz * 0.5, sz, sz), false)

		# Crisp skill name tag tucked across bottom rim
		var tw := w
		var th := 22.0
		var tr := Rect2(0.0, h - th, tw, th)
		var tsb := StyleBoxFlat.new()
		tsb.bg_color = Color(0.28, 0.18, 0.08, 0.94)
		tsb.set_corner_radius_all(11)
		draw_style_box(tsb, tr)
		draw_string(font, Vector2(0.0, tr.position.y + 16.5), _name, HORIZONTAL_ALIGNMENT_CENTER, tw, 15, Color(1.0, 0.98, 0.86))


# ==============================================================================
# ATMOSPHERIC SUNLIGHT MOTES OVER GARAGE_BG.JPG
# ==============================================================================
class SunlitMotesOverlay extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_delta: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 50.0 or h < 50.0:
			return
		# Seamless soft bottom depth vignette (no card/box!) so floating icons & numerals pop cleanly
		var grad_pts := PackedVector2Array([
			Vector2(0.0, h * 0.68),
			Vector2(w, h * 0.68),
			Vector2(w, h),
			Vector2(0.0, h),
		])
		var grad_cols := PackedColorArray([
			Color(0.04, 0.14, 0.03, 0.0),
			Color(0.04, 0.14, 0.03, 0.0),
			Color(0.04, 0.14, 0.03, 0.42),
			Color(0.04, 0.14, 0.03, 0.42),
		])
		draw_polygon(grad_pts, grad_cols)

		var t := Time.get_ticks_msec() * 0.001
		for i in range(14):
			var fi := float(i)
			var mx := fposmod(fi * 73.1 + sin(t * 0.7 + fi) * 22.0, w)
			var my := fposmod(h * 0.68 - t * (12.0 + fposmod(fi * 7.3, 14.0)) - fi * 46.0, h * 0.68)
			var r := 2.0 + fposmod(fi * 1.3, 2.2)
			draw_circle(Vector2(mx, my), r, Color(1.0, 0.98, 0.76, 0.42))


# ==============================================================================
# PROPORTIONED SWIPEABLE 3D HERO SHOWCASE (Tires Seated Dead-Center Inside Stone Circle!)
# ==============================================================================
class HeroShowcaseWidget extends Control:
	signal swiped(delta_dir: int)

	var cute_font: Font = null
	var tex_power: Texture2D = null
	var _id: String = "classic"
	var _tex: Texture2D = null
	var _unlocked: bool = true
	var _power: int = 1000
	var _power_pop: float = 0.0
	var _rarity_col: Color = Color(1.0, 0.98, 0.72)

	var _dragging: bool = false
	var _drag_start_x: float = 0.0
	var _drag_offset_x: float = 0.0
	var _slide_offset_x: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func setup_mower(mower_id: String, tex: Texture2D, unlocked: bool, power: int = 1000, r_col: Color = Color(1.0, 0.98, 0.72)) -> void:
		if mower_id == _id and power > _power:
			_power_pop = 1.0
		_id = mower_id
		_tex = tex
		_unlocked = unlocked
		_power = power
		_rarity_col = r_col
		queue_redraw()

	func trigger_slide(dir: int) -> void:
		_slide_offset_x = 95.0 if dir > 0 else -95.0

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_dragging = true
					_drag_start_x = mb.position.x
					_drag_offset_x = 0.0
				elif _dragging:
					_finish_drag(mb.position.x)
		elif event is InputEventMouseMotion and _dragging:
			var mm := event as InputEventMouseMotion
			_drag_offset_x = clampf(mm.position.x - _drag_start_x, -110.0, 110.0)
			queue_redraw()
		elif event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed:
				_dragging = true
				_drag_start_x = st.position.x
				_drag_offset_x = 0.0
			elif _dragging:
				_finish_drag(st.position.x)
		elif event is InputEventScreenDrag and _dragging:
			var sd := event as InputEventScreenDrag
			_drag_offset_x = clampf(sd.position.x - _drag_start_x, -110.0, 110.0)
			queue_redraw()

	func _finish_drag(end_x: float) -> void:
		var dx := end_x - _drag_start_x
		_dragging = false
		_drag_offset_x = 0.0
		if absf(dx) >= 38.0:
			swiped.emit(1 if dx < 0.0 else -1)
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		if absf(_slide_offset_x) > 0.5:
			_slide_offset_x = lerpf(_slide_offset_x, 0.0, minf(delta * 14.0, 1.0))
		else:
			_slide_offset_x = 0.0
		if _power_pop > 0.005:
			_power_pop = maxf(0.0, _power_pop - delta * 3.6)
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 60.0 or h < 60.0:
			return
		var t := Time.get_ticks_msec() * 0.001
		var hero_sz := clampf(minf(w * 1.04, h * 0.88), 220.0, 326.0)
		var ring_r := hero_sz * 0.44
		# Anchor tires cleanly inside the center of the painted stone circle (~55.5% viewport height!)
		var vp_h := get_viewport_rect().size.y
		var global_top := get_global_rect().position.y
		var target_tire_y := clampf(vp_h * 0.562 - global_top, h * 0.64, h - 8.0)
		var c := Vector2(w * 0.5 + _drag_offset_x * 0.55 + _slide_offset_x, target_tire_y - hero_sz * 0.35)

		# Soft flat perspective rarity-tinted pedestal highlight strictly inside the stone ring
		var glow_col := Color(1.0, 0.98, 0.72, 0.14) if _id == "classic" else Color(_rarity_col.r, _rarity_col.g, _rarity_col.b, 0.24)
		draw_set_transform(Vector2(c.x, target_tire_y - 8.0), 0.0, Vector2(1.0, 0.38))
		draw_circle(Vector2.ZERO, ring_r * 0.92, glow_col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if _id == "volt":
			var hex := PackedVector2Array()
			for i in range(7):
				var a := t * 1.3 + float(i) * (TAU / 6.0)
				hex.append(Vector2(c.x + cos(a) * ring_r * 1.08, target_tire_y - 12.0 + sin(a) * ring_r * 0.42))
			draw_polyline(hex, Color(0.50, 0.96, 1.0, 0.90), 3.4, false)
		elif _id == "cyclone" or _id == "rainbow":
			for i in range(4):
				var a := t * 4.0 + float(i) * (PI * 0.5)
				draw_set_transform(Vector2(c.x, target_tire_y - 10.0), 0.0, Vector2(1.0, 0.40))
				draw_arc(Vector2.ZERO, ring_r * 1.08, a, a + 0.95, 12, Color(1.0, 0.90, 0.24, 0.88), 5.0, false)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif _id == "crusher":
			var g := 0.50 + 0.30 * sin(t * 7.0)
			draw_set_transform(Vector2(c.x, target_tire_y - 10.0), 0.0, Vector2(1.0, 0.40))
			draw_arc(Vector2.ZERO, ring_r * 1.04, 0.0, TAU, 28, Color(1.0, 0.52, 0.14, g), 4.5, false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif _id == "frost":
			draw_set_transform(Vector2(c.x, target_tire_y - 10.0), 0.0, Vector2(1.0, 0.40))
			for i in range(6):
				var a := t * 2.8 + float(i) * (TAU / 6.0)
				draw_arc(Vector2.ZERO, ring_r * 1.08, a, a + 0.65, 10, Color(0.32, 0.96, 1.0, 0.92), 5.0, true)
			draw_arc(Vector2.ZERO, ring_r * 0.96, -t * 1.8, -t * 1.8 + TAU, 28, Color(0.86, 0.98, 1.0, 0.65), 2.8, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if _tex != null:
			var bob := sin(t * 2.6) * 2.2
			var sz := hero_sz
			# Grounded 3/4-perspective oval contact shadow resting right inside the stone ring!
			draw_set_transform(Vector2(c.x + 2.0, target_tire_y - 4.0), 0.0, Vector2(1.22, 0.34))
			draw_circle(Vector2.ZERO, sz * 0.31, Color(0.08, 0.22, 0.04, 0.34))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var tint := Color.WHITE if _unlocked else Color(0.95, 0.96, 0.99, 0.98)
			draw_texture_rect(_tex, Rect2(c.x - sz * 0.5, c.y - sz * 0.5 + bob, sz, sz), false, tint)

		# Sleek Power Rating Capsule ([Attack Sword Icon] + Number) right at lower rim of stone circle!
		var font := cute_font if cute_font != null else ThemeDB.fallback_font
		var power_y := vp_h * 0.595 - global_top
		var p_scale := 1.0 + sin(_power_pop * PI) * 0.16
		var pw := 156.0
		var ph := 44.0
		draw_set_transform(Vector2(w * 0.5, power_y), 0.0, Vector2(p_scale, p_scale))

		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(0.14, 0.22, 0.12, 0.88)
		psb.border_color = Color(1.0, 0.86, 0.36, 0.92)
		psb.set_border_width_all(3)
		psb.set_corner_radius_all(22)
		psb.shadow_color = Color(0.02, 0.08, 0.02, 0.32)
		psb.shadow_size = 5
		draw_style_box(psb, Rect2(-pw * 0.5, -ph * 0.5, pw, ph))

		# Glossy Hand-Painted Attack Sword Sprite on left side of Power Capsule!
		if tex_power != null:
			var psz := 32.0
			draw_texture_rect(tex_power, Rect2(-pw * 0.5 + 12.0, -psz * 0.5, psz, psz), false)
		else:
			var sc := Vector2(-pw * 0.5 + 26.0, 0.0)
			draw_circle(sc, 9.0, Color(1.0, 0.86, 0.28), true, -1.0, true)

		# Bold Power Rating Numerals
		var p_txt := "%d" % _power
		draw_string(font, Vector2(-pw * 0.5 + 44.0, 9.0), p_txt, HORIZONTAL_ALIGNMENT_CENTER, pw - 54.0, 25, Color(1.0, 0.98, 0.90))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ==============================================================================
# LIVE ANIMATED COSMETIC PREVIEW STAGE (Shows Equipped Hero + Trail + Blade Aura!)
# ==============================================================================
class WardrobePreviewStage extends Control:
	var cute_font: Font = null
	var _hero_tex: Texture2D = null
	var _trail_id: String = "default"
	var _blade_id: String = "default"
	var _status_text: String = ""
	var _show_trail := true
	var _time := 0.0

	func setup(hero_tex: Texture2D, trail_id: String, blade_id: String, status_text: String, show_trail: bool) -> void:
		if not show_trail and (_show_trail or _blade_id != blade_id):
			_time = 0.0
		_hero_tex = hero_tex
		_trail_id = trail_id
		_blade_id = blade_id
		_status_text = status_text
		_show_trail = show_trail
		queue_redraw()

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			_time += delta
			queue_redraw()

	const SHOWCASE_SIZE := 156.0
	# The showcase sprite points down-left. Its rear deck sits above and right of center.
	const EXHAUST_UV := Vector2(0.65, 0.38)
	const EXHAUST_AXIS := Vector2(0.82, -0.57)

	func _trail_position(age: float, time: float) -> Vector2:
		var center := Vector2(size.x * 0.5, size.y * 0.43 + sin(time * 2.4) * 13.0)
		var length := minf(size.x * 0.38, size.y * 0.88)
		return center + length * (EXHAUST_AXIS * age + Vector2(0.05, 0.22) * age * age)

	func _showcase_rect(center: Vector2, time: float) -> Rect2:
		var bob := sin(time * 3.0) * 3.0
		return Rect2(center - Vector2.ONE * SHOWCASE_SIZE * 0.5 + Vector2(0.0, bob - 8.0), Vector2.ONE * SHOWCASE_SIZE)

	func _ribbon_point(age: float, time: float) -> Vector2:
		var sprite_rect := _showcase_rect(_trail_position(age, time - age * age * 0.45), time)
		var wave := sin(age * 5.4 - time * 3.7) * 19.0
		if _trail_id == "cyber":
			wave += sin(age * 39.0 - time * 12.0) * 5.0
		return sprite_rect.position + sprite_rect.size * EXHAUST_UV + Vector2.DOWN * age * age * wave

	func _ribbon_normal(age: float, time: float) -> Vector2:
		var before := _ribbon_point(maxf(0.0, age - 0.005), time)
		var after := _ribbon_point(minf(1.0, age + 0.005), time)
		return (after - before).normalized().orthogonal() * -1.0

	func _draw_ribbon(time: float, palette: Array[Color], width: float) -> void:
		const SEGMENTS := 28
		for i in range(SEGMENTS - 1, -1, -1):
			var near_age := float(i) / SEGMENTS
			var far_age := float(i + 1) / SEGMENTS
			var near_point := _ribbon_point(near_age, time)
			var far_point := _ribbon_point(far_age, time)
			var near_normal := _ribbon_normal(near_age, time)
			var far_normal := _ribbon_normal(far_age, time)
			var near_width := width * pow(1.0 - near_age, 0.75)
			var far_width := maxf(0.05, width * pow(1.0 - far_age, 0.75))
			var near_alpha := (1.0 - near_age) * 0.94
			var far_alpha := (1.0 - far_age) * 0.94
			var glint := pow(maxf(0.0, sin(near_age * 20.0 - time * 11.0)), 7.0) * 0.27

			for band in range(palette.size()):
				var top := float(band) / palette.size() - 0.5
				var bottom := float(band + 1) / palette.size() - 0.5
				var ink := palette[band].lerp(Color.WHITE, glint)
				var points := PackedVector2Array([near_point + near_normal * near_width * top, far_point + far_normal * far_width * top,
					far_point + far_normal * far_width * bottom, near_point + near_normal * near_width * bottom])
				var colors := PackedColorArray([Color(ink, near_alpha), Color(ink, far_alpha), Color(ink, far_alpha), Color(ink, near_alpha)])
				draw_polygon(points, colors)

	func _draw_trail(time: float) -> void:
		var definition: Dictionary = ProgressManager.TRAIL_DEFS[_trail_id]
		var primary: Color = definition["col1"]
		var highlight: Color = definition["col2"]
		var palette: Array[Color] = [primary.darkened(0.20), primary, highlight, primary]
		var width := 32.0
		match _trail_id:
			"default":
				width = 14.0
			"sakura":
				palette = [Color("ee5baf"), primary, highlight, Color("fff3fa"), primary]
			"flame":
				palette = [Color("e83936"), primary, highlight, Color("fff3b0"), primary]
				width = 39.0
			"cyber":
				palette = [highlight, Color("3194ff"), Color("edffff"), primary, highlight]
				width = 27.0
			"galaxy":
				palette = [Color("7033be"), Color("dd74ff"), primary, highlight, Color("5076fa")]
				width = 40.0
			"gold_ribbon":
				palette = [Color("c87612"), primary, Color("fff6bd"), highlight, Color("f39821")]
				width = 38.0
		_draw_ribbon(time, palette, width)
		for i in range(17):
			var age := fposmod(time * 1.05 + float(i) / 17.0, 1.0)
			var spread := sin(float(i) * 2.39) * (7.0 + age * 24.0)
			var normal := _ribbon_normal(age, time)
			var point := _ribbon_point(age, time) + normal * spread * 1.55 * smoothstep(0.0, 0.42, age)
			var alpha := (1.0 - age) * smoothstep(0.0, 0.1, age)
			var ink := Color(primary.lerp(highlight, fposmod(i * 0.37, 1.0)), alpha)
			var scale_factor := lerpf(1.15, 0.55, age)
			draw_set_transform(point, normal.angle() - PI * 0.5 + sin(time * 6.0 + i) * 0.65, Vector2(-scale_factor, scale_factor))
			match _trail_id:
				"sakura":
					draw_colored_polygon(PackedVector2Array([Vector2(-7, 0), Vector2(-3, -4), Vector2(3, -5), Vector2(8, -2), Vector2(6, 0), Vector2(8, 2), Vector2(2, 5), Vector2(-3, 4)]), ink)
					draw_line(Vector2(-5, 1), Vector2(3, -1), Color(highlight, alpha), 1.3, true)
				"flame":
					draw_colored_polygon(PackedVector2Array([Vector2(-15, 3), Vector2(-5, -5), Vector2(5, -4), Vector2(8, 0), Vector2(5, 4), Vector2(-2, 5)]), ink)
					draw_line(Vector2(-7, 2), Vector2(4, 0), Color(highlight, alpha), 2.0, true)
				"cyber":
					var zigzag := PackedVector2Array([Vector2(-13, 4), Vector2(-5, -4), Vector2(-2, 3), Vector2(8, -4)])
					draw_polyline(zigzag, Color(primary, alpha * 0.35), 5.5, true)
					draw_polyline(zigzag, ink, 2.2, true)
				"galaxy", "gold_ribbon":
					draw_circle(Vector2.ZERO, 8.5, Color(ink, alpha * 0.24), true, -1.0, true)
					draw_colored_polygon(PackedVector2Array([Vector2(-7, 0), Vector2(-2, -2), Vector2(0, -7), Vector2(2, -2), Vector2(7, 0), Vector2(2, 2), Vector2(0, 7), Vector2(-2, 2)]), ink)
					draw_circle(Vector2.ZERO, 1.8, Color.WHITE * Color(1, 1, 1, alpha))
				_:
					draw_colored_polygon(PackedVector2Array([Vector2(-8, 2), Vector2(-2, -3), Vector2(7, -2), Vector2(2, 3)]), ink)
		draw_set_transform(Vector2.ZERO)

	const BladeSpinFX = preload("res://scripts/blade_spin_fx.gd")

	func _draw_blade_attack(center: Vector2, time: float, max_radius: float) -> void:
		var elapsed := fposmod(time, 1.28) - 0.14
		if elapsed < 0.0 or elapsed >= BladeSpinFX.DURATION or max_radius < 24.0:
			return
		var phase := elapsed / BladeSpinFX.DURATION
		draw_set_transform(center + Vector2(0.0, 15.0 + sin(time * 3.0) * 3.0), 0.0, Vector2(1.0, 0.48))
		BladeSpinFX.draw_spin(self, _blade_id, max_radius, BladeSpinFX.spin_angle(2.53, phase), phase)
		draw_set_transform(Vector2.ZERO)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 80.0 or h < 80.0:
			return
		var t := _time
		var c := _trail_position(0.0, t) if _show_trail else Vector2(w * 0.5, h * 0.40)

		# 1. Soft sunlit circular turf platform glow
		draw_set_transform(Vector2(c.x, c.y + 42.0), 0.0, Vector2(1.0, 0.36))
		draw_circle(Vector2.ZERO, 96.0, Color(0.08, 0.24, 0.04, 0.34))
		draw_circle(Vector2.ZERO, 88.0, Color(0.98, 0.96, 0.78, 0.22))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if _show_trail:
			_draw_trail(t)

		# 4. Equipped Hero Sprite bobbing smoothly
		if _hero_tex != null:
			draw_texture_rect(_hero_tex, _showcase_rect(c, t), false)
		if not _show_trail:
			_draw_blade_attack(c, t, minf(w * 0.39, (h * 0.60 - 66.0) / 0.48))

		# 5. Clean Preview Status Pill at Bottom of Stage
		if _status_text != "":
			var font := cute_font if cute_font != null else ThemeDB.fallback_font
			var pw := minf(332.0, w - 24.0)
			var ph := 38.0
			var pr := Rect2(w * 0.5 - pw * 0.5, h - ph - 2.0, pw, ph)
			var psb := StyleBoxFlat.new()
			psb.bg_color = Color(0.14, 0.10, 0.28, 0.86)
			psb.border_color = Color(0.84, 0.68, 1.0, 0.92)
			psb.set_border_width_all(2)
			psb.set_corner_radius_all(19)
			draw_style_box(psb, pr)
			draw_string(font, Vector2(pr.position.x, pr.position.y + 26.0), _status_text, HORIZONTAL_ALIGNMENT_CENTER, pw, 19, Color(1.0, 0.98, 0.90))


# ==============================================================================
# MOBILE-NATIVE FULL-WIDTH BOTTOM NAVIGATION TAB ITEM (Icon + Label + Indicator)
# ==============================================================================
class BottomNavTabItem extends Button:
	var cute_font: Font = null
	var label_text: String = ""
	var icon_tex: Texture2D = null
	var accent_col: Color = Color(0.46, 0.96, 0.36)
	var _selected: bool = false
	var _anim: float = 0.0

	func _ready() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", empty)
		add_theme_stylebox_override("hover", empty)
		add_theme_stylebox_override("pressed", empty)
		add_theme_stylebox_override("disabled", empty)
		add_theme_stylebox_override("focus", empty)

	func set_selected(sel: bool) -> void:
		_selected = sel
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var tgt := 1.0 if _selected else 0.0
		if absf(_anim - tgt) > 0.005:
			_anim = lerpf(_anim, tgt, minf(delta * 14.0, 1.0))
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40.0 or h < 44.0:
			return
		var cx := w * 0.5
		var font := cute_font if cute_font != null else ThemeDB.fallback_font

		# 1. Soft top-down active glow wash (clean navigation tab feel, NOT a chunky pill button!)
		if _anim > 0.02:
			var wash_pts := PackedVector2Array([
				Vector2(0.0, 0.0), Vector2(w, 0.0),
				Vector2(w, h), Vector2(0.0, h),
			])
			var wash_cols := PackedColorArray([
				Color(accent_col.r, accent_col.g, accent_col.b, 0.24 * _anim),
				Color(accent_col.r, accent_col.g, accent_col.b, 0.24 * _anim),
				Color(accent_col.r, accent_col.g, accent_col.b, 0.04 * _anim),
				Color(accent_col.r, accent_col.g, accent_col.b, 0.04 * _anim),
			])
			draw_polygon(wash_pts, wash_cols)

			# Crisp glowing top indicator bar centered at top edge of active tab
			var ind_w := lerpf(32.0, 88.0, _anim)
			var isb := StyleBoxFlat.new()
			isb.bg_color = accent_col
			isb.set_corner_radius_all(3)
			draw_style_box(isb, Rect2(cx - ind_w * 0.5, 2.0, ind_w, 5.5))

		# 2. Large Crisp Mipmapped Icon on Top (gently lifts & scales when active!)
		var ic_sz := lerpf(46.0, 54.0, _anim)
		var ic_y := lerpf(34.0, 31.0, _anim)
		if _anim > 0.05:
			draw_circle(Vector2(cx, ic_y), ic_sz * 0.56, Color(accent_col.r, accent_col.g, accent_col.b, 0.22 * _anim), true, -1.0, true)
		if icon_tex != null:
			var ic_mod := Color(1.0, 1.0, 1.0, lerpf(0.68, 1.0, _anim))
			draw_texture_rect(icon_tex, Rect2(cx - ic_sz * 0.5, ic_y - ic_sz * 0.5, ic_sz, ic_sz), false, ic_mod)

		# 3. Bold Mobile-Legible Label Below Icon
		var txt_col := Color(0.86, 0.92, 0.82, 0.74).lerp(Color(1.0, 0.99, 0.92, 1.0), _anim)
		var fs := 22 if _selected else 20
		if _selected:
			draw_string_outline(font, Vector2(0.0, h - 10.0), label_text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, 4, Color(0.05, 0.14, 0.04, 0.88))
		draw_string(font, Vector2(0.0, h - 10.0), label_text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, txt_col)
