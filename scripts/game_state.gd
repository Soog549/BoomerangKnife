extends Node

## Хранит выбор игрока, настройки и мета-прогрессию (разблокировки, магазин).
## Сохраняется в user://settings.cfg

signal settings_changed
signal economy_changed  # обновились владение/покупки
signal coins_changed(total: int)
signal stats_changed  # обновились счётчики прогресса
signal daily_changed  # обновились ежедневные награды
signal achievements_changed  # новая ачивка открыта
signal leaderboard_changed

const SAVE_PATH := "user://settings.cfg"
const SAVE_DEBOUNCE_SECONDS := 1.0   # как часто реально пишем на диск при частых событиях

var _save_timer: SceneTreeTimer = null

const DIFFICULTIES := {
	"easy":   {"label": "Лёгкий",  "lives": 5, "target_speed": 0.8, "base_segs": 4, "score_mult": 0.75},
	"normal": {"label": "Средний", "lives": 3, "target_speed": 1.0, "base_segs": 5, "score_mult": 1.0},
	"hard":   {"label": "Сложный", "lives": 2, "target_speed": 1.35, "base_segs": 8, "score_mult": 1.5},
}

# Каждый мод: label (имя), desc (описание), unlock_level (бесплатно при этом уровне).
const MODES := {
	"sturdy":   {"label": "Упорство",     "desc": "+2 жизни",              "unlock_level": 2},
	"swift":    {"label": "Молниеносный", "desc": "Нож летит на 35% быстрее", "unlock_level": 4},
	"scorpion": {"label": "Скорпион",     "desc": "Множитель каждые 2 удара", "unlock_level": 6},
	"greed":    {"label": "Жадность",     "desc": "+50% очков за попадание", "unlock_level": 8},
	"double":   {"label": "Удвоение",     "desc": "Попадание засчитывает 2 сегмента", "unlock_level": 10},
	"regen":    {"label": "Регенерация",  "desc": "+1 жизнь при возврате ножа", "unlock_level": 12},
}

# Каждый скин: label, unlock_level, цвета (для процедурного fallback).
const SKINS := [
	{"label": "Золото", "unlock_level": 1, "blade": Color(0.95, 0.8, 0.3),  "handle": Color(0.45, 0.3, 0.12)},
	{"label": "Неон",   "unlock_level": 3, "blade": Color(0.2, 1.0, 0.6),   "handle": Color(0.1, 0.45, 0.3)},
	{"label": "Лёд",    "unlock_level": 6, "blade": Color(0.5, 0.85, 1.0),  "handle": Color(0.2, 0.4, 0.6)},
	{"label": "Рубин",  "unlock_level": 9, "blade": Color(1.0, 0.3, 0.3),   "handle": Color(0.5, 0.1, 0.1)},
	{"label": "Тень",   "unlock_level": 12, "blade": Color(0.35, 0.35, 0.42), "handle": Color(0.1, 0.1, 0.12)},
	{"label": "Электро", "unlock_level": 15, "blade": Color(0.3, 0.7, 1.0), "handle": Color(0.15, 0.35, 0.6)},
	{"label": "Токси",   "unlock_level": 18, "blade": Color(0.6, 1.0, 0.3), "handle": Color(0.25, 0.5, 0.15)},
	{"label": "Космос",  "unlock_level": 22, "blade": Color(0.65, 0.35, 0.9), "handle": Color(0.3, 0.15, 0.5)},
	{"label": "Зона", "unlock_level": 26, "blade": Color(0.48, 0.55, 0.23), "handle": Color(0.25, 0.22, 0.15)},
	{"label": "Пустыня", "unlock_level": 30, "blade": Color(0.88, 0.65, 0.30), "handle": Color(0.45, 0.30, 0.15)},
	{"label": "Ретро", "unlock_level": 34, "blade": Color(1.00, 0.85, 0.10), "handle": Color(0.10, 0.10, 0.16)},
	{"label": "Империя", "unlock_level": 40, "blade": Color(0.85, 0.70, 0.30), "handle": Color(0.45, 0.10, 0.10)},
]

# ---- состояние ----
var difficulty := "normal"
var selected_skin := 0
var selected_modes: Array[String] = []
var gold_knife_active := false  # флаг забега: золотой нож даёт 2 сегмента за удар
var boosters: Dictionary = {"heart": 0, "shield": 0, "magnet": 0, "talisman": 0}  # инвентарь
var armed_booster := ""   # бустер, который сработает в следующем забеге
var owned_equipment: Array[String] = []      # купленные предметы снаряжения
var equipped: Dictionary = {}                 # слот -> id предмета (helmet/armor/boots/weapon/ring)
var player_xp := 0
var player_level := 1
var owned_glyphs: Array[String] = []           # купленные вечные глифы
var temp_glyphs: Dictionary = {}               # временные глифы: id -> осталось забегов
var equipped_glyphs: Array[String] = []        # активные глифы (слоты); лимит GLYPH_SLOTS
var shards := 0                                   # осколки кристаллов (валюта шлифовки)
var shards_today := 0                             # осколков за дуэли сегодня (дневной кап) | duel shards today (daily cap)
var shards_day := ""                              # дата счётчика shards_today | date for shards_today
var tournament_score := 0                          # очки за текущий турнир
var tournament_claimed_week := -1                  # номер недели, за которую забрана награда
var glyph_levels: Dictionary = {}                 # глиф -> уровень улучшения (1..5)
var vip_days_left := 0                         # остаток VIP-подписки (дней)
var last_vip_claim := ""                         # дата последнего забора VIP-бонуса
var volume := 1.0
var music_volume := 1.0
var sfx_volume := 1.0
var tutorial_done := false
var locale := "ru"
var control_mode := "auto"   # auto | touch | keyboard
var auto_detect := true
var is_touch := false
var last_screen := Vector2i.ZERO
var joy_scale := 1.0
var auto_aim := true
var avatar := 0
var shake_enabled := true
var particles_enabled := true
var landscape_mode := true
var orientation_mode := "auto"   # auto | portrait | landscape
var ui_scale := 1.0              # множитель интерфейса 0.75..1.3
var login_streak := 0            # серия заходов подряд (дни)
var last_login_unix := 0         # время последнего захода (unix), для серии
var rush_mode := false
var survival_arena := false

const HERO_NAME := "Верн"

func apply_orientation() -> void:
	# Игра альбомная: на Android всегда сенсорный ландшафт.
	if OS.get_name() == "Android":
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	elif OS.has_feature("web"):
		_lock_web_orientation("landscape")

func _lock_web_orientation(dir: String) -> void:
	if not ClassDB.class_exists("JavaScriptBridge"):
		return
	var js := "(function(){try{var o=(screen.orientation&&screen.orientation.lock)?screen.orientation:(screen.lockOrientation?screen:null);"
	js += "if(!o){return;}var p=o.lock('%s');if(p&&p.catch){p.catch(function(){});}}catch(e){}})();" % dir
	JavaScriptBridge.eval(js, true)
var high_score := 0

# ---- мета-прогрессия ----
var max_level_reached := 1        # достигнутый (наибольший) уровень за все сессии
var owned_skins: Array[int] = [0] # индексы купленных за рекламу скинов
var owned_avatars: Array = [0]
var relics_total := 0
var arena_tutorial_done := false
var music_track := -1
var style_pack := "imperial"
var seen_lore: Dictionary = {}
var arena_drops := true
var survival_mode := false
var extra_knives := 0
var arena_ach: Array = []
var owned_modes: Array[String] = []  # моды, купленные за рекламу

# ---- валюта и статистика ----
var coins := 0
var crystals := 0       # премиум-валюта (кристаллы)
var consumables: Dictionary = {"gold_knife": 0}   # расходники (золотой нож на N бросков)
var total_hits := 0
var total_catches := 0
var total_levels := 0
var total_ads_watched := 0
var total_duel_wins := 0
var ad_coins_watched_today := 0      # rewarded-реклам за монеты просмотрено сегодня
var ad_coins_watched_date := ""      # дата счётчика ad_coins_watched_today
var crystal_ads_today := 0           # rewarded-реклам за кристаллы сегодня
var crystal_ads_date := ""           # дата счётчика crystal_ads_today

# ---- ежедневные квесты ----
var quest_date := ""                 # дата актуального квеста
var quest_id := ""                   # id задания на сегодня
var quest_claimed := false           # забрано ли задание
var hits_today := 0                  # счётчики «сегодня» для прогресса квестов
var catches_today := 0
var golden_today := 0
var runs_today := 0
var earned_today := 0

var claimed_objectives: Array[String] = []
var unlocked_achievements: Array[String] = []
var endless_best_wave := 0
var endless_play_count := 0
var best_score_total := 0  # лучший суммарный счёт за все режимы
var leaderboard: Array = []   # [{name, score, mode}], топ-10 по убыванию

# ---- конфигурация дуэли (генерируется один раз на матч) ----
var duel_config: Dictionary = {}
var forced_skin := -1  # временный скин для дуэли (оба игрока стреляют одинаково)
var player_name := tr("Игрок")  # имя для лидерборда (можно редактировать в будущем)
var last_daily_claim: String = ""        # дата последнего получения (ГГГГ-ММ-ДД)
var daily_streak := 0                     # серия подряд дней
var daily_reward_index := 0               # какой день в календаре следующий (0..6)

# ---- паки кристаллов за рекламу ----
var crystal_pack_prog: Dictionary = {}            # пак -> просмотрено реклам
var crystal_pack_claimed_ids: Array[String] = []  # полученные паки

func _ready() -> void:
	load_settings()
	_load_content_data()
	var fresh := not FileAccess.file_exists(SAVE_PATH)
	_auto_detect()
	_apply_screen_mode.call_deferred()
	regions_init()
	region_poi_load()
	city_tick()
	city_sim_tick()
	if fresh:
		coins = 150
		save_settings()

func _apply_screen_mode() -> void:
	var fit := get_node_or_null("/root/DeviceFit")
	if fit != null:
		fit.apply_from_state(orientation_mode, ui_scale)
		landscape_mode = bool(fit.landscape)
		apply_orientation()

# ---------- доступ к данным ----------
func current_skin() -> Dictionary:
	if forced_skin >= 0 and forced_skin < SKINS.size():
		return SKINS[forced_skin]
	if selected_skin < 0 or selected_skin >= SKINS.size():
		selected_skin = 0
	return SKINS[selected_skin]

func difficulty_data() -> Dictionary:
	return DIFFICULTIES[difficulty]

func start_lives() -> int:
	var lives: int = difficulty_data().lives
	if has_mode("sturdy"):
		lives += 2
	lives += Economy.totals(equipped_ids()).lives
	if glyph_active("glyph_vital_e"):
		lives += 1
	return lives

func knife_speed_mult() -> float:
	var speed := 1.0
	if has_mode("swift"):
		speed = 1.35
	speed *= Economy.totals(equipped_ids()).speed
	if glyph_active("glyph_speed_t"):
		speed *= 1.2
	return speed

func target_speed_mult() -> float:
	return difficulty_data().target_speed

func score_mult() -> float:
	var mult: float = difficulty_data().score_mult
	if has_mode("greed"):
		mult *= 1.5
	mult *= Economy.totals(equipped_ids()).score
	if glyph_active("glyph_crit_t"):
		mult *= 1.5
	mult *= Economy.player_score_bonus(player_level)
	return mult

## Пассивный щит от снаряжения (блок первого промаха каждый забег).
func equip_shield_enabled() -> bool:
	return Economy.totals(equipped_ids()).shield

## Пассивный магнит от снаряжения (золотые монеты x2).
func equip_magnet_enabled() -> bool:
	return Economy.totals(equipped_ids()).magnet or glyph_active("glyph_magnet_e")

## Доп. множитель монет за золотые секторы (глиф удачи: +50%).
func gold_coin_mult() -> float:
	var m := 1.0
	if glyph_active("glyph_luck_e"):
		m *= 1.5
	return m

func multiplier_gap() -> int:
	if has_mode("scorpion"):
		return 2
	return 3

func double_hits() -> bool:
	return has_mode("double") or gold_knife_active

func regen_enabled() -> bool:
	return has_mode("regen")

# ---------- владение и разблокировка ----------
func is_skin_owned(index: int) -> bool:
	return SKINS[index].unlock_level <= max_level_reached or index in owned_skins

func is_mode_owned(mode: String) -> bool:
	var data: Dictionary = MODES[mode]
	return data.unlock_level <= max_level_reached or mode in owned_modes

func has_mode(mode: String) -> bool:
	return mode in selected_modes

func skin_unlock_level(index: int) -> int:
	return SKINS[index].unlock_level

func mode_unlock_level(mode: String) -> int:
	return MODES[mode].unlock_level

# ---------- валюта ----------
func add_coins(amount: int) -> void:
	if amount <= 0:
		return
	_reset_quest_day_if_needed()
	earned_today += amount
	coins += amount
	coins_changed.emit(coins)
	_schedule_save()

func spend_coins(amount: int) -> bool:
	if coins < amount:
		return false
	coins -= amount
	coins_changed.emit(coins)
	_schedule_save()
	return true

# ---------- премиум-валюта (кристаллы) ----------
func add_crystals(amount: int) -> void:
	if amount <= 0:
		return
	crystals += amount
	coins_changed.emit(coins)
	_schedule_save()
	Achievements.check_all()

func spend_crystals(amount: int) -> bool:
	if crystals < amount:
		return false
	crystals -= amount
	coins_changed.emit(coins)
	_schedule_save()
	return true

# ---------- расходники ----------
## Сколько штук указанного расходника есть.
func consumable_count(c_id: String) -> int:
	return int(consumables.get(c_id, 0))

## Добавить расходник.
func add_consumable(c_id: String, amount: int) -> void:
	consumables[c_id] = consumable_count(c_id) + amount
	_schedule_save()
	economy_changed.emit()

## Израсходовать один расходник.
func consume_consumable(c_id: String) -> bool:
	if consumable_count(c_id) <= 0:
		return false
	consumables[c_id] = consumable_count(c_id) - 1
	save_settings()
	economy_changed.emit()
	return true

# ---------- статистика (для целей) ----------
func record_hit() -> void:
	_reset_quest_day_if_needed()
	total_hits += 1
	hits_today += 1
	add_player_xp(1)
	stats_changed.emit()
	_schedule_save()
	Achievements.check_all()

func record_catch() -> void:
	_reset_quest_day_if_needed()
	total_catches += 1
	catches_today += 1
	add_player_xp(2)
	stats_changed.emit()
	_schedule_save()
	Achievements.check_all()

