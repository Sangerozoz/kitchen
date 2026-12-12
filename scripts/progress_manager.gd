extends RefCounted
class_name ProgressManager

const SAVE_PATH := "user://lawn_progress.cfg"
const LEGACY_SAVE_PATH := "user://lawn_save.cfg"

const MAX_MOWER_LEVEL := 30
const MAX_LEVEL := 5
const AD_FREE_COINS := 300

const WORLD_THEME_NAMES := [
	"阳光大草原",
	"城市大公园",
	"海岛大沙滩",
	"雪山大冰原",
	"星际糖果岛",
]

const WORLD_UNLOCK_SCORES := [0, 3000, 10000, 25000, 60000]
const WORLD_COIN_MULTS := [1.0, 1.15, 1.30, 1.50, 1.80]

const MOWER_ORDER := ["classic", "volt", "crusher", "cyclone", "rainbow", "frost"]

const MOWER_DEFS := {
	"classic": {
		"name": "经典小红车",
		"rarity": "普通",
		"rarity_color": Color(0.90, 0.94, 0.96),
		"rarity_outline": Color(0.24, 0.30, 0.36),
		"unlock_stage": 0,
		"unlock_score": 0,
		"price": 0,
		"upgrade_mult": 1.0,
		"color": Color(0.92, 0.22, 0.18),
		"trim": Color(1.0, 0.84, 0.24),
		"bonus_desc": "",
		"skill_name": "",
		"skill_type": "none",
		"cut_mult": 1.0,
		"speed_mult": 1.0,
		"coin_mult": 1.0,
	},
	"volt": {
		"name": "雷霆电锯战车",
		"rarity": "精良",
		"rarity_color": Color(0.36, 0.96, 0.48),
		"rarity_outline": Color(0.08, 0.38, 0.14),
		"unlock_stage": 5,
		"unlock_score": 3000,
		"price": 1200,
		"upgrade_mult": 1.4,
		"color": Color(0.98, 0.78, 0.10),
		"trim": Color(0.16, 0.18, 0.22),
		"bonus_desc": "移速 +10%",
		"skill_name": "闪电链",
		"skill_type": "lightning_chain",
		"cut_mult": 1.0,
		"speed_mult": 1.10,
		"coin_mult": 1.05,
	},
	"crusher": {
		"name": "熔岩暴龙号",
		"rarity": "稀有",
		"rarity_color": Color(0.38, 0.82, 1.0),
		"rarity_outline": Color(0.08, 0.28, 0.58),
		"unlock_stage": 12,
		"unlock_score": 10000,
		"price": 4500,
		"upgrade_mult": 2.0,
		"color": Color(0.94, 0.42, 0.10),
		"trim": Color(0.32, 0.36, 0.40),
		"bonus_desc": "刀盘 +12%",
		"skill_name": "烈焰震荡波",
		"skill_type": "magma_wave",
		"cut_mult": 1.12,
		"speed_mult": 1.0,
		"coin_mult": 1.12,
	},
	"cyclone": {
		"name": "青龙剑骑",
		"rarity": "史诗",
		"rarity_color": Color(0.84, 0.54, 1.0),
		"rarity_outline": Color(0.32, 0.10, 0.54),
		"unlock_stage": 22,
		"unlock_score": 25000,
		"price": 12000,
		"upgrade_mult": 2.8,
		"color": Color(0.14, 0.76, 0.44),
		"trim": Color(1.0, 0.88, 0.24),
		"bonus_desc": "金币 +25%",
		"skill_name": "扩散刀气",
		"skill_type": "blade_wave",
		"cut_mult": 1.06,
		"speed_mult": 1.06,
		"coin_mult": 1.25,
	},
	"rainbow": {
		"name": "星穹光翼飞船",
		"rarity": "传说",
		"rarity_color": Color(1.0, 0.86, 0.24),
		"rarity_outline": Color(0.50, 0.22, 0.02),
		"unlock_stage": 35,
		"unlock_score": 60000,
		"price": 30000,
		"upgrade_mult": 4.0,
		"color": Color(0.58, 0.34, 0.98),
		"trim": Color(0.28, 0.92, 1.0),
		"bonus_desc": "全属性+15% 金币+40%",
		"skill_name": "星陨齐射",
		"skill_type": "starfall",
		"cut_mult": 1.15,
		"speed_mult": 1.15,
		"coin_mult": 1.40,
	},
	"frost": {
		"name": "极寒冰龙号",
		"rarity": "神话",
		"rarity_color": Color(0.28, 0.96, 1.0),
		"rarity_outline": Color(0.04, 0.24, 0.48),
		"unlock_stage": 45,
		"unlock_score": 80000,
		"price": 48000,
		"upgrade_mult": 5.0,
		"color": Color(0.24, 0.88, 1.0),
		"trim": Color(1.0, 0.88, 0.34),
		"bonus_desc": "刀盘+22% 移速+18% 金币+55%",
		"skill_name": "极寒冰刃风暴",
		"skill_type": "frost_nova",
		"cut_mult": 1.22,
		"speed_mult": 1.18,
		"coin_mult": 1.55,
	},
}

