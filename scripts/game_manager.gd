extends Node2D
class_name GameManager

const RUN_DURATION := 90.0
const FEVER_DURATION := 7.0
const BOOST_DURATION := 5.0
const PRUNE_DIST := 1380.0

enum GameState { TITLE, PLAYING, PAUSED, ROGUE_PICK, EXTEND_PROMPT, GAME_OVER }

var state: GameState = GameState.TITLE
var time_left: float = RUN_DURATION
var score: int = 0
var fever_timer: float = 0.0
var special_cells_cut: int = 0
var flowers_harvested: int = 0
var selected_map: int = 1

# In-run Roguelite Upgrade State (9 Fine-Grained 10~15Lv Permanent + 5 Timed Max-Power Burst Skills!)
var _run_level: int = 1
var _run_exp: float = 0.0
var _run_exp_next: float = 95.0
var _run_picks: Dictionary = {}
var _run_perm_order: Array[String] = []
var _run_coin_mult: float = 1.0
var _run_exp_mult: float = 1.0
var _run_magnet_radius: float = 0.0
var _run_rainbow_rate_lv: int = 0
var _run_flower_rate_lv: int = 0
var _run_boost_dur_bonus: float = 0.0
var _run_blackhole_timer: float = 0.0
var _run_blackhole_max: float = 14.0
var _run_golden_fever_timer: float = 0.0
var _run_golden_fever_max: float = 15.0
var _run_flower_rain_timer: float = 0.0
var _run_flower_rain_max: float = 5.0
var _flower_rain_spawn_accum: float = 0.0
var _run_extratime_uses: int = 0
var _base_max_speed: float = 165.0
var _base_boost_speed: float = 228.0
var _free_rerolls_left: int = 1
var _ad_rerolls_left: int = 3
var _take_all_left: int = 1
var _extend_time_used: bool = false
var _current_rogue_ids: Array[String] = []
var _climax_triggered: bool = false
var _boss_dog_triggered: bool = false
var _planned_boss_dog_time: float = -1.0
var _stampede_count: int = 0
var _stampede_times: Array[float] = []
var _stampede_first_dir: float = 1.0
var _stampede_active_dir: float = 1.0
var _stampede_warn_timer: float = 0.0
var _stampede_waves_left: int = 0
var _stampede_wave_cd: float = 0.0
var _stampede_rumble_timer: float = 0.0
var _stampede_bleat_cd: float = 0.0
var _dropped_coins: Array[Dictionary] = []
var _dropped_coins_layer: DroppedCoinsLayer = null
var _boss_destroy_toast_cd: float = 0.0

# Active Battle-Mower Signature Ultimate State (Lightning / Magma / Blade Wave / Starfall!)
var _ult_type: String = "none"
var _ult_tier: int = 0
var _ult_cd: float = 6.0
var _ult_timer: float = 2.0
var _active_blade_waves: Array[Dictionary] = []
var _pending_echo_waves: Array[Dictionary] = []

var _last_whole_sec: int = 90
var _shake_intensity: float = 0.0
var _special_popup_accum: int = 0
var _special_popup_timer: float = 0.0
var _prune_accum: float = 0.0
var _hud_rack_accum: float = 0.0
var _round_bonus_coins: int = 0
var _last_round_coins: int = 0
var _double_coins_claimed: bool = false
var _active_stats: Dictionary = {}

var _progress: ProgressManager
var _lawn: LawnField
var _mower: Lawnmower
var _camera: Camera2D
var _sfx: SfxManager
var _ad_manager: AdManager
var _hud: GameHUD

var _world_objects: Node2D
var _obstacles: Array[LawnObstacle] = []
var _animals: Array[LawnAnimal] = []
var _flowers: Array[SpecialFlower] = []
var _boost_pickups: Array[BoostPickup] = []
var _mud_puddles: Array[MudPuddle] = []
var _floating_texts: Array[FloatingText] = []
var _last_blackhole_spawn_elapsed: float = -99.0

func _ready() -> void:
	if OS.has_feature("web"):
		for mcp_name in ["MCPGameInspector", "MCPGameInput"]:
			var mcp_node := get_node_or_null("/root/" + mcp_name)
			if mcp_node != null:
				mcp_node.set_process(false)
				mcp_node.set_physics_process(false)
				mcp_node.set_process_input(false)
	randomize()
	_progress = ProgressManager.new()
	_progress.load_data()
	selected_map = 1
	_build_scene_nodes()
	_setup_title_preview()
	_hud.show_title(_progress.best_score, _progress.coins, _progress.has_any_affordable_upgrade())
	_hud.set_signin_red_dot(_progress.can_claim_signin_today())
	_refresh_title_map_ui()
	# Sync existing local high score once to TapTap Cloud Leaderboard on launch
	if OS.has_feature("web") and _progress.best_score > 0:
		JavaScriptBridge.eval("window.__TapLeaderboardBridge && window.__TapLeaderboardBridge.submitScore(%d)" % _progress.best_score)

func _build_scene_nodes() -> void:
	_sfx = SfxManager.new()
	add_child(_sfx)

	_ad_manager = AdManager.new()
	_ad_manager.ad_started.connect(_on_ad_started)
	_ad_manager.ad_finished.connect(_on_ad_finished)
	add_child(_ad_manager)

	_lawn = LawnField.new()
	_lawn.chunk_created.connect(_on_chunk_created)
	add_child(_lawn)

	_world_objects = Node2D.new()
	add_child(_world_objects)

	_dropped_coins_layer = DroppedCoinsLayer.new()
	_dropped_coins_layer.z_index = 24
	add_child(_dropped_coins_layer)

	_mower = Lawnmower.new()
	_mower.unbounded_mode = true
	_mower.hit_rock.connect(_on_mower_hit_rock)
	_mower.rock_shattered.connect(_on_mower_rock_shattered)
	_mower.boost_started.connect(func() -> void: _sfx.play_boost())
	add_child(_mower)

	_camera = Camera2D.new()
	_camera.enabled = true
	# Camera is driven every render frame in _process() tracking the interpolated mower position (120/144Hz silky!)
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.position_smoothing_enabled = false
	_camera.limit_left = -10000000
	_camera.limit_top = -10000000
	_camera.limit_right = 10000000
	_camera.limit_bottom = 10000000
	_camera.zoom = Vector2(0.95, 0.95)
	add_child(_camera)

	_hud = GameHUD.new()
	_hud.start_requested.connect(_on_normal_start_requested)
	_hud.infinite_start_requested.connect(_on_normal_start_requested)
	_hud.roguelite_choice_picked.connect(_on_roguelite_choice_picked)
	_hud.roguelite_reroll_requested.connect(_on_roguelite_reroll_requested)
	_hud.roguelite_take_all_requested.connect(_on_roguelite_take_all_requested)
	_hud.extend_time_ad_requested.connect(_on_extend_time_ad_requested)
	_hud.extend_time_skip_requested.connect(_on_extend_time_skip_requested)
	_hud.start_ad_requested.connect(_on_start_ad_requested)
	_hud.double_coins_ad_requested.connect(_on_double_coins_ad_requested)
	_hud.garage_requested.connect(_on_garage_requested)
	_hud.signin_requested.connect(_on_signin_requested)
	_hud.leaderboard_requested.connect(_on_leaderboard_requested)
	_hud.level_prev_requested.connect(_on_map_prev_requested)
	_hud.level_next_requested.connect(_on_map_next_requested)
	_hud.restart_requested.connect(_on_normal_start_requested)
	_hud.home_requested.connect(_return_to_title)
	_hud.pause_requested.connect(_pause_game)
	_hud.resume_requested.connect(_resume_game)
	_hud.mute_toggled.connect(_on_mute_toggled)
	_hud.star_landed.connect(func(idx: int) -> void: _sfx.play_star(idx))
	add_child(_hud)
	_hud.joystick.input_changed.connect(func(v: Vector2) -> void: _mower.joystick_input = v)

	# Wire Garage Overlay signals
	_hud.garage.closed.connect(_on_garage_closed)
	_hud.garage.mower_buy_clicked.connect(_on_garage_mower_buy)
	_hud.garage.mower_equip_clicked.connect(_on_garage_mower_equip)
	_hud.garage.mower_upgrade_clicked.connect(_on_garage_mower_upgrade)
	_hud.garage.mower_trial_ad_clicked.connect(_on_garage_trial_ad)
	_hud.garage.free_coins_ad_clicked.connect(_on_garage_free_coins_ad)
	_hud.garage.skin_buy_clicked.connect(_on_garage_skin_buy)
	_hud.garage.skin_equip_clicked.connect(_on_garage_skin_equip)
	_hud.garage.skin_ad_clicked.connect(_on_garage_skin_ad)

	# Wire 7-Day Sign-In & Leaderboard Overlays
	_hud.social.signin_claim_clicked.connect(_on_signin_claim_clicked)
	_hud.social.signin_double_ad_clicked.connect(_on_signin_double_ad_clicked)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		_sfx.start_bgm(state == GameState.PLAYING)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_sfx.start_bgm(state == GameState.PLAYING)
	elif event is InputEventKey and (event as InputEventKey).pressed:
		var kev := event as InputEventKey
		if kev.keycode == KEY_ESCAPE and not kev.echo:
			if state == GameState.PLAYING:
				_pause_game()
			elif state == GameState.PAUSED:
				_resume_game()
		_sfx.start_bgm(state == GameState.PLAYING)

func _pause_game() -> void:
	if state != GameState.PLAYING:
		return
	state = GameState.PAUSED
	_mower.control_enabled = false
	_mower.joystick_input = Vector2.ZERO
	_mower.set_physics_process(false)
	for a in _animals:
		if is_instance_valid(a):
			a.set_physics_process(false)
	_sfx.stop_engine()
	_sfx.set_bgm_ducked(true)
	_hud.set_pause_overlay_visible(true)

func _resume_game() -> void:
	if state != GameState.PAUSED:
		return
	state = GameState.PLAYING
	_mower.set_physics_process(true)
	_mower.control_enabled = true
	for a in _animals:
		if is_instance_valid(a):
			a.set_physics_process(true)
	_hud.set_pause_overlay_visible(false)
	_sfx.set_bgm_ducked(false)
	_sfx.start_engine()

func _on_mute_toggled() -> void:
	var muted := _sfx.toggle_mute()
	_hud.set_muted_visual(muted)

func _refresh_title_map_ui() -> void:
	var unlocked := _progress.is_map_unlocked(selected_map)
	_hud.set_title_level_info(
		_progress.get_chinese_level_title(selected_map),
		unlocked,
		selected_map > 1,
		selected_map < ProgressManager.MAX_LEVEL
	)

func _on_map_prev_requested() -> void:
	if state != GameState.TITLE or selected_map <= 1:
		return
	selected_map -= 1
	_sfx.play_star(0)
	_setup_title_preview()
	_refresh_title_map_ui()

func _on_map_next_requested() -> void:
	if state != GameState.TITLE or selected_map >= ProgressManager.MAX_LEVEL:
		return
	selected_map += 1
	_sfx.play_star(0)
	_setup_title_preview()
	_refresh_title_map_ui()

func _clear_world_objects() -> void:
	for child in _world_objects.get_children():
		child.queue_free()
	_obstacles.clear()
	_animals.clear()
	_flowers.clear()
	_boost_pickups.clear()
	_mud_puddles.clear()
	_floating_texts.clear()

func _setup_title_preview() -> void:
	_clear_world_objects()
	_active_stats = _progress.compute_effective_stats()
	_mower.apply_loadout(_active_stats)
	_mower.unbounded_mode = true

	var theme_idx := _progress.get_world_index(selected_map)
	# Peaceful clean infinite meadow preview — ZERO flowers, ZERO pickups, ZERO glowing patches!
	_lawn.reset_infinite_world(theme_idx, Vector2.ZERO, false)
	_mower.reset_state(Vector2.ZERO, Rect2(-10000, -10000, 20000, 20000))
	_mower.control_enabled = false
	_camera.position = Vector2.ZERO
	_camera.zoom = Vector2(1.25, 1.25)

	# Place 1 scenic tree + 1 scenic rock gently framed around the parked mower
	var t_obs := LawnObstacle.new()
	t_obs.setup(LawnObstacle.Kind.TREE, Vector2(-150.0, -210.0), 24.0, _mower)
	_world_objects.add_child(t_obs)
	_obstacles.append(t_obs)

	var r_obs := LawnObstacle.new()
	r_obs.setup(LawnObstacle.Kind.ROCK, Vector2(148.0, -185.0), 23.0, _mower)
	_world_objects.add_child(r_obs)
	_obstacles.append(r_obs)

func _return_to_title() -> void:
	_progress.trial_mower = ""
	_mower.set_physics_process(true)
	_hud.set_pause_overlay_visible(false)
	_hud.hide_roguelite_choices()
	_setup_title_preview()
	state = GameState.TITLE
	_sfx.stop_engine()
	_sfx.set_bgm_ducked(true)
	_hud.show_title(_progress.best_score, _progress.coins, _progress.has_any_affordable_upgrade())
	_hud.set_signin_red_dot(_progress.can_claim_signin_today())
	_refresh_title_map_ui()
	# Sync existing local high score once to TapTap Cloud Leaderboard on launch
	if OS.has_feature("web") and _progress.best_score > 0:
		JavaScriptBridge.eval("window.__TapLeaderboardBridge && window.__TapLeaderboardBridge.submitScore(%d)" % _progress.best_score)

func _on_normal_start_requested() -> void:
	if state == GameState.TITLE and not _progress.is_map_unlocked(selected_map):
		var req := _progress.get_map_unlock_score(selected_map)
		_hud.show_toast("单局达到 %d 分即可解锁该地图！" % req, false)
		return
	_progress.trial_mower = ""
	_start_infinite_run()

func _start_infinite_run() -> void:
	_clear_world_objects()
	_run_level = 1
	_run_exp = 0.0
	_run_exp_next = 140.0
	_run_picks.clear()
	_run_perm_order.clear()
	_run_coin_mult = 1.0
	_run_exp_mult = 1.0
	_run_magnet_radius = 0.0
	_run_rainbow_rate_lv = 0
	_run_flower_rate_lv = 0
	_run_boost_dur_bonus = 0.0
	_run_blackhole_timer = 0.0
	_run_blackhole_max = 10.0
	_last_blackhole_spawn_elapsed = -99.0
	_run_golden_fever_timer = 0.0
	_run_golden_fever_max = 15.0
	_run_flower_rain_timer = 0.0
	_run_flower_rain_max = 5.0
	_flower_rain_spawn_accum = 0.0
	_run_extratime_uses = 0
	_free_rerolls_left = 1
	_ad_rerolls_left = 3
	_take_all_left = 1
	_extend_time_used = false
	_current_rogue_ids.clear()
	_active_blade_waves.clear()
	_pending_echo_waves.clear()
	_climax_triggered = false
	_boss_dog_triggered = false
	_planned_boss_dog_time = -1.0
	_stampede_count = 0
	_stampede_times.clear()
	_stampede_first_dir = 1.0 if randf() < 0.5 else -1.0
	_stampede_warn_timer = 0.0
	_stampede_waves_left = 0
	_stampede_wave_cd = 0.0
	_stampede_rumble_timer = 0.0
	_stampede_bleat_cd = 0.0
	_dropped_coins.clear()
	_boss_destroy_toast_cd = 0.0
	if _dropped_coins_layer != null:
		_dropped_coins_layer.set_coins(_dropped_coins)
	_prune_accum = 0.0
	var run_num := _progress.record_run_started()
	_roll_epic_events_for_run(run_num)

	_mower.set_physics_process(true)
	_mower.unbounded_mode = true
	_hud.set_pause_overlay_visible(false)
	_hud.hide_roguelite_choices()
	_hud.hide_extend_time_prompt()

	_active_stats = _progress.compute_effective_stats()
	_mower.apply_loadout(_active_stats)
	_base_max_speed = _mower.max_speed
	_base_boost_speed = _mower.boost_speed
	_ult_type = String(_active_stats.get("ult_type", "none"))
	_ult_tier = int(_active_stats.get("ult_tier", 0))
	_ult_cd = float(_active_stats.get("ult_cd", 6.0))
	_ult_timer = 1.6 # First signature ultimate fires quickly so player feels the car's power immediately!
	_free_rerolls_left += int(_active_stats.get("bonus_free_reroll", 0))

	time_left = RUN_DURATION
	_last_whole_sec = int(RUN_DURATION)
	score = 0
	fever_timer = 0.0
	special_cells_cut = 0
	flowers_harvested = 0
	_shake_intensity = 0.0
	_special_popup_accum = 0
	_special_popup_timer = 0.0
	_round_bonus_coins = 0
	_last_round_coins = 0
	_double_coins_claimed = false

	var theme_idx := _progress.get_world_index(selected_map)
	_mower.reset_state(Vector2.ZERO, Rect2(-1000000, -1000000, 2000000, 2000000))
	_mower.control_enabled = true
	_camera.position = Vector2.ZERO
	# CRITICAL: Set PLAYING before reset_infinite_world so initial 3x3 chunk_created signals populate trees/rocks/flowers/boosts/animals immediately!
	state = GameState.PLAYING
	_lawn.reset_infinite_world(theme_idx, Vector2.ZERO, true)
	_lawn.mow_circle(Vector2.ZERO, _mower.cut_radius * 1.15)
	_spawn_opening_sightline_goodies()
	_hud.show_playing(false)
	_sfx.start_bgm(true)
	_sfx.start_engine()

	var start_boost := float(_active_stats.get("start_boost_dur", 0.0))
	if start_boost > 0.1:
		_mower.activate_boost(start_boost, maxf(10.0, start_boost))
		_spawn_floating_text("开局冲刺 %.1fs!" % start_boost, Vector2(0, -40), Color(1.0, 0.94, 0.28), 26, 1.25)

	if bool(_active_stats.get("is_trial", false)):
		var m_name := String(ProgressManager.MOWER_DEFS[String(_active_stats["mower_id"])]["name"])
		_hud.show_toast("试驾中：%s（Lv.10体验）" % m_name, true)
	_update_hud_frame()