func record_level() -> void:
	total_levels += 1
	add_player_xp(5)
	stats_changed.emit()
	Achievements.check_all()

## Золотой сектор сегодня (для ежедневного квеста).
func record_golden() -> void:
	_reset_quest_day_if_needed()
	golden_today += 1
	stats_changed.emit()
	_schedule_save()
	Achievements.check_all()

## Победа в дуэли (для ачивки и статистики).
func record_duel_win() -> void:
	total_duel_wins += 1
	stats_changed.emit()
	_schedule_save()
	Achievements.check_all()
	Toast.show_reward(tr("Победа в дуэли! +2 осколка"))

## Классический забег завершён (для квеста «сыграй N забегов»).
func record_run() -> void:
	_reset_quest_day_if_needed()
	runs_today += 1
	_schedule_save()

func record_ad_watched() -> void:
	total_ads_watched += 1
	stats_changed.emit()
	_schedule_save()
	Achievements.check_all()

# ---- дневной лимит рекламы за монеты ----
## Можно ли сейчас посмотреть rewarded-рекламу за монеты (не больше лимита в сутки).
func can_watch_coins_ad() -> bool:
	_reset_ad_coin_counter_if_new_day()
	return ad_coins_watched_today < Economy.AD_DAILY_CAP

## Отметить просмотр монетной рекламы. Возвращает true, если засчитано.
func record_coin_ad() -> bool:
	if not can_watch_coins_ad():
		return false
	ad_coins_watched_today += 1
	save_settings()
	return true

## Можно ли посмотреть рекламу за кристаллы сегодня.
func can_watch_crystal_ad() -> bool:
	_reset_crystal_ad_counter_if_new_day()
	return crystal_ads_today < Economy.CRYSTAL_AD_DAILY_CAP

## Отметить рекламу за кристаллы. Возвращает true, если засчитано.
func record_crystal_ad() -> bool:
	if not can_watch_crystal_ad():
		return false
	crystal_ads_today += 1
	save_settings()
	return true

## Сколько реклам за кристаллы осталось сегодня.
func crystal_ads_left() -> int:
	_reset_crystal_ad_counter_if_new_day()
	return maxi(Economy.CRYSTAL_AD_DAILY_CAP - crystal_ads_today, 0)

func _reset_crystal_ad_counter_if_new_day() -> void:
	if crystal_ads_date != today_string():
		crystal_ads_date = today_string()
		crystal_ads_today = 0

## Сколько rewarded-просмотров за монеты осталось сегодня.
func coin_ads_left() -> int:
	_reset_ad_coin_counter_if_new_day()
	return maxi(Economy.AD_DAILY_CAP - ad_coins_watched_today, 0)

func _reset_ad_coin_counter_if_new_day() -> void:
	if ad_coins_watched_date != today_string():
		ad_coins_watched_date = today_string()
		ad_coins_watched_today = 0

func is_objective_claimed(obj_id: String) -> bool:
	return obj_id in claimed_objectives

func claim_objective(obj_id: String) -> void:
	if obj_id not in claimed_objectives:
		claimed_objectives.append(obj_id)
		save_settings()
		economy_changed.emit()

# ---------- лидерборд ----------
const MAX_LEADERBOARD := 10

func add_leaderboard_entry(name: String, score: int, mode: String) -> void:
	leaderboard.append({"name": name, "score": score, "mode": mode})
	leaderboard.sort_custom(func(a, b): return a.score > b.score)
	if leaderboard.size() > MAX_LEADERBOARD:
		leaderboard.resize(MAX_LEADERBOARD)
	save_settings()
	leaderboard_changed.emit()

# ---------- ачивки ----------
func unlock_achievement(a_id: String) -> bool:
	if a_id in unlocked_achievements:
		return false
	unlocked_achievements.append(a_id)
	achievements_changed.emit()
	save_settings()
	Toast.show_reward(tr(" Ачивка открыта!"))
	return true

func has_achievement(a_id: String) -> bool:
	return a_id in unlocked_achievements

# ---------- статистика бесконечного режима ----------
func record_endless_run(wave: int, score: int) -> void:
	_reset_quest_day_if_needed()
	runs_today += 1
	endless_play_count += 1
	add_player_xp(wave * 10)
	# Зачёт в турнир: лучший счёт за неделю.
	Tournament.record_score(score)
	if wave > endless_best_wave:
		endless_best_wave = wave
	if score > best_score_total:
		best_score_total = score
	stats_changed.emit()
	save_settings()
	Achievements.check_all()

# ---------- ежедневные награды ----------
const DAILY_INDEX := [0, 1, 2, 3, 4, 5, 6]  # индекс дня в цикле 7 дней

## Можно ли забрать награду сегодня.
func can_claim_daily() -> bool:
	return today_string() != last_daily_claim

## Забрать ежедневную награду. Возвращает число монет или 0, если нельзя.
func claim_daily() -> int:
	if not can_claim_daily():
		return 0
	# Проверяем серию: если вчера не забирали — серия сбрасывается
	if yesterday_string() != last_daily_claim:
		daily_streak = 0
	daily_streak += 1
	# Индекс дня по календарю повторяется циклом 7 дней
	var day_idx := (daily_reward_index) % 7
	var reward: int = Economy.DAILY_REWARDS[day_idx].coins
	daily_reward_index = (daily_reward_index + 1) % 7
	last_daily_claim = today_string()
	add_coins(reward)
	daily_changed.emit()
	save_settings()
	Achievements.check_all()
	Toast.show_reward(tr("Ежедневная награда: +%d монет") % reward)
	return reward

## Донладанная сумма награды для текущего дня.
func current_daily_reward() -> int:
	var day_idx := daily_reward_index % 7
	return Economy.DAILY_REWARDS[day_idx].coins

func today_string() -> String:
	return Time.get_date_string_from_system()

func yesterday_string() -> String:
	var now := Time.get_datetime_dict_from_system()
	var t := Time.get_unix_time_from_datetime_dict(now) - 86400
	return Time.get_date_string_from_unix_time(t)

# ---------- покупки за рекламу ----------
# Возвращает true, если покупка прошла (предполагается, что выдана награда за рекламу).
func purchase_skin(index: int) -> bool:
	if is_skin_owned(index):
		return false
	if index not in owned_skins:
		owned_skins.append(index)
	save_settings()
	economy_changed.emit()
	Achievements.check_all()
	return true

func purchase_mode(mode: String) -> bool:
	if is_mode_owned(mode):
		return false
	if mode not in owned_modes:
		owned_modes.append(mode)
	save_settings()
	economy_changed.emit()
	Achievements.check_all()
	return true

# ---------- снаряжение ----------
## Куплен ли предмет.
func is_equipment_owned(eq_id: String) -> bool:
	return eq_id in owned_equipment

## Надето ли снаряжение в слот.
func equipped_in(slot: String) -> String:
	return str(equipped.get(slot, ""))

## Купить предмет снаряжения (после списания монет).
func purchase_equipment(eq_id: String) -> void:
	if eq_id not in owned_equipment:
		owned_equipment.append(eq_id)
	save_settings()
	economy_changed.emit()
	Achievements.check_all()

## Надеть предмет в его слот (заменяет старое).
func equip_item(eq_id: String) -> void:
	var it := Economy.find_equipment(eq_id)
	if it.is_empty() or not is_equipment_owned(eq_id):
		return
	equipped[it.slot] = eq_id
	save_settings()
	economy_changed.emit()

## Снять снаряжение со слота.
func unequip_slot(slot: String) -> void:
	if equipped.has(slot):
		equipped.erase(slot)
		save_settings()
		economy_changed.emit()

## Список id надетого снаряжения (для расчёта бонусов).
func equipped_ids() -> Array[String]:
	var ids: Array[String] = []
	for slot: String in Economy.EQUIPMENT:
		if equipped.has(slot) and equipped[slot] != "":
			ids.append(str(equipped[slot]))
	return ids

# ---------- система персонажа (уровни/опыт) ----------
## Добавить опыт, прокачать уровень если нужно.
func add_player_xp(amount: int) -> void:
	if amount <= 0:
		return
	player_xp += amount
	while player_level < Economy.PLAYER_MAX_LEVEL and player_xp >= Economy.player_xp_needed(player_level):
		player_xp -= Economy.player_xp_needed(player_level)
		player_level += 1
	# после максимума — не зацикливаем (лишний опыт просто копится)
	if player_level >= Economy.PLAYER_MAX_LEVEL:
		player_xp = mini(player_xp, Economy.player_xp_needed(player_level))
	stats_changed.emit()
	_schedule_save()
	Achievements.check_all()

# ---------- глифы ----------
## Куплен ли вечный глиф.
func has_glyph(glyph_id: String) -> bool:
	return glyph_id in owned_glyphs

## Погасить один забег у временного глифа.
func tick_temp_glyphs() -> void:
	for gid in temp_glyphs.keys():
		var left := int(temp_glyphs[gid]) - 1
		if left <= 0:
			temp_glyphs.erase(gid)
		else:
			temp_glyphs[gid] = left
	save_settings()
	economy_changed.emit()

## Купить глиф за монеты. Временный — активируется, вечный — навсегда.
func purchase_glyph(glyph_id: String) -> bool:
	var g := Economy.find_glyph(glyph_id)
	if g.is_empty():
		return false
	if glyph_id in owned_glyphs or temp_glyphs.get(glyph_id, 0) > 0:
		return false
	if coins < int(g.price):
		return false
	if not spend_coins(int(g.price)):
		return false
	if g.type == "E":
		owned_glyphs.append(glyph_id)
	else:
		temp_glyphs[glyph_id] = int(g.get("runs", 10))
	# Пытаемся сразу экипировать в свободный слот (если есть место).
	if not glyph_equipped(glyph_id) and equipped_glyphs.size() < glyph_slots():
		equipped_glyphs.append(glyph_id)
	save_settings()
	economy_changed.emit()
	Achievements.check_all()
	return true

## Осталось забегов у временного глифа (или 0 для вечного/нет).
func temp_glyph_runs(glyph_id: String) -> int:
	return int(temp_glyphs.get(glyph_id, 0))

# ---------- шлифовка глифов ----------
## Уровень улучшения глифа (1..5).
func glyph_level(glyph_id: String) -> int:
	return int(glyph_levels.get(glyph_id, 1))

## Можно ли улучшить глиф (куплен и не максимальный уровень).
func can_upgrade_glyph(glyph_id: String) -> bool:
	var owned: bool = (glyph_id in owned_glyphs) or (temp_glyphs.get(glyph_id, 0) > 0)
	if not owned:
		return false
	if glyph_level(glyph_id) >= Economy.GLYPH_MAX_LEVEL:
		return false
	return shards >= Economy.glyph_upgrade_cost(glyph_level(glyph_id))

## Улучшить глиф на уровень. Возвращает true при успехе.
func upgrade_glyph(glyph_id: String) -> bool:
	if not can_upgrade_glyph(glyph_id):
		return false
	var cost := Economy.glyph_upgrade_cost(glyph_level(glyph_id))
	shards -= cost
	glyph_levels[glyph_id] = glyph_level(glyph_id) + 1
	save_settings()
	economy_changed.emit()
	stats_changed.emit()
	return true

func add_shards(amount: int) -> void:
	if amount <= 0:
		return
	shards += amount
	stats_changed.emit()
	_schedule_save()

## Дневной кап осколков за дуэли.
## Daily cap for duel shards.
const DUEL_SHARDS_DAILY_CAP := 10

## Начислить осколки за дуэль с дневным капом. Возвращает выданное кол-во.
## Grant duel shards with daily cap; returns amount actually granted.
func add_duel_shards(amount: int) -> int:
	if amount <= 0:
		return 0
	if shards_day != today_string():
		shards_day = today_string()
		shards_today = 0
	var left := DUEL_SHARDS_DAILY_CAP - shards_today
	if left <= 0:
		return 0
	var granted: int = mini(amount, left)
	shards_today += granted
	add_shards(granted)
	save_settings()
	return granted

## Сколько слотов под активные глифы (прокачивается уровнем персонажа).
func glyph_slots() -> int:
	return 1 + (player_level / 10)  # 1..6 слотов

## Активен ли глиф в слоте (экипирован).
func glyph_equipped(glyph_id: String) -> bool:
	return glyph_id in equipped_glyphs

## Экипировать глиф в свободный слот. Возвращает true/false.
func equip_glyph(glyph_id: String) -> bool:
	# Проверяем владение (вечный куплен или временный активен), но НЕ glyph_active —
	# иначе получается замкнутый цикл.
	if not (glyph_id in owned_glyphs or temp_glyphs.get(glyph_id, 0) > 0):
		return false
	if glyph_equipped(glyph_id):
		return true
	if equipped_glyphs.size() >= glyph_slots():
		return false
	equipped_glyphs.append(glyph_id)
	save_settings()
	economy_changed.emit()
	return true

## Снять глиф со слота.
func unequip_glyph(glyph_id: String) -> void:
	equipped_glyphs.erase(glyph_id)
	save_settings()
	economy_changed.emit()

## Совокупная проверка: глиф даёт эффект, только если он куплен/активен И экипирован в слот.
func glyph_active(glyph_id: String) -> bool:
	if not (glyph_id in owned_glyphs or temp_glyphs.get(glyph_id, 0) > 0):
		return false
	return glyph_equipped(glyph_id)

# ---------- VIP-подписка ----------
## Приносит +5 кристаллов/день, пока активна (не чаще раза в день, как ежедневка).
func claim_vip_daily() -> bool:
	if vip_days_left <= 0:
		return false
	if last_vip_claim == today_string():
		return false
	last_vip_claim = today_string()
	vip_days_left -= 1
	add_crystals(5)
	save_settings()
	return true

## Множитель монет за рекламу (VIP = x2).
func ad_coin_reward() -> int:
	return Economy.AD_REWARD_COINS * (2 if vip_days_left > 0 else 1)

# ---------- покупки (IAP) ----------
## Обработать покупку пака (волю для раздачи наград из PurchaseService).
func grant_iap_pack(pack_id: String) -> void:
	for p in Economy.IAP_PACKS:
		if p.id == pack_id:
			if p.has("coins"):
				add_coins(int(p.coins))
			if p.has("crystals"):
				add_crystals(int(p.crystals))
			if p.has("vip_days"):
				vip_days_left = maxi(vip_days_left, 0) + int(p.vip_days)
				stats_changed.emit()
			save_settings()
			economy_changed.emit()
			return

## Найти цену пака для отображения.
func iap_price(pack_id: String) -> String:
	for p in Economy.IAP_PACKS:
		if p.id == pack_id:
			return str(p.get("price", ""))
	return ""

