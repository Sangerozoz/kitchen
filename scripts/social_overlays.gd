extends Control
class_name SocialOverlays

signal signin_claim_clicked()
signal signin_double_ad_clicked()
signal closed()

var cute_font: Font = null
var _progress: ProgressManager = null
var _ad_loading: bool = false

var _tex_coin: Texture2D
var _tex_sakura: Texture2D
var _tex_celestial: Texture2D
var _tex_lucky: Texture2D
var _tex_crown: Texture2D

var _signin_root: ColorRect
var _signin_grid: GridContainer
var _signin_day7_box: PanelContainer
var _signin_day7_lbl: Label
var _signin_day7_tag: Label
var _signin_claim_btn: Button
var _signin_double_btn: Button


var _lb_root: ColorRect
var _lb_my_rank_lbl: Label
var _lb_my_score_lbl: Label
var _lb_gap_lbl: Label
var _lb_list_vbox: VBoxContainer
var _lb_native_btn: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex_coin = load("res://assets/sprites/icon_coin.png")
	_tex_sakura = load("res://assets/sprites/skin_trail_sakura.png")
	_tex_celestial = load("res://assets/sprites/skin_blade_celestial.png")
	_tex_lucky = load("res://assets/ui/star_gold.png")
	_tex_crown = load("res://assets/ui/icon_crown.png")
	_build_signin_ui()
	_build_leaderboard_ui()

func set_ad_loading(loading: bool) -> void:
	_ad_loading = loading
	if _signin_root != null and _signin_root.visible:
		refresh_signin()

func open_signin(prog: ProgressManager) -> void:
	_progress = prog
	if _lb_root != null:
		_lb_root.visible = false
	_signin_root.visible = true
	refresh_signin()

func open_leaderboard(prog: ProgressManager) -> void:
	_progress = prog
	if _signin_root != null:
		_signin_root.visible = false
	if OS.has_feature("web"):
		if _progress != null and _progress.best_score > 0:
			JavaScriptBridge.eval("window.__TapLeaderboardBridge && window.__TapLeaderboardBridge.submitScore(%d)" % _progress.best_score)
		var ready_v = JavaScriptBridge.eval("window.__TapLeaderboardBridge ? window.__TapLeaderboardBridge.isCloudReady() : false")
		if bool(ready_v):
			# Option A: Launch TapTap's official native full-server Leaderboard UI directly!
			var res = JavaScriptBridge.eval("window.__TapLeaderboardBridge.openNativeUI()")
			if String(res) == "opened":
				return
		JavaScriptBridge.eval("window.__TapLeaderboardBridge && window.__TapLeaderboardBridge.refreshScores()")
	_lb_root.visible = true
	refresh_leaderboard()

func hide_all() -> void:
	if _signin_root != null:
		_signin_root.visible = false
	if _lb_root != null:
		_lb_root.visible = false