func _start_game_with_ad_buff() -> void:
	_progress.trial_mower = ""
	_start_infinite_run()

	# 1. Permanent starter build boost (stays for the entire 90s run!)
	_apply_single_roguelite_upgrade("blade")
	_apply_single_roguelite_upgrade("blade")
	_apply_single_roguelite_upgrade("speed")
	_apply_single_roguelite_upgrade("speed")
	_apply_single_roguelite_upgrade("magnet")
	_apply_single_roguelite_upgrade("magnet")
	_apply_single_roguelite_upgrade("flower_rate")

	# 2. Explosive 10~15s Opening God-Mode Blitz (Giant Blade + Hyper Speed + Flower Sea + Auto-Magnet + Shield!)
	_mower.activate_temp_whirlwind(15.0)
	_mower.activate_temp_overdrive(12.0)
	_mower.activate_temp_invincible(10.0)
	_run_blackhole_timer = 15.0
	_run_blackhole_max = 15.0
	_run_flower_rain_timer = 10.0
	_run_flower_rain_max = 10.0
	_flower_rain_spawn_accum = 0.0
	_spawn_flower_rain_burst(20)
	fever_timer = maxf(fever_timer, 12.0)
	_mower.activate_boost(12.0, 14.0)

	# 3. Celebratory god-mode launch VFX & feedback!
	_sfx.play_star(2)
	_shake_intensity = maxf(_shake_intensity, 9.0)
	_mower.spawn_burst(Vector2.ZERO, 26, Color(1.0, 0.90, 0.22), 260.0)
	_spawn_floating_text("开局神装暴走! 巨刃·极速·花海·吸星!", Vector2(0, -48), Color(1.0, 0.94, 0.24), 26, 1.5)
	_hud.show_toast("开局冲刺神装已激活：巨型刀盘·高移速·满屏花海·自动吸道具！", true)
	_update_hud_frame(true)

func _spawn_opening_sightline_goodies() -> void:
	# Guarantee vibrant sightlines on frame 1 around (0,0) so the meadow immediately feels alive!
	var has_nearby_boost := false
	for bp in _boost_pickups:
		if is_instance_valid(bp) and bp.global_position.length() < 340.0:
			has_nearby_boost = true
			break
	if not has_nearby_boost:
		var b_pos := Vector2(150.0, -210.0)
		var bp := BoostPickup.new()
		bp.setup(b_pos, 999.0)
		bp.lifetime_paused = true
		bp.collected.connect(_on_boost_pickup_collected)
		bp.expired.connect(func(p: BoostPickup) -> void: _boost_pickups.erase(p))
		_world_objects.add_child(bp)
		_boost_pickups.append(bp)

	var has_nearby_flower := false
	for fl in _flowers:
		if is_instance_valid(fl) and fl.global_position.length() < 300.0:
			has_nearby_flower = true
			break
	if not has_nearby_flower:
		var fl := _new_special_flower()
		fl.setup(Vector2(-155.0, -175.0), SpecialFlower.FlowerKind.SUNFLOWER, 999.0)
		fl.lifetime_paused = true
		fl.collected.connect(_on_flower_collected)
		fl.expired.connect(func(f: SpecialFlower) -> void: _flowers.erase(f))
		_world_objects.add_child(fl)
		_flowers.append(fl)

	# Guarantee 2 visible starter Skill Props right on the opening lawn (zero-popup pickup discovery!)
	var has_nearby_skill := false
	for bp in _boost_pickups:
		if is_instance_valid(bp) and bp.skill_id != "" and bp.global_position.length() < 360.0:
			has_nearby_skill = true
			break
	if not has_nearby_skill:
		_spawn_map_skill_prop(Vector2(-135.0, -245.0), "blade")
		_spawn_map_skill_prop(Vector2(165.0, -135.0), "orbit" if randf() < 0.5 else "speed")

	var has_nearby_animal := false
	for a in _animals:
		if is_instance_valid(a) and a.global_position.length() < 380.0:
			has_nearby_animal = true
			break
	if not has_nearby_animal:
		var sheep := LawnAnimal.new()
		sheep.setup(LawnAnimal.AnimalType.SHEEP, Vector2(195.0, 170.0), Rect2(-640, -640, 1280, 1280), _mower)
		sheep.preview_mode = false
		sheep.interfered_with_mower.connect(_on_animal_interfered)
		sheep.spawned_mud.connect(_on_pig_spawned_mud)
		_world_objects.add_child(sheep)
		_animals.append(sheep)

# ==============================================================================
# SEAMLESS PER-CHUNK PROCEDURAL WORLD STREAMING (TRUE ZERO-BOUNDARY!)
# ==============================================================================
func _on_chunk_created(cc: Vector2i, rect: Rect2) -> void:
	if state == GameState.TITLE:
		return
	var near_origin := (cc.x >= -1 and cc.x <= 0 and cc.y >= -1 and cc.y <= 0)
	var is_climax := time_left <= 30.0
	var placed: Array[Dictionary] = []

	# 1. Organic Natural Lakes (34% chance on outer chunks — 4 natural shapes & small/medium/grand sizes!)
	if not near_origin and randf() < 0.34:
		var size_roll := randf()
		var p_scale := randf_range(46.0, 58.0) if size_roll < 0.35 else (randf_range(62.0, 78.0) if size_roll < 0.78 else randf_range(82.0, 100.0))
		var pond := LawnObstacle.new()
		var pond_pos := _pick_chunk_pos(rect, p_scale * 1.45, Vector2(1e9, 1e9), 0.0, placed, p_scale * 1.35)
		if pond_pos.x > -9e8:
			pond.setup(LawnObstacle.Kind.POND, pond_pos, p_scale, _mower)
			_world_objects.add_child(pond)
			_obstacles.append(pond)
			var ext_r := pond.get_pond_extent_radius()
			for lb in pond.get_pond_lobes_world():
				var lpos: Vector2 = lb["pos"]
				var lrad: float = float(lb["rad"])
				_lawn.mark_obstacle_circle(lpos, lrad + 6.0)
				placed.append({"pos": lpos, "rad": lrad + 18.0})
			# Reward scenic shoreline drifting with a golden 2x patch + lucky flower near the lake bank!
			var bank_ang := randf() * TAU
			var bank_p := pond_pos + Vector2(cos(bank_ang), sin(bank_ang)) * (ext_r + 36.0)
			_lawn.spawn_special_patch(bank_p, 48.0, true)
			var shore_fl := _new_special_flower()
			shore_fl.setup(pond_pos + Vector2(cos(bank_ang + 1.9), sin(bank_ang + 1.9)) * (ext_r + 30.0), SpecialFlower.FlowerKind.BLUE_BELL, 999.0)
			shore_fl.lifetime_paused = true
			shore_fl.collected.connect(_on_flower_collected)
			shore_fl.expired.connect(func(f: SpecialFlower) -> void: _flowers.erase(f))
			_world_objects.add_child(shore_fl)
			_flowers.append(shore_fl)
		else:
			pond.free()

	# 1.5 Scenic Trees & Rocks (never spawn right on top of player start or inside lakes!)
	var tree_n := 1 if near_origin else randi_range(1, 2)
	var rock_n := 1 if near_origin else randi_range(1, 2)
	for _i in range(tree_n):
		var rad := randf_range(21.0, 26.0)
		var pos := _pick_chunk_pos(rect, 72.0, Vector2.ZERO if near_origin else Vector2(1e9, 1e9), 195.0, placed, rad + 90.0)
		if pos.x > -9e8:
			var tree := LawnObstacle.new()
			tree.setup(LawnObstacle.Kind.TREE, pos, rad, _mower)
			_world_objects.add_child(tree)
			_obstacles.append(tree)
			_lawn.mark_obstacle_circle(pos, rad + 4.0)
			placed.append({"pos": pos, "rad": rad})

	for _i in range(rock_n):
		var rad := randf_range(19.0, 28.0)
		var pos := _pick_chunk_pos(rect, 66.0, Vector2.ZERO if near_origin else Vector2(1e9, 1e9), 185.0, placed, rad + 76.0)
		if pos.x > -9e8:
			var rock := LawnObstacle.new()
			rock.setup(LawnObstacle.Kind.ROCK, pos, rad, _mower)
			_world_objects.add_child(rock)
			_obstacles.append(rock)
			_lawn.mark_obstacle_circle(pos, rad + 2.0)
			placed.append({"pos": pos, "rad": rad})

	# 2. Glowing 2x Special Grass Pools (scaled by 花海绽放 + Last 30s Climax!)
	var extra_flower_roll := float(_run_flower_rate_lv) * 0.08
	var patch_n := (2 if is_climax else (1 if randf() < 0.65 else 2)) + (_run_flower_rate_lv / 3) + (1 if randf() < extra_flower_roll else 0)
	var patch_r_bonus := float(_run_flower_rate_lv) * 3.5
	for pi in range(patch_n):
		var p_pos := _pick_chunk_pos(rect, 78.0, Vector2.ZERO if near_origin else Vector2(1e9, 1e9), 135.0, placed, 72.0)
		if p_pos.x > -9e8:
			_lawn.spawn_special_patch(p_pos, randf_range(50.0, 68.0) + patch_r_bonus, (pi + cc.x + cc.y) % 2 == 0)
			placed.append({"pos": p_pos, "rad": 36.0})

	# 3. Independent Lucky Flowers (EXP + 2x Fever, denser with 花海绽放!)
	var fl_kinds := [SpecialFlower.FlowerKind.SUNFLOWER, SpecialFlower.FlowerKind.MAGENTA_STAR, SpecialFlower.FlowerKind.BLUE_BELL]
	var fl_n := (2 if is_climax else randi_range(1, 2)) + (_run_flower_rate_lv / 4) + (1 if randf() < extra_flower_roll else 0)
	for _fi in range(fl_n):
		var f_pos := _pick_chunk_pos(rect, 66.0, Vector2.ZERO if near_origin else Vector2(1e9, 1e9), 130.0, placed, 62.0)
		if f_pos.x > -9e8:
			var fl := _new_special_flower()
			fl.setup(f_pos, fl_kinds[randi() % fl_kinds.size()], 999.0)
			fl.lifetime_paused = true
			fl.collected.connect(_on_flower_collected)
			fl.expired.connect(func(f: SpecialFlower) -> void: _flowers.erase(f))
			_world_objects.add_child(fl)
			_flowers.append(fl)
			placed.append({"pos": f_pos, "rad": 26.0})

	# 4. Rainbow Auto-Cruise Turbo Boost Pickups (boosted by 彩虹祝福!)
	var boost_p := minf((0.62 if is_climax else 0.38) + float(_run_rainbow_rate_lv) * 0.06, 0.96)
	var boost_rolls := 2 if (_run_rainbow_rate_lv >= 6 and randf() < float(_run_rainbow_rate_lv - 5) * 0.10) else 1
	for _bi in range(boost_rolls):
		if randf() < boost_p:
			var b_pos := _pick_chunk_pos(rect, 80.0, Vector2.ZERO if near_origin else Vector2(1e9, 1e9), 150.0, placed, 76.0)
			if b_pos.x > -9e8:
				var bp := BoostPickup.new()
				bp.setup(b_pos, 999.0)
				bp.lifetime_paused = true
				bp.collected.connect(_on_boost_pickup_collected)
				bp.expired.connect(func(p: BoostPickup) -> void: _boost_pickups.erase(p))
				_world_objects.add_child(bp)
				_boost_pickups.append(bp)
				placed.append({"pos": b_pos, "rad": 28.0})

	# 4.5. Map Skill Props (all upgrade skills live directly on the lawn — drive into whichever you want!)
	var skill_n := 2 if (is_climax and randf() < 0.72) else (2 if (not near_origin and randf() < 0.44) else (1 if randf() < 0.92 else 0))
	var chunk_skill_ids: Array[String] = []
	for _si in range(skill_n):
		var s_pos := _pick_chunk_pos(rect, 84.0, Vector2.ZERO if near_origin else Vector2(1e9, 1e9), 155.0, placed, 84.0)
		if s_pos.x > -9e8:
			var sid := _pick_weighted_skill_id(chunk_skill_ids)
			if sid != "":
				chunk_skill_ids.append(sid)
				_spawn_map_skill_prop(s_pos, sid)
				placed.append({"pos": s_pos, "rad": 36.0})

	# 5. Lively Wandering Animals (slightly livelier early dogs & mud pigs!)
	if _animals.size() < 12 and randf() < 0.78:
		var a_pos := _pick_chunk_pos(rect, 80.0, _mower.global_position, 240.0, placed, 60.0)
		if a_pos.x > -9e8:
			var r := randf()
			var kind := LawnAnimal.AnimalType.SHEEP
			if r > 0.64:
				kind = LawnAnimal.AnimalType.DOG
			elif r > 0.34:
				kind = LawnAnimal.AnimalType.PIG
			var animal := LawnAnimal.new()
			# Give each wandering animal a huge roam zone around its spawn chunk!
			animal.setup(kind, a_pos, rect.grow(640.0), _mower)
			animal.preview_mode = false
			animal.interfered_with_mower.connect(_on_animal_interfered)
			animal.spawned_mud.connect(_on_pig_spawned_mud)
			_world_objects.add_child(animal)
			_animals.append(animal)

func _pick_chunk_pos(rect: Rect2, edge_pad: float, safe_center: Vector2, safe_rad: float, existing: Array[Dictionary], min_clearance: float) -> Vector2:
	for _attempt in range(28):
		var p := Vector2(
			randf_range(rect.position.x + edge_pad, rect.end.x - edge_pad),
			randf_range(rect.position.y + edge_pad, rect.end.y - edge_pad)
		)
		if safe_center.x < 1e8 and p.distance_to(safe_center) < safe_rad:
			continue
		var ok := true
		for item in existing:
			if p.distance_to(item["pos"]) < float(item["rad"]) + min_clearance:
				ok = false
				break
		if ok:
			return p
	return Vector2(-1e9, -1e9)

func _prune_distant_entities() -> void:
	var mpos := _mower.global_position
	var max_d2 := PRUNE_DIST * PRUNE_DIST
	for arr in [_obstacles, _animals, _flowers, _boost_pickups, _mud_puddles]:
		for i in range(arr.size() - 1, -1, -1):
			var node: Node2D = arr[i]
			if not is_instance_valid(node):
				arr.remove_at(i)
			elif node is LawnAnimal and ((node as LawnAnimal).is_giant_boss or (node as LawnAnimal).is_stampede):
				continue
			elif node.global_position.distance_squared_to(mpos) > max_d2:
				node.queue_free()
				arr.remove_at(i)