# ---------- турниры ----------
## Можно ли забрать турнирную награду за текущую неделю.
func can_claim_tournament() -> bool:
	var week := Tournament.current_week()
	return week != tournament_claimed_week and tournament_score > 0

## Забрать награду за участие в турнире (осколки).
func claim_tournament() -> int:
	if not can_claim_tournament():
		return 0
	var week := Tournament.current_week()
	tournament_claimed_week = week
	var shards_reward := Tournament.participation_shards()
	add_shards(shards_reward)
	save_settings()
	economy_changed.emit()
	Toast.show_reward(tr("Турнирная награда: +%d осколков") % shards_reward)
	return shards_reward

# ---------- паки кристаллов за рекламу ----------
## Прогресс по паку (сколько реклам просмотрено).
func crystal_pack_progress(pk_id: String) -> int:
	return int(crystal_pack_prog.get(pk_id, 0))

## Получен ли пак.
func crystal_pack_claimed(pk_id: String) -> bool:
	return pk_id in crystal_pack_claimed_ids

## Можно ли продолжать копить пак (не превышен общий дневной лимит рекламы за кристаллы).
func crystal_pack_progressable(pk_id: String) -> bool:
	return can_watch_crystal_ad()

## Занять прогресс пака одним просмотром рекламы; выдать награду, когда готово.
func record_crystal_pack_ad(pk_id: String) -> void:
	if not can_watch_crystal_ad():
		return
	# находим пак
	var ads_needed := 0
	var crystals := 0
	var found := false
	for pk in Economy.CRYSTAL_AD_PACKS:
		if pk.id == pk_id:
			ads_needed = int(pk.ads)
			crystals = int(pk.crystals)
			found = true
			break
	if not found or crystal_pack_claimed(pk_id):
		return
	record_crystal_ad()
	record_ad_watched()
	crystal_pack_prog[pk_id] = crystal_pack_progress(pk_id) + 1
	if crystal_pack_progress(pk_id) >= ads_needed:
		crystal_pack_claimed_ids.append(pk_id)
		add_crystals(crystals)
		AudioManager.play("level")
	save_settings()
	economy_changed.emit()

# ---------- инвентарь и бустеры ----------
## Сколько бустеров указанного типа есть в инвентаре.
func booster_count(bt_id: String) -> int:
	return int(boosters.get(bt_id, 0))

## Положить бустеры в инвентарь (покупка/награда).
func add_booster(bt_id: String, amount: int) -> void:
	boosters[bt_id] = booster_count(bt_id) + amount
	_schedule_save()
	economy_changed.emit()

## Израсходовать один бустер. Возвращает true, если был в наличии.
func consume_booster(bt_id: String) -> bool:
	if booster_count(bt_id) <= 0:
		return false
	boosters[bt_id] = booster_count(bt_id) - 1
	save_settings()
	economy_changed.emit()
	return true

## Список id бустеров, которые есть в наличии (для выбора экипировки).
func owned_boosters() -> Array[String]:
	var result: Array[String] = []
	for b: Dictionary in Economy.BOOSTER_ITEMS:
		if booster_count(b.id) > 0:
			result.append(b.id)
	return result

# ---------- прогрессия уровня ----------
func report_level(level: int) -> void:
	if level > max_level_reached:
		max_level_reached = level
		save_settings()
		economy_changed.emit()

# ---------- ежедневные квесты ----------
## Актуальное задание на сегодня (заполняется при первом обращении).
func current_quest() -> Dictionary:
	_reset_quest_day_if_needed()
	if quest_id == "":
		quest_id = Quests.pick_for_today().id
		_schedule_save()
	return Quests.pick_for_today()

## Прогресс по текущему заданию.
func quest_progress() -> int:
	var q := current_quest()
	return int(get(q.stat))

## Задание выполнено?
func is_quest_done() -> bool:
	var q := current_quest()
	return quest_progress() >= q.target

## Можно ли забрать награду квеста.
func can_claim_quest() -> bool:
	_reset_quest_day_if_needed()
	return is_quest_done() and not quest_claimed

## Забрать награду квеста. Возвращает число монет или 0.
func claim_quest() -> int:
	if not can_claim_quest():
		return 0
	var q := current_quest()
	var reward: int = q.reward
	quest_claimed = true
	add_coins(reward)
	if q.has("booster") and q.booster != "":
		add_booster(str(q.booster), 1)
	stats_changed.emit()
	_schedule_save()
	Toast.show_reward(tr("Задание выполнено! +%d монет") % reward)
	return reward

## Сброс счётчиков «сегодня», если наступил новый день.
func _reset_quest_day_if_needed() -> void:
	if quest_date != today_string():
		quest_date = today_string()
		hits_today = 0
		catches_today = 0
		golden_today = 0
		runs_today = 0
		earned_today = 0
		quest_claimed = false
		quest_id = Quests.pick_for_today().id

# ---------- отложенное сохранение ----------
## Планирует запись на диск через SAVE_DEBOUNCE_SECONDS, чтобы не писать
## конфиг при каждом попадании/монете. Явные вызовы save_settings() остаются
## для важных моментов (покупки, заход на уровень, завершение игры).
func _schedule_save() -> void:
	if _save_timer != null:
		return
	_save_timer = get_tree().create_timer(SAVE_DEBOUNCE_SECONDS)
	_save_timer.timeout.connect(_flush_save)

func _flush_save() -> void:
	_save_timer = null
	save_settings()

## При сворачивании/закрытии приложения сбрасываем несохранённое немедленно.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if _save_timer != null:
			_save_timer = null
		save_settings()

# ---------- авто-настройка под дисплей/управление ----------
func _auto_detect() -> void:
	last_screen = DisplayServer.screen_get_size()
	if DisplayServer.has_method("is_touchscreen_available"):
		is_touch = DisplayServer.is_touchscreen_available()
	if control_mode != "touch" and control_mode != "keyboard":
		control_mode = "touch" if is_touch else "keyboard"
	if auto_detect:
		save_settings()

# ---------- сохранение ----------
const SAVE_VERSION := 1

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	var sv: int = int(cfg.get_value("meta", "save_v", 0))
	if sv < SAVE_VERSION:
		_migrate_save(sv)
	volume = cfg.get_value("settings", "volume", 1.0)
	music_volume = cfg.get_value("settings", "music_volume", 1.0)
	sfx_volume = cfg.get_value("settings", "sfx_volume", 1.0)
	tutorial_done = cfg.get_value("settings", "tutorial_done", false)
	locale = cfg.get_value("settings", "locale", "ru")
	control_mode = cfg.get_value("settings", "control_mode", "auto")
	auto_detect = cfg.get_value("settings", "auto_detect", true)
	is_touch = cfg.get_value("settings", "is_touch", false)
	last_screen = cfg.get_value("settings", "last_screen", Vector2i.ZERO)
	joy_scale = cfg.get_value("settings", "joy_scale", 1.0)
	auto_aim = cfg.get_value("settings", "auto_aim", true)
	avatar = cfg.get_value("settings", "avatar", 0)
	shake_enabled = cfg.get_value("settings", "shake_enabled", true)
	particles_enabled = cfg.get_value("settings", "particles_enabled", true)
	landscape_mode = cfg.get_value("settings", "landscape_mode", false)
	orientation_mode = String(cfg.get_value("settings", "orientation_mode", "auto"))
	onboarding_done = bool(cfg.get_value("settings", "onboarding_done", false))
	ui_scale = float(cfg.get_value("settings", "ui_scale", 1.0))
	regions = cfg.get_value("settings", "regions", {})
	btn_side = String(cfg.get_value("settings", "btn_side", "right"))
	haptics_level = int(cfg.get_value("settings", "haptics_level", 1))
	theme_light = bool(cfg.get_value("settings", "theme_light", false))
	damage_numbers = bool(cfg.get_value("settings", "damage_numbers", true))
	swipe_sens = int(cfg.get_value("settings", "swipe_sens", 1))
	ui_alpha = float(cfg.get_value("settings", "ui_alpha", 1.0))
	big_text = bool(cfg.get_value("settings", "big_text", false))
	high_contrast = bool(cfg.get_value("settings", "high_contrast", false))
	accent_index = int(cfg.get_value("settings", "accent_index", 0))
	btn_scale_index = int(cfg.get_value("settings", "btn_scale_index", 1))
	armor_palette = int(cfg.get_value("settings", "armor_palette", 0))
	if orientation_mode == "auto" and landscape_mode:
		orientation_mode = "landscape"
	# Миграция: игра переведена в альбом, старые сохранения с портретом игнорируем.
	landscape_mode = true
	orientation_mode = "landscape"
	high_score = cfg.get_value("settings", "high_score", 0)
	difficulty = cfg.get_value("settings", "difficulty", "normal")
	selected_skin = cfg.get_value("settings", "selected_skin", 0)
	selected_modes = cfg.get_value("settings", "selected_modes", [])
	boosters = cfg.get_value("settings", "boosters", {"heart": 0, "shield": 0, "magnet": 0, "talisman": 0})
	armed_booster = cfg.get_value("settings", "armed_booster", "")
	owned_equipment = cfg.get_value("settings", "owned_equipment", [])
	equipped = cfg.get_value("settings", "equipped", {})
	player_xp = cfg.get_value("settings", "player_xp", 0)
	player_level = cfg.get_value("settings", "player_level", 1)
	owned_glyphs = cfg.get_value("settings", "owned_glyphs", [])
	temp_glyphs = cfg.get_value("settings", "temp_glyphs", {})
	equipped_glyphs = cfg.get_value("settings", "equipped_glyphs", [])
	shards = cfg.get_value("settings", "shards", 0)
	tournament_score = cfg.get_value("settings", "tournament_score", 0)
	tournament_claimed_week = cfg.get_value("settings", "tournament_claimed_week", -1)
	glyph_levels = cfg.get_value("settings", "glyph_levels", {})
	vip_days_left = cfg.get_value("settings", "vip_days_left", 0)
	last_vip_claim = cfg.get_value("settings", "last_vip_claim", "")
	max_level_reached = cfg.get_value("settings", "max_level_reached", 1)
	owned_skins = cfg.get_value("settings", "owned_skins", [0])
	owned_avatars = cfg.get_value("settings", "owned_avatars", [0])
	relics_total = cfg.get_value("settings", "relics_total", 0)
	arena_tutorial_done = cfg.get_value("settings", "arena_tutorial_done", false)
	music_track = cfg.get_value("settings", "music_track", -1)
	style_pack = str(cfg.get_value("settings", "style_pack", "epic"))
	var sl: Variant = cfg.get_value("settings", "seen_lore", {})
	if sl is Dictionary:
		seen_lore = sl
	arena_drops = cfg.get_value("settings", "arena_drops", true)
	survival_mode = cfg.get_value("settings", "survival_mode", false)
	extra_knives = cfg.get_value("settings", "extra_knives", 0)
	arena_ach = cfg.get_value("settings", "arena_ach", [])
	owned_modes = cfg.get_value("settings", "owned_modes", [])
	if 0 not in owned_skins:
		owned_skins.append(0)
	coins = cfg.get_value("settings", "coins", 0)
	crystals = cfg.get_value("settings", "crystals", 0)
	consumables = cfg.get_value("settings", "consumables", {"gold_knife": 0})
	total_hits = cfg.get_value("settings", "total_hits", 0)
	total_catches = cfg.get_value("settings", "total_catches", 0)
	total_levels = cfg.get_value("settings", "total_levels", 0)
	total_ads_watched = cfg.get_value("settings", "total_ads_watched", 0)
	total_duel_wins = cfg.get_value("settings", "total_duel_wins", 0)
	ad_coins_watched_today = cfg.get_value("settings", "ad_coins_watched_today", 0)
	ad_coins_watched_date = cfg.get_value("settings", "ad_coins_watched_date", "")
	shards_today = cfg.get_value("settings", "shards_today", 0)
	shards_day = cfg.get_value("settings", "shards_day", "")
	crystal_ads_today = cfg.get_value("settings", "crystal_ads_today", 0)
	crystal_ads_date = cfg.get_value("settings", "crystal_ads_date", "")
	crystal_pack_prog = cfg.get_value("settings", "crystal_pack_progress", {})
	crystal_pack_claimed_ids = cfg.get_value("settings", "crystal_pack_claimed", [])
	claimed_objectives = cfg.get_value("settings", "claimed_objectives", [])
	last_daily_claim = cfg.get_value("settings", "last_daily_claim", "")
	daily_streak = cfg.get_value("settings", "daily_streak", 0)
	login_streak = cfg.get_value("settings", "login_streak", 0)
	last_login_unix = cfg.get_value("settings", "last_login_unix", 0)
	route_done = cfg.get_value("settings", "route_done", {})
	route_quests_claimed = cfg.get_value("settings", "route_quests_claimed", [])
	route_last = cfg.get_value("settings", "route_last", {})
	map_choice = cfg.get_value("settings", "map_choice", {})
	target_level = cfg.get_value("settings", "target_level", 1)
	target_stars = cfg.get_value("settings", "target_stars", {})
	quiz_best_streak = cfg.get_value("settings", "quiz_best_streak", 0)
	quiz_runs = cfg.get_value("settings", "quiz_runs", 0)
	tournament = cfg.get_value("settings", "tournament", {})
	tournament_pending = cfg.get_value("settings", "tournament_pending", {})
	faction_rep = cfg.get_value("settings", "faction_rep", {})
	city = cfg.get_value("settings", "city", {})
	map_titans = cfg.get_value("settings", "map_titans", {})
	map_titans_day = cfg.get_value("settings", "map_titans_day", "")
	map_titan_result = cfg.get_value("settings", "map_titan_result", {})
	titan_fight_cell = cfg.get_value("settings", "titan_fight_cell", "")
	map_enemies = cfg.get_value("settings", "map_enemies", {})
	map_enemies_day = cfg.get_value("settings", "map_enemies_day", "")
	map_enemy_result = cfg.get_value("settings", "map_enemy_result", {})
	enemy_fight_cell = cfg.get_value("settings", "enemy_fight_cell", "")
	hero_mutations = cfg.get_value("settings", "hero_mutations", [])
	wall_breaches = cfg.get_value("settings", "wall_breaches", 0)
	wall_awake = cfg.get_value("settings", "wall_awake", [])
	tribes_status = cfg.get_value("settings", "tribes_status", {})
	city_raid_day = cfg.get_value("settings", "city_raid_day", "")
	memory_read = cfg.get_value("settings", "memory_read", [])
	micro_status = cfg.get_value("settings", "micro_status", {})
	human_status = cfg.get_value("settings", "human_status", {})
	infection = cfg.get_value("settings", "infection", 0)
	codex_read = cfg.get_value("settings", "codex_read", [])
	micro_fight_id = cfg.get_value("settings", "micro_fight_id", "")
	human_fight_id = cfg.get_value("settings", "human_fight_id", "")
	era = cfg.get_value("settings", "era", 0)
	daily_reward_index = cfg.get_value("settings", "daily_reward_index", 0)
	quest_date = cfg.get_value("settings", "quest_date", "")
	quest_id = cfg.get_value("settings", "quest_id", "")
	quest_claimed = cfg.get_value("settings", "quest_claimed", false)
	hits_today = cfg.get_value("settings", "hits_today", 0)
	catches_today = cfg.get_value("settings", "catches_today", 0)
	golden_today = cfg.get_value("settings", "golden_today", 0)
	runs_today = cfg.get_value("settings", "runs_today", 0)
	earned_today = cfg.get_value("settings", "earned_today", 0)
	unlocked_achievements = cfg.get_value("settings", "unlocked_achievements", [])
	endless_best_wave = cfg.get_value("settings", "endless_best_wave", 0)
	endless_play_count = cfg.get_value("settings", "endless_play_count", 0)
	best_score_total = cfg.get_value("settings", "best_score_total", 0)
	leaderboard = cfg.get_value("settings", "leaderboard", [])
	player_name = cfg.get_value("settings", "player_name", tr("Игрок"))