# ==============================================================================
# 7-DAY SHORT-CYCLE HIGH-RETENTION SIGN-IN UI (七日好礼签到)
# ==============================================================================
func _build_signin_ui() -> void:
	_signin_root = ColorRect.new()
	_signin_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_signin_root.color = Color(0.05, 0.14, 0.04, 0.72)
	_signin_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_signin_root.visible = false
	add_child(_signin_root)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_signin_root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(512.0, 0.0)
	card.name = "SigninCard"
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color("fff8e8")
	csb.border_color = Color("538240")
	csb.set_border_width_all(3)
	csb.set_corner_radius_all(30)
	csb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	csb.shadow_size = 18
	csb.content_margin_left = 18
	csb.content_margin_right = 18
	csb.content_margin_top = 18
	csb.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", csb)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 15)
	card.add_child(vb)

	# Header Row
	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var title := _make_lbl("七日好礼签到", 34, Color("23492b"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var close_b := _make_3d_btn("", Color("e7efd9"), Color("b5c8a4"), Color("294b2c"))
	close_b.name = "SigninClose"
	close_b.tooltip_text = "关闭签到"
	close_b.accessibility_name = "关闭签到"
	close_b.custom_minimum_size = Vector2(56, 56)
	close_b.draw.connect(func() -> void:
		var icon_center := close_b.size * 0.5
		var slash := Vector2(7, 7)
		var backslash := Vector2(-7, 7)
		var ink := Color("294b2c")
		close_b.draw_line(icon_center - slash, icon_center + slash, ink, 3.0, true)
		close_b.draw_line(icon_center - backslash, icon_center + backslash, ink, 3.0, true)
	)
	close_b.pressed.connect(func() -> void:
		_signin_root.visible = false
		closed.emit()
	)
	hdr.add_child(close_b)


	# Days 1-6 Grid (3 columns x 2 rows)
	_signin_grid = GridContainer.new()
	_signin_grid.columns = 3
	_signin_grid.add_theme_constant_override("h_separation", 10)
	_signin_grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(_signin_grid)

	# Day 7 Full-Width Grand Prize Showcase Banner
	_signin_day7_box = PanelContainer.new()
	var d7_sb := StyleBoxFlat.new()
	d7_sb.bg_color = Color("3a294c")
	d7_sb.border_color = Color("c99555")
	d7_sb.set_border_width_all(2)
	d7_sb.border_width_bottom = 4
	d7_sb.set_corner_radius_all(20)
	d7_sb.content_margin_left = 14
	d7_sb.content_margin_right = 14
	d7_sb.content_margin_top = 10
	d7_sb.content_margin_bottom = 10
	_signin_day7_box.add_theme_stylebox_override("panel", d7_sb)
	vb.add_child(_signin_day7_box)

	var d7_h := HBoxContainer.new()
	d7_h.add_theme_constant_override("separation", 14)
	_signin_day7_box.add_child(d7_h)

	var prize_stage := Control.new()
	prize_stage.custom_minimum_size = Vector2(116, 103)
	prize_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prize_stage.draw.connect(func() -> void:
		var center_point := prize_stage.size * 0.5
		prize_stage.draw_circle(center_point, 45, Color("4c365d"), true, -1.0, true)
		prize_stage.draw_circle(center_point, 36, Color("60476c"), true, -1.0, true)
		prize_stage.draw_arc(center_point, 42, 0.0, TAU, 48, Color("a78083"), 1.0, true)
		for offset in [Vector2(-44, -19), Vector2(43, 21), Vector2(39, -30)]:
			var point: Vector2 = center_point + offset
			var tips := PackedVector2Array([point + Vector2(0, -7), point + Vector2(3, 0), point + Vector2(0, 7), point + Vector2(-3, 0)])
			prize_stage.draw_colored_polygon(tips, Color("f6ce86"))
	)
	d7_h.add_child(prize_stage)
	var d7_ic := TextureRect.new()
	d7_ic.texture = _tex_celestial
	d7_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	d7_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	d7_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prize_stage.add_child(d7_ic)
	d7_ic.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	d7_ic.offset_left = -39
	d7_ic.offset_top = -39
	d7_ic.offset_right = 39
	d7_ic.offset_bottom = 39

	var d7_v := VBoxContainer.new()
	d7_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d7_v.alignment = BoxContainer.ALIGNMENT_CENTER
	d7_v.add_theme_constant_override("separation", 4)
	d7_h.add_child(d7_v)

	_signin_day7_tag = _make_lbl("第 7 天 · 签到大奖", 19, Color("f6ce86"))
	d7_v.add_child(_signin_day7_tag)
	_signin_day7_lbl = _make_lbl("", 22, Color("fff5e1"))
	_signin_day7_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d7_v.add_child(_signin_day7_lbl)

	# Action Buttons Row
	var act_h := HBoxContainer.new()
	act_h.add_theme_constant_override("separation", 12)
	vb.add_child(act_h)

	_signin_claim_btn = _make_3d_btn("立即签到领取", Color(0.22, 0.78, 0.32), Color(0.08, 0.46, 0.14), Color.WHITE, 22)
	_signin_claim_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_signin_claim_btn.custom_minimum_size = Vector2(0, 62)
	_signin_claim_btn.pressed.connect(func() -> void: signin_claim_clicked.emit())
	act_h.add_child(_signin_claim_btn)

	_signin_double_btn = _make_3d_btn("看视频·双倍领", Color(1.0, 0.68, 0.10), Color(0.72, 0.36, 0.02), Color(0.28, 0.12, 0.02), 21)
	_signin_double_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_signin_double_btn.custom_minimum_size = Vector2(0, 62)
	_signin_double_btn.pressed.connect(func() -> void: signin_double_ad_clicked.emit())
	act_h.add_child(_signin_double_btn)

func refresh_signin() -> void:
	if _progress == null or _signin_grid == null:
		return
	for ch in _signin_grid.get_children():
		_signin_grid.remove_child(ch)
		ch.queue_free()

	var claimed_n := _progress.get_effective_signin_claimed()
	var can_claim := _progress.can_claim_signin_today()
	var next_day := _progress.get_next_signin_day()


	for i in range(6):
		var def: Dictionary = ProgressManager.SIGNIN_REWARDS[i]
		var day_num := i + 1
		var is_done := day_num <= claimed_n
		var is_today := can_claim and (day_num == next_day)

		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tsb := StyleBoxFlat.new()
		var featured := day_num == 3 or day_num == 5
		tsb.bg_color = Color("f6eaf4") if featured else Color("fffcf5")
		tsb.border_color = Color("d8bfd7") if featured else Color("e6d9bd")
		if is_done:
			tsb.bg_color = Color("edf4e5")
			tsb.border_color = Color("a8c39d")
		elif is_today:
			tsb.bg_color = Color("fff0c7")
			tsb.border_color = Color("d9952f")
		tsb.set_border_width_all(3 if is_today else 2)
		tsb.border_width_bottom = 4 if is_today else 3
		tsb.set_corner_radius_all(16)
		tsb.content_margin_left = 6
		tsb.content_margin_right = 6
		tsb.content_margin_top = 6
		tsb.content_margin_bottom = 6
		tile.add_theme_stylebox_override("panel", tsb)
		_signin_grid.add_child(tile)

		var tv := VBoxContainer.new()
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", 4)
		tile.add_child(tv)

		var day_lbl := _make_lbl("第%d天" % day_num, 17, Color(0.16, 0.52, 0.18) if is_done else (Color(0.86, 0.36, 0.02) if is_today else Color(0.46, 0.32, 0.16)))
		day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(day_lbl)

		var ic_key := String(def.get("icon", "coin"))
		var ic_tex := _tex_coin
		if ic_key == "sakura":
			ic_tex = _tex_sakura
		elif ic_key == "lucky":
			ic_tex = _tex_lucky
		var ic := TextureRect.new()
		ic.texture = ic_tex
		ic.custom_minimum_size = Vector2(56, 56)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.modulate = Color(1, 1, 1, 0.55) if is_done else Color.WHITE
		tv.add_child(ic)

		var r_txt := "%d 金币" % int(def["amount"]) if def["type"] == "coins" else String(def["short"])
		if is_today and def["type"] == "skin" and _progress.is_skin_unlocked(String(def["cat"]), String(def["skin_id"])):
			r_txt = "%d 金币" % int(def["fallback_coins"])
		var r_lbl := _make_lbl(r_txt, 20, Color("3f342a"))
		r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(r_lbl)
		var status_text := "已领取" if is_done else ("今日可领" if is_today else "未到领取日")
		var status_color := Color("376a37") if is_done else (Color("8b4a0e") if is_today else Color("685c4e"))
		var status := _make_lbl(status_text, 19, status_color)
		status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var status_badge := PanelContainer.new()
		var badge_style := StyleBoxFlat.new()
		badge_style.bg_color = Color("d9e9d1") if is_done else (Color("ffe0a2") if is_today else Color("3f342a0c"))
		badge_style.set_corner_radius_all(9)
		badge_style.content_margin_left = 7
		badge_style.content_margin_right = 7
		status_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		status_badge.add_theme_stylebox_override("panel", badge_style)
		status_badge.add_child(status)
		tv.add_child(status_badge)

	# Day 7 banner styling
	var d7_done := claimed_n >= 7
	var d7_today := can_claim and (next_day == 7)
	_signin_day7_tag.text = "第 7 天 · 已领取" if d7_done else ("第 7 天 · 今日可领" if d7_today else "第 7 天 · 签到大奖")
	var grand_prize: Dictionary = ProgressManager.SIGNIN_REWARDS[6]
	_signin_day7_lbl.text = _signin_reward_text(grand_prize) if not d7_done else "本轮大奖已领取"

	# Claim & Double Video buttons
	if can_claim:
		_signin_claim_btn.disabled = _ad_loading
		var btn_txt := "立即抽奖领取!" if next_day == 5 else ("领取第%d天奖励" % next_day)
		_style_btn(_signin_claim_btn, btn_txt, Color(0.22, 0.78, 0.32), Color(0.08, 0.46, 0.14), Color.WHITE)
		var show_dbl := _progress.is_today_signin_coin_day()
		_signin_double_btn.visible = show_dbl
		_signin_double_btn.disabled = _ad_loading
		if show_dbl:
			_style_btn(_signin_double_btn, "加载中..." if _ad_loading else "看视频 · 双倍领", Color("fff0cf"), Color("d5aa67"), Color("704416"))
	else:
		_signin_claim_btn.disabled = true
		_style_btn(_signin_claim_btn, "今日已签到 · 明日再来", Color(0.76, 0.74, 0.68), Color(0.54, 0.52, 0.46), Color(0.42, 0.38, 0.32))
		_signin_double_btn.visible = false

func _signin_reward_text(reward: Dictionary) -> String:
	match reward["type"]:
		"coins":
			return "%d 金币" % int(reward["amount"])
		"skin", "grand_prize":
			var category := String(reward["cat"])
			var skin_id := String(reward["skin_id"])
			if _progress.is_skin_unlocked(category, skin_id):
				return "%d 金币（装扮已拥有）" % int(reward["fallback_coins"])
			if reward["type"] == "grand_prize":
				return "%s + %d 金币" % [ProgressManager.BLADE_DEFS[skin_id]["name"], reward["coins"]]
	return String(reward["title"])

# ==============================================================================
# LEADERBOARD UI (草坪积分排行榜 — TapTap Cloud SDK + Season Challengers!)
# ==============================================================================
func _build_leaderboard_ui() -> void:
	_lb_root = ColorRect.new()
	_lb_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lb_root.color = Color(0.05, 0.14, 0.04, 0.72)
	_lb_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_lb_root.visible = false
	add_child(_lb_root)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lb_root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(486.0, 690.0)
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(1.0, 0.98, 0.90)
	csb.border_color = Color(0.94, 0.64, 0.08)
	csb.set_border_width_all(6)
	csb.set_corner_radius_all(30)
	csb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	csb.shadow_size = 18
	csb.content_margin_left = 18
	csb.content_margin_right = 18
	csb.content_margin_top = 18
	csb.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", csb)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	# Header
	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var title := _make_lbl("草坪积分排行榜", 30, Color(0.36, 0.18, 0.02))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	var close_b := _make_3d_btn("关闭", Color(0.92, 0.40, 0.32), Color(0.60, 0.16, 0.12), Color.WHITE, 20)
	close_b.custom_minimum_size = Vector2(88, 46)
	close_b.pressed.connect(func() -> void:
		_lb_root.visible = false
		closed.emit()
	)
	hdr.add_child(close_b)

	# My Rank Hero Summary Card
	var my_box := PanelContainer.new()
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0.99, 0.92, 0.70)
	msb.border_color = Color(0.90, 0.56, 0.08)
	msb.set_border_width_all(3)
	msb.set_corner_radius_all(20)
	msb.content_margin_left = 16
	msb.content_margin_right = 16
	msb.content_margin_top = 12
	msb.content_margin_bottom = 12
	my_box.add_theme_stylebox_override("panel", msb)
	vb.add_child(my_box)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 5)
	my_box.add_child(mv)

	var mr_h := HBoxContainer.new()
	mv.add_child(mr_h)
	_lb_my_rank_lbl = _make_lbl("我的排名：第 -- 名", 22, Color(0.46, 0.18, 0.02))
	_lb_my_rank_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mr_h.add_child(_lb_my_rank_lbl)
	_lb_my_score_lbl = _make_lbl("0 分", 24, Color(0.92, 0.40, 0.04))
	mr_h.add_child(_lb_my_score_lbl)

	_lb_gap_lbl = _make_lbl("打完一局即可上榜冲击更高名次！", 17, Color(0.50, 0.32, 0.12))
	mv.add_child(_lb_gap_lbl)

	# Scrollable Ranking List (touch-friendly vertical drag!)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.scroll_deadzone = 6
	vb.add_child(sc)

	_lb_list_vbox = VBoxContainer.new()
	_lb_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lb_list_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_lb_list_vbox.add_theme_constant_override("separation", 8)
	sc.add_child(_lb_list_vbox)

	# Optional TapTap Native Official Leaderboard Button (shown when configured in TapTap App)
	_lb_native_btn = _make_3d_btn("打开 TapTap 官方全服榜", Color(0.14, 0.72, 0.78), Color(0.06, 0.44, 0.50), Color.WHITE, 20)
	_lb_native_btn.custom_minimum_size = Vector2(0, 56)
	_lb_native_btn.visible = false
	_lb_native_btn.pressed.connect(func() -> void:
		if OS.has_feature("web"):
			JavaScriptBridge.eval("window.__TapLeaderboardBridge && window.__TapLeaderboardBridge.openNativeUI()")
	)
	vb.add_child(_lb_native_btn)