const TRAIL_ORDER := ["default", "sakura", "flame", "cyber", "galaxy", "gold_ribbon"]
const TRAIL_DEFS := {
	"default": {"name": "经典草屑", "unlock_type": "free", "cost": 0, "col1": Color(0.32, 0.80, 0.28), "col2": Color(0.68, 0.94, 0.36)},
	"sakura": {"name": "樱花粉瓣", "unlock_type": "coins", "cost": 3000, "col1": Color(1.0, 0.56, 0.78), "col2": Color(1.0, 0.84, 0.92)},
	"flame": {"name": "烈焰炙轨", "unlock_type": "coins", "cost": 8000, "col1": Color(1.0, 0.36, 0.08), "col2": Color(1.0, 0.84, 0.16)},
	"cyber": {"name": "赛博电光", "unlock_type": "ad", "cost": 3, "col1": Color(0.18, 0.88, 1.0), "col2": Color(0.58, 0.42, 1.0)},
	"galaxy": {"name": "星空银河", "unlock_type": "coins", "cost": 18000, "col1": Color(0.52, 0.28, 0.98), "col2": Color(0.30, 0.92, 1.0)},
	"gold_ribbon": {"name": "至尊鎏金", "unlock_type": "ad", "cost": 5, "col1": Color(1.0, 0.82, 0.14), "col2": Color(1.0, 0.96, 0.64)},
}

const BLADE_ORDER := ["default", "jade", "magma", "plasma", "celestial"]
const BLADE_DEFS := {
	"default": {"name": "精钢银刃", "unlock_type": "free", "cost": 0, "col1": Color(0.88, 0.95, 0.98), "col2": Color(1.0, 1.0, 1.0)},
	"jade": {"name": "翠玉青锋", "unlock_type": "coins", "cost": 4000, "col1": Color(0.22, 0.96, 0.56), "col2": Color(0.76, 1.0, 0.82)},
	"magma": {"name": "熔岩火轮", "unlock_type": "ad", "cost": 2, "col1": Color(1.0, 0.42, 0.10), "col2": Color(1.0, 0.86, 0.24)},
	"plasma": {"name": "紫电激光", "unlock_type": "coins", "cost": 12000, "col1": Color(0.70, 0.32, 1.0), "col2": Color(0.36, 0.92, 1.0)},
	"celestial": {"name": "七彩圣刃", "unlock_type": "ad", "cost": 5, "col1": Color(1.0, 0.82, 0.22), "col2": Color(1.0, 0.44, 0.82)},
}

const SIGNIN_REWARDS := [
	{"day": 1, "title": "500金币", "short": "500金", "type": "coins", "amount": 500, "icon": "coin"},
	{"day": 2, "title": "800金币", "short": "800金", "type": "coins", "amount": 800, "icon": "coin"},
	{"day": 3, "title": "樱花粉瓣拖尾", "short": "樱花拖尾", "type": "skin", "cat": "trail", "skin_id": "sakura", "fallback_coins": 1500, "icon": "sakura"},
	{"day": 4, "title": "1200金币", "short": "1200金", "type": "coins", "amount": 1200, "icon": "coin"},
	{"day": 5, "title": "幸运抽奖×1", "short": "幸运抽奖", "type": "lucky_draw", "icon": "lucky"},
	{"day": 6, "title": "1800金币", "short": "1800金", "type": "coins", "amount": 1800, "icon": "coin"},
	{"day": 7, "title": "星穹圣光+3000金", "short": "限定大件", "type": "grand_prize", "cat": "blade", "skin_id": "celestial", "coins": 3000, "fallback_coins": 5000, "icon": "celestial"},
]