# ==============================================================================
# GARAGE & REWARDED VIDEO AD FLOWS
# ==============================================================================
func _on_garage_requested() -> void:
	if _hud.garage != null:
		_hud.garage.open_with_progress(_progress)

func _on_signin_requested() -> void:
	if _hud.social != null:
		_hud.social.open_signin(_progress)

func _on_leaderboard_requested() -> void:
	if _hud.social != null:
		_hud.social.open_leaderboard(_progress)

func _on_signin_claim_clicked() -> void:
	var res := _progress.claim_signin_today(false)
	if bool(res.get("ok", false)):
		_sfx.play_star(2)
		_active_stats = _progress.compute_effective_stats()
		_mower.apply_loadout(_active_stats)
		_hud.update_wallet_ui(_progress.coins, _progress.has_any_affordable_upgrade())
		_hud.set_signin_red_dot(_progress.can_claim_signin_today())
		_hud.social.refresh_signin()
		_hud.show_toast(String(res.get("summary", "签到成功！")), true)

func _on_signin_double_ad_clicked() -> void:
	if not _progress.can_claim_signin_today() or not _progress.is_today_signin_coin_day() or _ad_manager.is_busy():
		return
	_ad_manager.show_rewarded_video("signin_double")

func _on_garage_closed() -> void:
	_active_stats = _progress.compute_effective_stats()
	_mower.apply_loadout(_active_stats)
	_hud.update_wallet_ui(_progress.coins, _progress.has_any_affordable_upgrade())
	if state == GameState.TITLE:
		_mower.queue_redraw()

func _on_garage_mower_buy(mower_id: String) -> void:
	if _progress.buy_mower(mower_id):
		_sfx.play_star(2)
		_hud.garage.refresh()
		_hud.update_wallet_ui(_progress.coins, _progress.has_any_affordable_upgrade())
		_hud.show_toast("已解锁并装备 %s！" % String(ProgressManager.MOWER_DEFS[mower_id]["name"]), true)

func _on_garage_mower_equip(mower_id: String) -> void:
	if _progress.equip_mower(mower_id):
		_sfx.play_star(0)
		_hud.garage.refresh()
		_hud.update_wallet_ui(_progress.coins, _progress.has_any_affordable_upgrade())

func _on_garage_mower_upgrade(mower_id: String) -> void:
	if _progress.upgrade_mower(mower_id):
		_sfx.play_star(1)
		_hud.garage.refresh()
		_hud.update_wallet_ui(_progress.coins, _progress.has_any_affordable_upgrade())
		var lv := _progress.get_mower_level(mower_id)
		_hud.show_toast("%s 升级至 Lv.%d！" % [String(ProgressManager.MOWER_DEFS[mower_id]["name"]), lv], true)

func _on_garage_trial_ad(mower_id: String) -> void:
	if _ad_manager.is_busy():
		return
	_ad_manager.show_rewarded_video("trial:" + mower_id)

func _on_garage_free_coins_ad() -> void:
	if _ad_manager.is_busy():
		return
	_ad_manager.show_rewarded_video("free_coins")

func _on_garage_skin_buy(category: String, skin_id: String) -> void:
	if _progress.buy_skin(category, skin_id):
		_sfx.play_star(2)
		_active_stats = _progress.compute_effective_stats()
		_mower.apply_loadout(_active_stats)
		_hud.garage.refresh()
		_hud.update_wallet_ui(_progress.coins, _progress.has_any_affordable_upgrade())
		var defs := ProgressManager.TRAIL_DEFS if category == "trail" else ProgressManager.BLADE_DEFS
		_hud.show_toast("已解锁并装备 %s！" % String(defs[skin_id]["name"]), true)

func _on_garage_skin_equip(category: String, skin_id: String) -> void:
	if _progress.equip_skin(category, skin_id):
		_sfx.play_star(0)
		_active_stats = _progress.compute_effective_stats()
		_mower.apply_loadout(_active_stats)
		_hud.garage.refresh()

func _on_garage_skin_ad(category: String, skin_id: String) -> void:
	if _ad_manager.is_busy():
		return
	_ad_manager.show_rewarded_video("skin_ad:%s:%s" % [category, skin_id])

func _on_start_ad_requested() -> void:
	if state != GameState.TITLE or _ad_manager.is_busy():
		return
	if not _progress.is_map_unlocked(selected_map):
		_hud.show_toast("先达到分数解锁当前地图再开局哦！", false)
		return
	_ad_manager.show_rewarded_video("start_buff")

func _on_double_coins_ad_requested() -> void:
	if state != GameState.GAME_OVER or _double_coins_claimed or _last_round_coins <= 0 or _ad_manager.is_busy():
		return
	_ad_manager.show_rewarded_video("double_coins")

func _on_ad_started(_placement: String) -> void:
	_hud.set_ad_buttons_loading(true)
	_sfx.set_bgm_ducked(true)

func _on_ad_finished(placement: String, rewarded: bool, status: String, _error_msg: String = "") -> void:
	_hud.set_ad_buttons_loading(false)
	if rewarded:
		if placement == "start_buff":
			_start_game_with_ad_buff()
		elif placement == "rogue_reroll":
			if state == GameState.ROGUE_PICK:
				_ad_rerolls_left = maxi(0, _ad_rerolls_left - 1)
				_sfx.play_star(1)
				_present_roguelite_choices(_current_rogue_ids)
				_hud.show_toast("已刷新 3 张新技能卡！", true)
		elif placement == "rogue_take_all":
			if state == GameState.ROGUE_PICK:
				_take_all_left = maxi(0, _take_all_left - 1)
				_claim_all_roguelite_choices()
		elif placement == "extend_time":
			if state == GameState.EXTEND_PROMPT:
				_extend_time_used = true
				_resume_with_extended_time()
		elif placement == "double_coins":
			if not _double_coins_claimed and _last_round_coins > 0:
				_double_coins_claimed = true
				_progress.add_coins(_last_round_coins)
				_hud.mark_double_coins_claimed(_last_round_coins * 2)
				_hud.update_wallet_ui(_progress.coins, _progress.has_any_affordable_upgrade())
				_sfx.play_star(2)
				_hud.show_toast("双倍金币已到账！+%d" % _last_round_coins, true)
		elif placement == "signin_double":
			var res := _progress.claim_signin_today(true)
			if bool(res.get("ok", false)):
				_sfx.play_star(2)
				_hud.update_wallet_ui(_progress.coins, _progress.has_any_affordable_upgrade())
				_hud.set_signin_red_dot(_progress.can_claim_signin_today())
				if _hud.social != null:
					_hud.social.refresh_signin()
				_hud.show_toast(String(res.get("summary", "双倍签到奖励已到账！")), true)
		elif placement == "free_coins":
			var reward_c := _progress.get_ad_free_coins()
			_progress.add_coins(reward_c)
			_hud.update_wallet_ui(_progress.coins, _progress.has_any_affordable_upgrade())
			if _hud.garage != null and _hud.garage.visible:
				_hud.garage.refresh()
			_sfx.play_star(2)
			_hud.show_toast("已领取 +%d 金币！" % reward_c, true)
		elif placement.begins_with("skin_ad:"):
			var parts := placement.split(":")
			if parts.size() >= 3:
				var cat := parts[1]
				var sid := parts[2]
				var unlocked_now := _progress.record_skin_ad_watch(cat, sid)
				_active_stats = _progress.compute_effective_stats()
				_mower.apply_loadout(_active_stats)
				if _hud.garage != null and _hud.garage.visible:
					_hud.garage.refresh()
				_sfx.play_star(2 if unlocked_now else 1)
				var defs := ProgressManager.TRAIL_DEFS if cat == "trail" else ProgressManager.BLADE_DEFS
				var s_name := String(defs.get(sid, {}).get("name", "装扮"))
				if unlocked_now:
					_hud.show_toast("已解锁并装备 %s！" % s_name, true)
				else:
					var cur_w := _progress.get_skin_ad_progress(cat, sid)
					var req_w := int(defs.get(sid, {}).get("ad_req", 1))
					_hud.show_toast("%s 解锁进度 %d/%d！" % [s_name, cur_w, req_w], true)
		elif placement.begins_with("trial:"):
			var trial_id := placement.substr(6)
			if ProgressManager.MOWER_DEFS.has(trial_id):
				_progress.trial_mower = trial_id
				_hud.garage.visible = false
				_start_infinite_run()
		return
	if (placement == "rogue_reroll" or placement == "rogue_take_all") and state == GameState.ROGUE_PICK:
		_hud.style_reroll_btn(_free_rerolls_left, _ad_rerolls_left)
		_hud.style_take_all_btn(_take_all_left)
	elif placement == "extend_time" and state == GameState.EXTEND_PROMPT:
		_hud.show_extend_time_prompt(score, _run_level)
	match status:
		"cancelled":
			_hud.show_toast("完整观看视频才能获得奖励哦", false)
		"unsupported":
			_hud.show_toast("请在 TapTap App 内观看视频领福利", false)
		"missing_unit_id":
			_hud.show_toast("广告位配置中，请稍后再试", false)
		_:
			_hud.show_toast("广告加载失败，请稍后再试", false)

# ==============================================================================
# MAIN GAMEPLAY LOOP (STREAMING CHUNKS + ORBITING BLADES + ROGUELITE EXP!)
# ==============================================================================
func _process(delta: float) -> void:
	var mower_vis_pos: Vector2 = _mower.get_visual_position() if is_instance_valid(_mower) else Vector2.ZERO
	var target_cam: Vector2 = Vector2.ZERO if state == GameState.TITLE else mower_vis_pos
	if state == GameState.PLAYING:
		target_cam += _mower.velocity * 0.14
	var cam_alpha := 1.0 - exp(-13.5 * delta)
	_camera.position = _camera.position.lerp(target_cam, cam_alpha)

	var target_zoom := Vector2(1.25, 1.25) if state == GameState.TITLE else (Vector2(0.86, 0.86) if (_stampede_warn_timer > 0.0 or _stampede_rumble_timer > 0.0) else Vector2(0.95, 0.95))
	_camera.zoom = _camera.zoom.lerp(target_zoom, 1.0 - exp(-7.0 * delta))

	if _shake_intensity > 0.1:
		_camera.offset = Vector2(randf_range(-_shake_intensity, _shake_intensity), randf_range(-_shake_intensity, _shake_intensity))
		_shake_intensity = lerpf(_shake_intensity, 0.0, 1.0 - exp(-10.0 * delta))
	else:
		_camera.offset = Vector2.ZERO

	if state != GameState.PLAYING:
		_sfx.update_engine(0.0, false, false)
		return

	# Stream infinite seamless chunks ahead of the mower + prune distant entities!
	_lawn.update_focus(_mower.global_position, true)
	_prune_accum += delta
	if _prune_accum >= 1.2:
		_prune_accum = 0.0
		_prune_distant_entities()

	# Countdown 90s timer + Last-30s Climax Fever!
	time_left = maxf(0.0, time_left - delta)
	var whole := int(ceil(time_left))
	if whole != _last_whole_sec:
		_last_whole_sec = whole
		if whole > 0 and whole <= 10:
			_sfx.play_tick(whole <= 3)

	if not _climax_triggered and time_left <= 30.0:
		_climax_triggered = true
		fever_timer = maxf(fever_timer, FEVER_DURATION)
		_sfx.play_star(2)
		_mower.spawn_burst(_mower.global_position, 24, Color(1.0, 0.90, 0.24), 220.0)
		_hud.show_toast("最后 30 秒 · 史诗传说暴走时刻！", true)

	# Epic Random Hazard Events (0 events in runs 1-3, surprise debut around run 4-5, randomized per run thereafter!)
	var elapsed_t := _get_elapsed_run_time()
	if _stampede_count < _stampede_times.size() and elapsed_t >= _stampede_times[_stampede_count]:
		_stampede_count += 1
		_trigger_sheep_stampede()
	if not _boss_dog_triggered and _planned_boss_dog_time > 0.0 and elapsed_t >= _planned_boss_dog_time:
		_boss_dog_triggered = true
		_trigger_giant_boss_dog()

	if time_left <= 0.0:
		if not _extend_time_used and score > 0:
			_trigger_extend_time_prompt()
		else:
			_end_game()
		return

	# Tick active Battle-Mower Signature Ultimate (Lightning / Magma / Expanding Blade Wave / Starfall!)
	var ult_cut := _tick_vehicle_ultimate(delta)
	_tick_stampede_avalanche(delta)
	_tick_dropped_coins(delta)
	if _boss_destroy_toast_cd > 0.0:
		_boss_destroy_toast_cd = maxf(0.0, _boss_destroy_toast_cd - delta)

	if fever_timer > 0.0:
		fever_timer = maxf(0.0, fever_timer - delta)
	if _run_blackhole_timer > 0.0:
		_run_blackhole_timer = maxf(0.0, _run_blackhole_timer - delta)
	_mower.blackhole_vfx_active = _run_blackhole_timer > 0.0
	if _run_golden_fever_timer > 0.0:
		_run_golden_fever_timer = maxf(0.0, _run_golden_fever_timer - delta)
		fever_timer = maxf(fever_timer, 0.2)
	if _run_flower_rain_timer > 0.0:
		_run_flower_rain_timer = maxf(0.0, _run_flower_rain_timer - delta)
		_flower_rain_spawn_accum += delta
		if _flower_rain_spawn_accum >= 0.38:
			_flower_rain_spawn_accum = 0.0
			_spawn_flower_rain_burst(5)
	_mower.fever_active = fever_timer > 0.0 or _run_golden_fever_timer > 0.0
	_lawn.set_fever_strength(clampf(maxf(fever_timer, _run_golden_fever_timer) / 1.5, 0.0, 1.0))

	# 1. Mow grass beneath mower deck + all Orbiting Roguelite Blades ("环绕飞刃")!
	var active_cut_r := _mower.get_active_cut_radius()
	var cut_res := _lawn.mow_circle(_mower.global_position, active_cut_r)
	if int(cut_res["normal"]) + int(cut_res["special"]) > 0:
		_mower.show_cosmetic_cut()
	var normal_cut: int = int(cut_res["normal"]) + int(ult_cut["normal"])
	var special_cut: int = int(cut_res["special"]) + int(ult_cut["special"])

	if _mower.orbit_blade_count > 0:
		var ob_r := _mower.orbit_blade_cut_radius
		for bp in _mower.get_orbit_blade_positions():
			var b_res := _lawn.mow_circle(bp, ob_r)
			normal_cut += int(b_res["normal"])
			special_cut += int(b_res["special"])

	# Auto-vacuum stray blades hugging nearby obstacles (supports multi-lobe organic lakes!)
	var edge_snap := float(_active_stats.get("edge_snap_radius", 14.0))
	for obs in _obstacles:
		if is_instance_valid(obs) and not obs.is_shattered:
			if obs.kind == LawnObstacle.Kind.POND:
				for lb in obs.get_pond_lobes_world():
					var lpos: Vector2 = lb["pos"]
					var lrad: float = float(lb["rad"])
					var td := lrad + active_cut_r + edge_snap
					if _mower.global_position.distance_squared_to(lpos) <= td * td:
						var snap_res := _lawn.snap_clear_around_point(lpos, lrad + edge_snap + 6.0)
						normal_cut += int(snap_res["normal"])
						special_cut += int(snap_res["special"])
			else:
				var trigger_d := obs.radius + active_cut_r + edge_snap
				if _mower.global_position.distance_squared_to(obs.global_position) <= trigger_d * trigger_d:
					var snap_res := _lawn.snap_clear_around_point(obs.global_position, obs.radius + edge_snap + 6.0)
					normal_cut += int(snap_res["normal"])
					special_cut += int(snap_res["special"])

	var total_cut := normal_cut + special_cut
	if total_cut > 0:
		var fever_mult := 3 if _run_golden_fever_timer > 0.0 else (2 if fever_timer > 0.0 else 1)
		var blade_mult: float = float(_active_stats.get("blade_score_mult", 1.0))
		var raw_pts := float(normal_cut * 2 * fever_mult + special_cut * 4 * fever_mult) * blade_mult
		score += int(round(raw_pts))
		special_cells_cut += special_cut
		_mower.spawn_cut_particles(special_cut > 0, total_cut)
		_sfx.play_cut(special_cut > 0)

		# Feed In-Run EXP Bar (levels up seamlessly with zero popup — drops 3 skill props ahead!)
		_run_exp += (float(total_cut) + float(special_cut) * 0.7) * _run_exp_mult
		if _run_exp >= _run_exp_next:
			_trigger_roguelite_level_up()

		if special_cut > 0:
			_special_popup_accum += int(round(float(special_cut * 4 * fever_mult) * blade_mult))
			if _special_popup_timer <= 0.0:
				_special_popup_timer = 0.28

	if _special_popup_timer > 0.0:
		_special_popup_timer -= delta
		if _special_popup_timer <= 0.0 and _special_popup_accum > 0:
			var tag := "6× +%d" if _run_golden_fever_timer > 0.0 else ("4× +%d" if fever_timer > 0.0 else "2× +%d")
			_spawn_floating_text(tag % _special_popup_accum, _mower.global_position + Vector2(0, -34), Color(1.0, 0.90, 0.22), 24)
			_special_popup_accum = 0

	var pull_r := 680.0 if _run_blackhole_timer > 0.0 else _run_magnet_radius
	var pull_spd := 640.0 if _run_blackhole_timer > 0.0 else 400.0

	# 2. Flower harvesting (+ Magnet / Blackhole pull!)
	for i in range(_flowers.size() - 1, -1, -1):
		var fl := _flowers[i]
		if not is_instance_valid(fl):
			_flowers.remove_at(i)
		else:
			if pull_r > 0.0:
				var d_fl := fl.global_position.distance_to(_mower.global_position)
				if d_fl < pull_r and d_fl > 8.0:
					fl.global_position = fl.global_position.move_toward(_mower.global_position, pull_spd * delta)
			if fl.try_collect(_mower.global_position, active_cut_r * 0.76):
				_flowers.remove_at(i)

	# 3. Rainbow Turbo Boost & Map/Drop Skill Prop collection (+ Magnet / Blackhole pull!)
	# Note: Blackhole ("全屏吸星") vacuums all Flowers/Boosts across the full screen (680px),
	# while keeping Map Skill Props within a controlled range so off-screen skills don't blindly chain-trigger!
	var skill_pull_r := maxf(_run_magnet_radius, 220.0) if _run_blackhole_timer > 0.0 else _run_magnet_radius
	for i in range(_boost_pickups.size() - 1, -1, -1):
		var bp := _boost_pickups[i]
		if not is_instance_valid(bp):
			_boost_pickups.remove_at(i)
		else:
			var bp_pull_r := pull_r
			if bp.is_boss_drop and bp.collect_grace <= 0.0:
				bp_pull_r = maxf(pull_r, 165.0)
			elif bp.skill_id != "":
				bp_pull_r = skill_pull_r
			if bp_pull_r > 0.0 and bp.collect_grace <= 0.0:
				var d_bp := bp.global_position.distance_to(_mower.global_position)
				if d_bp < bp_pull_r and d_bp > 8.0:
					bp.global_position = bp.global_position.move_toward(_mower.global_position, pull_spd * delta)
			if bp.try_collect(_mower.global_position, active_cut_r * 0.76):
				_boost_pickups.remove_at(i)

	# 4. Mud puddles from Pig
	for i in range(_mud_puddles.size() - 1, -1, -1):
		var puddle := _mud_puddles[i]
		if not is_instance_valid(puddle):
			_mud_puddles.remove_at(i)
		elif puddle.contains_point(_mower.global_position, 8.0):
			if _mower.apply_mud_slip():
				_sfx.play_mud()
				_spawn_floating_text("打滑!", _mower.global_position + Vector2(0, -34), Color(0.95, 0.74, 0.48), 22)

	if _mower.velocity.length() > 35.0 or (RUN_DURATION - time_left) > 4.5:
		_hud.hide_touch_hint()

	var spd_ratio := _mower.velocity.length() / maxf(_mower.max_speed, 1.0)
	_sfx.update_engine(spd_ratio, _mower.is_boosting, true)
	_hud_rack_accum += delta
	var refresh_rack := _hud_rack_accum >= 0.125
	if refresh_rack:
		_hud_rack_accum = 0.0
	_update_hud_frame(refresh_rack)