func _score_rank_tier(sc: int) -> String:
	if sc >= 80000: return "SSS"
	if sc >= 45000: return "SS"
	if sc >= 20000: return "S"
	if sc >= 8000: return "A"
	return "B"

func refresh_leaderboard() -> void:
	if _progress == null or _lb_list_vbox == null:
		return
	for ch in _lb_list_vbox.get_children():
		ch.queue_free()

	var cloud_ready := false
	var rows: Array[Dictionary] = []
	if OS.has_feature("web"):
		var ready_v = JavaScriptBridge.eval("window.__TapLeaderboardBridge ? window.__TapLeaderboardBridge.isCloudReady() : false")
		cloud_ready = bool(ready_v)
		var raw_json = JavaScriptBridge.eval("window.__TapLeaderboardBridge ? window.__TapLeaderboardBridge.getCachedScores() : ''")
		if raw_json is String and not (raw_json as String).is_empty():
			var parsed = JSON.parse_string(raw_json as String)
			if parsed is Array and not (parsed as Array).is_empty():
				for it in (parsed as Array):
					if it is Dictionary:
						rows.append({
							"name": String(it.get("name", "玩家")),
							"score": int(it.get("score", 0)),
							"rank": int(it.get("rank", rows.size() + 1)),
							"is_me": false,
						})

	_lb_native_btn.visible = cloud_ready

	var my_tier := _score_rank_tier(_progress.best_score)
	_lb_my_score_lbl.text = "%d 分" % _progress.best_score
	if rows.is_empty():
		_lb_my_rank_lbl.text = "历史最高 · %s 级" % my_tier
		if cloud_ready:
			_lb_gap_lbl.text = "点击下方按钮查看 TapTap 官方全服实时排行榜！"
		else:
			_lb_gap_lbl.text = "在 TapTap App 内游玩可同步全服真实排行榜！"

		# Real personal record entry only (NO fake bot rows!)
		var empty_p := PanelContainer.new()
		empty_p.mouse_filter = Control.MOUSE_FILTER_PASS
		var esb := StyleBoxFlat.new()
		esb.bg_color = Color(0.98, 0.96, 0.89)
		esb.border_color = Color(0.88, 0.82, 0.66)
		esb.set_border_width_all(2)
		esb.set_corner_radius_all(18)
		esb.content_margin_left = 18
		esb.content_margin_right = 18
		esb.content_margin_top = 24
		esb.content_margin_bottom = 24
		empty_p.add_theme_stylebox_override("panel", esb)
		_lb_list_vbox.add_child(empty_p)

		var ev := VBoxContainer.new()
		ev.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ev.add_theme_constant_override("separation", 10)
		empty_p.add_child(ev)

		var e_title := _make_lbl("已接入 TapTap 官方全服榜", 22, Color(0.32, 0.16, 0.02))
		e_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		e_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ev.add_child(e_title)

		var e_desc := _make_lbl("每局结束将自动上传你的真实最高分至 TapTap「草坪最高分榜」。\n当前为本地预览环境，请在 TapTap App 内查看实时全服排名。", 18, Color(0.46, 0.30, 0.12))
		e_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		e_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ev.add_child(e_desc)
		return

	_lb_my_rank_lbl.text = "历史最高 · %s 级" % my_tier
	_lb_gap_lbl.text = "已同步 TapTap「草坪最高分榜」实时前 %d 名" % rows.size()

	for i in range(rows.size()):
		var r: Dictionary = rows[i]
		var rank_i := int(r.get("rank", i + 1))
		var is_me := bool(r.get("is_me", false))
		var sc_val := int(r["score"])

		var row_p := PanelContainer.new()
		row_p.mouse_filter = Control.MOUSE_FILTER_PASS
		var rsb := StyleBoxFlat.new()
		rsb.bg_color = Color(1.0, 0.94, 0.72) if is_me else Color(0.98, 0.96, 0.89)
		rsb.border_color = Color(0.94, 0.56, 0.06) if is_me else Color(0.88, 0.82, 0.66)
		rsb.set_border_width_all(3 if is_me else 2)
		rsb.set_corner_radius_all(14)
		rsb.content_margin_left = 10
		rsb.content_margin_right = 12
		rsb.content_margin_top = 9
		rsb.content_margin_bottom = 9
		row_p.add_theme_stylebox_override("panel", rsb)
		_lb_list_vbox.add_child(row_p)

		var rh := HBoxContainer.new()
		rh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_theme_constant_override("separation", 8)
		row_p.add_child(rh)

		var rk_col := Color(0.92, 0.52, 0.04) if rank_i == 1 else (Color(0.46, 0.54, 0.62) if rank_i == 2 else (Color(0.72, 0.42, 0.16) if rank_i == 3 else Color(0.48, 0.36, 0.22)))
		var rk_lbl := _make_lbl("#%d" % rank_i, 21, rk_col)
		rk_lbl.custom_minimum_size = Vector2(46, 0)
		rk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(rk_lbl)

		var nm_lbl := _make_lbl(String(r["name"]), 20, Color(0.28, 0.14, 0.02))
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(nm_lbl)

		var tier_lbl := _make_lbl(_score_rank_tier(sc_val), 17, Color(0.56, 0.24, 0.86))
		tier_lbl.custom_minimum_size = Vector2(44, 0)
		tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tier_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(tier_lbl)

		var sc_lbl := _make_lbl("%d" % sc_val, 21, Color(0.88, 0.38, 0.04))
		sc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(sc_lbl)

func _make_lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	if cute_font != null:
		l.add_theme_font_override("font", cute_font)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l

func _make_3d_btn(txt: String, bg: Color, border: Color, font_col: Color, sz: int = 16) -> Button:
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
	n.set_corner_radius_all(20)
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