var coins: int = 0
var best_score: int = 0
var total_runs: int = 0
var epic_events_seen: int = 0
var signin_claimed_days: int = 0
var signin_last_date: String = ""
var signin_cycle_count: int = 0
var max_unlocked_level: int = 1
var equipped_mower: String = "classic"
var trial_mower: String = ""
var equipped_trail: String = "default"
var equipped_blade: String = "default"
var unlocked_trails: Dictionary = {"default": true}
var unlocked_blades: Dictionary = {"default": true}
var skin_ad_progress: Dictionary = {}

var unlocked_mowers: Dictionary = {
	"classic": true,
	"volt": false,
	"crusher": false,
	"cyclone": false,
	"rainbow": false,
	"frost": false,
}

var mower_levels: Dictionary = {
	"classic": 1,
	"volt": 1,
	"crusher": 1,
	"cyclone": 1,
	"rainbow": 1,
	"frost": 1,
}

func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		coins = maxi(0, int(cfg.get_value("wallet", "coins", 0)))
		best_score = maxi(0, int(cfg.get_value("records", "best_score", 0)))
		total_runs = maxi(0, int(cfg.get_value("records", "total_runs", 0)))
		epic_events_seen = maxi(0, int(cfg.get_value("records", "epic_events_seen", 0)))
		signin_claimed_days = clampi(int(cfg.get_value("signin", "claimed_days", 0)), 0, 7)
		signin_last_date = String(cfg.get_value("signin", "last_date", ""))
		signin_cycle_count = maxi(0, int(cfg.get_value("signin", "cycle_count", 0)))
		max_unlocked_level = clampi(int(cfg.get_value("progress", "max_unlocked_level", 1)), 1, MAX_LEVEL)
		equipped_mower = String(cfg.get_value("garage", "equipped_mower", "classic"))
		if not MOWER_DEFS.has(equipped_mower):
			equipped_mower = "classic"
		for m_raw in MOWER_ORDER:
			var m: String = String(m_raw)
			unlocked_mowers[m] = true if m == "classic" else bool(cfg.get_value("mowers_unlocked", m, false))
			# Migrate legacy skill_levels if mower_levels not yet saved
			var fallback_lv := int(cfg.get_value("mower_skills", m, 1))
			mower_levels[m] = clampi(int(cfg.get_value("mower_levels", m, fallback_lv)), 1, MAX_MOWER_LEVEL)
		if not bool(unlocked_mowers.get(equipped_mower, false)):
			equipped_mower = "classic"
		equipped_trail = String(cfg.get_value("skins", "equipped_trail", "default"))
		if not TRAIL_DEFS.has(equipped_trail):
			equipped_trail = "default"
		equipped_blade = String(cfg.get_value("skins", "equipped_blade", "default"))
		if not BLADE_DEFS.has(equipped_blade):
			equipped_blade = "default"
		for t_id in TRAIL_ORDER:
			unlocked_trails[t_id] = true if t_id == "default" else bool(cfg.get_value("skins_trail", t_id, false))
			skin_ad_progress["trail:" + t_id] = int(cfg.get_value("skins_ad", "trail:" + t_id, 0))
		for b_id in BLADE_ORDER:
			unlocked_blades[b_id] = true if b_id == "default" else bool(cfg.get_value("skins_blade", b_id, false))
			skin_ad_progress["blade:" + b_id] = int(cfg.get_value("skins_ad", "blade:" + b_id, 0))
		if not bool(unlocked_trails.get(equipped_trail, false)):
			equipped_trail = "default"
		if not bool(unlocked_blades.get(equipped_blade, false)):
			equipped_blade = "default"
	else:
		var legacy := ConfigFile.new()
		if legacy.load(LEGACY_SAVE_PATH) == OK:
			best_score = maxi(0, int(legacy.get_value("records", "best_score", 0)))
		save_data()