func save_settings() -> void:
	var cfg := ConfigFile.new()
	_fill_cfg(cfg)
	cfg.set_value("meta", "save_v", SAVE_VERSION)
	cfg.save(SAVE_PATH)
	settings_changed.emit()

	cfg.set_value("settings", "accent_index", accent_index)
	cfg.set_value("settings", "armor_palette", armor_palette)
	cfg.set_value("settings", "big_text", big_text)
	cfg.set_value("settings", "btn_scale_index", btn_scale_index)
	cfg.set_value("settings", "btn_side", btn_side)
	cfg.set_value("settings", "damage_numbers", damage_numbers)
	cfg.set_value("settings", "haptics_level", haptics_level)
	cfg.set_value("settings", "high_contrast", high_contrast)
	cfg.set_value("settings", "swipe_name", swipe_name)
	cfg.set_value("settings", "swipe_sens", swipe_sens)
	cfg.set_value("settings", "theme_light", theme_light)
	cfg.set_value("settings", "ui_alpha", ui_alpha)
## Выгружает текущее состояние в текст (для облачного сейва Yandex playerData).
func dump_settings_text() -> String:
	var cfg := ConfigFile.new()
	_fill_cfg(cfg)
	return cfg.to_text()

## Облачная загрузка: переносит ключи, которых нет локально (локальные — приоритет).
func merge_from_text(text: String) -> void:
	if text.is_empty():
		return
	# Не перезаписываем локальные несохранённые изменения (идёт дебаунс-таймер).
	if _save_timer != null:
		return
	var cloud := ConfigFile.new()
	if cloud.parse(text) != OK:
		return
	var current := ConfigFile.new()
	current.load(SAVE_PATH)
	var merged := false
	if cloud.has_section("settings"):
		for key in cloud.get_section_keys("settings"):
			if not current.has_section_key("settings", key):
				current.set_value("settings", key, cloud.get_value("settings", key))
				merged = true
	if merged:
		current.save(SAVE_PATH)
		load_settings()

func _fill_cfg(cfg: ConfigFile) -> void:
	cfg.set_value("settings", "volume", volume)
	cfg.set_value("settings", "music_volume", music_volume)
	cfg.set_value("settings", "sfx_volume", sfx_volume)
	cfg.set_value("settings", "tutorial_done", tutorial_done)
	cfg.set_value("settings", "locale", locale)
	cfg.set_value("settings", "control_mode", control_mode)
	cfg.set_value("settings", "auto_detect", auto_detect)
	cfg.set_value("settings", "is_touch", is_touch)
	cfg.set_value("settings", "last_screen", last_screen)
	cfg.set_value("settings", "joy_scale", joy_scale)
	cfg.set_value("settings", "auto_aim", auto_aim)
	cfg.set_value("settings", "avatar", avatar)
	cfg.set_value("settings", "shake_enabled", shake_enabled)
	cfg.set_value("settings", "particles_enabled", particles_enabled)
	cfg.set_value("settings", "landscape_mode", landscape_mode)
	cfg.set_value("settings", "orientation_mode", orientation_mode)
	cfg.set_value("settings", "onboarding_done", onboarding_done)
	cfg.set_value("settings", "ui_scale", ui_scale)
	cfg.set_value("settings", "regions", regions)
	cfg.set_value("settings", "high_score", high_score)
	cfg.set_value("settings", "difficulty", difficulty)
	cfg.set_value("settings", "selected_skin", selected_skin)
	cfg.set_value("settings", "selected_modes", selected_modes)
	cfg.set_value("settings", "boosters", boosters)
	cfg.set_value("settings", "armed_booster", armed_booster)
	cfg.set_value("settings", "owned_equipment", owned_equipment)
	cfg.set_value("settings", "equipped", equipped)
	cfg.set_value("settings", "player_xp", player_xp)
	cfg.set_value("settings", "player_level", player_level)
	cfg.set_value("settings", "owned_glyphs", owned_glyphs)
	cfg.set_value("settings", "temp_glyphs", temp_glyphs)
	cfg.set_value("settings", "equipped_glyphs", equipped_glyphs)
	cfg.set_value("settings", "shards", shards)
	cfg.set_value("settings", "tournament_score", tournament_score)
	cfg.set_value("settings", "tournament_claimed_week", tournament_claimed_week)
	cfg.set_value("settings", "glyph_levels", glyph_levels)
	cfg.set_value("settings", "vip_days_left", vip_days_left)
	cfg.set_value("settings", "last_vip_claim", last_vip_claim)
	cfg.set_value("settings", "max_level_reached", max_level_reached)
	cfg.set_value("settings", "owned_skins", owned_skins)
	cfg.set_value("settings", "owned_avatars", owned_avatars)
	cfg.set_value("settings", "relics_total", relics_total)
	cfg.set_value("settings", "arena_tutorial_done", arena_tutorial_done)
	cfg.set_value("settings", "music_track", music_track)
	cfg.set_value("settings", "style_pack", style_pack)
	cfg.set_value("settings", "seen_lore", seen_lore)
	cfg.set_value("settings", "arena_drops", arena_drops)
	cfg.set_value("settings", "survival_mode", survival_mode)
	cfg.set_value("settings", "extra_knives", extra_knives)
	cfg.set_value("settings", "arena_ach", arena_ach)
	cfg.set_value("settings", "owned_modes", owned_modes)
	cfg.set_value("settings", "coins", coins)
	cfg.set_value("settings", "crystals", crystals)
	cfg.set_value("settings", "consumables", consumables)
	cfg.set_value("settings", "total_hits", total_hits)
	cfg.set_value("settings", "total_catches", total_catches)
	cfg.set_value("settings", "total_levels", total_levels)
	cfg.set_value("settings", "total_ads_watched", total_ads_watched)
	cfg.set_value("settings", "total_duel_wins", total_duel_wins)
	cfg.set_value("settings", "ad_coins_watched_today", ad_coins_watched_today)
	cfg.set_value("settings", "ad_coins_watched_date", ad_coins_watched_date)
	cfg.set_value("settings", "shards_today", shards_today)
	cfg.set_value("settings", "shards_day", shards_day)
	cfg.set_value("settings", "crystal_ads_today", crystal_ads_today)
	cfg.set_value("settings", "crystal_ads_date", crystal_ads_date)
	cfg.set_value("settings", "crystal_pack_progress", crystal_pack_prog)
	cfg.set_value("settings", "crystal_pack_claimed", crystal_pack_claimed_ids)
	cfg.set_value("settings", "claimed_objectives", claimed_objectives)
	cfg.set_value("settings", "last_daily_claim", last_daily_claim)
	cfg.set_value("settings", "daily_streak", daily_streak)
	cfg.set_value("settings", "login_streak", login_streak)
	cfg.set_value("settings", "last_login_unix", last_login_unix)
	cfg.set_value("settings", "route_done", route_done)
	cfg.set_value("settings", "route_quests_claimed", route_quests_claimed)
	cfg.set_value("settings", "route_last", route_last)
	cfg.set_value("settings", "map_choice", map_choice)
	cfg.set_value("settings", "target_level", target_level)
	cfg.set_value("settings", "target_stars", target_stars)
	cfg.set_value("settings", "quiz_best_streak", quiz_best_streak)
	cfg.set_value("settings", "quiz_runs", quiz_runs)
	cfg.set_value("settings", "tournament", tournament)
	cfg.set_value("settings", "tournament_pending", tournament_pending)
	cfg.set_value("settings", "faction_rep", faction_rep)
	cfg.set_value("settings", "city", city)
	cfg.set_value("settings", "map_titans", map_titans)
	cfg.set_value("settings", "map_titans_day", map_titans_day)
	cfg.set_value("settings", "map_titan_result", map_titan_result)
	cfg.set_value("settings", "titan_fight_cell", titan_fight_cell)
	cfg.set_value("settings", "map_enemies", map_enemies)
	cfg.set_value("settings", "map_enemies_day", map_enemies_day)
	cfg.set_value("settings", "map_enemy_result", map_enemy_result)
	cfg.set_value("settings", "enemy_fight_cell", enemy_fight_cell)
	cfg.set_value("settings", "hero_mutations", hero_mutations)
	cfg.set_value("settings", "wall_breaches", wall_breaches)
	cfg.set_value("settings", "wall_awake", wall_awake)
	cfg.set_value("settings", "tribes_status", tribes_status)
	cfg.set_value("settings", "city_raid_day", city_raid_day)
	cfg.set_value("settings", "memory_read", memory_read)
	cfg.set_value("settings", "micro_status", micro_status)
	cfg.set_value("settings", "human_status", human_status)
	cfg.set_value("settings", "infection", infection)
	cfg.set_value("settings", "codex_read", codex_read)
	cfg.set_value("settings", "micro_fight_id", micro_fight_id)
	cfg.set_value("settings", "human_fight_id", human_fight_id)
	cfg.set_value("settings", "era", era)
	cfg.set_value("settings", "daily_reward_index", daily_reward_index)
	cfg.set_value("settings", "quest_date", quest_date)
	cfg.set_value("settings", "quest_id", quest_id)
	cfg.set_value("settings", "quest_claimed", quest_claimed)
	cfg.set_value("settings", "hits_today", hits_today)
	cfg.set_value("settings", "catches_today", catches_today)
	cfg.set_value("settings", "golden_today", golden_today)
	cfg.set_value("settings", "runs_today", runs_today)
	cfg.set_value("settings", "earned_today", earned_today)
	cfg.set_value("settings", "unlocked_achievements", unlocked_achievements)
	cfg.set_value("settings", "endless_best_wave", endless_best_wave)
	cfg.set_value("settings", "endless_play_count", endless_play_count)
	cfg.set_value("settings", "best_score_total", best_score_total)
	cfg.set_value("settings", "leaderboard", leaderboard)
	cfg.set_value("settings", "player_name", player_name)

func is_avatar_owned(index: int) -> bool:
	return index in owned_avatars

func avatar_price(index: int) -> int:
	return 200 + index * 40

func buy_avatar(index: int) -> bool:
	var pr := avatar_price(index)
	if is_avatar_owned(index) or coins < pr:
		return false
	coins -= pr
	owned_avatars.append(index)
	save_settings()
	economy_changed.emit()
	return true

func unlock_arena_ach(id: String) -> bool:
	if id in arena_ach:
		return false
	arena_ach.append(id)
	save_settings()
	return true

func skin_set_price(indices: Array) -> int:
	var total := 0
	for i in indices:
		if not is_skin_owned(int(i)):
			total += Economy.skin_price(int(i))
	return int(float(total) * 0.8)

func buy_skin_set(indices: Array) -> bool:
	var pr := skin_set_price(indices)
	if pr <= 0 or coins < pr:
		return false
	coins -= pr
	for i in indices:
		if not is_skin_owned(int(i)):
			owned_skins.append(int(i))
	save_settings()
	economy_changed.emit()
	return true


func _migrate_save(from_v: int) -> void:
	# Каркас миграций: сюда добавляются шаги при изменении формата сохранений.
	if from_v == 0:
		pass
	Telemetry.event("save_migrated", {"from": from_v, "to": SAVE_VERSION})


# ===================== ВОССТАНОВЛЕНО 21.11 (кампания/трансмедиа/локации/цвета/экономика) =====================

var CAMPAIGN: Array = []
var transmedia: Dictionary = {}
var LOCATIONS: Array = []
var _dungeons_data: Dictionary = {}
var _levels_data: Dictionary = {}

var campaign_active: int = -1
var last_campaign_active: int = -1
var campaign_done: Array = []
var mission_beat: int = 0
var mission_beats: Array = []
var last_mode_scene: String = ""
var comic_chapter: int = 1
var last_win: bool = false
var pending_scene: String = ""
var narrative_node: String = ""
var frontier_mode: bool = false

var current_location: int = -1
var companion_id: int = 0
var continue_mode: String = ""
var secret_found_list: Array = []

var profession: String = ""
var profession_level: int = 0
var evo_points: int = 0
var evo_opened: Array = []
var season_points: int = 0
var season_claimed: Array = []
var class_battles: Dictionary = {}
var class_wins: Dictionary = {}
var run_scores: int = 0

var postfx_enabled: bool = true
var onboarding_done: bool = false
var skip_intro: bool = false

const SEASON_LEVELS := 20
const SEASON_POINTS_PER_LEVEL := 100
const EQUIPMENT_SLOTS := ["dmg", "hp", "speed", "score"]
const EVO := [
	{"id": "memory", "name": "Память", "desc": "Больше памяти", "cost": 100},
	{"id": "focus", "name": "Фокус", "desc": "Точность", "cost": 150},
	{"id": "vision", "name": "Зрение", "desc": "Видеть дальше", "cost": 200},
]
const UNIT_TYPES := [
	{"id": "worker", "name": "Рабочий", "desc": "Собирает ресурсы", "cost": 50},
	{"id": "melee", "name": "Боец", "desc": "Ближний бой", "cost": 100},
	{"id": "ranged", "name": "Стрелок", "desc": "Дальний бой", "cost": 150},
]
const ACCENTS := [
	Color(0.98, 0.72, 0.22),
	Color(0.30, 0.70, 0.55),
	Color(0.30, 0.55, 0.90),
]


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f:
		var data = JSON.parse_string(f.get_as_text())
		if data is Dictionary:
			return data
	return {}