# ==============================================================================
# IN-RUN ROGUELITE 3-CHOICE SYSTEM (15 SKILLS WITH 4 RARITY TIERS: 普通/稀有/史诗/传说!)
# ==============================================================================
const RARITY_WEIGHTS := {
	"common": 100.0,
	"rare": 76.0,
	"epic": 54.0,
	"legendary": 36.0,
}

# Per-skill map spawn weight multipliers (keeps screen-wide vacuum & jackpot skills rare & exciting on the lawn!)
const SKILL_MAP_WEIGHT_MULT := {
	"blackhole": 0.18,
	"flower_rain": 0.55,
	"giant_storm": 0.55,
	"golden_fever": 0.60,
}

const SKILL_CATALOG := {
	# --- 4 COMMON PERMANENT SKILLS (普通 · 绿框) ---
	"blade": {
		"id": "blade", "title": "巨型刀盘", "icon": "blade", "is_timed": false, "max_lv": 15,
		"rarity": "common", "accent": Color(0.22, 0.68, 0.36),
	},
	"speed": {
		"id": "speed", "title": "疾风引擎", "icon": "speed", "is_timed": false, "max_lv": 12,
		"rarity": "common", "accent": Color(0.22, 0.68, 0.36),
	},
	"armor": {
		"id": "armor", "title": "重装车身", "icon": "armor", "is_timed": false, "max_lv": 10,
		"rarity": "common", "accent": Color(0.22, 0.68, 0.36),
	},
	"coin": {
		"id": "coin", "title": "财神收割", "icon": "coin", "is_timed": false, "max_lv": 12,
		"rarity": "common", "accent": Color(0.22, 0.68, 0.36),
	},
	# --- 4 RARE PERMANENT SKILLS (稀有 · 蓝框) ---
	"exp": {
		"id": "exp", "title": "学霸割草", "icon": "exp", "is_timed": false, "max_lv": 10,
		"rarity": "rare", "accent": Color(0.16, 0.56, 0.98),
	},
	"magnet": {
		"id": "magnet", "title": "引力磁铁", "icon": "magnet", "is_timed": false, "max_lv": 10,
		"rarity": "rare", "accent": Color(0.16, 0.56, 0.98),
	},
	"rainbow_rate": {
		"id": "rainbow_rate", "title": "彩虹祝福", "icon": "rainbow_rate", "is_timed": false, "max_lv": 10,
		"rarity": "rare", "accent": Color(0.16, 0.56, 0.98),
	},
	"flower_rate": {
		"id": "flower_rate", "title": "花海绽放", "icon": "flower_rate", "is_timed": false, "max_lv": 10,
		"rarity": "rare", "accent": Color(0.16, 0.56, 0.98),
	},
	# --- 4 EPIC SKILLS (史诗 · 紫框: 1 Permanent + 3 Timed Max-Power!) ---
	"orbit": {
		"id": "orbit", "title": "环绕飞刃", "icon": "orbit", "is_timed": false, "max_lv": 10,
		"rarity": "epic", "accent": Color(0.64, 0.28, 0.98),
	},
	"overdrive": {
		"id": "overdrive", "title": "极速超载", "icon": "overdrive", "is_timed": true, "dur": 12.0, "renew": 10.0,
		"rarity": "epic", "desc": "直接满速彩虹冲刺\n无视泥潭减速",
		"accent": Color(0.64, 0.28, 0.98),
	},
	"invincible": {
		"id": "invincible", "title": "无敌战甲", "icon": "invincible", "is_timed": true, "dur": 16.0, "renew": 12.0,
		"rarity": "epic", "desc": "护盾+霸体无敌\n碎石爆金弹飞动物",
		"accent": Color(0.64, 0.28, 0.98),
	},
	"blackhole": {
		"id": "blackhole", "title": "全屏吸星", "icon": "blackhole", "is_timed": true, "dur": 10.0, "renew": 6.0,
		"rarity": "epic", "desc": "超大黑洞磁力\n吸光全屏花与加速",
		"accent": Color(0.64, 0.28, 0.98),
	},
	# --- 3 LEGENDARY TIMED JACKPOT SKILLS (★传说 · 鎏金框!) ---
	"flower_rain": {
		"id": "flower_rain", "title": "满屏花海", "icon": "flower_rain", "is_timed": true, "dur": 5.0, "renew": 5.0,
		"rarity": "legendary", "desc": "满屏疯狂绽放鲜花\n5秒爽收爆分狂欢",
		"accent": Color(0.96, 0.68, 0.06),
	},
	"giant_storm": {
		"id": "giant_storm", "title": "巨刃风暴", "icon": "giant_storm", "is_timed": true, "dur": 15.0, "renew": 12.0,
		"rarity": "legendary", "desc": "瞬间暴涨终极巨刃\n金光旋风清半屏",
		"accent": Color(0.96, 0.68, 0.06),
	},
	"golden_fever": {
		"id": "golden_fever", "title": "黄金狂热", "icon": "golden_fever", "is_timed": true, "dur": 15.0, "renew": 12.0,
		"rarity": "legendary", "desc": "全场3×黄金高分\n前2次额外+10秒",
		"accent": Color(0.96, 0.68, 0.06),
	},
}

func _coin_bonus_pct(lv: int) -> int:
	return 0 if lv <= 0 else (5 + (lv - 1) * 2) # Lv.1: 5%, Lv.2: 7%, Lv.3: 9% ... Lv.12: 27%

func _speed_bonus_pct(lv: int) -> int:
	return 0 if lv <= 0 else (6 + (lv - 1) * 3) # Lv.1: 6%, Lv.2: 9%, Lv.3: 12% ... Lv.12: 39%

func _exp_bonus_pct(lv: int) -> int:
	return 0 if lv <= 0 else (10 + (lv - 1) * 5) # Lv.1: 10%, Lv.2: 15% ... Lv.10: 55%

func _magnet_rad_for_lv(lv: int) -> int:
	return 0 if lv <= 0 else (130 + (lv - 1) * 35) # Lv.1: 130 ... Lv.10: 445

func _build_skill_card_desc(cid: String, cur_lv: int) -> String:
	var nxt := cur_lv + 1
	match cid:
		"coin":
			return "金币+%d%%→+%d%%\n采花额外爆金币" % [_coin_bonus_pct(cur_lv), _coin_bonus_pct(nxt)]
		"blade":
			var cur_w := int(round(_mower.cut_radius))
			return "刀盘宽 %d→%d\n可连续升至15级" % [cur_w, cur_w + 3]
		"speed":
			return "移速+%d%%→+%d%%\n跑图割草更丝滑" % [_speed_bonus_pct(cur_lv), _speed_bonus_pct(nxt)]
		"orbit":
			if nxt % 2 == 1:
				var cur_n := (cur_lv + 1) / 2 if cur_lv > 0 else 0
				return "飞刃数量 %d→%d把\n绕车旋转自动割草" % [cur_n, cur_n + 1]
			return "飞刃加大且提速\n环绕清草更宽广"
		"armor":
			return "抗控%d%%→%d%%\n满级完全免疫干扰" % [cur_lv * 10, nxt * 10]
		"exp":
			return "经验+%d%%→+%d%%\n更快升级领高分金币" % [_exp_bonus_pct(cur_lv), _exp_bonus_pct(nxt)]
		"magnet":
			return "吸花范围 %d→%d\n自动吸花与加速" % [_magnet_rad_for_lv(cur_lv), _magnet_rad_for_lv(nxt)]
		"rainbow_rate":
			return "加速率+%d%%→+%d%%\n冲刺时长+0.3秒" % [cur_lv * 6, nxt * 6]
		"flower_rate":
			return "花草率+%d%%→+%d%%\n立刻绽放一片花海" % [cur_lv * 8, nxt * 8]
	return String(SKILL_CATALOG.get(cid, {}).get("desc", ""))

func _trigger_roguelite_level_up() -> void:
	_run_exp = maxf(0.0, _run_exp - _run_exp_next)
	_run_level += 1
	var step := float(_run_level - 1)
	# Well-paced pure score & coin level-up bonus (skills live cleanly as static map props!)
	_run_exp_next = 140.0 + step * 95.0 + step * step * 14.0

	score += 300
	_round_bonus_coins += 15
	_sfx.play_star(2)
	_mower.spawn_burst(_mower.global_position, 20, Color(1.0, 0.90, 0.24), 210.0)
	_spawn_floating_text("升级 Lv.%d! +300分 +15金!" % _run_level, _mower.global_position + Vector2(0, -48), Color(1.0, 0.94, 0.24), 25, 1.25)
	_update_hud_frame(true)

func _has_active_map_skill(cid: String) -> bool:
	for bp in _boost_pickups:
		if is_instance_valid(bp) and bp.skill_id == cid:
			return true
	return false

func _spawn_map_skill_prop(pos: Vector2, cid: String) -> void:
	if not SKILL_CATALOG.has(cid):
		return
	if cid == "blackhole":
		_last_blackhole_spawn_elapsed = _get_elapsed_run_time()
	var def: Dictionary = SKILL_CATALOG[cid]
	var bp := BoostPickup.new()
	bp.setup_map_skill(
		pos,
		cid,
		String(def.get("title", "随机技能")),
		def.get("accent", Color(1.0, 0.78, 0.16)),
		String(def.get("rarity", "common")),
		_hud.get_skill_icon(String(def.get("icon", cid))),
		_hud.get_cute_font()
	)
	bp.collected.connect(_on_boost_pickup_collected)
	bp.expired.connect(func(p: BoostPickup) -> void: _boost_pickups.erase(p))
	_world_objects.add_child(bp)
	_boost_pickups.append(bp)

func _pick_weighted_skill_id(exclude_ids: Array[String]) -> String:
	var elapsed := _get_elapsed_run_time()
	var pool: Array[Dictionary] = []
	var fallback: Array[Dictionary] = []
	for key in SKILL_CATALOG.keys():
		var cid := String(key)
		var def: Dictionary = SKILL_CATALOG[cid]
		var rarity := String(def.get("rarity", "common"))
		if elapsed < 20.0 and rarity == "legendary":
			continue
		# Keep screen-wide vacuum ("全屏吸星") genuinely rare on the map & prevent infinite chaining!
		if cid == "blackhole":
			if elapsed < 28.0 or _run_blackhole_timer > 0.0 or (elapsed - _last_blackhole_spawn_elapsed) < 24.0 or _has_active_map_skill("blackhole"):
				continue
		var is_timed := bool(def.get("is_timed", false))
		if not is_timed:
			var cur_lv := int(_run_picks.get(cid, 0))
			if cur_lv >= int(def.get("max_lv", 10)):
				continue
		if cid in exclude_ids:
			fallback.append(def)
		else:
			pool.append(def)
	if not pool.is_empty():
		var picked := _weighted_pop(pool)
		return String(picked.get("id", ""))
	if not fallback.is_empty():
		var picked_fb := _weighted_pop(fallback)
		return String(picked_fb.get("id", ""))
	return ""

func _get_elapsed_run_time() -> float:
	if _extend_time_used:
		return RUN_DURATION
	return clampf(RUN_DURATION - time_left, 0.0, RUN_DURATION)

func _get_time_gated_rarity_weight(rarity: String) -> float:
	var elapsed := _get_elapsed_run_time()
	if elapsed < 25.0:
		match rarity:
			"common": return 100.0
			"rare": return 26.0
			"epic": return 6.0
			"legendary": return 0.0
	elif elapsed < 50.0:
		match rarity:
			"common": return 82.0
			"rare": return 64.0
			"epic": return 26.0
			"legendary": return 6.0
	else:
		match rarity:
			"common": return 48.0
			"rare": return 66.0
			"epic": return 74.0
			"legendary": return 64.0
	return float(RARITY_WEIGHTS.get(rarity, 60.0))

func _is_timed_skill_active(cid: String) -> bool:
	match cid:
		"overdrive":
			return _mower.temp_overdrive_timer > 0.0
		"giant_storm":
			return _mower.temp_whirlwind_timer > 0.0
		"invincible":
			return _mower.temp_shield_timer > 0.0
		"blackhole":
			return _run_blackhole_timer > 0.0
		"golden_fever":
			return _run_golden_fever_timer > 0.0
		"flower_rain":
			return _run_flower_rain_timer > 0.0
	return false