func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("wallet", "coins", coins)
	cfg.set_value("records", "best_score", best_score)
	cfg.set_value("records", "total_runs", total_runs)
	cfg.set_value("records", "epic_events_seen", epic_events_seen)
	cfg.set_value("signin", "claimed_days", signin_claimed_days)
	cfg.set_value("signin", "last_date", signin_last_date)
	cfg.set_value("signin", "cycle_count", signin_cycle_count)
	cfg.set_value("progress", "max_unlocked_level", max_unlocked_level)
	cfg.set_value("garage", "equipped_mower", equipped_mower)
	for m_raw in MOWER_ORDER:
		var m: String = String(m_raw)
		cfg.set_value("mowers_unlocked", m, bool(unlocked_mowers.get(m, m == "classic")))
		cfg.set_value("mower_levels", m, int(mower_levels.get(m, 1)))
	cfg.set_value("skins", "equipped_trail", equipped_trail)
	cfg.set_value("skins", "equipped_blade", equipped_blade)
	for t_id in TRAIL_ORDER:
		cfg.set_value("skins_trail", t_id, bool(unlocked_trails.get(t_id, t_id == "default")))
		cfg.set_value("skins_ad", "trail:" + t_id, int(skin_ad_progress.get("trail:" + t_id, 0)))
	for b_id in BLADE_ORDER:
		cfg.set_value("skins_blade", b_id, bool(unlocked_blades.get(b_id, b_id == "default")))
		cfg.set_value("skins_ad", "blade:" + b_id, int(skin_ad_progress.get("blade:" + b_id, 0)))
	cfg.save(SAVE_PATH)

## Dynamic high-value Garage Rewarded Video coin reward (~1.5-2 runs worth so ads always feel awesome!)
func get_ad_free_coins() -> int:
	var unlocked_cnt := 0
	for m in MOWER_ORDER:
		if is_mower_unlocked(m):
			unlocked_cnt += 1
	if best_score >= 60000 or unlocked_cnt >= 4:
		return 2800
	if best_score >= 25000 or unlocked_cnt >= 3:
		return 1800
	if best_score >= 10000 or unlocked_cnt >= 2:
		return 1000
	return 500

func is_skin_unlocked(category: String, skin_id: String) -> bool:
	if skin_id == "default":
		return true
	return bool(unlocked_trails.get(skin_id, false)) if category == "trail" else bool(unlocked_blades.get(skin_id, false))

func get_skin_ad_progress(category: String, skin_id: String) -> int:
	return int(skin_ad_progress.get(category + ":" + skin_id, 0))

func buy_skin(category: String, skin_id: String) -> bool:
	if is_skin_unlocked(category, skin_id):
		return false
	var defs: Dictionary = TRAIL_DEFS if category == "trail" else BLADE_DEFS
	if not defs.has(skin_id):
		return false
	var d: Dictionary = defs[skin_id]
	if String(d.get("unlock_type", "")) != "coins":
		return false
	var cost := int(d.get("cost", 0))
	if coins < cost:
		return false
	coins -= cost
	if category == "trail":
		unlocked_trails[skin_id] = true
		equipped_trail = skin_id
	else:
		unlocked_blades[skin_id] = true
		equipped_blade = skin_id
	save_data()
	return true

func record_skin_ad_watch(category: String, skin_id: String) -> bool:
	var defs: Dictionary = TRAIL_DEFS if category == "trail" else BLADE_DEFS
	if not defs.has(skin_id):
		return false
	var req := int(defs[skin_id].get("cost", 1))
	var key := category + ":" + skin_id
	var cur := int(skin_ad_progress.get(key, 0)) + 1
	skin_ad_progress[key] = cur
	var unlocked_now := cur >= req
	if unlocked_now:
		if category == "trail":
			unlocked_trails[skin_id] = true
			equipped_trail = skin_id
		else:
			unlocked_blades[skin_id] = true
			equipped_blade = skin_id
	save_data()
	return unlocked_now

func equip_skin(category: String, skin_id: String) -> bool:
	if not is_skin_unlocked(category, skin_id):
		return false
	if category == "trail":
		equipped_trail = skin_id
	else:
		equipped_blade = skin_id
	save_data()
	return true

func add_coins(amount: int) -> void:
	if amount <= 0:
		return
	coins += amount
	save_data()

func record_run_started() -> int:
	total_runs += 1
	save_data()
	return total_runs

func record_epic_event_seen() -> void:
	epic_events_seen += 1
	save_data()

func _get_today_key() -> String:
	return Time.get_date_string_from_system()

func can_claim_signin_today() -> bool:
	return _get_today_key() != signin_last_date

func get_effective_signin_claimed() -> int:
	# If completed a full 7-day cycle on an earlier day, start a fresh 7-day cycle!
	if signin_claimed_days >= 7 and can_claim_signin_today():
		return 0
	return signin_claimed_days

func get_next_signin_day() -> int:
	return clampi(get_effective_signin_claimed() + 1, 1, 7)