func _load_content_data() -> void:
	if CAMPAIGN.is_empty():
		CAMPAIGN = _load_json("res://assets/data/game-levels.json").get("levels", [])
		transmedia = _load_json("res://assets/data/transmedia.json")
		LOCATIONS = _load_json("res://assets/data/locations.json").get("locations", [])
		_dungeons_data = _load_json("res://assets/data/dungeons.json")
		_levels_data = _load_json("res://assets/data/levels.json")
		for lv in CAMPAIGN:
			if not lv.has("ep"):
				lv["ep"] = lv.get("chapter", 1)
		for loc in LOCATIONS:
			if not loc.has("style"):
				loc["style"] = loc.get("stage", "forge")
			if not loc.has("desc"):
				loc["desc"] = loc.get("description", "")


func accent() -> Color:
	return Color(0.98, 0.72, 0.22)


func ui_bg_color() -> Color:
	return Color(0.05, 0.06, 0.10)


func ui_fg_color() -> Color:
	return Color(0.92, 0.93, 0.96)


func pack_asset(name: String, style: String = "") -> String:
	var st := style if style != "" else style_pack
	var p := "res://assets/images/packs/%s/%s" % [st, name]
	if ResourceLoader.exists(p):
		return p
	var pb := "res://assets/images/packs/base/%s" % name
	if ResourceLoader.exists(pb):
		return pb
	return "res://assets/images/" + name


func dungeons() -> Dictionary:
	return _dungeons_data


func levels() -> Dictionary:
	return _levels_data


func campaign_bg() -> String:
	return pack_asset("bg.jpg")


const MODE_BG := {
	"td": ["res://assets/backgrounds-web/bg-citadel.png", "res://assets/backgrounds-web/bg-city-ruins.png", "res://assets/backgrounds-web/bg-forge.png"],
	"arena": ["res://assets/maps-web/arena-01.png", "res://assets/backgrounds-web/bg-rift.png", "res://assets/backgrounds-web/bg-cosmos.png", "res://assets/backgrounds-web/bg-ice.png"],
	"campaign": ["res://assets/maps-web/campaign-field-01.png", "res://assets/backgrounds-web/map-imperia-v5.png", "res://assets/backgrounds-web/bg-forest.png", "res://assets/backgrounds-web/bg-sea.png"],
	"rts": ["res://assets/maps-web/td-battlefield-01.png", "res://assets/backgrounds-web/bg-desert.png", "res://assets/backgrounds-web/bg-citadel.png"],
	"survival": ["res://assets/maps-web/survival-forest-01.png", "res://assets/backgrounds-web/bg-forest.png", "res://assets/backgrounds-web/bg-ice.png"],
	"duel": ["res://assets/maps-web/duel-pit-01.png", "res://assets/backgrounds-web/bg-market.png", "res://assets/backgrounds-web/bg-rift.png"],
	"target": ["res://assets/maps-web/target-range-01.png", "res://assets/backgrounds-web/bg-forge.png"],
	"dungeon": ["res://assets/maps-web/dungeon-01.png", "res://assets/backgrounds-web/bg-cosmos.png"],
	"adventure": ["res://assets/maps-web/adventure-valley-01.png", "res://assets/backgrounds-web/bg-forest.png"],
}


## Случайный фон для конкретного режима: карта режима идёт с двойным весом.
func mode_bg_for(mode: String) -> String:
	var pool: Array = []
	var variants: Array = MODE_BG.get(mode, [])
	for i in variants.size():
		var p := str(variants[i])
		if not ResourceLoader.exists(p):
			continue
		pool.append(p)
		if i == 0:
			pool.append(p)
	if pool.is_empty():
		return mode_bg()
	return str(pool[randi() % pool.size()])


## Общий случайный фон (для экранов без своего режима) — только фоны, без карт режимов,
## чтобы одна и та же карта не всплывала везде.
func mode_bg() -> String:
	var pool: Array = []
	for k in MODE_BG.keys():
		var variants: Array = MODE_BG[k]
		for v in variants:
			var p := str(v)
			if p.find("/maps-web/") >= 0:
				continue
			if ResourceLoader.exists(p):
				pool.append(p)
	if pool.is_empty():
		return pack_asset("bg.jpg")
	return str(pool[randi() % pool.size()])


func chapter_index() -> int:
	return campaign_active


## Отметить заход сегодняшнего дня и обновить серию (дни подряд).
func record_login() -> void:
	var now := int(Time.get_unix_time_from_system())
	var today := now / 86400
	var last := last_login_unix / 86400
	if today == last:
		return
	if today == last + 1:
		login_streak += 1
	else:
		login_streak = 1
	last_login_unix = now
	save_settings()


## Название текущей главы кампании (для шапки экрана Империи).
func chapter_name() -> String:
	if CAMPAIGN.is_empty():
		return ""
	var i := clampi(chapter_index(), 0, CAMPAIGN.size() - 1)
	return str(CAMPAIGN[i].get("title", ""))


func campaign_done_count() -> int:
	return campaign_done.size()


func campaign_unlocked(i: int) -> bool:
	if i <= 0:
		return true
	return (i - 1) in campaign_done


func campaign_launch(idx: int) -> void:
	campaign_active = idx
	last_campaign_active = idx
	save_settings()


func campaign_win() -> void:
	if campaign_active >= 0 and campaign_active not in campaign_done:
		campaign_done.append(campaign_active)
	last_win = true
	save_settings()


func location_sub() -> String:
	return ""


func location_node() -> String:
	return "forge"


func location_total(i: int) -> int:
	return 0


func location_unlocked(i: int) -> bool:
	return true


func location_levels_done(i: int) -> int:
	return 0


func set_location(idx: int) -> void:
	current_location = idx


func ending_for(i: int) -> String:
	return "none"


func unit_level(uid: String) -> int:
	return 1


func unit_hire_cost(uid: String) -> int:
	for u in UNIT_TYPES:
		if u.get("id", "") == uid:
			return int(u.get("cost", 100))
	return 100


func hire_unit(uid: String) -> bool:
	return true


func item_level(iid: String) -> int:
	return int(glyph_levels.get(iid, 1))


func upgrade_cost(iid: String) -> int:
	return 100


func upgrade_item(iid: String) -> bool:
	return true


func spend_shards(n: int) -> bool:
	if shards >= n:
		shards -= n
		save_settings()
		return true
	return false


func equipment_mult(stat: String) -> float:
	return 1.0


func evo_add(n: int) -> void:
	evo_points += n
	save_settings()


func evo_open(idx: int) -> bool:
	if idx < 0 or idx >= EVO.size() or idx in evo_opened:
		return false
	var c: int = int(EVO[idx].get("cost", 0))
	if evo_points >= c:
		evo_points -= c
		evo_opened.append(idx)
		save_settings()
		return true
	return false


func evo_can_open(i: int) -> bool:
	if i in evo_opened:
		return false
	return evo_points >= int(EVO[i].get("cost", 0))


func evo_unlocked(i: int) -> bool:
	return i in evo_opened


func evo_progress(i: int) -> float:
	return 1.0 if i in evo_opened else 0.0


func season_level() -> int:
	return season_points / SEASON_POINTS_PER_LEVEL


func season_claim_level(lv: int) -> bool:
	if lv in season_claimed or lv > season_level():
		return false
	season_claimed.append(lv)
	coins += 50
	save_settings()
	return true


func daily_challenges() -> Array:
	return []


func daily_ch_progress(item: Dictionary) -> int:
	return 0


## Сколько ежедневных испытаний готово к получению (для индикатора в меню).
func daily_ready_count() -> int:
	var n := 0
	for item in daily_challenges():
		if bool(item.get("claimed", false)):
			continue
		if daily_ch_progress(item) >= int(item.get("target", 0)):
			n += 1
	return n


func claim_daily_challenge(cid: String) -> bool:
	return true


func fortune_available() -> bool:
	return true


func claim_fortune() -> Dictionary:
	return {"coins": 0}


func secret_found(id: String) -> bool:
	return id in secret_found_list


func try_secret(code: String) -> Dictionary:
	return {"ok": false}


func grant_secret(id: String) -> Dictionary:
	if id not in secret_found_list:
		secret_found_list.append(id)
	return {"ok": true, "id": id}


func is_strategy_unlocked() -> bool:
	return true


func mode_has(key: String) -> bool:
	return _levels_data.has(key)


func mode_load(key: String) -> Dictionary:
	var d = _levels_data.get(key)
	if d is Dictionary:
		return d
	return {}


func mode_save(key: String, data: Dictionary) -> void:
	pass


func show_outro(win: bool) -> void:
	last_win = win


func show_victory(caller: Node, text: String) -> void:
	pass


func ensure_player_id() -> String:
	return "player"


func purchase_iap(id: String) -> void:
	pass


func reload_content() -> void:
	_load_content_data()


# ---- настройки экрана/доступности и профиль (восстановлено из истории) ----


var btn_side := "right"
var haptics_level := 1
var theme_light := false
var damage_numbers := true
var swipe_sens := 1
var ui_alpha := 1.0
var big_text := false
var high_contrast := false
var accent_index := 0
var btn_scale_index := 1
var armor_palette := 0


func swipe_name() -> String:
	return ["Свайп", "Стик", "Кнопки"][clampi(swipe_sens, 0, 2)]


func toggle_postfx() -> void:
	postfx_enabled = not postfx_enabled
	save_settings()