func _weighted_pop(pool: Array[Dictionary]) -> Dictionary:
	if pool.is_empty():
		return {}
	var total_w := 0.0
	for c in pool:
		var r: String = String(c.get("rarity", "common"))
		var cid: String = String(c.get("id", ""))
		var mult: float = float(SKILL_MAP_WEIGHT_MULT.get(cid, 1.0))
		total_w += _get_time_gated_rarity_weight(r) * mult
	if total_w <= 0.001:
		return pool.pop_back()
	var roll := randf() * total_w
	var accum := 0.0
	for i in range(pool.size()):
		var c: Dictionary = pool[i]
		var r: String = String(c.get("rarity", "common"))
		var cid: String = String(c.get("id", ""))
		var mult: float = float(SKILL_MAP_WEIGHT_MULT.get(cid, 1.0))
		accum += _get_time_gated_rarity_weight(r) * mult
		if roll <= accum:
			pool.remove_at(i)
			return c
	return pool.pop_back()

func _present_roguelite_choices(exclude_ids: Array[String]) -> void:
	var elapsed := _get_elapsed_run_time()
	var perm_owned: Array[Dictionary] = []
	var perm_new: Array[Dictionary] = []
	var timed_pool: Array[Dictionary] = []
	var fallback: Array[Dictionary] = []

	for key in SKILL_CATALOG.keys():
		var cid: String = String(key)
		var def: Dictionary = SKILL_CATALOG[cid]
		var rarity: String = String(def.get("rarity", "common"))
		# Hold back Legendary bursts in opening 25s so early build feels grounded & post-50s feels explosive!
		if elapsed < 25.0 and rarity == "legendary":
			continue
		var is_timed: bool = bool(def.get("is_timed", false))
		var cur_lv: int = int(_run_picks.get(cid, 0))
		if not is_timed:
			var max_lv: int = int(def.get("max_lv", 10))
			if cur_lv >= max_lv:
				continue
		var card: Dictionary = def.duplicate()
		card["desc"] = _build_skill_card_desc(cid, cur_lv)
		if is_timed:
			card["is_new"] = not _is_timed_skill_active(cid)
			card["next_lv"] = 0
			if _is_timed_skill_active(cid):
				card["tag"] = "续时 +%d秒" % int(def.get("renew", 10.0))
			else:
				card["tag"] = "限时 %d秒" % int(def.get("dur", 15.0))
		else:
			card["is_new"] = cur_lv <= 0
			card["next_lv"] = cur_lv + 1
			if cur_lv <= 0:
				card["tag"] = "永久技能"
			else:
				card["tag"] = "等级%d ↑" % (cur_lv + 1)

		if cid in exclude_ids:
			fallback.append(card)
		elif is_timed:
			timed_pool.append(card)
		elif cur_lv > 0:
			perm_owned.append(card)
		else:
			perm_new.append(card)

	# Time-gated balanced hand: timed bursts start rare early (35%) and surge after 50s (85%)!
	var timed_chance := 0.35 if elapsed < 25.0 else (0.62 if elapsed < 50.0 else 0.85)
	var picks: Array[Dictionary] = []
	if not perm_owned.is_empty():
		picks.append(_weighted_pop(perm_owned))
	if not timed_pool.is_empty() and randf() < timed_chance:
		picks.append(_weighted_pop(timed_pool))
	var rest: Array[Dictionary] = []
	rest.append_array(perm_owned)
	rest.append_array(perm_new)
	rest.append_array(timed_pool)
	while picks.size() < 3 and not rest.is_empty():
		picks.append(_weighted_pop(rest))
	while picks.size() < 3 and not fallback.is_empty():
		picks.append(_weighted_pop(fallback))
	picks.shuffle()

	_current_rogue_ids.clear()
	for p in picks:
		_current_rogue_ids.append(String(p["id"]))
	_hud.show_roguelite_choices(_run_level, picks, _free_rerolls_left, _ad_rerolls_left, _take_all_left)

func _on_roguelite_reroll_requested() -> void:
	if state != GameState.ROGUE_PICK or _ad_manager.is_busy():
		return
	if _free_rerolls_left > 0:
		_free_rerolls_left -= 1
		_sfx.play_star(1)
		_present_roguelite_choices(_current_rogue_ids)
		_hud.show_toast("免费刷新成功！", true)
	elif _ad_rerolls_left > 0:
		_ad_manager.show_rewarded_video("rogue_reroll")

func _on_roguelite_take_all_requested() -> void:
	if state != GameState.ROGUE_PICK or _take_all_left <= 0 or _ad_manager.is_busy():
		return
	_ad_manager.show_rewarded_video("rogue_take_all")

func _claim_all_roguelite_choices() -> void:
	if state != GameState.ROGUE_PICK:
		return
	var ids := _current_rogue_ids.duplicate()
	for uid in ids:
		_apply_single_roguelite_upgrade(uid)
	_hud.hide_roguelite_choices()
	state = GameState.PLAYING
	_mower.set_physics_process(true)
	_mower.control_enabled = true
	for a in _animals:
		if is_instance_valid(a):
			a.set_physics_process(true)
	_sfx.start_engine()
	_sfx.play_star(2)
	_mower.spawn_burst(_mower.global_position, 28, Color(1.0, 0.88, 0.22), 240.0)
	_spawn_floating_text("三个奖励全部拿走!", _mower.global_position + Vector2(0, -44), Color(1.0, 0.92, 0.26), 27, 1.4)
	_update_hud_frame()

func _trigger_extend_time_prompt() -> void:
	state = GameState.EXTEND_PROMPT
	_mower.control_enabled = false
	_mower.joystick_input = Vector2.ZERO
	_mower.set_physics_process(false)
	for a in _animals:
		if is_instance_valid(a):
			a.set_physics_process(false)
	_sfx.stop_engine()
	_sfx.set_bgm_ducked(true)
	_hud.show_extend_time_prompt(score, _run_level)

func _on_extend_time_ad_requested() -> void:
	if state != GameState.EXTEND_PROMPT or _extend_time_used or _ad_manager.is_busy():
		return
	_ad_manager.show_rewarded_video("extend_time")

func _on_extend_time_skip_requested() -> void:
	if state != GameState.EXTEND_PROMPT:
		return
	_hud.hide_extend_time_prompt()
	_end_game()

func _resume_with_extended_time() -> void:
	_hud.hide_extend_time_prompt()
	time_left = 30.0
	_last_whole_sec = 30
	state = GameState.PLAYING
	_mower.set_physics_process(true)
	_mower.control_enabled = true
	for a in _animals:
		if is_instance_valid(a):
			a.set_physics_process(true)
	_mower.activate_boost(5.0, 14.0)
	fever_timer = maxf(fever_timer, FEVER_DURATION)
	_sfx.set_bgm_ducked(false)
	_sfx.start_engine()
	_sfx.play_star(2)
	_mower.spawn_burst(_mower.global_position, 28, Color(1.0, 0.90, 0.24), 240.0)
	_spawn_floating_text("续时 +30秒 满配冲榜!", _mower.global_position + Vector2(0, -44), Color(1.0, 0.92, 0.26), 27, 1.4)
	_update_hud_frame()

# ==============================================================================
# ACTIVE BATTLE-MOWER SIGNATURE ULTIMATES (LIGHTNING / MAGMA / BLADE WAVE / STARFALL)
# ==============================================================================
func _tick_vehicle_ultimate(delta: float) -> Dictionary:
	var cut_n := 0
	var cut_s := 0

	# 1. Advance active expanding Blade Waves ("青龙剑气号 · 扩散环形刀气")!
	for i in range(_active_blade_waves.size() - 1, -1, -1):
		var w: Dictionary = _active_blade_waves[i]
		w["life"] = float(w["life"]) - delta
		var prog := clampf(1.0 - float(w["life"]) / float(w["max_life"]), 0.0, 1.0)
		var cur_r := lerpf(32.0, float(w["max_r"]), ease(prog, 0.45))
		var orig: Vector2 = w["origin"]
		var samples := 14
		for si in range(samples):
			var ang := float(si) * (TAU / float(samples)) + prog * 2.2
			var pt := orig + Vector2(cos(ang), sin(ang)) * cur_r
			var res := _lawn.mow_circle(pt, 26.0)
			cut_n += int(res["normal"])
			cut_s += int(res["special"])
		if float(w["life"]) <= 0.0:
			_active_blade_waves.remove_at(i)

	# 2. Fire delayed echo waves (Lv.15+ Double Blade Wave / Lv.25+ Triple Blade Wave!)
	for i in range(_pending_echo_waves.size() - 1, -1, -1):
		var ew: Dictionary = _pending_echo_waves[i]
		ew["delay"] = float(ew["delay"]) - delta
		if float(ew["delay"]) <= 0.0:
			var max_r := float(ew["max_r"])
			var col: Color = ew["col"]
			var orig := _mower.global_position
			_mower.trigger_blade_wave_vfx(orig, max_r, col)
			_active_blade_waves.append({"origin": orig, "max_r": max_r, "life": 0.62, "max_life": 0.62})
			_sfx.play_cut(true)
			_pending_echo_waves.remove_at(i)

	if _ult_type == "none":
		return {"normal": cut_n, "special": cut_s}

	_ult_timer -= delta
	if _ult_timer > 0.0:
		return {"normal": cut_n, "special": cut_s}
	_ult_timer = _ult_cd

	var origin := _mower.global_position
	match _ult_type:
		"lightning_chain":
			# 雷霆电锯号: Zaps 3/5/7/9 surrounding spots with glowing cyan lightning!
			var bolts := 3 + _ult_tier * 2
			var targets: Array[Vector2] = []
			for bi in range(bolts):
				var ang := float(bi) * (TAU / float(bolts)) + randf_range(-0.28, 0.28)
				var rad := randf_range(115.0, 215.0 + float(_ult_tier) * 18.0)
				var tgt := origin + Vector2(cos(ang), sin(ang)) * rad
				targets.append(tgt)
				var r := _lawn.mow_circle(tgt, 40.0)
				cut_n += int(r["normal"])
				cut_s += int(r["special"])
			_mower.trigger_lightning_vfx(origin, targets)
			_sfx.play_star(0)
			_spawn_floating_text("闪电链!", origin + Vector2(0, -34), Color(0.45, 0.94, 1.0), 21, 0.8)

		"magma_wave":
			# 熔岩碎岩重卡: Fiery magma ring mows + shatters rocks for coins + pushes animals!
			var max_r := 125.0 + float(_ult_tier) * 24.0
			_mower.trigger_magma_wave_vfx(origin, max_r)
			var r := _lawn.mow_circle(origin, max_r)
			cut_n += int(r["normal"])
			cut_s += int(r["special"])
			var coin_bonus := 36 if _ult_tier >= 3 else 18
			for obs in _obstacles:
				if is_instance_valid(obs) and not obs.is_shattered and obs.kind == LawnObstacle.Kind.ROCK:
					if obs.global_position.distance_to(origin) <= max_r + obs.radius:
						var pos := obs.global_position
						obs.shatter()
						_lawn.clear_obstacle_cells(pos, obs.radius + 4.0)
						_round_bonus_coins += coin_bonus
						score += 120
						_spawn_floating_text("熔岩碎石 +%d金!" % coin_bonus, pos + Vector2(0, -24), Color(1.0, 0.72, 0.16), 22, 0.95)
			for a in _animals:
				if is_instance_valid(a) and a.global_position.distance_to(origin) <= max_r + 24.0:
					a.knock_flying((a.global_position - origin).normalized())
			_shake_intensity = maxf(_shake_intensity, 6.0)
			_sfx.play_rock()
			_spawn_floating_text("烈焰震荡波!", origin + Vector2(0, -36), Color(1.0, 0.56, 0.14), 22, 0.85)

		"blade_wave":
			# 青龙剑气号: Expanding jade-gold circular blade wave (Double at Lv.15+, Triple at Lv.25+!)
			var max_r := 175.0 + float(_ult_tier) * 26.0
			_mower.trigger_blade_wave_vfx(origin, max_r, Color(0.24, 1.0, 0.54))
			_active_blade_waves.append({"origin": origin, "max_r": max_r, "life": 0.62, "max_life": 0.62})
			if _ult_tier >= 2:
				_pending_echo_waves.append({"delay": 0.26, "max_r": max_r * 1.08, "col": Color(1.0, 0.88, 0.24)})
			if _ult_tier >= 3:
				_pending_echo_waves.append({"delay": 0.52, "max_r": max_r * 1.16, "col": Color(0.32, 1.0, 0.74)})
			_sfx.play_star(1)
			var w_lbl := "三重刀气!" if _ult_tier >= 3 else ("双重刀气!" if _ult_tier >= 2 else "扩散刀气!")
			_spawn_floating_text(w_lbl, origin + Vector2(0, -36), Color(0.38, 1.0, 0.64), 22, 0.85)

		"starfall":
			# 星际幻影战舰: Spiraling rainbow star barrage mowing rays + gentle flower vacuum!
			var stars := 4 + _ult_tier * 2
			var max_len := 205.0 + float(_ult_tier) * 24.0
			for si in range(stars):
				var ang := float(si) * (TAU / float(stars)) + _mower.facing_angle
				var end_p := origin + Vector2(cos(ang), sin(ang)) * max_len
				var col: Color = Lawnmower.RAINBOW_BANDS[si % Lawnmower.RAINBOW_BANDS.size()]
				_mower.trigger_starfall_vfx(origin, end_p, col)
				for step_i in range(1, 5):
					var pt := origin.lerp(end_p, float(step_i) / 4.0)
					var r := _lawn.mow_circle(pt, 32.0)
					cut_n += int(r["normal"])
					cut_s += int(r["special"])
			for fl in _flowers:
				if is_instance_valid(fl) and fl.global_position.distance_to(origin) < 340.0:
					fl.global_position = fl.global_position.lerp(origin, 0.55)
			_sfx.play_star(2)
			_spawn_floating_text("星陨齐射!", origin + Vector2(0, -36), Color(0.76, 0.54, 1.0), 22, 0.85)

		"frost_nova":
			# 极寒冰龙号: Glacier frost nova + radial piercing ice-shard corridors + rock shatter & animal knockback!
			var shards := 6 + _ult_tier * 2
			var max_len := 215.0 + float(_ult_tier) * 26.0
			var nova_r := 130.0 + float(_ult_tier) * 24.0
			var r_center := _lawn.mow_circle(origin, nova_r)
			cut_n += int(r_center["normal"])
			cut_s += int(r_center["special"])
			var shard_ends: Array[Vector2] = []
			for si in range(shards):
				var ang := float(si) * (TAU / float(shards)) + _mower.facing_angle
				var end_p := origin + Vector2(cos(ang), sin(ang)) * max_len
				shard_ends.append(end_p)
				for step_i in range(1, 6):
					var pt := origin.lerp(end_p, float(step_i) / 5.0)
					var r := _lawn.mow_circle(pt, 34.0)
					cut_n += int(r["normal"])
					cut_s += int(r["special"])
			_mower.trigger_frost_nova_vfx(origin, nova_r, shard_ends)
			var ice_coin := 36 if _ult_tier >= 3 else 24
			for obs in _obstacles:
				if is_instance_valid(obs) and not obs.is_shattered and obs.kind == LawnObstacle.Kind.ROCK:
					if obs.global_position.distance_to(origin) <= nova_r + obs.radius + 18.0:
						var pos := obs.global_position
						obs.shatter()
						_lawn.clear_obstacle_cells(pos, obs.radius + 4.0)
						_round_bonus_coins += ice_coin
						score += 150
						_spawn_floating_text("冰爆碎石 +%d金!" % ice_coin, pos + Vector2(0, -24), Color(0.45, 0.96, 1.0), 22, 0.95)
			for a in _animals:
				if is_instance_valid(a) and not a.is_giant_boss and a.global_position.distance_to(origin) <= nova_r + 45.0:
					a.knock_flying((a.global_position - origin).normalized())
			_shake_intensity = maxf(_shake_intensity, 5.5)
			_sfx.play_star(2)
			_spawn_floating_text("极寒冰刃风暴!", origin + Vector2(0, -38), Color(0.42, 0.96, 1.0), 24, 0.9)

	return {"normal": cut_n, "special": cut_s}

func _new_special_flower() -> SpecialFlower:
	var flower := SpecialFlower.new()
	flower.meadow_art = _lawn.yard_theme == 0
	return flower