func is_today_signin_coin_day() -> bool:
	if not can_claim_signin_today():
		return false
	var idx := get_next_signin_day() - 1
	return String(SIGNIN_REWARDS[idx].get("type", "")) == "coins"

func claim_signin_today(double_coins: bool = false) -> Dictionary:
	if not can_claim_signin_today():
		return {"ok": false, "summary": "今日已完成签到，明天再来哦！"}
	if signin_claimed_days >= 7:
		signin_claimed_days = 0
		signin_cycle_count += 1
	var day_idx := signin_claimed_days # 0..6
	var def: Dictionary = SIGNIN_REWARDS[day_idx]
	var r_type := String(def.get("type", "coins"))
	var summary := ""

	match r_type:
		"coins":
			var amt := int(def.get("amount", 500)) * (2 if double_coins else 1)
			coins += amt
			summary = "签到成功！获得 +%d 金币！" % amt
		"skin":
			var cat := String(def.get("cat", "trail"))
			var sid := String(def.get("skin_id", "sakura"))
			if is_skin_unlocked(cat, sid):
				var fb := int(def.get("fallback_coins", 1500))
				coins += fb
				summary = "已拥有该装扮，自动折算 +%d 金币！" % fb
			else:
				if cat == "trail":
					unlocked_trails[sid] = true
					equipped_trail = sid
				else:
					unlocked_blades[sid] = true
					equipped_blade = sid
				summary = "签到成功！已解锁并装备「%s」！" % String(def["title"])
		"lucky_draw":
			# Day-5 Lucky Lawn Draw (guaranteed awesome prize!)
			var roll := randf()
			if roll < 0.30 and not is_skin_unlocked("blade", "jade"):
				unlocked_blades["jade"] = true
				equipped_blade = "jade"
				summary = "幸运抽奖中大奖！解锁刀刃光效「翡翠剑芒」！"
			elif roll < 0.55:
				coins += 1800
				summary = "幸运抽奖！获得 +1800 金币！"
			elif roll < 0.85:
				coins += 2800
				summary = "幸运抽奖暴击！获得 +2800 金币！"
			else:
				coins += 4500
				summary = "幸运抽奖超级大奖！获得 +4500 金币！"
		"grand_prize":
			var cat := String(def.get("cat", "blade"))
			var sid := String(def.get("skin_id", "celestial"))
			var bonus_c := int(def.get("coins", 3000))
			if is_skin_unlocked(cat, sid):
				var fb := int(def.get("fallback_coins", 5000))
				coins += fb
				summary = "第7天满签大奖！已拥有光效折算 +%d 金币！" % fb
			else:
				unlocked_blades[sid] = true
				equipped_blade = sid
				coins += bonus_c
				summary = "第7天满签主大奖！获得「星穹圣光」+ %d 金币！" % bonus_c

	signin_claimed_days = day_idx + 1
	signin_last_date = _get_today_key()
	save_data()
	return {"ok": true, "day": signin_claimed_days, "summary": summary}

func unlock_level(lv: int) -> void:
	var clamped := clampi(lv, 1, MAX_LEVEL)
	if clamped > max_unlocked_level:
		max_unlocked_level = clamped
		save_data()

func get_world_index(map_num: int) -> int:
	return clampi(map_num - 1, 0, WORLD_THEME_NAMES.size() - 1)

func get_yard_theme_name(map_num: int) -> String:
	return String(WORLD_THEME_NAMES[get_world_index(map_num)])

func get_map_unlock_score(map_num: int) -> int:
	return int(WORLD_UNLOCK_SCORES[get_world_index(map_num)])

func get_map_coin_mult(map_num: int) -> float:
	return float(WORLD_COIN_MULTS[get_world_index(map_num)])

func is_map_unlocked(map_num: int) -> bool:
	return best_score >= get_map_unlock_score(map_num)

func get_chinese_level_title(map_num: int) -> String:
	var nm := get_yard_theme_name(map_num)
	var mult := get_map_coin_mult(map_num)
	if not is_map_unlocked(map_num):
		return "%s (%d分解锁)" % [nm, get_map_unlock_score(map_num)]
	if mult > 1.01:
		return "%s · 金币×%.2g" % [nm, mult]
	return nm

func _to_chinese_num(n: int) -> String:
	const DIGITS := ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九"]
	if n <= 0:
		return "一"
	if n < 10:
		return DIGITS[n]
	if n < 20:
		return "十" if n == 10 else ("十" + DIGITS[n % 10])
	if n < 100:
		var tens := n / 10
		var ones := n % 10
		return DIGITS[tens] + "十" + ("" if ones == 0 else DIGITS[ones])
	return "%d" % n