func export_profile_to_downloads() -> String:
	if OS.get_name() == "Web":
		return ""
	if not FileAccess.file_exists(SAVE_PATH):
		save_settings()
	var data := FileAccess.get_file_as_bytes(SAVE_PATH)
	if data.is_empty():
		return ""
	var dl := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if dl.is_empty():
		return ""
	var dst := dl.path_join("boomerangknife-profile.cfg")
	var f := FileAccess.open(dst, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_buffer(data)
	f.close()
	return dst


func import_profile(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var data := FileAccess.get_file_as_bytes(path)
	if data.is_empty():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(data)
	f.close()
	load_settings()
	return true


func reset_modes_only() -> void:
	selected_modes.clear()
	owned_modes.clear()
	save_settings()


func reset_all() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	load_settings()

## ---- активация режимов: единственная точка правды ----
## scene (без .tscn) -> открыт ли режим для игрока
const MODE_STATUS := {
	"mob_arena": true,
	"td": true,
	"rts": true,
	"game": true,
	"survival": true,
	"duel": true,
	"quiz": true,
	"editor": false,
	"dungeons": true,
	"net_screen": false,
	"campaign": true,
}


func mode_enabled(scene_name: String) -> bool:
	return bool(MODE_STATUS.get(scene_name, true))

## ---- перки-моды: единственная правда для магазина и геймплея ----
const MODE_PERKS := {
	"sturdy":   {"label": "Упорство",     "desc": "+1 жизнь",                "price": 160, "unlock_level": 1},
	"swift":    {"label": "Молниеносный", "desc": "Нож летит на 25% быстрее", "price": 240, "unlock_level": 3},
	"scorpion": {"label": "Скорпион",     "desc": "Множитель каждые 2 удара", "price": 320, "unlock_level": 5},
	"greed":    {"label": "Жадность",     "desc": "+50% очков за попадание",  "price": 400, "unlock_level": 8},
	"double":   {"label": "Удвоение",     "desc": "Попадание = 2 сегмента",   "price": 480, "unlock_level": 11},
	"regen":    {"label": "Регенерация",  "desc": "+1 жизнь при возврате",   "price": 560, "unlock_level": 14},
}


func perk_price(key: String) -> int:
	return int(MODE_PERKS.get(key, {}).get("price", 0))

## ---- КАРТА ИМПЕРИИ: участки (10x10 рабочих клеток по 120 м = 1.2 км район) ----
const REGION_CELLS := 10
const REGION_CELL_M := 120.0

var regions: Dictionary = {}      # "x,y" -> {type, owner, poi}
var region_origin := Vector2i(0, 0)
var region_poi: Array = []        # точки интереса из assets/data/regions_poi.json
var region_poi_icons: Dictionary = {}
var route_done: Dictionary = {}       # "point_id" -> Array пройденных mode id
var route_quests_claimed: Array = []  # id точек, у которых квест забран
var route_last: Dictionary = {}       # {"point": id, "mode": id} — последний запущенный режим
var _route_cache: Dictionary = {}
var map_choice: Dictionary = {}       # kind -> индекс выбранной карты (см. assets/data/maps.json)
var _maps_cache: Dictionary = {}
var target_level := 1                 # текущий/максимальный открытый уровень «Мишени»
var target_stars: Dictionary = {}     # номер уровня -> лучшие звёзды (1..3)
var quiz_best_streak := 0             # лучшая серия верных ответов
var quiz_runs := 0                    # сколько забегов испытания сыграно
var tournament: Dictionary = {}       # турнирная сетка (8 бойцов)
var tournament_pending: Dictionary = {}  # результат последнего боя игрока
var faction_rep: Dictionary = {}      # id фракции -> репутация
var city: Dictionary = {}             # город-хаб: ресурсы, постройки, задачи
var _city_cache: Dictionary = {}
var _citizens_cache: Dictionary = {}
var _titans_cache: Dictionary = {}
var map_titans: Dictionary = {}       # "x,y" -> титан на карте мира
var map_titans_day := ""              # дата спавна (обновление раз в день)
var map_titan_result: Dictionary = {} # {"cell": "x,y", "win": bool}
var titan_fight_cell := ""            # какую клетку бьём в PvP
var map_enemies: Dictionary = {}      # "x,y" -> враг (жуки/полузвери/полукровки)
var map_enemies_day := ""
var map_enemy_result: Dictionary = {}
var enemy_fight_cell := ""

var hero_mutations: Array = []        # мутации героя (с особых титанов)
var wall_breaches := 0                # прорывы слоя (копятся)
var wall_awake: Array = []            # id проснувшихся колоссов
var tribes_status: Dictionary = {}     # id племени -> "дикое"/"служит"
var city_raid_day := ""                # день последней проверки набега
var memory_read: Array = []           # прочитанные хроники
var _memory_cache: Dictionary = {}
var _microworlds_cache: Dictionary = {}
var micro_status: Dictionary = {}   # id -> стадия 0..2
var human_status: Dictionary = {}   # id точки -> стадия 0..2
var infection := 0                  # заражение (0..100)
var micro_fight_id := ""            # племя, за которое идёт бой
var human_fight_id := ""            # людская точка, за которую идёт бой
var city_fight_return := false      # вернуть в город после боя
var codex_read: Array = []           # изученные статьи полевого справочника
var quiz_filter_vol := ""            # том для проверки (пусто — общий квиз)
var _codex_cache: Dictionary = {}
var _volumes_cache: Dictionary = {}
var era := 0                        # эра восхождения (см. assets/data/eras.json)
var _eras_cache: Dictionary = {}
var _factions_cache: Dictionary = {}


## Первичная раскладка участков активной области (детерминированная, без рандома).
func regions_init() -> void:
	if not regions.is_empty():
		return
	for x in REGION_CELLS:
		for y in REGION_CELLS:
			var kind := "land"
			if x == 4 and y == 4:
				kind = "center"
			elif (x + y) % 7 == 0:
				kind = "forest"
			elif (x * y) % 11 == 0:
				kind = "rock"
			elif x == 0 or y == REGION_CELLS - 1:
				kind = "road"
			regions["%d,%d" % [x, y]] = {"type": kind, "owner": "none", "poi": ""}
	save_settings()


func region_at(x: int, y: int) -> Dictionary:
	return regions.get("%d,%d" % [x, y], {})


func region_owner_name(x: int, y: int) -> String:
	return str(region_at(x, y).get("owner", "none"))


## ---- ТОЧКИ ИНТЕРЕСА (POI) НА КАРТЕ ----
## Реестр статичен: assets/data/regions_poi.json. Каждая точка привязана к участку
## сетки и открывается по числу пройденных глав (required_chapter).

func region_poi_load() -> void:
	if not region_poi.is_empty():
		return
	var data := _load_json("res://assets/data/regions_poi.json")
	region_poi = data.get("poi", [])
	region_poi_icons = data.get("icons", {})
	for p in region_poi:
		var key := str(p.get("region", ""))
		if regions.has(key):
			regions[key]["poi"] = str(p.get("id", ""))


func region_poi_at(x: int, y: int) -> Array:
	var out: Array = []
	var key := "%d,%d" % [x, y]
	for p in region_poi:
		if str(p.get("region", "")) == key:
			out.append(p)
	return out


func region_poi_by_id(id: String) -> Dictionary:
	for p in region_poi:
		if str(p.get("id", "")) == id:
			return p
	return {}


## Точка открыта, если пройдено достаточно глав (глава 1 доступна с самого начала).
func region_poi_unlocked(p: Dictionary) -> bool:
	return campaign_done_count() + 1 >= int(p.get("required_chapter", 1))


func region_poi_icon(p: Dictionary) -> String:
	var name := str(p.get("type", "shop"))
	return str(region_poi_icons.get(name, "settlement"))


## Полоса карты (сезон I..V) для топо-подложки; сезон задан у точки или по колонке x.
func region_season(x: int, y: int) -> int:
	for p in region_poi_at(x, y):
		return int(p.get("season", 1))
	if x < 2:
		return 1
	if x < 4:
		return 2
	if x < 6:
		return 3
	if x < 8:
		return 4
	return 5


# ---- ВОССТАНОВЛЕНО 23.11: потерянные при рефакторинге члены GameState ----
# На них ссылаются empire.gd, daily_rewards.gd, objectives_screen.gd, screen_flow.gd, duel.gd.
const SLOT_COUNT := 3
var tracker: Dictionary = {}
var chest_day := ""
var training_mode := false
var best_rush_waves := 0
var best_survival_waves := 0
var chapter_quest := ""

const TRACKER_GROUPS := [
	{
		"name": "БОЙ",
		"items": [
			{"key": "arena_waves", "label": "Волн в арене", "target": 10},
			{"key": "campaign_levels", "label": "Уровней кампании", "target": 8},
			{"key": "boss_kills", "label": "Боссов побеждено", "target": 3},
		],
	},
	{
		"name": "РАЗВИТИЕ",
		"items": [
			{"key": "shop_buys", "label": "Покупок в магазине", "target": 5},
			{"key": "items_upgraded", "label": "Улучшений предметов", "target": 3},
			{"key": "classes_used", "label": "Классов опробовано", "target": 3},
		],
	},
	{
		"name": "СООБЩЕСТВО",
		"items": [
			{"key": "reviews_written", "label": "Отзывов оставлено", "target": 1},
			{"key": "daily_arena", "label": "Сыграно в арене", "target": 3},
		],
	},
	{
		"name": "ЕЖЕДНЕВНО",
		"items": [
			{"key": "daily_claim", "label": "Ежедневная награда", "target": 1},
			{"key": "daily_spin", "label": "Рулетка", "target": 1},
			{"key": "daily_arena", "label": "Бой в арене", "target": 1},
		],
	},
]


func today_key() -> String:
	return Time.get_date_string_from_system()


func track_value(key: String) -> int:
	return int(tracker.get(key, 0))


func track(key: String, amount: int = 1) -> void:
	tracker[key] = int(tracker.get(key, 0)) + amount
	save_settings()


func tracker_progress() -> Array:
	var out: Array = []
	for g in TRACKER_GROUPS:
		var rows: Array = []
		var done_count := 0
		for it in g["items"]:
			var val: int = track_value(str(it["key"]))
			var target: int = int(it["target"])
			if val >= target:
				done_count += 1
			rows.append({"label": str(it["label"]), "value": mini(val, target), "target": target})
		out.append({"name": str(g["name"]), "rows": rows, "done": done_count, "total": rows.size()})
	return out


func chest_available() -> bool:
	return chest_day != today_key()


func claim_chest() -> Dictionary:
	if not chest_available():
		return {}
	chest_day = today_key()
	var roll := randi() % 3
	var rew := {}
	if roll == 0:
		add_coins(120)
		rew = {"kind": "coins", "amount": 120}
	elif roll == 1:
		crystals += 3
		rew = {"kind": "crystals", "amount": 3}
	else:
		add_coins(60)
		crystals += 1
		rew = {"kind": "mix", "amount": 61}
	save_settings()
	return rew


func season_days_left() -> int:
	var day_index: int = int(int(Time.get_unix_time_from_system()) / 86400)
	return 30 - (day_index % 30)


func ad_reset_in_text() -> String:
	var now := Time.get_datetime_dict_from_system()
	var secs: int = int(now["hour"]) * 3600 + int(now["minute"]) * 60 + int(now["second"])
	var left: int = 86400 - secs
	var h: int = left / 3600
	var m: int = (left % 3600) / 60
	return "%02d:%02d" % [h, m]


func exit_target() -> String:
	if last_campaign_active >= 0:
		if not mission_beats.is_empty():
			return "res://scenes/mission.tscn"
		return "res://scenes/campaign.tscn"
	return "res://scenes/main_menu.tscn"


func save_slot(slot: int) -> void:
	if slot < 0 or slot >= SLOT_COUNT:
		return
	var f := FileAccess.open("user://slot_%d.cfg" % slot, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(dump_settings_text())
	f.close()


func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists("user://slot_%d.cfg" % slot)


func load_slot(slot: int) -> bool:
	var p := "user://slot_%d.cfg" % slot
	if not FileAccess.file_exists(p):
		return false
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return false
	var text := f.get_as_text()
	f.close()
	var cfg := ConfigFile.new()
	if cfg.parse(text) != OK:
		return false
	cfg.save(SAVE_PATH)
	load_settings()
	settings_changed.emit()
	return true


func slot_summary(slot: int) -> String:
	if not slot_exists(slot):
		return "Пусто"
	var f := FileAccess.open("user://slot_%d.cfg" % slot, FileAccess.READ)
	if f == null:
		return "Пусто"
	var cfg := ConfigFile.new()
	if cfg.parse(f.get_as_text()) != OK:
		return "Пусто"
	var lvl := int(cfg.get_value("settings", "player_level", 1))
	var coins := int(cfg.get_value("settings", "coins", 0))
	return "Уровень %d · Монет %d" % [lvl, coins]


# ---- МАРШРУТ КАМПАНИИ: сезон -> точка -> режимы ----
# Данные: assets/data/campaign-route.json. Прогресс: route_done / route_quests_claimed.

func route_data() -> Dictionary:
	if not _route_cache.is_empty():
		return _route_cache
	_route_cache = _load_json("res://assets/data/campaign-route.json")
	return _route_cache


func route_seasons() -> Array:
	return route_data().get("seasons", [])


func route_kinds() -> Dictionary:
	return route_data().get("mode_kinds", {})


func route_season(idx: int) -> Dictionary:
	var arr := route_seasons()
	if idx < 0 or idx >= arr.size():
		return {}
	return arr[idx]


func route_point_by_id(pid: String) -> Dictionary:
	for s in route_seasons():
		for p in s.get("points", []):
			if str(p.get("id", "")) == pid:
				return p
	return {}


func route_mode_done(pid: String, mid: String) -> bool:
	var arr: Array = route_done.get(pid, [])
	return mid in arr


func route_mark(pid: String, mid: String) -> void:
	var arr: Array = route_done.get(pid, [])
	if not (mid in arr):
		arr.append(mid)
		route_done[pid] = arr
		save_settings()
		_queue_transition(pid, mid)


## После первого прохождения точки в главе — карточка перехода (караван).
func _queue_transition(pid: String, mid: String) -> void:
	if str(route_last.get("point", "")) != pid:
		return
	if str(route_last.get("mode", "")) != mid:
		return
	var ch := campaign_active + 1
	if ch <= 0:
		return
	var nid := ""
	var point := route_point_by_id(pid)
	var total: int = int(point.get("modes", []).size())
	var done := route_point_done(point)
	if done >= total and total > 0:
		if _is_last_point_of_season(pid):
			nid = "s%d_end" % _season_index_of_point(pid)
			if not _load_json("res://assets/data/narrative.json").get("nodes", {}).has(nid):
				nid = "season_end"
		else:
			var chs2: Array = point.get("chapters", [])
			var part2 := int(point.get("part", 0))
			if not chs2.is_empty() and part2 == 1:
				nid = "ch%02d_end" % int(chs2[0])
			elif not chs2.is_empty() and _load_json("res://assets/data/narrative.json").get("nodes", {}).has("ch%02d_b_start" % int(chs2[0])):
				nid = "point_end"
			elif not chs2.is_empty():
				nid = "ch%02d_end" % int(chs2[0])
			else:
				nid = "point_end"
			if not _load_json("res://assets/data/narrative.json").get("nodes", {}).has(nid):
				nid = "point_end"
	elif mid == "m1":
		nid = "beat_" + str(route_last.get("kind", ""))
	else:
		nid = "ch%02d_transition" % ch
	var narr := _load_json("res://assets/data/narrative.json")
	if not narr.get("nodes", {}).has(nid):
		return
	var st := _narr_state()
	var flags: Dictionary = st.get("flags", {})
	var key := "narr_%d_%s_%s" % [ch, pid, mid]
	if flags.has(key):
		return
	flags[key] = true
	st["flags"] = flags
	_narr_save(st)
	narrative_node = nid


func _season_index_of_point(pid: String) -> int:
	var seasons := route_seasons()
	for i in seasons.size():
		for p in seasons[i].get("points", []):
			if str(p.get("id", "")) == pid:
				return i
	return 0


func _is_last_point_of_season(pid: String) -> bool:
	for season in route_seasons():
		var pts: Array = season.get("points", [])
		if pts.is_empty():
			continue
		if str(pts[pts.size() - 1].get("id", "")) == pid:
			return true
	return false


func _narr_state() -> Dictionary:
	var p := "user://narrative_state.json"
	if not FileAccess.file_exists(p):
		return {"flags": {}, "items": {}, "trust": {}, "vars": {}}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return {"flags": {}, "items": {}, "trust": {}, "vars": {}}
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	return d if d is Dictionary else {"flags": {}, "items": {}, "trust": {}, "vars": {}}


func _narr_save(st: Dictionary) -> void:
	var f := FileAccess.open("user://narrative_state.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(st, "  "))
		f.close()


func route_point_done(point: Dictionary) -> int:
	var pid := str(point.get("id", ""))
	var arr: Array = route_done.get(pid, [])
	var n := 0
	for m in point.get("modes", []):
		if str(m.get("id", "")) in arr:
			n += 1
	return n


func route_point_total(point: Dictionary) -> int:
	return point.get("modes", []).size()


## Точка открыта: первая — всегда, следующая — когда предыдущая пройдена
## хотя бы на квестовый минимум (или полностью).
func route_point_unlocked(season_idx: int, point_idx: int) -> bool:
	var s := route_season(season_idx)
	if s.is_empty() or point_idx <= 0:
		return not s.is_empty()
	var prev: Dictionary = s["points"][point_idx - 1]
	var need := int(prev.get("quest", {}).get("need", route_point_total(prev)))
	return route_point_done(prev) >= mini(need, route_point_total(prev))


func route_quest_ready(point: Dictionary) -> bool:
	var pid := str(point.get("id", ""))
	if pid in route_quests_claimed:
		return false
	var need := int(point.get("quest", {}).get("need", 0))
	return need > 0 and route_point_done(point) >= need


func route_claim_quest(point: Dictionary) -> int:
	if not route_quest_ready(point):
		return 0
	var pid := str(point.get("id", ""))
	var reward := int(point.get("quest", {}).get("reward", 0))
	route_quests_claimed.append(pid)
	add_coins(reward)
	var pt2 := route_point_by_id(pid)
	add_faction_rep(str(pt2.get("faction", "")), 5)
	save_settings()
	return reward


## Запуск режима из маршрута: запоминаем точку/режим и открываем сцену.
func route_launch(pid: String, mode: Dictionary) -> bool:
	var kinds := route_kinds()
	var k := str(mode.get("kind", ""))
	var scene := str(kinds.get(k, {}).get("scene", ""))
	if scene == "" or not ResourceLoader.exists(scene):
		return false
	var pt := route_point_by_id(pid)
	add_faction_rep(str(pt.get("faction", "")), 2)
	route_last = {"point": pid, "mode": str(mode.get("id", "")), "kind": k}
	save_settings()
	var narr := _load_json("res://assets/data/narrative.json")
	var nodes: Dictionary = narr.get("nodes", {})
	var nid := ""
	if str(mode.get("id", "")) == "m1":
		if pid.begins_with("s0"):
			nid = "prologue_start"
		else:
			var pt2 := route_point_by_id(pid)
			var chs: Array = pt2.get("chapters", [])
			if not chs.is_empty():
				nid = "ch%02d_start" % int(chs[0])
				if int(pt2.get("part", 0)) == 1:
					nid = "ch%02d_b_start" % int(chs[0])
	if nid == "" or not nodes.has(nid):
		nid = k + "_start"
	if nodes.has(nid):
		pending_scene = scene
		narrative_node = nid
		get_tree().change_scene_to_file("res://scenes/narrative.tscn")
		return true
	get_tree().change_scene_to_file(scene)
	return true


# ---- ЭРЫ ВОСХОЖДЕНИЯ ----
func eras_data() -> Dictionary:
	if not _eras_cache.is_empty():
		return _eras_cache
	_eras_cache = _load_json("res://assets/data/eras.json")
	return _eras_cache


func era_list() -> Array:
	return eras_data().get("eras", [])


func era_current() -> Dictionary:
	var arr := era_list()
	if arr.is_empty():
		return {}
	return arr[clampi(era, 0, arr.size() - 1)]


func era_name() -> String:
	return str(era_current().get("name", ""))


func era_palette() -> Array:
	var out: Array = []
	for h in era_current().get("palette", []):
		out.append(Color(str(h)))
	return out


func era_accent() -> Color:
	var pal := era_palette()
	if pal.size() >= 2:
		return pal[1]
	return Color(0.85, 0.72, 0.4)


func era_ink() -> Color:
	var pal := era_palette()
	if pal.size() >= 3:
		return pal[2]
	return Color(0.07, 0.055, 0.04)


func era_next() -> Dictionary:
	var arr := era_list()
	var i := era + 1
	if i < 0 or i >= arr.size():
		return {}
	return arr[i]


## Переход эры требует город нужного тира и знаний (наука/память).
func era_can_advance() -> bool:
	var nx := era_next()
	if nx.is_empty():
		return false
	var st := city_state()
	if int(st.get("tier", 0)) < int(nx.get("city_tier", 99)):
		return false
	return int(st.get("res", {}).get("knowledge", 0)) >= int(nx.get("knowledge", 0))


func era_advance() -> bool:
	if not era_can_advance():
		return false
	var st := city_state()
	st["res"]["knowledge"] = int(st["res"].get("knowledge", 0)) - int(era_next().get("knowledge", 0))
	era += 1
	save_settings()
	return true


# ---- МИКРОМИРЫ (жуки/полузвери/полукровки/племена) ----
func microworlds_data() -> Dictionary:
	if not _microworlds_cache.is_empty():
		return _microworlds_cache
	_microworlds_cache = _load_json("res://assets/data/microworlds.json")
	return _microworlds_cache


func micro_groups() -> Array:
	return microworlds_data().get("groups", [])


func micro_stages() -> Array:
	return microworlds_data().get("stages", ["дикое", "вассал", "интегрировано"])


func micro_stage(id: String) -> int:
	return clampi(int(micro_status.get(id, 0)), 0, 2)


func micro_stage_name(id: String) -> String:
	var arr := micro_stages()
	return str(arr[micro_stage(id)]) if not arr.is_empty() else ""


func codex_data() -> Dictionary:
	if not _codex_cache.is_empty():
		return _codex_cache
	_codex_cache = _load_json("res://assets/data/survival-codex.json")
	return _codex_cache


func codex_volumes() -> Array:
	if not _volumes_cache.is_empty():
		return _volumes_cache.get("volumes", [])
	_volumes_cache = _load_json("res://assets/data/codex-volumes.json")
	return _volumes_cache.get("volumes", [])


func codex_volume(id: String) -> Dictionary:
	for v in codex_volumes():
		if str(v.get("id", "")) == id:
			return v
	return {}


func codex_volume_complete(id: String) -> bool:
	var v := codex_volume(id)
	if v.is_empty():
		return false
	var chapters: Array = v.get("chapters", [])
	if chapters.is_empty():
		return false
	for ch in chapters:
		if not codex_is_read(str(ch.get("id", ""))):
			return false
	return true


## Множитель механики за изученные тома (только полностью изученные).
func codex_mult(key: String, base: float = 1.0) -> float:
	var m := base
	for v in codex_volumes():
		if not codex_volume_complete(str(v.get("id", ""))):
			continue
		var eff: Dictionary = v.get("effect", {})
		if eff.has(key):
			m *= float(eff[key])
	return m


func codex_entries() -> Array:
	return codex_data().get("entries", [])


func codex_is_read(id: String) -> bool:
	return id in codex_read


func codex_read_entry(id: String) -> int:
	if codex_is_read(id):
		return 0
	codex_read.append(id)
	var st := city_state()
	st["res"]["knowledge"] = int(st["res"].get("knowledge", 0)) + 2
	save_settings()
	return 2


func infection_heal() -> bool:
	var st := city_state()
	var cost := int(round(5.0 * codex_mult("heal", 1.0)))
	if int(st["res"].get("knowledge", 0)) < cost:
		return false
	st["res"]["knowledge"] = int(st["res"]["knowledge"]) - cost
	infection = maxi(0, infection - 50)
	save_settings()
	return true


## Итог боя за племя/точку: победа двигает этап, поражение — ничего.
func fight_resolve(win: bool) -> void:
	if micro_fight_id != "" and win:
		var st := micro_stage(micro_fight_id)
		if st == 0:
			micro_status[micro_fight_id] = 1
	micro_fight_id = ""
	if human_fight_id != "" and win:
		human_advance(human_fight_id)
	human_fight_id = ""
	save_settings()


func human_sites() -> Array:
	return microworlds_data().get("human_sites", [])


func human_stages() -> Array:
	return microworlds_data().get("human_stages", ["нейтрально", "союз", "под управлением"])


func human_site_at(x: int, y: int) -> Dictionary:
	for s in human_sites():
		var cell: Array = s.get("cell", [])
		if cell.size() == 2 and int(cell[0]) == x and int(cell[1]) == y:
			return s
	return {}


func human_stage(id: String) -> int:
	return clampi(int(human_status.get(id, 0)), 0, 2)


func human_stage_name(id: String) -> String:
	var arr := human_stages()
	return str(arr[human_stage(id)]) if not arr.is_empty() else ""


func human_advance(id: String) -> bool:
	if id == "":
		return false
	var st := human_stage(id)
	if st >= 2:
		return false
	human_status[id] = st + 1
	save_settings()
	return true


func micro_advance(id: String) -> bool:
	if id == "":
		return false
	var st := micro_stage(id)
	if st >= 2:
		return false
	micro_status[id] = st + 1
	save_settings()
	return true


# ---- ЛИНИЯ «ПАМЯТЬ» ----
func memory_data() -> Dictionary:
	if not _memory_cache.is_empty():
		return _memory_cache
	_memory_cache = _load_json("res://assets/data/memory.json")
	return _memory_cache


func memory_entries() -> Array:
	return memory_data().get("entries", [])


func memory_missions() -> Array:
	return memory_data().get("missions", [])


func memory_is_read(id: String) -> bool:
	return id in memory_read


func memory_read_entry(id: String) -> int:
	if memory_is_read(id):
		return 0
	var reward := 2
	for e in memory_entries():
		if str(e.get("id", "")) == id:
			break
	memory_read.append(id)
	var st := city_state()
	st["res"]["knowledge"] = int(st["res"].get("knowledge", 0)) + reward
	save_settings()
	return reward


# ---- ГОРОД-ХАБ (idle): постройки и экспедиции по реальному времени ----
func city_data() -> Dictionary:
	if not _city_cache.is_empty():
		return _city_cache
	_city_cache = _load_json("res://assets/data/city.json")
	return _city_cache


func _city_default() -> Dictionary:
	return {
		"tier": 0,
		"res": city_data().get("start_res", {"wood": 60, "stone": 40, "food": 30, "knowledge": 0}).duplicate(true),
		"people": 4,
		"buildings": [],   # {id, ends_at}
		"missions": [],    # {id, ends_at}
		"log": [],         # что готово (оффлайн)
		"built": {},       # id -> сколько раз построено
		"citizens": _citizens_starter(),
		"sim_at": city_now(),
	}


func city_state() -> Dictionary:
	if city.is_empty():
		city = _city_default()
	return city


func city_now() -> int:
	return int(Time.get_unix_time_from_system())


func city_building_def(id: String) -> Dictionary:
	for b in city_data().get("buildings", []):
		if str(b.get("id", "")) == id:
			return b
	return {}


func city_mission_def(id: String) -> Dictionary:
	for m in city_data().get("missions", []):
		if str(m.get("id", "")) == id:
			return m
	return {}


func titans_data() -> Dictionary:
	if not _titans_cache.is_empty():
		return _titans_cache
	_titans_cache = _load_json("res://assets/data/titans.json")
	return _titans_cache


## Раз в сутки на карте появляются бродячие титаны (малые/средние/редко особые).
func map_titans_refresh() -> void:
	var today := Time.get_date_string_from_system()
	if map_titans_day == today and not map_titans.is_empty():
		return
	map_titans_day = today
	map_titans = {}
	var classes := ["small", "small", "medium", "medium"]
	if randi() % 5 == 0:
		classes.append("special")
	for _i in classes.size():
		for _try in 20:
			var x := randi() % REGION_CELLS
			var y := randi() % REGION_CELLS
			if x == 4 and y == 4:
				continue
			var key := "%d,%d" % [x, y]
			if map_titans.has(key):
				continue
			map_titans[key] = _make_map_titan(str(classes[_i]))
			break
	save_settings()


func _make_map_titan(cls: String) -> Dictionary:
	var hp := 80
	var strength := 0.8
	var name := "Отродье"
	if cls == "medium":
		hp = 220
		strength = 1.0
		name = "Средний титан"
	elif cls == "special":
		hp = 600
		strength = 1.2
		var sp := titan_special()
		if not sp.is_empty():
			var s: Dictionary = sp[randi() % sp.size()]
			name = str(s.get("name", name))
	return {"class": cls, "name": name, "hp": hp, "strength": strength}


## Раз в сутки на карте появляются стаи/рои/отряды врагов.
func map_enemies_refresh() -> void:
	var today := Time.get_date_string_from_system()
	if map_enemies_day == today and not map_enemies.is_empty():
		return
	map_enemies_day = today
	map_enemies = {}
	var pool := titan_enemies()
	if pool.is_empty():
		return
	for _i in 3:
		for _try in 20:
			var x := randi() % REGION_CELLS
			var y := randi() % REGION_CELLS
			if x == 4 and y == 4:
				continue
			var key := "%d,%d" % [x, y]
			if map_enemies.has(key) or map_titans.has(key):
				continue
			var e: Dictionary = pool[randi() % pool.size()]
			map_enemies[key] = {
				"id": str(e.get("id", "")), "name": str(e.get("name", "")),
				"type": str(e.get("type", "")), "hp": int(e.get("hp", 60)),
				"strength": 0.7 + 0.1 * int(e.get("threat", 1)),
			}
			break
	save_settings()


func map_enemy_at(x: int, y: int) -> Dictionary:
	return map_enemies.get("%d,%d" % [x, y], {})


func map_enemy_resolve(cell: String, win: bool) -> void:
	if not map_enemies.has(cell):
		return
	var edata: Dictionary = map_enemies[cell]
	if win:
		add_coins(40)
		if str(edata.get("id", "")) == "kabane":
			infection = mini(100, infection + 30)
			log_event("Заражение: +30% (кабане)")
	else:
		coins = maxi(0, coins - 10)
	map_enemies.erase(cell)
	save_settings()


func map_titan_at(x: int, y: int) -> Dictionary:
	return map_titans.get("%d,%d" % [x, y], {})


const MUTATION_BONUS := {
	"пепел": {"dmg": 2.0}, "лёд": {"hp": 6.0}, "камень": {"hp": 10.0},
	"ток": {"dmg": 1.0}, "тьма": {"memory": 8.0}, "скорость": {"speed": 0.06},
	"ветер": {"speed": 0.04}, "коррозия": {"dmg": 1.5}, "мрак": {"memory": 6.0},
	"ярость": {"hp": 4.0}, "хрупкость": {"crit": 0.03}, "древность": {"memory": 10.0},
}


func add_mutation(sp: Dictionary) -> bool:
	var name := str(sp.get("name", ""))
	for m in hero_mutations:
		if str(m.get("name", "")) == name:
			return false
	hero_mutations.append({
		"name": name, "element": str(sp.get("element", "")), "mutation": str(sp.get("mutation", ""))
	})
	save_settings()
	return true


func mutation_bonus() -> Dictionary:
	var out := {"hp": 0.0, "dmg": 0.0, "speed": 0.0, "memory": 0.0, "crit": 0.0}
	for m in hero_mutations:
		var el := str(m.get("element", ""))
		for k in MUTATION_BONUS.get(el, {}).keys():
			out[k] = float(out.get(k, 0.0)) + float(MUTATION_BONUS[el][k])
	return out


func _special_by_name(name: String) -> Dictionary:
	for sp in titan_special():
		if str(sp.get("name", "")) == name:
			return sp
	return {}


func map_titan_resolve(cell: String, win: bool) -> void:
	if not map_titans.has(cell):
		return
	var titan: Dictionary = map_titans[cell]
	if win:
		add_coins(60)
		if str(titan.get("class", "")) == "special" and randf() < 0.6:
			var sp := _special_by_name(str(titan.get("name", "")))
			if add_mutation(sp):
				log_event("Мутация: " + str(sp.get("name", "")))
	elif randi() % 2 == 0:
		coins = maxi(0, coins - 20)
	map_titans.erase(cell)
	save_settings()


func log_event(text: String) -> void:
	var st := city_state()
	if not st.has("log"):
		st["log"] = []
	st["log"].append({"kind": "event", "name": text})


func titan_classes() -> Array:
	return titans_data().get("classes", [])


## Сезон кампании (1..5 сейчас, 6+ — новые территории, 12+ — колоссы).
func campaign_season() -> int:
	return clampi(1 + chapter_index() / 8, 1, 12)


func outer_ring_unlocked() -> bool:
	return campaign_season() >= int(titans_data().get("rules", {}).get("outer_ring_access_season", 6))


func colossi_allowed() -> bool:
	return campaign_season() >= int(titans_data().get("rules", {}).get("colossi_wake_season", 12))


func titan_tribes() -> Array:
	return titans_data().get("tribes", [])


func titan_wild_spawns() -> Array:
	return titans_data().get("wild_spawns", [])


func titan_enemies() -> Array:
	return titans_data().get("enemies", [])


func tribe_status(id: String) -> String:
	return str(tribes_status.get(id, "дикое"))


func tribe_serve(id: String) -> bool:
	if not outer_ring_unlocked():
		return false
	tribes_status[id] = "служит"
	save_settings()
	return true


func titan_special() -> Array:
	return titans_data().get("special", [])


func titan_wall() -> Array:
	return titans_data().get("wall", [])


func _city_slot_def() -> Dictionary:
	return city_data().get("slots", {})


func city_slots_total() -> int:
	var per: Dictionary = _city_slot_def().get("per_tier", {})
	return int(per.get(str(int(city_state().get("tier", 0))), per.get("0", 6)))


func city_slots_core() -> int:
	var per: Dictionary = _city_slot_def().get("core_per_tier", {})
	return int(per.get(str(int(city_state().get("tier", 0))), per.get("0", 2)))


func _building_class(id: String) -> String:
	return str(city_building_def(id).get("class", "production"))


func city_slots_used() -> int:
	var st := city_state()
	var n := 0
	for k in st.get("built", {}).keys():
		n += int(st["built"][k])
	n += st.get("buildings", []).size()
	return n


func city_slots_used_core() -> int:
	var st := city_state()
	var n := 0
	for k in st.get("built", {}).keys():
		if _building_class(str(k)) in ["life", "science", "military"]:
			n += int(st["built"][k])
	for b in st.get("buildings", []):
		if _building_class(str(b.get("id", ""))) in ["life", "science", "military"]:
			n += 1
	return n


func city_slot_free(id: String) -> bool:
	if _building_class(id) in ["life", "science", "military"]:
		return city_slots_used_core() < city_slots_core()
	return city_slots_used() < city_slots_total()


func city_has_res(cost: Dictionary) -> bool:
	var st := city_state()
	for k in cost.keys():
		if int(st["res"].get(k, 0)) < int(cost[k]):
			return false
	return true


func city_pay(cost: Dictionary) -> void:
	var st := city_state()
	for k in cost.keys():
		st["res"][k] = int(st["res"].get(k, 0)) - int(cost[k])


## Старт постройки: списываем ресурсы, ставим реальное время окончания.
func city_start_building(id: String) -> bool:
	var b := city_building_def(id)
	if b.is_empty():
		return false
	var st := city_state()
	for cur in st["buildings"]:
		if str(cur.get("id", "")) == id:
			return false
	var cost: Dictionary = b.get("cost", {})
	if not city_has_res(cost):
		return false
	if not city_slot_free(id):
		return false
	city_pay(cost)
	st["buildings"].append({"id": id, "ends_at": city_now() + int(b.get("time_min", 10)) * 60})
	save_settings()
	return true


func city_start_mission(id: String) -> bool:
	var m := city_mission_def(id)
	if m.is_empty():
		return false
	var st := city_state()
	var need := int(m.get("cost", {}).get("people", 1))
	if int(st.get("people", 0)) < need:
		return false
	var mult := 0.9 if int(st.get("built", {}).get("roads", 0)) > 0 else 1.0
	st["missions"].append({"id": id, "ends_at": city_now() + int(round(int(m.get("time_min", 5)) * 60 * mult))})
	save_settings()
	return true


## Завершение задач по времени (в т.ч. оффлайн). Возвращает список готовых.
func city_tick() -> Array:
	var st := city_state()
	var done: Array = []
	var now := city_now()
	var keep: Array = []
	for b in st["buildings"]:
		if now >= int(b.get("ends_at", 0)):
			var def := city_building_def(str(b.get("id", "")))
			for k in def.get("yield", {}).keys():
				st["res"][k] = int(st["res"].get(k, 0)) + int(def["yield"][k])
			var bid := str(b.get("id", ""))
			if not st.has("built"):
				st["built"] = {}
			st["built"][bid] = int(st["built"].get(bid, 0)) + 1
			done.append({"kind": "build", "name": str(def.get("name", b.get("id", "")))})
		else:
			keep.append(b)
	st["buildings"] = keep
	keep = []
	for m in st["missions"]:
		if now >= int(m.get("ends_at", 0)):
			var def2 := city_mission_def(str(m.get("id", "")))
			for k in def2.get("reward", {}).keys():
				if k == "coins":
					add_coins(int(def2["reward"][k]))
				else:
					st["res"][k] = int(st["res"].get(k, 0)) + int(def2["reward"][k])
			done.append({"kind": "mission", "name": str(def2.get("name", m.get("id", "")))})
		else:
			keep.append(m)
	st["missions"] = keep
	var today := Time.get_date_string_from_system()
	if city_raid_day != today:
		city_raid_day = today
		var serving := 0
		for tid in tribes_status.keys():
			if str(tribes_status[tid]) == "служит":
				serving += 1
		if serving > 0:
			st["res"]["food"] = int(st["res"].get("food", 0)) + serving
		var quarantine := 0
		for site in human_sites():
			if str(site.get("group", "")) == "outposts" and human_stage(str(site.get("id", ""))) >= 2:
				quarantine += 1
		if quarantine > 0 and infection > 0:
			infection = maxi(0, infection - 5 * quarantine)
		if st.get("titan", {}).is_empty() and randf() < 0.05:
			var tribes := titan_tribes()
			if not tribes.is_empty():
				var tr: Dictionary = tribes[randi() % tribes.size()]
				st["titan"] = {
					"id": str(tr.get("id", "")),
					"name": str(tr.get("name", "")) + " (отродье)",
					"ray": ["north", "east", "south", "west"][randi() % 4],
					"ends_at": now + 240,
					"notified": false,
				}
	var titan: Dictionary = st.get("titan", {})
	if not titan.is_empty() and not bool(titan.get("notified", false)) and now >= int(titan.get("ends_at", 0)):
		titan["notified"] = true
		done.append({"kind": "titan", "name": str(titan.get("name", "Титан")) + " у лучей"})
	if not done.is_empty():
		for d in done:
			st["log"].append(d)
		save_settings()
	return done


## Доля контролируемой территории (для открытия Города-Твердыни).
func city_territory_ratio() -> float:
	if regions.is_empty():
		return 0.0
	var owned := 0
	for k in regions.keys():
		if str(regions[k].get("owner", "none")) == "player":
			owned += 1
	return float(owned) / float(regions.size())


func city_unlock_ratio() -> float:
	return float(city_data().get("unlock", {}).get("territory", 0.65))


func city_unlocked() -> bool:
	return city_territory_ratio() >= city_unlock_ratio()


func citizens_data() -> Dictionary:
	if not _citizens_cache.is_empty():
		return _citizens_cache
	_citizens_cache = _load_json("res://assets/data/citizens.json")
	return _citizens_cache


func _citizens_starter() -> Array:
	var out: Array = []
	for c in citizens_data().get("starter", []):
		out.append({
			"name": str(c.get("name", "?")),
			"job": str(c.get("job", "gatherer")),
			"trait": str(c.get("trait", "")),
			"needs": {"food": 100.0, "rest": 100.0, "safety": 100.0, "memory": 100.0},
		})
	return out


func citizen_job(id: String) -> Dictionary:
	for j in citizens_data().get("jobs", []):
		if str(j.get("id", "")) == id:
			return j
	return {}


func citizen_mood(c: Dictionary) -> float:
	var n: Dictionary = c.get("needs", {})
	var s := 0.0
	var k := 0
	for key in n.keys():
		s += float(n[key])
		k += 1
	return (s / maxf(1.0, float(k))) / 100.0


## Тик граждан: потребности падают по реальному времени, работа даёт ресурсы по настроению.
func city_sim_tick() -> void:
	var st := city_state()
	var now := city_now()
	if int(st.get("sim_at", 0)) <= 0:
		st["sim_at"] = now
		return
	var dt_h := clampf(float(now - int(st["sim_at"])) / 3600.0, 0.0, 24.0)
	if dt_h <= 0.001:
		return
	st["sim_at"] = now
	var decay: Dictionary = citizens_data().get("decay", {})
	var food := float(st["res"].get("food", 0))
	var people := int(st.get("people", 4))
	food = maxf(0.0, food - 0.5 * float(people) * dt_h)
	for c in st.get("citizens", []):
		var n: Dictionary = c.get("needs", {})
		for k in ["food", "rest", "safety", "memory"]:
			n[k] = maxf(0.0, float(n.get(k, 100.0)) - float(decay.get(k, 2.0)) * dt_h)
		if food > 0.0:
			n["food"] = minf(100.0, float(n["food"]) + 6.0 * dt_h)
		var job := citizen_job(str(c.get("job", "")))
		var out_key := str(job.get("output", ""))
		if out_key != "" and out_key != "safety":
			var rate := 2.0 * citizen_mood(c) * dt_h
			st["res"][out_key] = float(st["res"].get(out_key, 0.0)) + rate
	st["res"]["food"] = food
	save_settings()


func city_feed(index: int) -> bool:
	var st := city_state()
	var arr: Array = st.get("citizens", [])
	if index < 0 or index >= arr.size():
		return false
	if float(st["res"].get("food", 0)) < 2.0:
		return false
	st["res"]["food"] = float(st["res"]["food"]) - 2.0
	arr[index]["needs"]["food"] = minf(100.0, float(arr[index]["needs"].get("food", 0.0)) + 25.0)
	save_settings()
	return true


## Набег титана: выбираем особого, луч и время подхода.
func city_spawn_titan() -> bool:
	var st := city_state()
	if not st.get("titan", {}).is_empty():
		return false
	var arr := titan_special()
	if arr.is_empty():
		return false
	var sp: Dictionary = arr[randi() % arr.size()]
	var rays := ["north", "east", "south", "west", "center"]
	st["titan"] = {
		"id": str(sp.get("id", "")),
		"name": str(sp.get("name", "Титан")),
		"ray": rays[randi() % rays.size()],
		"ends_at": city_now() + 180,
		"notified": false,
	}
	save_settings()
	return true


func city_resolve_titan(win: bool) -> void:
	var st := city_state()
	if st.get("titan", {}).is_empty():
		return
	if win:
		add_coins(120)
		st["res"]["knowledge"] = int(st["res"].get("knowledge", 0)) + 10
		if randf() < 0.6:
			var sp2 := _special_by_name(str(st["titan"].get("name", "")))
			if add_mutation(sp2):
				log_event("Мутация: " + str(sp2.get("name", "")))
	else:
		st["res"]["knowledge"] = maxi(0, int(st["res"].get("knowledge", 0)) - 5)
		st["res"]["food"] = maxi(0, int(st["res"].get("food", 0)) - 10)
		wall_breaches += 1
		if wall_breaches >= 3:
			wall_breaches = 0
			if not colossi_allowed():
				log_event("Колоссы спят: пробуждение с 12-го сезона")
			for w in titan_wall() if colossi_allowed() else []:
				var wid := str(w.get("id", ""))
				if not (wid in wall_awake):
					wall_awake.append(wid)
					log_event("ПРОБУЖДЕНИЕ: " + str(w.get("name", "")))
					break
	st["log"].append({"kind": "titan", "name": ("Отбит: " if win else "Прорыв: ") + str(st["titan"].get("name", ""))})
	st["titan"] = {}
	st["titan_result"] = 0
	save_settings()


func city_remaining(ends_at: int) -> int:
	return maxi(0, ends_at - city_now())


# ---- ФРАКЦИИ И РЕПУТАЦИЯ ----
func factions_data() -> Dictionary:
	if not _factions_cache.is_empty():
		return _factions_cache
	_factions_cache = _load_json("res://assets/data/factions.json")
	return _factions_cache


func faction_list() -> Array:
	return factions_data().get("factions", [])


func faction_name(id: String) -> String:
	for f in faction_list():
		if str(f.get("id", "")) == id:
			return str(f.get("name", id))
	return id


func faction_rep_of(id: String) -> int:
	return int(faction_rep.get(id, 0))


func add_faction_rep(id: String, amount: int) -> void:
	if id == "" or amount == 0:
		return
	faction_rep[id] = faction_rep_of(id) + amount
	save_settings()


## Лучшая фракция по репутации (для скидки в магазине).
func faction_best() -> String:
	var best := ""
	var bv := -1
	for f in faction_list():
		var v := faction_rep_of(str(f.get("id", "")))
		if v > bv:
			bv = v
			best = str(f.get("id", ""))
	return best


## Множитель цен: репутация лучшей фракции даёт скидку до 20%.
func shop_mult() -> float:
	var d := factions_data()
	var per := float(d.get("price_per_rep", 0.002))
	var best := faction_rep_of(faction_best())
	var m := 1.0 - best * per
	return clampf(m, float(d.get("price_min", 0.8)), float(d.get("price_max", 1.2)))


# ---- БОЕВЫЕ КАРТЫ: единый реестр (assets/data/maps.json) ----
# Каждый режим спрашивает map_current(kind) и грузит выбранную карту.

func maps_data() -> Dictionary:
	if not _maps_cache.is_empty():
		return _maps_cache
	_maps_cache = _load_json("res://assets/data/maps.json")
	return _maps_cache


func map_list(kind: String) -> Array:
	return maps_data().get("modes", {}).get(kind, {}).get("maps", [])


func map_index(kind: String) -> int:
	var list := map_list(kind)
	if list.is_empty():
		return 0
	return clampi(int(map_choice.get(kind, 0)), 0, list.size() - 1)


func set_map_index(kind: String, idx: int) -> void:
	var list := map_list(kind)
	if list.is_empty():
		return
	map_choice[kind] = clampi(idx, 0, list.size() - 1)
	save_settings()


func map_cycle(kind: String, step: int = 1) -> Dictionary:
	var list := map_list(kind)
	if list.is_empty():
		return {}
	set_map_index(kind, (map_index(kind) + step + list.size()) % list.size())
	return map_current(kind)


func map_current(kind: String) -> Dictionary:
	var list := map_list(kind)
	if list.is_empty():
		return {}
	return list[map_index(kind)]


func map_title(kind: String) -> String:
	return str(map_current(kind).get("title", ""))


## Файл выбранной карты или пустая строка (тогда режим берёт свой дефолт).
func map_file(kind: String) -> String:
	var p := str(map_current(kind).get("file", ""))
	return p if ResourceLoader.exists(p) else ""


# ---- МИШЕНЬ: прогресс уровней и звёзды ----
const TARGET_LEVELS := 12

func target_star(level: int) -> int:
	return int(target_stars.get(str(level), 0))

func target_set_stars(level: int, stars: int) -> void:
	var k := str(level)
	if stars > target_star(level):
		target_stars[k] = stars
	target_level = maxi(target_level, mini(level + 1, TARGET_LEVELS))
	save_settings()

func target_total_stars() -> int:
	var n := 0
	for v in target_stars.values():
		n += int(v)
	return n