func _spawn_flower_rain_burst(count: int) -> void:
	var fl_kinds := [SpecialFlower.FlowerKind.SUNFLOWER, SpecialFlower.FlowerKind.MAGENTA_STAR, SpecialFlower.FlowerKind.BLUE_BELL]
	var center := _mower.global_position
	var fwd := Vector2.from_angle(_mower.facing_angle)
	var max_fl := 30 if OS.has_feature("web") else 48
	for i in range(count):
		if _flowers.size() >= max_fl:
			break
		var ang := randf() * TAU
		var rad := randf_range(85.0, 345.0)
		var pos := center + Vector2(cos(ang), sin(ang)) * rad + fwd * randf_range(0.0, 90.0)
		var fl := _new_special_flower()
		fl.setup(pos, fl_kinds[randi() % fl_kinds.size()], 6.5)
		fl.lifetime_paused = false
		fl.is_bonus_rain = true
		fl.collected.connect(_on_flower_collected)
		fl.expired.connect(func(f: SpecialFlower) -> void: _flowers.erase(f))
		_world_objects.add_child(fl)
		_flowers.append(fl)

func _spawn_instant_rainbow_meadow() -> void:
	var center := _mower.global_position
	var fl_kinds := [SpecialFlower.FlowerKind.SUNFLOWER, SpecialFlower.FlowerKind.MAGENTA_STAR, SpecialFlower.FlowerKind.BLUE_BELL]
	for i in range(2):
		var ang := randf() * TAU + float(i) * PI
		var p_pos := center + Vector2(cos(ang), sin(ang)) * randf_range(125.0, 210.0)
		_lawn.spawn_special_patch(p_pos, randf_range(56.0, 74.0), i % 2 == 0)
		var fl := _new_special_flower()
		fl.setup(p_pos + Vector2(randf_range(-28.0, 28.0), randf_range(-28.0, 28.0)), fl_kinds[randi() % fl_kinds.size()], 999.0)
		fl.lifetime_paused = true
		fl.collected.connect(_on_flower_collected)
		fl.expired.connect(func(f: SpecialFlower) -> void: _flowers.erase(f))
		_world_objects.add_child(fl)
		_flowers.append(fl)

func _on_roguelite_choice_picked(upgrade_id: String) -> void:
	if state != GameState.ROGUE_PICK:
		return
	var toast_msg := _apply_single_roguelite_upgrade(upgrade_id)
	_hud.hide_roguelite_choices()
	state = GameState.PLAYING
	_mower.set_physics_process(true)
	_mower.control_enabled = true
	for a in _animals:
		if is_instance_valid(a):
			a.set_physics_process(true)
	_sfx.start_engine()
	_mower.spawn_burst(_mower.global_position, 22, Color(1.0, 0.90, 0.24), 210.0)
	_spawn_floating_text(toast_msg, _mower.global_position + Vector2(0, -40), Color(1.0, 0.94, 0.26), 26, 1.2)
	_update_hud_frame()

func _apply_single_roguelite_upgrade(upgrade_id: String) -> String:
	var def: Dictionary = SKILL_CATALOG.get(upgrade_id, {})
	var is_timed: bool = bool(def.get("is_timed", false))
	if not is_timed:
		if not (upgrade_id in _run_perm_order):
			_run_perm_order.append(upgrade_id)
		_run_picks[upgrade_id] = int(_run_picks.get(upgrade_id, 0)) + 1

	var cur_lv: int = int(_run_picks.get(upgrade_id, 1))
	var toast_msg := ""
	match upgrade_id:
		"coin":
			var pct := _coin_bonus_pct(cur_lv)
			_run_coin_mult = 1.0 + float(pct) * 0.01
			toast_msg = "财神收割 金币+%d%%!" % pct
		"blade":
			_mower.cut_radius = minf(_mower.cut_radius + 3.0, 128.0)
			_mower.boost_cut_radius = minf(_mower.boost_cut_radius + 3.5, 165.0)
			toast_msg = "巨型刀盘 宽度 %d!" % int(round(_mower.cut_radius))
		"speed":
			var pct := _speed_bonus_pct(cur_lv)
			var mult := 1.0 + float(pct) * 0.01
			_mower.max_speed = minf(_base_max_speed * mult, 390.0)
			_mower.boost_speed = minf(_base_boost_speed * mult, 500.0)
			toast_msg = "疾风引擎 移速+%d%%!" % pct
		"orbit":
			_mower.upgrade_orbit_blade()
			toast_msg = "环绕飞刃 Lv.%d (×%d把)!" % [_mower.orbit_blade_lv, _mower.orbit_blade_count]
		"armor":
			_mower.add_armor_stack()
			toast_msg = "重装车身 完全免控!" if _mower.armor_stacks >= 10 else ("重装车身 抗控 %d%%!" % (_mower.armor_stacks * 10))
		"exp":
			var pct := _exp_bonus_pct(cur_lv)
			_run_exp_mult = 1.0 + float(pct) * 0.01
			toast_msg = "学霸割草 经验+%d%%!" % pct
		"magnet":
			_run_magnet_radius = float(_magnet_rad_for_lv(cur_lv))
			toast_msg = "引力磁铁 范围 %d!" % int(_run_magnet_radius)
		"rainbow_rate":
			_run_rainbow_rate_lv = cur_lv
			_run_boost_dur_bonus = float(cur_lv) * 0.3
			toast_msg = "彩虹祝福 概率+%d%%!" % (cur_lv * 6)
		"flower_rate":
			_run_flower_rate_lv = cur_lv
			_spawn_instant_rainbow_meadow()
			toast_msg = "花海绽放 概率+%d%%!" % (cur_lv * 8)
		"overdrive":
			var dur: float = float(def.get("renew", 10.0)) if _mower.temp_overdrive_timer > 0.0 else float(def.get("dur", 12.0))
			_mower.activate_temp_overdrive(dur)
			toast_msg = "极速超载 满速%d秒!" % int(ceil(_mower.temp_overdrive_timer))
		"giant_storm":
			var dur: float = float(def.get("renew", 12.0)) if _mower.temp_whirlwind_timer > 0.0 else float(def.get("dur", 15.0))
			_mower.activate_temp_whirlwind(dur)
			toast_msg = "巨刃风暴 %d秒!" % int(ceil(_mower.temp_whirlwind_timer))
		"invincible":
			var dur: float = float(def.get("renew", 12.0)) if _mower.temp_shield_timer > 0.0 else float(def.get("dur", 16.0))
			_mower.activate_temp_invincible(dur)
			toast_msg = "无敌战甲 %d秒!" % int(ceil(_mower.temp_shield_timer))
		"blackhole":
			var dur: float = float(def.get("renew", 6.0)) if _run_blackhole_timer > 0.0 else float(def.get("dur", 10.0))
			_run_blackhole_timer = minf(_run_blackhole_timer + dur, 14.0)
			_run_blackhole_max = maxf(dur, _run_blackhole_timer)
			_mower.spawn_burst(_mower.global_position, 18, Color(0.62, 0.34, 1.0), 195.0)
			toast_msg = "全屏吸星 %d秒!" % int(ceil(_run_blackhole_timer))
		"flower_rain":
			var dur: float = float(def.get("renew", 5.0)) if _run_flower_rain_timer > 0.0 else float(def.get("dur", 5.0))
			_run_flower_rain_timer = minf(_run_flower_rain_timer + dur, 10.0)
			_run_flower_rain_max = maxf(dur, _run_flower_rain_timer)
			_flower_rain_spawn_accum = 0.0
			_spawn_flower_rain_burst(18)
			_mower.spawn_burst(_mower.global_position, 24, Color(1.0, 0.56, 0.82), 230.0)
			toast_msg = "满屏花海 狂欢%d秒!" % int(ceil(_run_flower_rain_timer))
		"golden_fever":
			var dur: float = float(def.get("renew", 12.0)) if _run_golden_fever_timer > 0.0 else float(def.get("dur", 15.0))
			_run_golden_fever_timer = minf(_run_golden_fever_timer + dur, 28.0)
			_run_golden_fever_max = maxf(dur, _run_golden_fever_timer)
			fever_timer = maxf(fever_timer, _run_golden_fever_timer)
			if _run_extratime_uses < 2:
				_run_extratime_uses += 1
				time_left += 10.0
				_last_whole_sec = int(ceil(time_left))
				toast_msg = "黄金狂热 3× +10秒!"
			else:
				toast_msg = "黄金狂热 3× %d秒!" % int(ceil(_run_golden_fever_timer))
	return toast_msg

func _build_active_skill_rack_items() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	# 1. Active TIMED max-power preview skills on top (live countdown; disappear cleanly at 0!)
	if _mower.temp_overdrive_timer > 0.0:
		var d: Dictionary = SKILL_CATALOG["overdrive"]
		items.append({
			"id": "overdrive", "icon": d["icon"], "accent": d["accent"], "is_timed": true,
			"time_left": _mower.temp_overdrive_timer, "time_max": _mower.temp_overdrive_max,
		})
	if _mower.temp_whirlwind_timer > 0.0:
		var d: Dictionary = SKILL_CATALOG["giant_storm"]
		items.append({
			"id": "giant_storm", "icon": d["icon"], "accent": d["accent"], "is_timed": true,
			"time_left": _mower.temp_whirlwind_timer, "time_max": _mower.temp_whirlwind_max,
		})
	if _mower.temp_shield_timer > 0.0:
		var d: Dictionary = SKILL_CATALOG["invincible"]
		items.append({
			"id": "invincible", "icon": d["icon"], "accent": d["accent"], "is_timed": true,
			"time_left": _mower.temp_shield_timer, "time_max": _mower.temp_shield_max,
		})
	if _run_blackhole_timer > 0.0:
		var d: Dictionary = SKILL_CATALOG["blackhole"]
		items.append({
			"id": "blackhole", "icon": d["icon"], "accent": d["accent"], "is_timed": true,
			"time_left": _run_blackhole_timer, "time_max": _run_blackhole_max,
		})
	if _run_flower_rain_timer > 0.0:
		var d: Dictionary = SKILL_CATALOG["flower_rain"]
		items.append({
			"id": "flower_rain", "icon": d["icon"], "accent": d["accent"], "is_timed": true,
			"time_left": _run_flower_rain_timer, "time_max": _run_flower_rain_max,
		})
	if _run_golden_fever_timer > 0.0:
		var d: Dictionary = SKILL_CATALOG["golden_fever"]
		items.append({
			"id": "golden_fever", "icon": d["icon"], "accent": d["accent"], "is_timed": true,
			"time_left": _run_golden_fever_timer, "time_max": _run_golden_fever_max,
		})
	# 2. All acquired PERMANENT skills in stable order (Lv.1 .. Lv.15 / MAX!)
	for cid in _run_perm_order:
		var lv: int = int(_run_picks.get(cid, 0))
		if lv <= 0 or not SKILL_CATALOG.has(cid):
			continue
		var d: Dictionary = SKILL_CATALOG[cid]
		items.append({
			"id": cid, "icon": d["icon"], "accent": d["accent"], "is_timed": false,
			"level": lv, "max_level": int(d.get("max_lv", 10)),
		})
	return items

# ==============================================================================
# PICKUP & COLLISION CALLBACKS
# ==============================================================================
func _on_mower_rock_shattered(rock_node: Node2D) -> void:
	if not (rock_node is LawnObstacle):
		return
	var obs := rock_node as LawnObstacle
	if obs.is_shattered:
		return
	var pos := obs.global_position
	var rad := obs.radius
	obs.shatter()
	_lawn.clear_obstacle_cells(pos, rad + 4.0)
	_round_bonus_coins += 18
	score += 120
	_sfx.play_star(1)
	_shake_intensity = maxf(_shake_intensity, 6.5)
	_spawn_floating_text("碎石 +18金!", pos + Vector2(0, -24), Color(1.0, 0.88, 0.22), 24, 1.0)

func _on_flower_collected(flower: SpecialFlower) -> void:
	flowers_harvested += 1
	var bonus_pts := 150
	var flower_name := "向日葵"
	match flower.kind:
		SpecialFlower.FlowerKind.MAGENTA_STAR:
			flower_name = "星光花"
			bonus_pts = 180
		SpecialFlower.FlowerKind.BLUE_BELL:
			flower_name = "风铃花"
			bonus_pts = 160
	var world_pos := flower.global_position
	score += bonus_pts
	fever_timer = maxf(fever_timer, FEVER_DURATION)
	var fl_exp := 10.0 if flower.is_bonus_rain else 28.0
	_run_exp += fl_exp * _run_exp_mult
	if int(_run_picks.get("coin", 0)) > 0:
		_round_bonus_coins += 2 * int(_run_picks.get("coin", 0)) if flower.is_bonus_rain else 4 * int(_run_picks.get("coin", 0))
	_sfx.play_flower()
	_mower.spawn_burst(world_pos, 14 if flower.is_bonus_rain else 18, flower.get_primary_color(), 180.0)
	_spawn_floating_text("%s +%d  2×!" % [flower_name, bonus_pts], world_pos + Vector2(0, -28), Color(1.0, 0.92, 0.22), 22 if flower.is_bonus_rain else 23)

func _on_boost_pickup_collected(pickup: BoostPickup) -> void:
	var world_pos := pickup.global_position
	if pickup.skill_id != "":
		var def: Dictionary = SKILL_CATALOG.get(pickup.skill_id, {})
		var is_timed := bool(def.get("is_timed", false))
		var cur_lv := int(_run_picks.get(pickup.skill_id, 0))
		var max_lv := int(def.get("max_lv", 10))
		if not is_timed and cur_lv >= max_lv:
			score += 300
			_round_bonus_coins += 30
			_sfx.play_star(2)
			_mower.spawn_burst(world_pos, 18, Color(1.0, 0.90, 0.24), 200.0)
			_spawn_floating_text("技能已满级 +30金!", world_pos + Vector2(0, -34), Color(1.0, 0.92, 0.26), 24, 1.15)
			_update_hud_frame(true)
			return
		var msg := _apply_single_roguelite_upgrade(pickup.skill_id)
		score += 150
		_sfx.play_star(2)
		_mower.spawn_burst(world_pos, 20, pickup.skill_accent, 210.0)
		_spawn_floating_text(msg, world_pos + Vector2(0, -34), pickup.skill_accent.lightened(0.32), 25, 1.25)
		_update_hud_frame(true)
		return
	var b_dur := BOOST_DURATION + _run_boost_dur_bonus
	_mower.activate_boost(b_dur, maxf(12.0, b_dur + 4.0))
	score += 100
	_run_exp += 20.0 * _run_exp_mult
	_spawn_floating_text("彩虹冲刺! %d秒" % int(round(b_dur)), world_pos + Vector2(0, -32), Color(0.45, 0.95, 1.0), 25, 1.1)

func _on_mower_hit_rock(_pos: Vector2) -> void:
	_sfx.play_rock()
	_shake_intensity = maxf(_shake_intensity, 7.5)