func is_mower_unlocked(mower_id: String) -> bool:
	return true if mower_id == "classic" else bool(unlocked_mowers.get(mower_id, false))

func has_mower_skill(mower_id: String) -> bool:
	if not MOWER_DEFS.has(mower_id):
		return false
	return String(MOWER_DEFS[mower_id].get("skill_type", "none")) != "none"

func get_mower_price(mower_id: String) -> int:
	if not MOWER_DEFS.has(mower_id):
		return 0
	return int(MOWER_DEFS[mower_id]["price"])

func get_mower_unlock_stage(mower_id: String) -> int:
	if not MOWER_DEFS.has(mower_id):
		return 0
	return int(MOWER_DEFS[mower_id].get("unlock_stage", 0))

func get_mower_unlock_score(mower_id: String) -> int:
	if not MOWER_DEFS.has(mower_id):
		return 0
	return int(MOWER_DEFS[mower_id].get("unlock_score", 0))

func is_mower_stage_met(mower_id: String) -> bool:
	return best_score >= get_mower_unlock_score(mower_id)

func get_next_unlock_hint(extra_coins: int) -> String:
	var after_coins := coins + extra_coins
	for m_raw in MOWER_ORDER:
		var m: String = String(m_raw)
		if not is_mower_unlocked(m) and is_mower_stage_met(m):
			var p := get_mower_price(m)
			if coins < p and after_coins >= p:
				return "翻倍即可解锁【%s】!" % String(MOWER_DEFS[m]["name"])
	var cur_cost := get_mower_upgrade_cost(equipped_mower)
	if cur_cost > 0 and coins < cur_cost and after_coins >= cur_cost:
		return "翻倍即可升级【%s】!" % String(MOWER_DEFS[equipped_mower]["name"])
	return ""

func get_mower_level(mower_id: String) -> int:
	return clampi(int(mower_levels.get(mower_id, 1)), 1, MAX_MOWER_LEVEL)

func get_mower_upgrade_cost(mower_id: String) -> int:
	var lv := get_mower_level(mower_id)
	if lv >= MAX_MOWER_LEVEL:
		return 0
	var idx := float(lv - 1)
	var base_cost := 80.0 + idx * 24.0 + pow(idx, 1.82) * 2.5
	var tier_mult := float(MOWER_DEFS.get(mower_id, {}).get("upgrade_mult", 1.0))
	return int(round((base_cost * tier_mult) / 10.0)) * 10

func buy_mower(mower_id: String) -> bool:
	if is_mower_unlocked(mower_id) or not MOWER_DEFS.has(mower_id):
		return false
	if not is_mower_stage_met(mower_id):
		return false
	var price := get_mower_price(mower_id)
	if coins < price:
		return false
	coins -= price
	unlocked_mowers[mower_id] = true
	equipped_mower = mower_id
	save_data()
	return true

func equip_mower(mower_id: String) -> bool:
	if not is_mower_unlocked(mower_id):
		return false
	equipped_mower = mower_id
	save_data()
	return true

func upgrade_mower(mower_id: String) -> bool:
	if not is_mower_unlocked(mower_id):
		return false
	var lv := get_mower_level(mower_id)
	if lv >= MAX_MOWER_LEVEL:
		return false
	var cost := get_mower_upgrade_cost(mower_id)
	if coins < cost:
		return false
	coins -= cost
	mower_levels[mower_id] = lv + 1
	save_data()
	return true

func has_any_affordable_upgrade() -> bool:
	for m_raw in MOWER_ORDER:
		var m: String = String(m_raw)
		if not is_mower_unlocked(m):
			if is_mower_stage_met(m) and coins >= get_mower_price(m):
				return true
		elif get_mower_level(m) < MAX_MOWER_LEVEL and coins >= get_mower_upgrade_cost(m):
			return true
	return false

func get_active_mower_id() -> String:
	if trial_mower != "" and MOWER_DEFS.has(trial_mower):
		return trial_mower
	return equipped_mower