func _on_animal_interfered(animal: LawnAnimal, kind: LawnAnimal.AnimalType, push_dir: Vector2) -> void:
	if state != GameState.PLAYING:
		return
	if is_instance_valid(animal) and animal.is_giant_boss:
		# Punish window during panting recovery after Tail-Whip!
		if animal.is_boss_recovering() and (_mower.is_boosting or _mower.is_smash_active()):
			animal.mark_boss_punished()
			_round_bonus_coins += 25
			score += 250
			_sfx.play_star(2)
			_shake_intensity = maxf(_shake_intensity, 8.0)
			_mower.spawn_burst(animal.global_position, 22, Color(1.0, 0.90, 0.22), 230.0)
			_spawn_floating_text("趁机反击 +25金!", animal.global_position + Vector2(0, -48), Color(1.0, 0.92, 0.22), 26, 1.1)
			return
		if _mower.is_smash_active():
			animal.knock_flying(-push_dir)
			_round_bonus_coins += 30
			score += 300
			_sfx.play_star(2)
			_shake_intensity = maxf(_shake_intensity, 9.0)
			_mower.spawn_burst(animal.global_position, 22, Color(1.0, 0.88, 0.24), 220.0)
			_spawn_floating_text("霸体顶开巨犬 +30金!", animal.global_position + Vector2(0, -42), Color(1.0, 0.90, 0.24), 25, 1.1)
		else:
			_apply_boss_slam_to_mower(push_dir, false, animal)
		return
	if is_instance_valid(animal) and animal.is_stampede:
		if _mower.is_smash_active():
			animal.knock_flying(-push_dir)
			_round_bonus_coins += 6
			score += 50
			_sfx.play_star(0)
			_shake_intensity = maxf(_shake_intensity, 5.0)
			_mower.spawn_burst(animal.global_position, 12, Color(1.0, 0.92, 0.30), 170.0)
			_spawn_floating_text("撞飞羊群 +6金!", animal.global_position + Vector2(0, -28), Color(1.0, 0.92, 0.28), 22)
		elif _mower.apply_stampede_shove(push_dir):
			_sfx.play_sheep()
			_shake_intensity = maxf(_shake_intensity, 15.0)
			var lost := mini(_round_bonus_coins, 12)
			_round_bonus_coins -= lost
			if lost < 6:
				score = maxi(0, score - 80)
			_scatter_dropped_coins(_mower.global_position, 3, 4)
			_spawn_floating_text("被羊潮撞飞! 掉金币!", _mower.global_position + Vector2(0, -40), Color(1.0, 0.56, 0.18), 26, 1.05)
		return
	if _mower.is_smash_active() and is_instance_valid(animal):
		animal.knock_flying(-push_dir)
		_round_bonus_coins += 5
		score += 40
		_sfx.play_star(0)
		_shake_intensity = maxf(_shake_intensity, 4.5)
		_mower.spawn_burst(animal.global_position, 12, Color(1.0, 0.92, 0.30), 170.0)
		_spawn_floating_text("弹开 +5金!", animal.global_position + Vector2(0, -28), Color(1.0, 0.92, 0.28), 22)
		return

	match kind:
		LawnAnimal.AnimalType.SHEEP:
			if _mower.apply_sheep_bump(push_dir):
				_sfx.play_sheep()
				_shake_intensity = maxf(_shake_intensity, 8.5)
				_spawn_floating_text("咩!", _mower.global_position + Vector2(0, -34), Color(1.0, 0.98, 0.90), 24)
		LawnAnimal.AnimalType.DOG:
			if _mower.apply_dog_dizzy(push_dir):
				_sfx.play_dog()
				_shake_intensity = maxf(_shake_intensity, 7.0)
				_spawn_floating_text("眩晕!", _mower.global_position + Vector2(0, -36), Color(1.0, 0.82, 0.25), 24)
		LawnAnimal.AnimalType.PIG:
			if _mower.apply_mud_slip():
				_sfx.play_mud()
				_shake_intensity = maxf(_shake_intensity, 5.5)
				_spawn_floating_text("打滑!", _mower.global_position + Vector2(0, -34), Color(1.0, 0.72, 0.80), 24)

func _apply_boss_slam_to_mower(push_dir: Vector2, is_tail_swipe: bool, boss: LawnAnimal) -> void:
	if _mower.apply_giant_boss_hit(push_dir, is_tail_swipe):
		if is_instance_valid(boss):
			boss.mark_boss_hit_player()
		_sfx.play_dog()
		_shake_intensity = maxf(_shake_intensity, 16.0 if is_tail_swipe else 13.0)
		var drop_n := 7 if is_tail_swipe else 5
		var coin_val := 4
		var lost := mini(_round_bonus_coins, drop_n * coin_val)
		_round_bonus_coins -= lost
		if lost < 8:
			score = maxi(0, score - (150 if is_tail_swipe else 100))
		_scatter_dropped_coins(_mower.global_position, drop_n, coin_val)
		var msg := "摆尾重击! 震落金币!" if is_tail_swipe else "巨犬撞飞! 震落金币!"
		_spawn_floating_text(msg, _mower.global_position + Vector2(0, -48), Color(1.0, 0.28, 0.16), 27, 1.15)
	else:
		_sfx.play_star(1)
		_shake_intensity = maxf(_shake_intensity, 7.0)
		_spawn_floating_text("护盾弹反巨犬!", _mower.global_position + Vector2(0, -44), Color(0.36, 0.92, 1.0), 26, 1.05)

func _roll_epic_events_for_run(run_num: int) -> void:
	_stampede_times.clear()
	_planned_boss_dog_time = -1.0

	# Run 1: Guaranteed 1 surprise epic event (Golden Sheep Stampede OR Giant Boss Dog)
	if run_num <= 1:
		if randf() < 0.50:
			_stampede_times.append(randf_range(24.0, 50.0))
		else:
			_planned_boss_dog_time = randf_range(30.0, 54.0)
		return

	# Run 2+: Dynamic Event Director — unpredictable per-run mix, clean >=18s spacing, never in final 10s!
	# 20% Calm harvest run
	# 30% Golden Sheep Stampede (1-2 waves)
	# 28% Giant Boss Dog (15s rampage with 2x Tail-Whip)
	# 22% Double-feature chaotic run (Golden Sheep Stampede + Giant Boss Dog spaced >=18s apart!)
	var roll := randf()
	if roll < 0.20:
		return
	elif roll < 0.50:
		if randf() < 0.55:
			_stampede_times.append(randf_range(22.0, 58.0))
		else:
			var t1 := randf_range(18.0, 32.0)
			var t2 := randf_range(maxf(t1 + 22.0, 50.0), 68.0)
			_stampede_times.append(t1)
			_stampede_times.append(t2)
	elif roll < 0.78:
		_planned_boss_dog_time = randf_range(28.0, 56.0)
	else:
		var boss_t := randf_range(38.0, 54.0)
		_planned_boss_dog_time = boss_t
		_stampede_times.append(randf_range(16.0, boss_t - 18.0))

func _trigger_sheep_stampede() -> void:
	_progress.record_epic_event_seen()
	var dir_x := _stampede_first_dir if (_stampede_count % 2 == 1) else -_stampede_first_dir
	_stampede_active_dir = dir_x
	_stampede_warn_timer = 1.35
	_stampede_waves_left = 3
	_stampede_wave_cd = 0.0
	_stampede_rumble_timer = 0.0
	_stampede_bleat_cd = 0.55
	_hud.show_stampede_warning(dir_x, 1.45)
	_sfx.play_sheep()
	_shake_intensity = maxf(_shake_intensity, 7.5)

func _tick_stampede_avalanche(delta: float) -> void:
	# Stage 1: 1.35s Screen-Edge Warning + Building Hoofbeat Rumble!
	if _stampede_warn_timer > 0.0:
		_stampede_warn_timer = maxf(0.0, _stampede_warn_timer - delta)
		var pulse := 4.0 + 2.2 * absf(sin(Time.get_ticks_msec() * 0.022))
		_shake_intensity = maxf(_shake_intensity, pulse)
		_stampede_bleat_cd -= delta
		if _stampede_bleat_cd <= 0.0:
			_stampede_bleat_cd = 0.65
			_sfx.play_sheep()
		if _stampede_warn_timer <= 0.0:
			# Launch Wave 1 IMMEDIATELY at the mower's LIVE viewport edge!
			_stampede_rumble_timer = 5.4
			_spawn_stampede_wave(1)
			_stampede_waves_left = 2
			_stampede_wave_cd = 1.05
		return

	# Stage 2: Rolling 3-Wave Full-Screen-Height Avalanche (36 Sheep total, ALWAYS anchored to live camera!)
	if _stampede_waves_left > 0:
		_stampede_wave_cd -= delta
		if _stampede_wave_cd <= 0.0:
			var wave_idx := 4 - _stampede_waves_left # 2, then 3
			_spawn_stampede_wave(wave_idx)
			_stampede_waves_left -= 1
			_stampede_wave_cd = 1.05

	if _stampede_rumble_timer > 0.0:
		_stampede_rumble_timer = maxf(0.0, _stampede_rumble_timer - delta)
		var thump := 5.2 + 2.8 * absf(sin(Time.get_ticks_msec() * 0.026))
		_shake_intensity = maxf(_shake_intensity, thump)
		_stampede_bleat_cd -= delta
		if _stampede_bleat_cd <= 0.0:
			_stampede_bleat_cd = 0.85
			_sfx.play_sheep()

func _spawn_stampede_wave(wave_idx: int) -> void:
	var dir_x := _stampede_active_dir
	var cam_c := _camera.position
	# Spawn RIGHT at the incoming viewport edge so sheep surge onscreen immediately!
	var edge_x := cam_c.x - dir_x * 340.0
	var count := 12 if wave_idx == 1 else (14 if wave_idx == 2 else 10)
	var span_y := 920.0 # Covers the ENTIRE portrait viewport height around the mower!
	var base_y := _mower.global_position.y
	var gold_slot := count / 2

	for i in range(count):
		var is_gold := (wave_idx == 2 and i == gold_slot)
		var frac := (float(i) / float(maxi(count - 1, 1))) - 0.5
		var sy := base_y + (randf_range(-58.0, 58.0) if is_gold else (frac * span_y + randf_range(-24.0, 24.0)))
		var sx := edge_x - dir_x * (0.0 if is_gold else randf_range(0.0, 125.0))
		var sheep := LawnAnimal.new()
		sheep.setup_stampede_sheep(Vector2(sx, sy), Vector2(dir_x, 0.0), _mower, is_gold)
		sheep.interfered_with_mower.connect(_on_animal_interfered)
		sheep.stampede_graze_step.connect(_on_stampede_graze_step)
		if is_gold:
			sheep.golden_sheep_sheared.connect(_on_golden_sheep_sheared)
		_world_objects.add_child(sheep)
		_animals.append(sheep)

func _on_stampede_graze_step(pos: Vector2, rad: float) -> void:
	if state != GameState.PLAYING:
		return
	if _lawn != null:
		_lawn.destroy_grass_circle(pos, rad)
	# Stampede hooves trample flowers in their path!
	for i in range(_flowers.size() - 1, -1, -1):
		var fl: SpecialFlower = _flowers[i]
		if not is_instance_valid(fl):
			_flowers.remove_at(i)
			continue
		var fd := rad + 18.0
		if fl.global_position.distance_squared_to(pos) <= fd * fd:
			_mower.spawn_burst(fl.global_position, 8, fl.get_primary_color(), 140.0)
			fl.queue_free()
			_flowers.remove_at(i)

func _on_golden_sheep_sheared(_animal: LawnAnimal, pos: Vector2) -> void:
	if state != GameState.PLAYING:
		return
	score += 1200
	_round_bonus_coins += 60
	_run_exp += 42.0 * _run_exp_mult
	var b_dur := maxf(6.0, BOOST_DURATION + _run_boost_dur_bonus)
	_mower.activate_boost(b_dur, maxf(12.0, b_dur + 4.0))
	_sfx.play_star(2)
	_shake_intensity = maxf(_shake_intensity, 12.0)
	_mower.spawn_burst(pos, 26, Color(1.0, 0.90, 0.22), 260.0)
	_spawn_floating_text("剪到金羊毛! +1200分 +60金!", pos + Vector2(0, -48), Color(1.0, 0.92, 0.22), 28, 1.45)
	_hud.show_toast("剪到黄金绵羊！+1200分 +60金 +6秒彩虹冲刺！", true)

func _trigger_giant_boss_dog() -> void:
	_progress.record_epic_event_seen()
	_hud.show_toast("警告！巨型暴走犬来袭（15秒）！小心践踏与狂暴摆尾！", false)
	_sfx.play_dog()
	_shake_intensity = maxf(_shake_intensity, 11.0)
	var ang := _mower.facing_angle + randf_range(-0.65, 0.65)
	var spawn_pos := _mower.global_position + Vector2(cos(ang), sin(ang)) * 410.0
	var boss := LawnAnimal.new()
	boss.setup_giant_boss(spawn_pos, _mower, 15.0)
	boss.interfered_with_mower.connect(_on_animal_interfered)
	boss.boss_rampage_step.connect(_on_boss_rampage_step)
	boss.boss_tail_windup.connect(_on_boss_tail_windup)
	boss.boss_ambush_leap.connect(func(lpos: Vector2) -> void:
		if state == GameState.PLAYING:
			_sfx.play_dog()
			_shake_intensity = maxf(_shake_intensity, 9.0)
			_mower.spawn_burst(lpos, 18, Color(1.0, 0.36, 0.18), 210.0)
			_spawn_floating_text("巨犬飞扑截击!", lpos + Vector2(0, -64), Color(1.0, 0.34, 0.16), 26, 1.0)
	)
	boss.boss_tail_swipe.connect(func(origin: Vector2, dir: Vector2, rad: float, half_angle: float) -> void:
		_on_boss_tail_swipe(origin, dir, rad, half_angle, boss)
	)
	boss.boss_departed.connect(func(a: LawnAnimal, survived_unhit: bool) -> void:
		var bpos := a.global_position if is_instance_valid(a) else _mower.global_position
		_animals.erase(a)
		if state == GameState.PLAYING:
			_spawn_boss_departure_loot(bpos, survived_unhit)
	)
	_world_objects.add_child(boss)
	_animals.append(boss)

func _spawn_boss_departure_loot(boss_pos: Vector2, survived_unhit: bool) -> void:
	# Keep loot explosion visibly inside the player's screen so skills & coins are easy to scoop up!
	var drop_origin := boss_pos
	var to_boss := boss_pos - _mower.global_position
	if to_boss.length() > 240.0:
		drop_origin = _mower.global_position + to_boss.normalized() * 195.0

	var skill_count := 3 if survived_unhit else 2
	var coin_count := 12 if survived_unhit else 8
	var coin_val := 8 if survived_unhit else 6
	var direct_coins := 60 if survived_unhit else 30

	# Build distinct random skill reward pool (guarantee >= 1 Epic/Legendary skill!)
	var high_tier: Array[String] = []
	var normal_pool: Array[String] = []
	for key in SKILL_CATALOG.keys():
		var cid := String(key)
		var def: Dictionary = SKILL_CATALOG[cid]
		var is_timed := bool(def.get("is_timed", false))
		if not is_timed:
			var cur_lv := int(_run_picks.get(cid, 0))
			if cur_lv >= int(def.get("max_lv", 10)):
				continue
		var rar := String(def.get("rarity", "common"))
		if rar == "epic" or rar == "legendary":
			high_tier.append(cid)
		else:
			normal_pool.append(cid)
	high_tier.shuffle()
	normal_pool.shuffle()

	var picked_skills: Array[String] = []
	if not high_tier.is_empty():
		picked_skills.append(high_tier.pop_front())
	var combined: Array[String] = []
	combined.append_array(normal_pool)
	combined.append_array(high_tier)
	combined.shuffle()
	while picked_skills.size() < skill_count and not combined.is_empty():
		var nxt := String(combined.pop_front())
		if not (nxt in picked_skills):
			picked_skills.append(nxt)

	# Burst glowing Skill Loot Orbs radially outward!
	var base_ang := randf() * TAU
	var cute_f := _hud.get_cute_font()
	for i in range(picked_skills.size()):
		var cid := picked_skills[i]
		var def: Dictionary = SKILL_CATALOG[cid]
		var ang := base_ang + float(i) * (TAU / float(maxi(picked_skills.size(), 1))) + randf_range(-0.22, 0.22)
		var launch_v := Vector2(cos(ang), sin(ang)) * randf_range(175.0, 235.0)
		var bp := BoostPickup.new()
		bp.setup_skill_drop(
			drop_origin,
			cid,
			String(def.get("title", "随机技能")),
			def.get("accent", Color(1.0, 0.78, 0.16)),
			_hud.get_skill_icon(String(def.get("icon", cid))),
			cute_f,
			launch_v,
			22.0,
			String(def.get("rarity", "common")),
			true
		)
		bp.collected.connect(_on_boost_pickup_collected)
		bp.expired.connect(func(p: BoostPickup) -> void: _boost_pickups.erase(p))
		_world_objects.add_child(bp)
		_boost_pickups.append(bp)

	# Burst physical golden coins onto the lawn + direct bonus coins & score!
	_scatter_dropped_coins(drop_origin, coin_count, coin_val, 14.0)
	_round_bonus_coins += direct_coins
	_shake_intensity = maxf(_shake_intensity, 9.0)
	_mower.spawn_burst(drop_origin, 30, Color(1.0, 0.90, 0.22), 260.0)
	_sfx.play_star(2)

	if survived_unhit:
		score += 1500
		_run_exp += 45.0 * _run_exp_mult
		_spawn_floating_text("完美躲过巨犬! 爆出%d技能+%d金!" % [picked_skills.size(), direct_coins], drop_origin + Vector2(0, -56), Color(1.0, 0.92, 0.24), 27, 1.55)
		_hud.show_toast("完美躲过巨型暴走犬！爆出 %d 个随机技能 + 满地金币！" % picked_skills.size(), true)
	else:
		score += 400
		_run_exp += 25.0 * _run_exp_mult
		_spawn_floating_text("巨犬退散! 掉落%d技能+%d金!" % [picked_skills.size(), direct_coins], drop_origin + Vector2(0, -52), Color(1.0, 0.94, 0.36), 25, 1.4)
		_hud.show_toast("巨犬撤退！掉落 %d 个随机技能 + 奖励金币，快去捡！" % picked_skills.size(), true)