func get_skill_desc(mower_id: String, lv_override: int = -1) -> String:
	var lv := lv_override if lv_override > 0 else get_mower_level(mower_id)
	var u := float(lv - 1) / float(MAX_MOWER_LEVEL - 1) # 0.0 -> 1.0
	var tier := 3 if lv >= 25 else (2 if lv >= 15 else (1 if lv >= 5 else 0))
	match mower_id:
		"classic":
			return ""
		"volt":
			var bolts := 3 + tier * 2
			var cd := lerpf(5.4, 3.4, u)
			return "每%.1fs劈出%d道闪电链割草" % [cd, bolts]
		"crusher":
			var cd := lerpf(6.8, 4.4, u)
			return "每%.1fs烈焰震荡波碎石爆金" % cd
		"cyclone":
			var waves := 3 if tier >= 3 else (2 if tier >= 2 else 1)
			var cd := lerpf(5.2, 3.4, u)
			return "每%.1fs向外扩散%d道环形刀气" % [cd, waves]
		"rainbow":
			var stars := 4 + tier * 2
			var cd := lerpf(5.8, 3.6, u)
			return "每%.1fs%d道星陨齐射+引力吸花" % [cd, stars]
		"frost":
			var shards := 6 + tier * 2
			var cd := lerpf(5.4, 3.2, u)
			return "每%.1fs%d道冰刃风暴+冰盾碎石" % [cd, shards]
	return ""

func _calc_core_values(mower_id: String, lv: int) -> Dictionary:
	var def: Dictionary = MOWER_DEFS[mower_id]
	var step := float(clampi(lv, 1, MAX_MOWER_LEVEL) - 1)
	var cut_r := (34.0 + step * 1.1) * float(def.get("cut_mult", 1.0))
	var max_spd := (165.0 + step * 3.0) * float(def.get("speed_mult", 1.0))
	var coin_mult := 1.0 + step * 0.06 + (float(def.get("coin_mult", 1.0)) - 1.0)
	return {
		"cut_radius": cut_r,
		"max_speed": max_spd,
		"coin_mult": coin_mult,
	}

func get_mower_power(mower_id: String, lv_override: int = -1) -> int:
	if not MOWER_DEFS.has(mower_id):
		return 1000
	var lv := clampi(lv_override if lv_override > 0 else get_mower_level(mower_id), 1, MAX_MOWER_LEVEL)
	var core := _calc_core_values(mower_id, lv)
	var cut_r: float = float(core["cut_radius"]) / 34.0
	var spd_r: float = float(core["max_speed"]) / 165.0
	var coin_r: float = float(core["coin_mult"])
	# Classic Lv.1 = 450 + 350 + 200 = 1000 exact!
	var stat_score := 450.0 * cut_r + 350.0 * spd_r + 200.0 * coin_r
	var step := float(lv - 1)
	var growth := step * 85.0 + step * step * 4.0
	var tier_bonus := 0.0
	match mower_id:
		"volt":
			tier_bonus = 280.0 + step * 25.0
		"crusher":
			tier_bonus = 650.0 + step * 45.0
		"cyclone":
			tier_bonus = 1150.0 + step * 70.0
		"rainbow":
			tier_bonus = 2200.0 + step * 115.0
		"frost":
			tier_bonus = 3400.0 + step * 155.0
	return int(round(stat_score + growth + tier_bonus))

func get_mower_power_delta(mower_id: String) -> int:
	var lv := get_mower_level(mower_id)
	if lv >= MAX_MOWER_LEVEL:
		return 0
	return get_mower_power(mower_id, lv + 1) - get_mower_power(mower_id, lv)

func get_mower_compare_rows(mower_id: String) -> Array[Dictionary]:
	var unlocked := is_mower_unlocked(mower_id)
	var lv := get_mower_level(mower_id)
	var is_max := lv >= MAX_MOWER_LEVEL
	var show_next := unlocked and not is_max
	var cur := _calc_core_values(mower_id, lv)
	var nxt := _calc_core_values(mower_id, mini(lv + 1, MAX_MOWER_LEVEL))

	var r1 := "%.1fpx" % float(cur["cut_radius"])
	var r2 := "%.1fpx" % float(nxt["cut_radius"])
	var s1 := "%d" % int(round(float(cur["max_speed"])))
	var s2 := "%d" % int(round(float(nxt["max_speed"])))
	var c1 := "%d%%" % int(round(float(cur["coin_mult"]) * 100.0))
	var c2 := "%d%%" % int(round(float(nxt["coin_mult"]) * 100.0))

	return [
		{"icon": "blade", "label": "割草半径", "cur": r1, "next": r2 if show_next else ""},
		{"icon": "speed", "label": "移动速度", "cur": s1, "next": s2 if show_next else ""},
		{"icon": "coin", "label": "金币收益", "cur": c1, "next": c2 if show_next else ""},
	]

func compute_effective_stats(override_mower_id: String = "") -> Dictionary:
	var m_id := override_mower_id if override_mower_id != "" else get_active_mower_id()
	if not MOWER_DEFS.has(m_id):
		m_id = "classic"

	# Trial mowers run at Lv.10 preview so players immediately feel the power!
	var is_trial := (trial_mower != "" and m_id == trial_mower and not is_mower_unlocked(m_id))
	var lv := 10 if is_trial else get_mower_level(m_id)
	var u := float(lv - 1) / float(MAX_MOWER_LEVEL - 1)

	var core := _calc_core_values(m_id, lv)
	var cut_r: float = core["cut_radius"]
	var max_spd: float = core["max_speed"]
	var coin_mult: float = core["coin_mult"]

	var boost_spd := max_spd * 1.38
	var boost_cut_r := cut_r * 1.44
	var debuff_mult := clampf(1.0 - u * 0.55, 0.45, 1.0)

	# Active Ultimate Signature Skill per Battle-Mower (with Lv.5 / Lv.15 / Lv.25 Evolutions!)
	var ult_type := String(MOWER_DEFS[m_id].get("skill_type", "none"))
	var ult_tier := 3 if lv >= 25 else (2 if lv >= 15 else (1 if lv >= 5 else 0))
	var ult_cd := 6.0
	var bonus_free_reroll := 0
	var start_boost_dur := 0.0
	var has_shield := false
	var shield_dur := 0.0
	var shield_cd := 11.0
	var has_smash := false
	var smash_periodic := false
	var smash_dur := 3.5
	var smash_cd := 12.0
	var smash_max_rock_rad := 0.0
	var smash_animals := false
	var has_whirlwind := false
	var whirlwind_dur := 0.0
	var whirlwind_cd := 11.0

	match m_id:
		"classic":
			pass
		"volt":
			ult_cd = lerpf(5.4, 3.4, u)
		"crusher":
			ult_cd = lerpf(6.8, 4.4, u)
			smash_max_rock_rad = 99.0
			smash_animals = true
		"cyclone":
			ult_cd = lerpf(5.2, 3.4, u)
		"rainbow":
			ult_cd = lerpf(5.8, 3.6, u)
			start_boost_dur = lerpf(3.5, 6.5, u)
			bonus_free_reroll = 1 if lv >= 25 else 0
		"frost":
			ult_cd = lerpf(5.4, 3.2, u)
			start_boost_dur = lerpf(4.5, 7.5, u)
			has_shield = true
			shield_dur = lerpf(3.5, 5.5, u)
			shield_cd = 12.0
			smash_max_rock_rad = 99.0
			smash_animals = true
			bonus_free_reroll = 1 if lv >= 25 else 0

	return {
		"mower_id": m_id,
		"is_trial": is_trial,
		"mower_level": lv,
		"trail_skin": equipped_trail,
		"blade_skin": equipped_blade,
		"ult_type": ult_type,
		"ult_tier": ult_tier,
		"ult_cd": ult_cd,
		"bonus_free_reroll": bonus_free_reroll,
		"cut_radius": cut_r,
		"boost_cut_radius": boost_cut_r,
		"max_speed": max_spd,
		"boost_speed": boost_spd,
		"turn_mult": 1.25 if lv >= 10 else 1.0,
		"clear_boost_dur": 2.0 if lv >= 20 else 1.2,
		"blade_score_mult": 1.20 if lv >= 20 else 1.0,
		"edge_snap_radius": 24.0 if lv >= 10 else 14.0,
		"debuff_mult": debuff_mult,
		"immune_mud": lv >= 15,
		"immune_dizzy": lv >= 25,
		"immune_rock": false,
		"coin_mult": coin_mult,
		"start_boost_dur": start_boost_dur,
		"has_shield": has_shield,
		"shield_dur": shield_dur,
		"shield_cd": shield_cd,
		"has_smash": has_smash,
		"smash_periodic": smash_periodic,
		"smash_dur": smash_dur,
		"smash_cd": smash_cd,
		"smash_max_rock_rad": smash_max_rock_rad,
		"smash_animals": smash_animals,
		"has_whirlwind": has_whirlwind,
		"whirlwind_dur": whirlwind_dur,
		"whirlwind_cd": whirlwind_cd,
	}