func _on_boss_rampage_step(pos: Vector2, rad: float) -> void:
	if state != GameState.PLAYING:
		return
	if _lawn != null:
		_lawn.destroy_grass_circle(pos, rad)
	# Heavy footstep rumble when Giant Boss Dog is breathing down your neck!
	if is_instance_valid(_mower) and pos.distance_squared_to(_mower.global_position) < 310.0 * 310.0:
		_shake_intensity = maxf(_shake_intensity, 3.0)
	# Smash trees & rocks (preserve lakes!)
	for i in range(_obstacles.size() - 1, -1, -1):
		var obs: LawnObstacle = _obstacles[i]
		if not is_instance_valid(obs) or obs.is_shattered or obs.kind == LawnObstacle.Kind.POND:
			continue
		var d := rad + obs.radius
		if obs.global_position.distance_squared_to(pos) <= d * d:
			var opos := obs.global_position
			var orad := obs.radius
			var is_tree := (obs.kind == LawnObstacle.Kind.TREE)
			obs.shatter()
			_obstacles.remove_at(i)
			if _lawn != null:
				_lawn.clear_obstacle_cells(opos, orad + 4.0)
			var col := Color(0.42, 0.72, 0.22) if is_tree else Color(0.68, 0.66, 0.62)
			_mower.spawn_burst(opos, 14, col, 185.0)
			_shake_intensity = maxf(_shake_intensity, 4.5)
	# Wipe out special flowers & boost pickups in the Boss Dog's path!
	var destroyed_any := false
	for i in range(_flowers.size() - 1, -1, -1):
		var fl: SpecialFlower = _flowers[i]
		if not is_instance_valid(fl):
			_flowers.remove_at(i)
			continue
		var fd := rad + 22.0
		if fl.global_position.distance_squared_to(pos) <= fd * fd:
			_mower.spawn_burst(fl.global_position, 10, Color(0.95, 0.42, 0.30), 150.0)
			fl.queue_free()
			_flowers.remove_at(i)
			destroyed_any = true
	for i in range(_boost_pickups.size() - 1, -1, -1):
		var bp: BoostPickup = _boost_pickups[i]
		if not is_instance_valid(bp):
			_boost_pickups.remove_at(i)
			continue
		var bd := rad + 24.0
		if bp.global_position.distance_squared_to(pos) <= bd * bd:
			_mower.spawn_burst(bp.global_position, 12, Color(1.0, 0.38, 0.24), 170.0)
			bp.queue_free()
			_boost_pickups.remove_at(i)
			destroyed_any = true
	if destroyed_any and _boss_destroy_toast_cd <= 0.0:
		_boss_destroy_toast_cd = 1.6
		_spawn_floating_text("道具被巨犬毁掉了!", pos + Vector2(0, -52), Color(1.0, 0.44, 0.30), 22, 1.0)

func _on_boss_tail_windup(pos: Vector2, _dir: Vector2) -> void:
	if state != GameState.PLAYING:
		return
	_sfx.play_dog()
	_shake_intensity = maxf(_shake_intensity, 5.0)
	_spawn_floating_text("狂暴摆尾蓄力!", pos + Vector2(0, -76), Color(1.0, 0.32, 0.16), 26, 0.95)

func _on_boss_tail_swipe(origin: Vector2, dir: Vector2, rad: float, half_angle: float, boss: LawnAnimal) -> void:
	if state != GameState.PLAYING:
		return
	var fwd := dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	var cos_lim := cos(half_angle)
	if _lawn != null:
		_lawn.destroy_grass_sector(origin, fwd, rad, half_angle)
	_sfx.play_rock()
	_shake_intensity = maxf(_shake_intensity, 14.0)

	# Shatter all rocks & trees inside the fan sector!
	for i in range(_obstacles.size() - 1, -1, -1):
		var obs: LawnObstacle = _obstacles[i]
		if not is_instance_valid(obs) or obs.is_shattered or obs.kind == LawnObstacle.Kind.POND:
			continue
		var rel := obs.global_position - origin
		var dist := rel.length()
		if dist <= rad + obs.radius and (dist < 30.0 or rel.normalized().dot(fwd) >= cos_lim):
			var opos := obs.global_position
			var orad := obs.radius
			var is_tree := (obs.kind == LawnObstacle.Kind.TREE)
			obs.shatter()
			_obstacles.remove_at(i)
			if _lawn != null:
				_lawn.clear_obstacle_cells(opos, orad + 4.0)
			_mower.spawn_burst(opos, 16, Color(0.42, 0.72, 0.22) if is_tree else Color(0.68, 0.66, 0.62), 210.0)

	# Blow away all flowers & boost pickups inside the fan sector!
	for i in range(_flowers.size() - 1, -1, -1):
		var fl: SpecialFlower = _flowers[i]
		if not is_instance_valid(fl):
			_flowers.remove_at(i)
			continue
		var rel := fl.global_position - origin
		var dist := rel.length()
		if dist <= rad + 22.0 and (dist < 30.0 or rel.normalized().dot(fwd) >= cos_lim):
			_mower.spawn_burst(fl.global_position, 10, Color(1.0, 0.42, 0.24), 170.0)
			fl.queue_free()
			_flowers.remove_at(i)
	for i in range(_boost_pickups.size() - 1, -1, -1):
		var bp: BoostPickup = _boost_pickups[i]
		if not is_instance_valid(bp):
			_boost_pickups.remove_at(i)
			continue
		var rel := bp.global_position - origin
		var dist := rel.length()
		if dist <= rad + 24.0 and (dist < 30.0 or rel.normalized().dot(fwd) >= cos_lim):
			_mower.spawn_burst(bp.global_position, 12, Color(1.0, 0.36, 0.20), 190.0)
			bp.queue_free()
			_boost_pickups.remove_at(i)

	# Check if mower is caught inside the devastating tail-whip fan!
	var m_rel := _mower.global_position - origin
	var m_dist := m_rel.length()
	if m_dist <= rad + 22.0 and (m_dist < 36.0 or m_rel.normalized().dot(fwd) >= cos_lim):
		var push_d := m_rel.normalized() if m_dist > 1.0 else fwd
		_apply_boss_slam_to_mower(push_d, true, boss)

func _scatter_dropped_coins(origin: Vector2, count: int, value_each: int, life_dur: float = 8.5) -> void:
	for i in range(count):
		var a := float(i) * (TAU / float(maxi(count, 1))) + randf_range(-0.28, 0.28)
		var spd := randf_range(155.0, 265.0)
		_dropped_coins.append({
			"pos": origin + Vector2(cos(a), sin(a)) * 18.0,
			"vel": Vector2(cos(a), sin(a)) * spd,
			"val": value_each,
			"life": life_dur,
			"grace": 0.45,
		})
	if _dropped_coins_layer != null:
		_dropped_coins_layer.set_coins(_dropped_coins)

func _tick_dropped_coins(delta: float) -> void:
	if _dropped_coins.is_empty():
		return
	var mpos := _mower.global_position
	var pull_r := 118.0 + _run_magnet_radius * 0.45
	for i in range(_dropped_coins.size() - 1, -1, -1):
		var c: Dictionary = _dropped_coins[i]
		c["life"] = float(c["life"]) - delta
		c["grace"] = maxf(0.0, float(c["grace"]) - delta)
		if float(c["life"]) <= 0.0:
			_dropped_coins.remove_at(i)
			continue
		var pos: Vector2 = c["pos"]
		var vel: Vector2 = c["vel"]
		pos += vel * delta
		vel = vel.lerp(Vector2.ZERO, minf(delta * 5.2, 1.0))
		if float(c["grace"]) <= 0.0:
			var to_m := mpos - pos
			var d := to_m.length()
			if d < 36.0:
				var v := int(c["val"])
				_round_bonus_coins += v
				_sfx.play_star(0)
				_spawn_floating_text("+%d金" % v, pos + Vector2(0, -18), Color(1.0, 0.90, 0.24), 19, 0.65)
				_dropped_coins.remove_at(i)
				continue
			elif d < pull_r and d > 0.1:
				pos += to_m.normalized() * (340.0 * delta)
		c["pos"] = pos
		c["vel"] = vel
		_dropped_coins[i] = c
	if _dropped_coins_layer != null:
		_dropped_coins_layer.set_coins(_dropped_coins)

func _on_pig_spawned_mud(pos: Vector2) -> void:
	if state != GameState.PLAYING:
		return
	if _mud_puddles.size() >= 14:
		var old: MudPuddle = _mud_puddles.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var puddle := MudPuddle.new()
	puddle.setup(pos, randf_range(26.0, 34.0))
	_world_objects.add_child(puddle)
	_mud_puddles.append(puddle)

func _spawn_floating_text(msg: String, pos: Vector2, col: Color, sz: int = 20, dur: float = 0.95) -> void:
	# Prune freed entries and cap concurrent FloatingText Labels to protect iOS WebGL Font Atlas & draw calls!
	for i in range(_floating_texts.size() - 1, -1, -1):
		if not is_instance_valid(_floating_texts[i]):
			_floating_texts.remove_at(i)
	var max_ft := 7 if OS.has_feature("web") else 12
	while _floating_texts.size() >= max_ft:
		var old_ft: FloatingText = _floating_texts.pop_front()
		if is_instance_valid(old_ft):
			old_ft.queue_free()
	# Quantize font_size into 3 canonical buckets (20 / 24 / 26) to avoid fragmented Font Atlas VRAM pages on iOS!
	var bucket_sz := 20 if sz <= 21 else (24 if sz <= 24 else 26)
	var ft := FloatingText.new()
	ft.setup(msg, pos, col, bucket_sz, dur)
	_world_objects.add_child(ft)
	_floating_texts.append(ft)

func _update_hud_frame(refresh_skill_rack: bool = true) -> void:
	var exp_ratio := clampf(_run_exp / maxf(_run_exp_next, 1.0), 0.0, 1.0)
	var skill_t := _mower.whirlwind_timer
	var skill_max := maxf(_mower.whirlwind_dur, 1.0)
	var skill_lbl := "旋风"
	if skill_t <= 0.0 and _mower.smash_periodic and _mower.smash_timer > 0.0:
		skill_t = _mower.smash_timer
		skill_max = maxf(_mower.smash_dur, 1.0)
		skill_lbl = "霸体"
	_hud.update_hud(
		time_left,
		exp_ratio,
		score,
		fever_timer,
		maxf(FEVER_DURATION, _run_golden_fever_max),
		_mower.boost_timer,
		maxf(BOOST_DURATION + _run_boost_dur_bonus, _mower.boost_timer),
		_mower.get_status_label(),
		_mower.shield_timer,
		maxf(_mower.shield_dur, 1.0),
		skill_t,
		skill_max,
		skill_lbl,
		"Lv.%d" % _run_level
	)
	if refresh_skill_rack:
		_hud.update_active_skills(_build_active_skill_rack_items())

func _compute_build_summary() -> Dictionary:
	var skills: Array[Dictionary] = []
	for cid in _run_perm_order:
		var lv := int(_run_picks.get(cid, 0))
		if lv <= 0 or not SKILL_CATALOG.has(cid):
			continue
		var def: Dictionary = SKILL_CATALOG[cid]
		skills.append({
			"id": cid,
			"icon": def["icon"],
			"accent": def["accent"],
			"level": lv,
		})
	skills.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["level"]) > int(b["level"])
	)
	if skills.size() > 6:
		skills.resize(6)

	var arch := "全能割草王"
	var top_id := String(skills[0]["id"]) if not skills.is_empty() else ""
	if flowers_harvested >= 18 or int(_run_picks.get("flower_rate", 0)) >= 3 or int(_run_picks.get("magnet", 0)) >= 3:
		arch = "花海收割王"
	elif top_id == "orbit":
		arch = "飞刃风暴流"
	elif top_id == "blade":
		arch = "巨刃碾压流"
	elif top_id == "speed" or top_id == "rainbow_rate":
		arch = "极速狂飙流"
	elif top_id == "coin":
		arch = "财神暴富流"
	elif top_id == "armor":
		arch = "重装战神流"
	elif top_id == "exp":
		arch = "光速进化流"
	elif skills.is_empty():
		arch = "草坪热身手"

	return {
		"title": "【%s · Lv.%d】" % [arch, _run_level],
		"skills": skills,
	}

func _end_game() -> void:
	state = GameState.GAME_OVER
	_mower.control_enabled = false
	_hud.hide_roguelite_choices()
	_sfx.stop_engine()
	_sfx.set_bgm_ducked(true)
	_sfx.play_finish()

	var is_new_record := score > _progress.best_score
	if is_new_record:
		_progress.best_score = score
	if OS.has_feature("web") and score > 0:
		JavaScriptBridge.eval("window.__TapLeaderboardBridge && window.__TapLeaderboardBridge.submitScore(%d)" % score)

	# Calibrated anti-inflation coin curve: ~220-1,450 coins per run (never broken 7,000 spikes!)
	var capped_bonus := mini(_round_bonus_coins, 260)
	var score_coins := int(round(pow(maxf(float(score), 1.0), 0.56) * 0.62))
	var base_coins := maxi(65, 65 + score_coins + _run_level * 6 + capped_bonus)
	var map_mult := _progress.get_map_coin_mult(selected_map)
	var coin_mult := float(_active_stats.get("coin_mult", 1.0)) * _run_coin_mult * map_mult
	var raw_coins := int(round(float(base_coins) * coin_mult))
	if raw_coins > 1400:
		raw_coins = 1400 + int(round(float(raw_coins - 1400) * 0.28))
	_last_round_coins = maxi(65, raw_coins)
	_double_coins_claimed = false
	_progress.trial_mower = ""
	_progress.add_coins(_last_round_coins)

	var summary := _compute_build_summary()
	_hud.show_gameover(
		score,
		clampf(float(_run_level) / 8.0, 0.15, 1.0),
		_lawn.get_mowed_sq_meters(),
		special_cells_cut,
		flowers_harvested,
		_progress.best_score,
		is_new_record,
		_last_round_coins,
		0,
		_progress.coins,
		_progress.has_any_affordable_upgrade(),
		true,
		_run_level,
		false,
		0.0,
		true,
		String(summary["title"]),
		summary["skills"]
	)
	_hud.set_double_coins_unlock_hint(_progress.get_next_unlock_hint(_last_round_coins))


# ==============================================================================
# LIGHTWEIGHT RECOVERABLE DROPPED COINS LAYER (1 single draw call for all coins!)
# ==============================================================================
class DroppedCoinsLayer extends Node2D:
	var _coins: Array[Dictionary] = []
	var _tex: Texture2D = null

	func _ready() -> void:
		_tex = load("res://assets/sprites/icon_coin.png")

	func set_coins(arr: Array[Dictionary]) -> void:
		_coins = arr
		queue_redraw()

	func _draw() -> void:
		if _coins.is_empty():
			return
		var t := Time.get_ticks_msec() * 0.001
		for i in range(_coins.size()):
			var c: Dictionary = _coins[i]
			var p: Vector2 = c["pos"]
			var life := float(c["life"])
			var a := 1.0
			if life < 1.8:
				a = 0.45 + 0.55 * sin(t * 22.0 + float(i))
			var bob := sin(t * 9.0 + float(i) * 1.3) * 3.0
			draw_circle(p + Vector2(0.0, 9.0), 11.0, Color(0.05, 0.14, 0.04, 0.28 * a), true, -1.0, true)
			if _tex != null:
				draw_texture_rect(_tex, Rect2(p.x - 13.0, p.y - 13.0 + bob, 26.0, 26.0), false, Color(1.0, 1.0, 1.0, a))
			else:
				draw_circle(p + Vector2(0.0, bob), 11.0, Color(1.0, 0.84, 0.16, a), true, -1.0, true)
