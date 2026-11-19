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
	{"label": "Клинок Верна", "unlock_level": 1, "blade": Color(0.95, 0.8, 0.3),  "handle": Color(0.45, 0.3, 0.12), "lore": "Золото памяти: возвращается, если помнишь хозяина."},
	{"label": "Неон Рынка",   "unlock_level": 3, "blade": Color(0.2, 1.0, 0.6),   "handle": Color(0.1, 0.45, 0.3), "lore": "Имя куплено — имя продано. Свет торгует."},
	{"label": "Лёд Скита",    "unlock_level": 6, "blade": Color(0.5, 0.85, 1.0),  "handle": Color(0.2, 0.4, 0.6), "lore": "Холод не убивает. Холод хранит."},
	{"label": "Рубин Мор",    "unlock_level": 9, "blade": Color(1.0, 0.3, 0.3),   "handle": Color(0.5, 0.1, 0.1), "lore": "Кровь зовёт громче света."},
	{"label": "Тень Кай",     "unlock_level": 12, "blade": Color(0.35, 0.35, 0.42), "handle": Color(0.1, 0.1, 0.12), "lore": "Ты — моя тень или я твоя?"},
	{"label": "Электро Дружин", "unlock_level": 15, "blade": Color(0.3, 0.7, 1.0), "handle": Color(0.15, 0.35, 0.6), "lore": "Северный разряд: совет бьёт один раз."},
	{"label": "Токси Топей",   "unlock_level": 18, "blade": Color(0.6, 1.0, 0.3), "handle": Color(0.25, 0.5, 0.15), "lore": "Машина шепчет голосом предка."},
	{"label": "Космос Грани",  "unlock_level": 22, "blade": Color(0.65, 0.35, 0.9), "handle": Color(0.3, 0.15, 0.5), "lore": "За гранью нет верха и низа."},
	{"label": "Зона Разлома", "unlock_level": 26, "blade": Color(0.48, 0.55, 0.23), "handle": Color(0.25, 0.22, 0.15), "lore": "Трещина дышит. Не отвечай."},
	{"label": "Песок Грани", "unlock_level": 30, "blade": Color(0.88, 0.65, 0.30), "handle": Color(0.45, 0.30, 0.15), "lore": "Караван ушёл. Память осталась."},
	{"label": "Ретро Круга", "unlock_level": 34, "blade": Color(1.00, 0.85, 0.10), "handle": Color(0.10, 0.10, 0.16), "lore": "Двенадцать лет назад всё было проще."},
	{"label": "Империя Артёма", "unlock_level": 40, "blade": Color(0.85, 0.70, 0.30), "handle": Color(0.45, 0.10, 0.10), "lore": "Империя не просит. Империя помнит."},
]

# ---- состояние ----
var difficulty := "normal"
var selected_skin := 0
var last_mode_scene := ""
var btn_side := "right"
var frontier_mode := false
var rush_mode := false
var survival_arena := false
var campaign_intro_seen := false
var skip_intro := false
var chapter_quest := ""
var comic_chapter := 1
var last_win := false
var _catalog_cache := {}
var _catalog_loaded := false
var _levels_cache := {}
var _levels_loaded := false
var _rules_cache := {}
var _rules_loaded := false

const CHAPTER_STORY := {
	1: ["Эхо: Морские Берега зовут Верна домой.", "Брошенное возвращается."],
	2: ["Кузня: молот бьёт, камень помнит.", "Уйти — значит бросить."],
	3: ["Рынок Имён: здесь торгуют именами.", "Правда стоит дороже вранья."],
	4: ["Северные Дружины: совет, свеча и молчание.", "За молчание платят."],
	5: ["Удар с тыла: союзники становятся ценой.", "Кто ударил первым?"],
	6: ["Пустая Кузня: огонь ушёл, память осталась.", "Верни то, что не твоё."],
	7: ["Союз: лесной круг помнит двенадцать лет.", "Долг отдают, не мстят."],
	8: ["Разлом: трещина в мире.", "Здесь теряют память."],
	9: ["Цена: за силу платят памятью.", "Твоя цена?"],
	10: ["Выбор: лёд хранит то, что огонь сжёг.", "Разорвать круг — или стать им."],
	11: ["Битва: дружины идут на дружины.", "Победа не равна возвращению."],
	12: ["Круг: возвращение в Морские Берега.", "Это не конец. Это обещание."],
	13: ["Тень: Кай снова здесь.", "Ты — моя тень или я твоя?"],
	14: ["Долг крови: Мор и Аврора.", "Долг крови не отменить."],
	15: ["Ночь: не разжигай огонь.", "Уснёшь — найдёшь."],
	16: ["Зеркало: кого видишь?", "Себя двенадцать лет назад."],
	17: ["Возврат: шторм идёт настоящий.", "Держись за меня."],
	18: ["Второй разлом: круг начался заново.", "Брошенное всегда возвращается."],
}

const CLASS_BONUS := {
	0: {"hp": 1.15},            # Воин — живучесть
	1: {"move": 1.10},          # Разбойник — скорость
	2: {"throw": 1.12},         # Маг — сила броска
	3: {"throw": 1.08, "move": 1.04},  # Лучник
	4: {"hp": 1.20, "move": 0.95},     # Рыцарь
	5: {"dmg": 1.10, "hp": 0.95},      # Берсерк
	6: {"move": 1.14, "hp": 0.92},     # Ассасин
	7: {"hp": 1.18, "dmg": 1.05},      # Паладин
	8: {"hp": 1.10, "throw": 1.05},    # Друид
	9: {"dmg": 1.15, "hp": 0.95},      # Монах (КИ)
	10: {"move": 1.08, "dmg": 1.06},   # Пират
	11: {"dmg": 1.12},                 # Самурай
	12: {"move": 1.16, "hp": 0.90},    # Ниндзя
	13: {"hp": 1.22, "move": 0.94},    # Викинг
	14: {"throw": 1.14},               # Стрелок
	15: {"hp": 1.08, "throw": 1.08},   # Алхимик
	16: {"dmg": 1.14, "hp": 0.93},     # Некромант
	17: {"hp": 1.12, "dmg": 1.05},     # Инженер
	18: {"throw": 1.10, "move": 1.05}, # Охотник
	19: {"hp": 1.10, "dmg": 1.10, "move": 0.96}, # Шаман (аура)
	20: {"dmg": 1.12, "hp": 1.10},     # Чемпион
	21: {"throw": 1.12, "move": 1.06}, # Принцесса
	22: {"dmg": 1.20, "hp": 1.05},     # Кулачный
	23: {"dmg": 1.15, "move": 1.08},  # Кинетик
	24: {"dmg": 1.25},                # Пиромант
	25: {"hp": 1.15},                 # Криомант
	26: {"throw": 1.18},              # Псайкер
	27: {"throw": 1.15, "dmg": 1.08}, # Телекинетик
	28: {"dmg": 1.22, "move": 1.05},  # Мастер КИ
	29: {"hp": 1.18, "dmg": 1.06},    # Аурат
	30: {"dmg": 1.12, "hp": 1.10},    # Гравитоник
	31: {"hp": 1.20, "move": 1.04},   # Симбиот
	32: {"hp": 1.10, "throw": 1.10},  # Эмпат
}

const CHAPTERS := [
	{"n": "ЭХО", "unlock": 1},
	{"n": "КУЗНЯ", "unlock": 2},
	{"n": "РЫНОК ИМЁН", "unlock": 3},
	{"n": "СОВЕТ", "unlock": 4},
	{"n": "УДАР С ТЫЛА", "unlock": 5},
	{"n": "ПУСТАЯ КУЗНЯ", "unlock": 6},
	{"n": "СОЮЗ", "unlock": 7},
	{"n": "РАЗЛОМ", "unlock": 8},
	{"n": "ЦЕНА", "unlock": 9},
	{"n": "ВЫБОР", "unlock": 10},
	{"n": "БИТВА", "unlock": 11},
	{"n": "КРУГ", "unlock": 12},
	{"n": "ТЕНЬ", "unlock": 13},
	{"n": "ДОЛГ КРОВИ", "unlock": 14},
	{"n": "НОЧЬ", "unlock": 15},
	{"n": "ЗЕРКАЛО", "unlock": 16},
	{"n": "ВОЗВРАТ", "unlock": 17},
	{"n": "ВТОРОЙ РАЗЛОМ", "unlock": 18},
]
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

func apply_orientation() -> void:
	if OS.get_name() != "Android":
		return
	var w := get_window()
	if landscape_mode:
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
		w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	else:
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_PORTRAIT)
		w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
var high_score := 0

# ---- мета-прогрессия ----
var max_level_reached := 1        # достигнутый (наибольший) уровень за все сессии
var owned_skins: Array[int] = [0] # индексы купленных за рекламу скинов
var owned_avatars: Array = [0]
var relics_total := 0
var arena_tutorial_done := false
var music_track := -1
var style_pack := "imperial"
var profession := "Берсерк"
var profession_level := 0
var seen_lore: Dictionary = {}
var is_supporter := false
var fortune_day := ""
var login_streak := 0
var last_login_unix := 0
var arena_drops := true
var survival_mode := false
var extra_knives := 0
var arena_ach: Array = []
var owned_modes: Array[String] = []  # моды, купленные за рекламу

# ---- валюта и статистика ----
var coins := 0
var revive_tokens := 0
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
var best_rush_waves := 0
var best_survival_waves := 0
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
	_load_transmedia()
	avatar = 4
	selected_skin = 0
	var fresh := not FileAccess.file_exists(SAVE_PATH)
	_auto_detect()
	_apply_screen_mode()
	if fresh:
		coins = 150
		save_settings()

func _apply_screen_mode() -> void:
	var w := get_window()
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	w.content_scale_size = Vector2i(1280, 720)
	if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available():
		w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	else:
		w.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP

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

func spend_shards(amount: int) -> bool:
	if shards < amount:
		return false
	shards -= amount
	stats_changed.emit()
	_schedule_save()
	return true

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
	return 2 + (player_level / 10)  # 2..7 слотов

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
	last_mode_scene = str(cfg.get_value("settings", "last_mode_scene", ""))
	btn_side = str(cfg.get_value("settings", "btn_side", "right"))
	campaign_intro_seen = bool(cfg.get_value("settings", "campaign_intro_seen", false))
	joy_scale = cfg.get_value("settings", "joy_scale", 1.0)
	auto_aim = cfg.get_value("settings", "auto_aim", true)
	avatar = cfg.get_value("settings", "avatar", 0)
	shake_enabled = cfg.get_value("settings", "shake_enabled", true)
	particles_enabled = cfg.get_value("settings", "particles_enabled", true)
	landscape_mode = cfg.get_value("settings", "landscape_mode", false)
	high_score = cfg.get_value("settings", "high_score", 0)
	difficulty = cfg.get_value("settings", "difficulty", "normal")
	selected_skin = cfg.get_value("settings", "selected_skin", 0)
	secrets_found = cfg.get_value("settings", "secrets_found", [])
	if typeof(secrets_found) != TYPE_ARRAY:
		secrets_found = []
	selected_modes = cfg.get_value("settings", "selected_modes", [])
	boosters = cfg.get_value("settings", "boosters", {"heart": 0, "shield": 0, "magnet": 0, "talisman": 0})
	armed_booster = cfg.get_value("settings", "armed_booster", "")
	revive_tokens = int(cfg.get_value("settings", "revive_tokens", 0))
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
	style_pack = str(cfg.get_value("settings", "style_pack", "imperial"))
	var sl: Variant = cfg.get_value("settings", "seen_lore", {})
	if sl is Dictionary:
		seen_lore = sl
	is_supporter = bool(cfg.get_value("settings", "supporter", false))
	fortune_day = str(cfg.get_value("settings", "fortune_day", ""))
	login_streak = int(cfg.get_value("settings", "login_streak", 0))
	last_login_unix = int(cfg.get_value("settings", "last_login_unix", 0))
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
	best_rush_waves = cfg.get_value("settings", "best_rush_waves", 0)
	best_survival_waves = cfg.get_value("settings", "best_survival_waves", 0)
	haptics_level = int(cfg.get_value("settings", "haptics_level", 2))
	accent_index = int(cfg.get_value("settings", "accent_index", 0))
	btn_scale_index = int(cfg.get_value("settings", "btn_scale_index", 1))
	ui_alpha = float(cfg.get_value("settings", "ui_alpha", 0.75))
	big_text = bool(cfg.get_value("settings", "big_text", false))
	high_contrast = bool(cfg.get_value("settings", "high_contrast", false))
	armor_palette = int(cfg.get_value("settings", "armor_palette", 0))
	player_id = str(cfg.get_value("settings", "player_id", ""))
	season_points = int(cfg.get_value("settings", "season_points", 0))
	var _ssu = cfg.get_value("settings", "season_start_unix", 0)
	season_start_unix = int(str(_ssu).to_int()) if str(_ssu) != "" else 0
	var _ts = cfg.get_value("settings", "tutorial_seen", "{}")
	if _ts is String and _ts != "":
		var _tsp = JSON.parse_string(_ts)
		if _tsp is Dictionary:
			tutorial_seen = _tsp
	var _sc = cfg.get_value("settings", "season_claimed", "[]")
	if _sc is String and _sc != "":
		var _sp = JSON.parse_string(_sc)
		if _sp is Array:
			season_claimed = _sp
	var _dc = cfg.get_value("settings", "daily_ch", "{}")
	if _dc is String and _dc != "":
		var _dp = JSON.parse_string(_dc)
		if _dp is Dictionary:
			daily_ch = _dp
	var _tr = cfg.get_value("settings", "tracker", "{}")
	if _tr is String and _tr != "":
		var _tp = JSON.parse_string(_tr)
		if _tp is Dictionary:
			tracker = _tp
	aim_mode = int(cfg.get_value("settings", "aim_mode", 0))
	swipe_sens = int(cfg.get_value("settings", "swipe_sens", 1))
	damage_numbers = bool(cfg.get_value("settings", "damage_numbers", true))
	chest_day = str(cfg.get_value("settings", "chest_day", ""))
	theme_light = bool(cfg.get_value("settings", "theme_light", false))
	postfx_enabled = bool(cfg.get_value("settings", "postfx_enabled", true))
	onboarding_done = bool(cfg.get_value("settings", "onboarding_done", false))
	current_location = int(cfg.get_value("settings", "current_location", 0))
	var _le = cfg.get_value("settings", "loc_endings", "{}")
	if _le is String and _le != "":
		var _lep = JSON.parse_string(_le)
		if _lep is Dictionary:
			loc_endings = _lep
	var _lp = cfg.get_value("settings", "location_progress", "{}")
	if _lp is String and _lp != "":
		var _lpp = JSON.parse_string(_lp)
		if _lpp is Dictionary:
			location_progress = _lpp
	var _cw = cfg.get_value("settings", "class_wins", "{}")
	if _cw is String and _cw != "":
		var _cwp = JSON.parse_string(_cw)
		if _cwp is Dictionary:
			class_wins = _cwp
	var _cb = cfg.get_value("settings", "class_battles", "{}")
	if _cb is String and _cb != "":
		var _cbp = JSON.parse_string(_cb)
		if _cbp is Dictionary:
			class_battles = _cbp
	var _il = cfg.get_value("settings", "item_levels", "{}")
	if _il is String and _il != "":
		var _ip = JSON.parse_string(_il)
		if _ip is Dictionary:
			item_levels = _ip
	var _un = cfg.get_value("settings", "units", "{}")
	if _un is String and _un != "":
		var _up = JSON.parse_string(_un)
		if _up is Dictionary:
			units = _up
	var _cd = cfg.get_value("settings", "campaign_done", "[]")
	if _cd is String and _cd != "":
		var _cp = JSON.parse_string(_cd)
		if _cp is Array:
			campaign_done = _cp
	campaign_active = int(cfg.get_value("settings", "campaign_active", -1))
	var _rr = cfg.get_value("settings", "recent_runs", "[]")
	if _rr is String and _rr != "":
		var _rp = JSON.parse_string(_rr)
		if _rp is Array:
			recent_runs = _rp
	var _mp = cfg.get_value("settings", "mode_progress", "{}")
	if _mp is String and _mp != "":
		var _parsed = JSON.parse_string(_mp)
		if _parsed is Dictionary:
			mode_progress = _parsed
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

## Слоты сейвов: быстрый бэкап текущего состояния в user://slot_N.cfg.
const SLOT_COUNT := 3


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
	cfg.set_value("settings", "high_score", high_score)
	cfg.set_value("settings", "best_rush_waves", best_rush_waves)
	cfg.set_value("settings", "best_survival_waves", best_survival_waves)
	cfg.set_value("settings", "haptics_level", haptics_level)
	cfg.set_value("settings", "recent_runs", JSON.stringify(recent_runs))
	cfg.set_value("settings", "item_levels", JSON.stringify(item_levels))
	cfg.set_value("settings", "units", JSON.stringify(units))
	cfg.set_value("settings", "campaign_done", JSON.stringify(campaign_done))
	cfg.set_value("settings", "campaign_active", campaign_active)
	cfg.set_value("settings", "accent_index", accent_index)
	cfg.set_value("settings", "btn_scale_index", btn_scale_index)
	cfg.set_value("settings", "ui_alpha", ui_alpha)
	cfg.set_value("settings", "big_text", big_text)
	cfg.set_value("settings", "high_contrast", high_contrast)
	cfg.set_value("settings", "armor_palette", armor_palette)
	cfg.set_value("settings", "player_id", player_id)
	cfg.set_value("settings", "tracker", JSON.stringify(tracker))
	cfg.set_value("settings", "daily_ch", JSON.stringify(daily_ch))
	cfg.set_value("settings", "season_points", season_points)
	cfg.set_value("settings", "season_claimed", JSON.stringify(season_claimed))
	cfg.set_value("settings", "tutorial_seen", JSON.stringify(tutorial_seen))
	cfg.set_value("settings", "season_start_unix", season_start_unix)
	cfg.set_value("settings", "aim_mode", aim_mode)
	cfg.set_value("settings", "swipe_sens", swipe_sens)
	cfg.set_value("settings", "damage_numbers", damage_numbers)
	cfg.set_value("settings", "chest_day", chest_day)
	cfg.set_value("settings", "class_battles", JSON.stringify(class_battles))
	cfg.set_value("settings", "class_wins", JSON.stringify(class_wins))
	cfg.set_value("settings", "theme_light", theme_light)
	cfg.set_value("settings", "postfx_enabled", postfx_enabled)
	cfg.set_value("settings", "onboarding_done", onboarding_done)
	cfg.set_value("settings", "current_location", current_location)
	cfg.set_value("settings", "location_progress", JSON.stringify(location_progress))
	cfg.set_value("settings", "loc_endings", JSON.stringify(location_endings))
	cfg.set_value("settings", "mode_progress", JSON.stringify(mode_progress))
	cfg.set_value("settings", "difficulty", difficulty)
	cfg.set_value("settings", "selected_skin", selected_skin)
	cfg.set_value("settings", "secrets_found", secrets_found)
	cfg.set_value("settings", "last_mode_scene", last_mode_scene)
	cfg.set_value("settings", "btn_side", btn_side)
	cfg.set_value("settings", "campaign_intro_seen", campaign_intro_seen)
	cfg.set_value("settings", "selected_modes", selected_modes)
	cfg.set_value("settings", "boosters", boosters)
	cfg.set_value("settings", "armed_booster", armed_booster)
	cfg.set_value("settings", "revive_tokens", revive_tokens)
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
	cfg.set_value("settings", "supporter", is_supporter)
	cfg.set_value("settings", "fortune_day", fortune_day)
	cfg.set_value("settings", "login_streak", login_streak)
	cfg.set_value("settings", "last_login_unix", last_login_unix)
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


func mark_supporter() -> void:
	if is_supporter:
		return
	is_supporter = true
	save_settings()


func fortune_available() -> bool:
	var d := Time.get_date_string_from_system()
	return fortune_day != d


func claim_fortune() -> Dictionary:
	if not fortune_available():
		return {}
	fortune_day = Time.get_date_string_from_system()
	var roll: int = randi() % 12
	var reward: Dictionary = {"index": roll}
	match roll:
		0:
			add_coins(20)
			reward.merge({"kind": "coins", "amount": 20, "label": "+20 монет"})
		1:
			add_coins(30)
			reward.merge({"kind": "coins", "amount": 30, "label": "+30 монет"})
		2:
			add_coins(40)
			reward.merge({"kind": "coins", "amount": 40, "label": "+40 монет"})
		3:
			add_coins(60)
			reward.merge({"kind": "coins", "amount": 60, "label": "+60 монет"})
		4:
			add_coins(100)
			reward.merge({"kind": "coins", "amount": 100, "label": "+100 монет"})
		5:
			add_player_xp(30)
			reward.merge({"kind": "xp", "amount": 30, "label": "+30 опыта"})
		6:
			add_player_xp(50)
			reward.merge({"kind": "xp", "amount": 50, "label": "+50 опыта"})
		7:
			add_player_xp(80)
			reward.merge({"kind": "xp", "amount": 80, "label": "+80 опыта"})
		8:
			crystals += 5
			reward.merge({"kind": "crystals", "amount": 5, "label": "+5 кристаллов"})
		9:
			crystals += 10
			reward.merge({"kind": "crystals", "amount": 10, "label": "+10 кристаллов"})
		10:
			shards += 20
			reward.merge({"kind": "shards", "amount": 20, "label": "+20 осколков"})
		_:
			reward.merge({"kind": "booster", "label": "Усилитель удачи"})
	save_settings()
	return reward


func _migrate_save(from_v: int) -> void:
	# Каркас миграций: сюда добавляются шаги при изменении формата сохранений.
	if from_v == 0:
		pass
	Telemetry.event("save_migrated", {"from": from_v, "to": SAVE_VERSION})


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
	Telemetry.event("login", {"streak": login_streak})


func buy_class(index: int, price: int) -> bool:
	if index in owned_avatars:
		return false
	if not spend_crystals(price):
		return false
	owned_avatars.append(index)
	avatar = index
	save_settings()
	economy_changed.emit()
	return true


func chapter_index() -> int:
	var idx := 0
	for i in CHAPTERS.size():
		if max_level_reached >= int(CHAPTERS[i]["unlock"]):
			idx = i
	return idx


func chapter_name() -> String:
	return str(CHAPTERS[chapter_index()]["n"])


func chapter_next_unlock() -> int:
	var i := chapter_index()
	if i + 1 < CHAPTERS.size():
		return int(CHAPTERS[i + 1]["unlock"])
	return 0


func class_bonus(key: String) -> float:
	var b: Dictionary = CLASS_BONUS.get(GameState.avatar, {})
	var base: float = float(b.get(key, 1.0))
	var sb: Dictionary = set_bonus(key)
	return base * float(sb.get(key, 1.0))


const EQUIPMENT_SLOTS := ["helmet", "armor", "boots", "weapon", "ring", "shield"]


func equipment_set_counts() -> Dictionary:
	var counts: Dictionary = {}
	for slot in EQUIPMENT_SLOTS:
		var eid: String = equipped_in(slot)
		if eid == "":
			continue
		var it: Dictionary = ItemsDB.find_item(slot, eid)
		if it.is_empty():
			continue
		var s: String = str(it.get("set", ""))
		if s == "":
			continue
		counts[s] = int(counts.get(s, 0)) + 1
	return counts


func set_bonus(key: String) -> Dictionary:
	var best := 0
	for v in equipment_set_counts().values():
		best = maxi(best, int(v))
	var out: Dictionary = {}
	if best >= 2:
		out["hp"] = 1.03
	if best >= 4:
		out["hp"] = 1.05
		out["dmg"] = 1.05
	if best >= 6:
		out["hp"] = 1.10
		out["dmg"] = 1.08
		out["speed"] = 1.05
	if key == "":
		return out
	return out

func export_profile() -> String:
	save_settings()
	var dst := "user://bk_profile_backup.cfg"
	var src := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if src == null:
		return ""
	var data := src.get_buffer(src.get_length())
	src.close()
	var out := FileAccess.open(dst, FileAccess.WRITE)
	if out == null:
		return ""
	out.store_buffer(data)
	out.close()
	return ProjectSettings.globalize_path(dst)


func export_profile_to_downloads() -> String:
	var p := export_profile()
	if p == "":
		return ""
	var dl := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if dl == "":
		return p
	var target := dl.path_join("boomerangknife_profile.cfg")
	var src := FileAccess.open(p, FileAccess.READ)
	if src == null:
		return p
	var data := src.get_buffer(src.get_length())
	src.close()
	var out := FileAccess.open(target, FileAccess.WRITE)
	if out == null:
		return p
	out.store_buffer(data)
	out.close()
	return target


func record_mode_wave(rush: bool, waves: int) -> bool:
	if rush:
		if waves > best_rush_waves:
			best_rush_waves = waves
			save_settings()
			return true
	else:
		if waves > best_survival_waves:
			best_survival_waves = waves
			save_settings()
			return true
	return false

# ================= ПРОГРЕСС ПО РЕЖИМАМ (чекпоинты) =================
var mode_progress: Dictionary = {}
var continue_mode := ""
var haptics_level := 2
var recent_runs: Array = []
var item_levels: Dictionary = {}
var units: Dictionary = {}
var accent_index := 0
var btn_scale_index := 1
var ui_alpha := 0.75
var big_text := false
var high_contrast := false
var armor_palette := 0
var player_id := ""
var tracker: Dictionary = {}
var daily_ch: Dictionary = {}
var season_points := 0
var season_claimed: Array = []
var tutorial_seen: Dictionary = {}
var season_start_unix := 0
var aim_mode := 0
var swipe_sens := 1
var damage_numbers := true
var chest_day := ""
var class_battles: Dictionary = {}
var class_wins: Dictionary = {}
var training_mode := false
var current_location := 0
var last_hero_scene := ""
var evo_stage := 0
var companion_id := 0
var ach_reward_claimed := false
var evo_points := 0
var location_progress: Dictionary = {}
var loc_endings: Dictionary = {}
var onboarding_done := false
var theme_light := false
var postfx_enabled := true
var transmedia: Dictionary = {}
var game_levels: Dictionary = {}
var secrets_found: Array = []
const HERO_NAME := "Верн"


func mode_save(mode: String, data: Dictionary) -> void:
	data["saved_unix"] = int(Time.get_unix_time_from_system())
	mode_progress[mode] = data
	save_settings()
	Telemetry.event("mode_checkpoint", {"mode": mode})


func mode_load(mode: String) -> Dictionary:
	var d = mode_progress.get(mode, {})
	return d if d is Dictionary else {}


func mode_has(mode: String) -> bool:
	return mode_progress.has(mode) and not mode_load(mode).is_empty()


func mode_clear(mode: String) -> void:
	if mode_progress.erase(mode):
		save_settings()


func mode_label(mode: String) -> String:
	match mode:
		"campaign":
			return tr("КАМПАНИЯ")
		"arena":
			return tr("АРЕНА")
		"frontier":
			return tr("ЗАЩИТА РУБЕЖА")
		"rush":
			return tr("БОСС-РАШ")
		"survival":
			return tr("ВЫЖИВАНИЕ")
		"survival_world":
			return tr("ВЫЖИВАНИЕ-МИР")
		"td":
			return tr("ОБОРОНА")
		"duel":
			return tr("ДУЭЛЬ")
	return mode


func mode_summary(mode: String) -> String:
	var d: Dictionary = mode_load(mode)
	if d.is_empty():
		return ""
	var parts: Array = []
	if d.has("wave"):
		parts.append(tr("волна %d") % int(d["wave"]))
	if d.has("level"):
		parts.append(tr("уровень %d") % int(d["level"]))
	if d.has("score"):
		parts.append(tr("счёт %d") % int(d["score"]))
	return " · ".join(parts)


func modes_with_saves() -> Array:
	var out: Array = []
	for m in mode_progress.keys():
		if mode_has(str(m)):
			out.append(str(m))
	return out


func reset_all() -> void:
	mode_progress.clear()
	continue_mode = ""
	coins = 0
	crystals = 0
	shards = 0
	player_level = 1
	player_xp = 0
	high_score = 0
	login_streak = 0
	last_login_unix = 0
	fortune_day = ""
	daily_streak = 0
	arena_ach.clear()
	owned_equipment.clear()
	equipped.clear()
	selected_modes.clear()
	relics_total = 0
	avatar = 0
	selected_skin = 0
	style_pack = "imperial"
	chapter_quest = ""
	campaign_intro_seen = false
	tutorial_done = false
	save_settings()
	Telemetry.event("progress_reset", {})


func ad_reset_in_text() -> String:
	var now := Time.get_datetime_dict_from_system()
	var secs: int = int(now["hour"]) * 3600 + int(now["minute"]) * 60 + int(now["second"])
	var left: int = 86400 - secs
	var h: int = left / 3600
	var m: int = (left % 3600) / 60
	return "%02d:%02d" % [h, m]


func equipment_bonus(key: String) -> float:
	var total := 0.0
	for slot in EQUIPMENT_SLOTS:
		var eid: String = equipped_in(slot)
		if eid == "":
			continue
		var it: Dictionary = ItemsDB.find_item(slot, eid)
		if it.is_empty():
			continue
		var stats: Dictionary = it.get("stats", {})
		var lv: int = item_level(eid)
		total += float(stats.get(key, 0.0)) * (1.0 + 0.08 * float(lv))
	return total


func equipment_mult(key: String) -> float:
	var add := equipment_bonus(key)
	match key:
		"hp":
			return 1.0 + add / 100.0
		"dmg":
			return 1.0 + add / 50.0
		"speed":
			return 1.0 + add
		"throw":
			return 1.0 + add
		"crit", "dodge", "luck":
			return 1.0 + add
		"block":
			return 1.0 + add / 100.0
	return 1.0


func haptics_ms() -> int:
	match haptics_level:
		0:
			return 0
		1:
			return 18
		2:
			return 35
	return 60


func add_run(mode: String, wave: int, score: int) -> void:
	recent_runs.push_front({
		"mode": mode, "wave": wave, "score": score,
		"ts": int(Time.get_unix_time_from_system()),
	})
	while recent_runs.size() > 5:
		recent_runs.pop_back()
	save_settings()


func item_level(eq_id: String) -> int:
	return int(item_levels.get(eq_id, 0))


func upgrade_cost(eq_id: String) -> int:
	var base: int = 0
	for slot in EQUIPMENT_SLOTS:
		for it in ItemsDB.build_slot(str(slot)):
			if str(it["id"]) == eq_id:
				base = int(it["price"])
				break
	if base == 0:
		base = 150
	return int(base * 0.35 * (1.0 + float(item_level(eq_id))))


func upgrade_item(eq_id: String) -> bool:
	var cost := upgrade_cost(eq_id)
	if coins < cost:
		return false
	if not spend_coins(cost):
		return false
	item_levels[eq_id] = item_level(eq_id) + 1
	save_settings()
	return true


# --- Казарма: юниты (найм/прокачка) ---
const UNIT_TYPES := [
	{"id": "warrior", "name": "Воин", "cost": 120, "desc": "Ближний бой, крепкий"},
	{"id": "archer", "name": "Лучник", "cost": 100, "desc": "Дальний бой, хрупкий"},
	{"id": "tank", "name": "Танк", "cost": 180, "desc": "Щит, держит удар"},
	{"id": "mage", "name": "Маг", "cost": 220, "desc": "Урон по площади"},
]


func unit_level(uid: String) -> int:
	return int(units.get(uid, 0))


func unit_hire_cost(uid: String) -> int:
	var base: int = 120
	for u in UNIT_TYPES:
		if str(u["id"]) == uid:
			base = int(u["cost"])
			break
	var lvl := unit_level(uid)
	if lvl <= 0:
		return base
	return int(base * 0.6 * (1.0 + float(lvl)))


func hire_unit(uid: String) -> bool:
	var cost := unit_hire_cost(uid)
	if coins < cost:
		return false
	if not spend_coins(cost):
		return false
	units[uid] = unit_level(uid) + 1
	save_settings()
	return true


# --- Кампания-РПГ: эпизоды S1 → режимы-встречи ---
var CAMPAIGN := [
	{"ep": "E1", "title": "Эхо", "scene": "res://scenes/mob_arena.tscn", "flag": "", "loc": "forge", "chapter": 1, "summary": "Двенадцать лет назад мир треснул — не по земле, по памяти.", "story": "res://assets/images/story/s1-ch01.jpg", "location_id": "skit", "people": "svarghi", "modifier": "heat", "difficulty": "easy", "waves": 4, "boss": "нет", "goal": "выстоять волны и вернуть имя", "card": "res://assets/locations/skit/scene.jpg", "voice": "svarghi"},
	{"ep": "E2", "title": "Кузня", "scene": "res://scenes/mob_arena.tscn", "flag": "training", "loc": "forge", "chapter": 2, "summary": "Скит держал горн так, будто держал чужую вину: осторожно, обеими руками, и всё равно боялся уронить.", "story": "res://assets/images/story/s1-ch02.jpg", "location_id": "pyro-m", "people": "svarghi", "modifier": "heat", "difficulty": "easy", "waves": 4, "boss": "нет", "goal": "выстоять волны и вернуть имя", "card": "res://assets/locations/pyro-m/scene.jpg", "voice": "svarghi"},
	{"ep": "E3", "title": "Рынок имён", "scene": "res://scenes/quiz.tscn", "flag": "", "loc": "desert", "chapter": 3, "summary": "На Рынке торговали не вещами — именами. Хлеб был так себе, оружие — хуже, зато имя можно было выбрать по вкусу и по кошельку: тяжёлое, звонкое, с гарантией, или б/у, с чужой судьбой и скидкой.", "story": "res://assets/images/story/s1-ch03.jpg", "location_id": "rogue", "people": "stepnye", "modifier": "dust", "difficulty": "easy", "waves": 3, "boss": "нет", "goal": "пройти испытание памяти", "card": "res://assets/locations/rogue/scene.jpg", "voice": "stepnye"},
	{"ep": "E4", "title": "Совет", "scene": "res://scenes/td.tscn", "flag": "", "loc": "citadel", "chapter": 4, "summary": "Совет собрался, когда трещина дошла до стен. Не до города — до стен зала. Камень под колоннами трещал так вежливо, что было слышно, как каждый из присутствующих делает вид, что не слышит.", "story": "res://assets/images/story/s1-ch04.jpg", "location_id": "aurate", "people": "auraty", "modifier": "law", "difficulty": "normal", "waves": 3, "boss": "нет", "goal": "защитить кузню и не отдать память", "card": "res://assets/locations/aurate/scene.jpg", "voice": "auraty"},
	{"ep": "E5", "title": "Удар с тыла", "scene": "res://scenes/mob_arena.tscn", "flag": "arena", "loc": "forest", "chapter": 5, "summary": "Предательство пришло с той стороны, где его не ждали. Не от врага — от друга. Причём от того друга, с которым ты делил последний хлеб и сомневался в нём ровно один раз, коротко, и тут же извинился перед собой.", "story": "res://assets/images/story/s1-ch05.jpg", "location_id": "vern", "people": "ponti", "modifier": "root", "difficulty": "normal", "waves": 4, "boss": "нет", "goal": "выстоять волны и вернуть имя", "card": "res://assets/locations/vern/scene.jpg", "voice": "ponti"},
	{"ep": "E6", "title": "Пустая кузня", "scene": "res://scenes/survival.tscn", "flag": "", "loc": "forge", "chapter": 6, "summary": "Он потерял то, что нельзя выковать заново. Кузня стояла пустой, горн остыл. Скит не убрал овсянку — кастрюля стояла на плите, и в ней уже начала расти шерсть от плесени.", "story": "res://assets/images/story/s1-ch06.jpg", "location_id": "alchemist", "people": "svarghi", "modifier": "heat", "difficulty": "normal", "waves": 3, "boss": "да", "goal": "выжить ночью и собрать припасы", "card": "res://assets/locations/alchemist/scene.jpg", "voice": "svarghi"},
	{"ep": "E7", "title": "Союз", "scene": "res://scenes/rts.tscn", "flag": "", "loc": "desert", "chapter": 7, "summary": "Союзники не приходят готовыми — их делают из долгов. Верн собирал их тем, что возвращал: чью-то отданную вещь, чьё-то забытое имя, чью-то украденную ночь.", "story": "res://assets/images/story/s1-ch07.jpg", "location_id": "berserker", "people": "stepnye", "modifier": "dust", "difficulty": "normal", "waves": 4, "boss": "нет", "goal": "удержать район и провести караван", "card": "res://assets/locations/berserker/scene.jpg", "voice": "stepnye"},
	{"ep": "E8", "title": "Разлом", "scene": "res://scenes/adventure.tscn", "flag": "", "loc": "forest", "chapter": 8, "summary": "Трещина вернулась глубже, и на этот раз в неё уходило не только время — уходило место. Люди просыпались и не находили домов, хотя дом стоял. Просто теперь он стоял не здесь.", "story": "res://assets/images/story/s1-ch08.jpg", "location_id": "shaman-m", "people": "divyi", "modifier": "root", "difficulty": "normal", "waves": 4, "boss": "нет", "goal": "пройти локацию, найти улику и выбор", "card": "res://assets/locations/shaman-m/scene.jpg", "voice": "divyi"},
	{"ep": "E9", "title": "Цена", "scene": "res://scenes/mob_arena.tscn", "flag": "arena", "loc": "forest", "chapter": 9, "summary": "За победу платят не монетой.", "story": "res://assets/images/story/s1-ch09.jpg", "location_id": "empath-f", "people": "divyi", "modifier": "root", "difficulty": "normal", "waves": 5, "boss": "нет", "goal": "выстоять волны и вернуть имя", "card": "res://assets/locations/empath-f/scene.jpg", "voice": "divyi"},
	{"ep": "E10", "title": "Выбор", "scene": "res://scenes/locations.tscn", "flag": "", "loc": "forest", "chapter": 10, "summary": "Развилка была не на дороге. Она была в воздухе.", "story": "res://assets/images/story/s1-ch10.jpg", "location_id": "druid-m", "people": "divyi", "modifier": "root", "difficulty": "normal", "waves": 4, "boss": "нет", "goal": "исследовать место и открыть карточку", "card": "res://assets/locations/druid-m/scene.jpg", "voice": "divyi"},
	{"ep": "E11", "title": "Битва", "scene": "res://scenes/rts.tscn", "flag": "", "loc": "forest", "chapter": 11, "summary": "Армии сошлись у Зеркального холма. Верн и Кай — два ученика Скита, две стороны одной кузни. Один выбирал возвращать, другой — переплавлять. Оба были правы. В этом и была вся проблема.", "story": "res://assets/images/story/s1-ch11.jpg", "location_id": "empath", "people": "divyi", "modifier": "root", "difficulty": "normal", "waves": 4, "boss": "нет", "goal": "удержать район и провести караван", "card": "res://assets/locations/empath/scene.jpg", "voice": "divyi"},
	{"ep": "E12", "title": "Круг", "scene": "res://scenes/adventure.tscn", "flag": "", "loc": "forge", "chapter": 12, "summary": "Мир не стал прежним. Он стал — своим.", "story": "res://assets/images/story/s1-ch12.jpg", "location_id": "graviton-f", "people": "svarghi", "modifier": "heat", "difficulty": "normal", "waves": 4, "boss": "да", "goal": "пройти локацию, найти улику и выбор", "card": "res://assets/locations/graviton-f/scene.jpg", "voice": "svarghi"},
	{"ep": "E13", "title": "Тень", "scene": "res://scenes/mob_arena.tscn", "flag": "arena", "loc": "forge", "chapter": 13, "summary": "После того как круг замкнулся, Верн думал, что вернулся домой. Дом думал иначе.", "story": "res://assets/images/story/s2-ch13.jpg", "location_id": "kinetic", "people": "svarghi", "modifier": "heat", "difficulty": "normal", "waves": 6, "boss": "нет", "goal": "выстоять волны и вернуть имя", "card": "res://assets/locations/kinetic/scene.jpg", "voice": "svarghi"},
	{"ep": "E14", "title": "Долг крови", "scene": "res://scenes/rts.tscn", "flag": "", "loc": "forge", "chapter": 14, "summary": "Верн вернулся из-под города на рассвете.", "story": "res://assets/images/story/s2-ch14.jpg", "location_id": "alchemist-f", "people": "svarghi", "modifier": "heat", "difficulty": "normal", "waves": 5, "boss": "нет", "goal": "удержать район и провести караван", "card": "res://assets/locations/alchemist-f/scene.jpg", "voice": "svarghi"},
	{"ep": "E15", "title": "Ночь", "scene": "res://scenes/survival.tscn", "flag": "", "loc": "forge", "chapter": 15, "summary": "Они ушли в лес втроём: Верн, Скит и молчание. Молчание было тяжелее обоих.", "story": "res://assets/images/story/s2-ch15.jpg", "location_id": "alchemist-m", "people": "svarghi", "modifier": "heat", "difficulty": "normal", "waves": 5, "boss": "нет", "goal": "выжить ночью и собрать припасы", "card": "res://assets/locations/alchemist-m/scene.jpg", "voice": "svarghi"},
	{"ep": "E16", "title": "Зеркало", "scene": "res://scenes/mob_arena.tscn", "flag": "arena", "loc": "sea", "chapter": 16, "summary": "Утром они вышли из первой кузни.", "story": "res://assets/images/story/s2-ch16.jpg", "location_id": "archer", "people": "ponti", "modifier": "tide", "difficulty": "normal", "waves": 6, "boss": "нет", "goal": "выстоять волны и вернуть имя", "card": "res://assets/locations/archer/scene.jpg", "voice": "ponti"},
	{"ep": "E17", "title": "Возврат", "scene": "res://scenes/adventure.tscn", "flag": "", "loc": "sea", "chapter": 17, "summary": "Город стоял у моря, хотя на старых картах моря не было. Оно появилось в ту ночь, когда Разлом впервые открылся, и с тех пор не уходило.", "story": "res://assets/images/story/s2-ch17.jpg", "location_id": "archer-f", "people": "ponti", "modifier": "tide", "difficulty": "normal", "waves": 5, "boss": "нет", "goal": "пройти локацию, найти улику и выбор", "card": "res://assets/locations/archer-f/scene.jpg", "voice": "ponti"},
	{"ep": "E18", "title": "Второй разлом", "scene": "res://scenes/rts.tscn", "flag": "", "loc": "sea", "chapter": 18, "summary": "Второй разлом открылся не в земле — в небе. Тонкая трещина, как волос, как паутина, как первая морщина на лице, которое ещё молодо.", "story": "res://assets/images/story/s2-ch18.jpg", "location_id": "archer-m", "people": "ponti", "modifier": "tide", "difficulty": "normal", "waves": 5, "boss": "да", "goal": "удержать район и провести караван", "card": "res://assets/locations/archer-m/scene.jpg", "voice": "ponti"},
	{"ep": "E19", "title": "Пробуждение", "scene": "res://scenes/adventure.tscn", "flag": "", "loc": "rift", "chapter": 19, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s3-ch19.jpg", "location_id": "assassin", "people": "navi", "modifier": "void", "difficulty": "hard", "waves": 6, "boss": "нет", "goal": "пройти локацию, найти улику и выбор", "card": "res://assets/locations/assassin/scene.jpg", "voice": "navi"},
	{"ep": "E20", "title": "Чужое имя", "scene": "res://scenes/quiz.tscn", "flag": "", "loc": "rift", "chapter": 20, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s3-ch20.jpg", "location_id": "assassin-f", "people": "navi", "modifier": "void", "difficulty": "hard", "waves": 6, "boss": "нет", "goal": "пройти испытание памяти", "card": "res://assets/locations/assassin-f/scene.jpg", "voice": "navi"},
	{"ep": "E21", "title": "Долг света", "scene": "res://scenes/survival.tscn", "flag": "", "loc": "rift", "chapter": 21, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s3-ch21.jpg", "location_id": "assassin-m", "people": "navi", "modifier": "void", "difficulty": "hard", "waves": 6, "boss": "нет", "goal": "выжить ночью и собрать припасы", "card": "res://assets/locations/assassin-m/scene.jpg", "voice": "navi"},
	{"ep": "E22", "title": "Песнь кузни", "scene": "res://scenes/td.tscn", "flag": "", "loc": "citadel", "chapter": 22, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s3-ch22.jpg", "location_id": "knight-f", "people": "auraty", "modifier": "law", "difficulty": "hard", "waves": 6, "boss": "нет", "goal": "защитить кузню и не отдать память", "card": "res://assets/locations/knight-f/scene.jpg", "voice": "auraty"},
	{"ep": "E23", "title": "Тихий совет", "scene": "res://scenes/rts.tscn", "flag": "", "loc": "citadel", "chapter": 23, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s3-ch23.jpg", "location_id": "aurate-f", "people": "auraty", "modifier": "law", "difficulty": "hard", "waves": 6, "boss": "нет", "goal": "удержать район и провести караван", "card": "res://assets/locations/aurate-f/scene.jpg", "voice": "auraty"},
	{"ep": "E24", "title": "Третий разлом", "scene": "res://scenes/mob_arena.tscn", "flag": "arena", "loc": "citadel", "chapter": 24, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s3-ch24.jpg", "location_id": "aurate-m", "people": "auraty", "modifier": "law", "difficulty": "hard", "waves": 7, "boss": "да", "goal": "выстоять волны и вернуть имя", "card": "res://assets/locations/aurate-m/scene.jpg", "voice": "auraty"},
	{"ep": "E25", "title": "Пепел", "scene": "res://scenes/adventure.tscn", "flag": "", "loc": "citadel", "chapter": 25, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s4-ch25.jpg", "location_id": "aurora", "people": "auraty", "modifier": "law", "difficulty": "hard", "waves": 6, "boss": "нет", "goal": "пройти локацию, найти улику и выбор", "card": "res://assets/locations/aurora/scene.jpg", "voice": "auraty"},
	{"ep": "E26", "title": "Голос пепла", "scene": "res://scenes/quiz.tscn", "flag": "", "loc": "desert", "chapter": 26, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s4-ch26.jpg", "location_id": "berserker-f", "people": "stepnye", "modifier": "dust", "difficulty": "hard", "waves": 6, "boss": "нет", "goal": "пройти испытание памяти", "card": "res://assets/locations/berserker-f/scene.jpg", "voice": "stepnye"},
	{"ep": "E27", "title": "Белый шторм", "scene": "res://scenes/survival.tscn", "flag": "", "loc": "desert", "chapter": 27, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s4-ch27.jpg", "location_id": "warrior", "people": "stepnye", "modifier": "dust", "difficulty": "hard", "waves": 6, "boss": "нет", "goal": "выжить ночью и собрать припасы", "card": "res://assets/locations/warrior/scene.jpg", "voice": "stepnye"},
	{"ep": "E28", "title": "Пустой горн", "scene": "res://scenes/td.tscn", "flag": "", "loc": "desert", "chapter": 28, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s4-ch28.jpg", "location_id": "berserker-m", "people": "stepnye", "modifier": "dust", "difficulty": "hard", "waves": 6, "boss": "нет", "goal": "защитить кузню и не отдать память", "card": "res://assets/locations/berserker-m/scene.jpg", "voice": "stepnye"},
	{"ep": "E29", "title": "Совет из пепла", "scene": "res://scenes/rts.tscn", "flag": "", "loc": "forest", "chapter": 29, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s4-ch29.jpg", "location_id": "bounty_hunter", "people": "divyi", "modifier": "root", "difficulty": "hard", "waves": 6, "boss": "нет", "goal": "удержать район и провести караван", "card": "res://assets/locations/bounty_hunter/scene.jpg", "voice": "divyi"},
	{"ep": "E30", "title": "Пепельный круг", "scene": "res://scenes/mob_arena.tscn", "flag": "arena", "loc": "forest", "chapter": 30, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s4-ch30.jpg", "location_id": "bounty_hunter-f", "people": "divyi", "modifier": "root", "difficulty": "hard", "waves": 7, "boss": "да", "goal": "выстоять волны и вернуть имя", "card": "res://assets/locations/bounty_hunter-f/scene.jpg", "voice": "divyi"},
	{"ep": "E31", "title": "Чужое горло", "scene": "res://scenes/adventure.tscn", "flag": "", "loc": "forest", "chapter": 31, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s5-ch31.jpg", "location_id": "bounty_hunter-m", "people": "divyi", "modifier": "root", "difficulty": "nightmare", "waves": 6, "boss": "нет", "goal": "пройти локацию, найти улику и выбор", "card": "res://assets/locations/bounty_hunter-m/scene.jpg", "voice": "divyi"},
	{"ep": "E32", "title": "Цена имени", "scene": "res://scenes/quiz.tscn", "flag": "", "loc": "desert", "chapter": 32, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s5-ch32.jpg", "location_id": "champion", "people": "stepnye", "modifier": "dust", "difficulty": "nightmare", "waves": 6, "boss": "нет", "goal": "пройти испытание памяти", "card": "res://assets/locations/champion/scene.jpg", "voice": "stepnye"},
	{"ep": "E33", "title": "Ночь имён", "scene": "res://scenes/survival.tscn", "flag": "", "loc": "desert", "chapter": 33, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s5-ch33.jpg", "location_id": "champion-f", "people": "stepnye", "modifier": "dust", "difficulty": "nightmare", "waves": 6, "boss": "нет", "goal": "выжить ночью и собрать припасы", "card": "res://assets/locations/champion-f/scene.jpg", "voice": "stepnye"},
	{"ep": "E34", "title": "Молот имени", "scene": "res://scenes/td.tscn", "flag": "", "loc": "desert", "chapter": 34, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s5-ch34.jpg", "location_id": "champion-m", "people": "stepnye", "modifier": "dust", "difficulty": "nightmare", "waves": 6, "boss": "нет", "goal": "защитить кузню и не отдать память", "card": "res://assets/locations/champion-m/scene.jpg", "voice": "stepnye"},
	{"ep": "E35", "title": "Совет имён", "scene": "res://scenes/rts.tscn", "flag": "", "loc": "ice", "chapter": 35, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s5-ch35.jpg", "location_id": "cryo", "people": "kriosy", "modifier": "frost", "difficulty": "nightmare", "waves": 6, "boss": "нет", "goal": "удержать район и провести караван", "card": "res://assets/locations/cryo/scene.jpg", "voice": "kriosy"},
	{"ep": "E36", "title": "Имя", "scene": "res://scenes/mob_arena.tscn", "flag": "arena", "loc": "ice", "chapter": 36, "summary": "Верн очнулся на берегу, где море было цвета старой бронзы. В ладони лежали часы с песком вместо стрелок. Песок шёл вверх, и от этого болела голова. Аврора стояла по колено в воде и смотрела так, будто ждала его двенадцать лет — или…", "story": "res://assets/images/story/s5-ch36.jpg", "location_id": "cryo-f", "people": "kriosy", "modifier": "frost", "difficulty": "nightmare", "waves": 7, "boss": "да", "goal": "выстоять волны и вернуть имя", "card": "res://assets/locations/cryo-f/scene.jpg", "voice": "kriosy"},
]
var campaign_done: Array = []
var campaign_active: int = -1
var last_campaign_active: int = -1
var mission_beats: Array = []
var mission_beat: int = 0


func campaign_done_count() -> int:
	return campaign_done.size()


func campaign_unlocked(idx: int) -> bool:
	return idx == 0 or (idx - 1) in campaign_done


func campaign_complete(idx: int) -> void:
	if idx not in campaign_done:
		campaign_done.append(idx)
		# награда за первое прохождение
		var _coins := 80 + idx * 10
		var _xp := 20 + idx * 2
		var _cr := 2 + idx / 6
		coins += _coins
		crystals += _cr
		add_player_xp(_xp)
		economy_changed.emit()
		save_settings()


## Вызывается режимами при ПОБЕДЕ — закрывает активный эпизод кампании.
func campaign_win() -> void:
	if campaign_active >= 0:
		campaign_complete(campaign_active)
		campaign_active = -1
		save_settings()


func exit_target() -> String:
	if last_campaign_active >= 0:
		if not mission_beats.is_empty():
			return "res://scenes/mission.tscn"
		return "res://scenes/campaign.tscn"
	return "res://scenes/main_menu.tscn"


func show_outro(win: bool) -> void:
	last_win = win
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/chapter_outro.tscn")


func show_victory(host: Node, detail: String = "") -> void:
	if host.has_meta("victory_shown"):
		return
	host.set_meta("victory_shown", true)
	campaign_win()
	show_outro(true)
	return
	host.get_tree().paused = true
	var vp: Vector2 = host.get_viewport_rect().size
	var cl := CanvasLayer.new()
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(cl)
	var root := Control.new()
	root.size = vp
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	cl.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.86)
	dim.size = vp
	root.add_child(dim)
	var t := Label.new()
	t.text = "ГЛАВА ПРОЙДЕНА"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.position = Vector2(0, vp.y * 0.32)
	t.size = Vector2(vp.x, 60)
	t.add_theme_font_size_override("font_size", 34)
	t.add_theme_color_override("font_color", Color(0.83, 0.66, 0.26))
	root.add_child(t)
	if detail != "":
		var s := Label.new()
		s.text = detail
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.position = Vector2(0, vp.y * 0.32 + 70)
		s.size = Vector2(vp.x, 36)
		s.add_theme_font_size_override("font_size", 18)
		root.add_child(s)
	var b := Button.new()
	b.text = "ПРОДОЛЖИТЬ"
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	b.position = Vector2(vp.x * 0.5 - 130, vp.y * 0.52)
	b.size = Vector2(260, 64)
	b.pressed.connect(func() -> void:
		host.get_tree().paused = false
		host.get_tree().change_scene_to_file(exit_target()))
	root.add_child(b)


func campaign_launch(idx: int) -> void:
	campaign_active = idx
	last_campaign_active = idx
	mission_beats = []
	mission_beat = 0
	var e: Dictionary = CAMPAIGN[idx]
	var node := str(e.get("loc", ""))
	for i in LOCATIONS.size():
		if str(LOCATIONS[i].get("node", "")) == node:
			current_location = i
			break
	var flag: String = str(e.get("flag", ""))
	training_mode = false
	match flag:
		"training", "arena":
			last_mode_scene = "res://scenes/mob_arena.tscn"
		_:
			pass
	save_settings()
	get_tree().change_scene_to_file("res://scenes/chapter_intro.tscn")


const ACCENTS := [
	Color(0.35, 0.85, 0.75), Color(0.40, 0.70, 1.00), Color(0.75, 0.50, 1.00),
	Color(1.00, 0.55, 0.45), Color(1.00, 0.82, 0.35), Color(0.55, 0.95, 0.45),
	Color(0.95, 0.45, 0.70), Color(0.75, 0.80, 0.90),
]


func accent() -> Color:
	return ACCENTS[clampi(accent_index, 0, ACCENTS.size() - 1)]


func ui_scale_mult() -> float:
	match btn_scale_index:
		0:
			return 0.85
		1:
			return 1.0
	return 1.18


const ARMOR_TINTS := [
	Color(1.0, 1.0, 1.0),
	Color(1.0, 0.82, 0.72),
	Color(0.78, 0.9, 1.0),
	Color(0.85, 1.0, 0.86),
]


func armor_tint() -> Color:
	return ARMOR_TINTS[clampi(armor_palette, 0, ARMOR_TINTS.size() - 1)]


func aim_mode_name() -> String:
	match aim_mode:
		0:
			return "АВТО"
		1:
			return "РУЧНОЙ"
	return "ГИБРИД"


func ensure_player_id() -> String:
	if player_id == "":
		var alphabet := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
		var out := ""
		seed(Time.get_unix_time_from_system() + randi())
		for i in 8:
			out += alphabet[randi() % alphabet.length()]
		player_id = out
		save_settings()
	return player_id


func track(key: String, amount: int = 1) -> void:
	tracker[key] = int(tracker.get(key, 0)) + amount
	save_settings()


func track_value(key: String) -> int:
	return int(tracker.get(key, 0))


func reset_daily_tracker() -> void:
	for k in ["daily_arena", "daily_campaign", "daily_shop", "daily_spin"]:
		tracker.erase(k)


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


const CH_POOL := [
	{"key": "arena_waves", "label": "Пройди 3 волны в арене", "target": 3, "reward": 60},
	{"key": "campaign_levels", "label": "Очисти 1 уровень кампании", "target": 1, "reward": 50},
	{"key": "boss_kills", "label": "Победи босса", "target": 1, "reward": 80},
	{"key": "shop_buys", "label": "Купи предмет в магазине", "target": 1, "reward": 40},
	{"key": "items_upgraded", "label": "Улучши предмет", "target": 1, "reward": 45},
	{"key": "daily_spin", "label": "Крути рулетку", "target": 1, "reward": 30},
]


func today_key() -> String:
	return Time.get_date_string_from_system()


func ensure_daily_challenges() -> void:
	if str(daily_ch.get("date", "")) == today_key():
		return
	var day_seed: int = hash(today_key())
	var picked: Array = []
	var idx := 0
	for i in 3:
		idx = abs(day_seed + i * 7) % CH_POOL.size()
		var item: Dictionary = CH_POOL[idx].duplicate(true)
		item["id"] = "%s_%d" % [today_key(), i]
		item["claimed"] = false
		item["base"] = track_value(str(item["key"]))
		picked.append(item)
	daily_ch = {"date": today_key(), "items": picked}
	save_settings()


func daily_challenges() -> Array:
	ensure_daily_challenges()
	return daily_ch.get("items", [])


func daily_ch_progress(item: Dictionary) -> int:
	var base: int = int(item.get("base", 0))
	return maxi(0, track_value(str(item["key"])) - base)


func claim_daily_challenge(ch_id: String) -> bool:
	ensure_daily_challenges()
	for item in daily_ch.get("items", []):
		if str(item["id"]) != ch_id or bool(item["claimed"]):
			continue
		if daily_ch_progress(item) < int(item["target"]):
			return false
		item["claimed"] = true
		add_coins(int(item["reward"]))
		season_points += int(item["reward"]) / 4
		save_settings()
		return true
	return false


const SEASON_LEVELS := 30
const SEASON_POINTS_PER_LEVEL := 120


func season_level() -> int:
	return clampi(1 + season_points / SEASON_POINTS_PER_LEVEL, 1, SEASON_LEVELS)


func season_claim_level(lv: int) -> bool:
	if lv > season_level() or season_claimed.has(lv):
		return false
	season_claimed.append(lv)
	add_coins(40 + lv * 10)
	save_settings()
	return true


func daily_ready_count() -> int:
	var n := 0
	for item in daily_challenges():
		if bool(item.get("claimed", false)):
			continue
		if daily_ch_progress(item) >= int(item["target"]):
			n += 1
	return n


func season_init() -> void:
	if season_start_unix <= 0:
		season_start_unix = int(Time.get_unix_time_from_system())
		save_settings()


func season_days_left() -> int:
	var day_index: int = int(int(Time.get_unix_time_from_system()) / 86400)
	return 30 - (day_index % 30)


func tip_shown(mode: String) -> bool:
	return bool(tutorial_seen.get(mode, false))


func mark_tip(mode: String) -> void:
	tutorial_seen[mode] = true
	save_settings()


func reset_modes_only() -> void:
	mode_progress.clear()
	continue_mode = ""
	best_rush_waves = 0
	best_survival_waves = 0
	high_score = 0
	recent_runs.clear()
	save_settings()


func swipe_mult() -> float:
	match swipe_sens:
		0:
			return 0.75
		1:
			return 1.0
	return 1.3


func swipe_name() -> String:
	match swipe_sens:
		0:
			return "МЕДЛЕННАЯ"
		1:
			return "ОБЫЧНАЯ"
	return "БЫСТРАЯ"


func streak_bonus_mult() -> float:
	return 1.0 + 0.15 * float(clampi(login_streak, 0, 6))


func item_score(it: Dictionary) -> float:
	var stats: Dictionary = it.get("stats", {})
	var s := 0.0
	for k in stats.keys():
		var v: float = float(stats[k])
		if k in ["speed", "crit", "luck", "dodge", "throw"]:
			s += v * 100.0
		else:
			s += v
	return s


func auto_equip_best() -> int:
	var changed := 0
	for slot in EQUIPMENT_SLOTS:
		var best_id := ""
		var best_score := -1.0
		for it in ItemsDB.build_slot(str(slot)):
			var eid := str(it["id"])
			if not is_equipment_owned(eid):
				continue
			var sc := item_score(it) * (1.0 + 0.08 * float(item_level(eid)))
			if sc > best_score:
				best_score = sc
				best_id = eid
		if best_id != "" and equipped_in(str(slot)) != best_id:
			equip_item(best_id)
			changed += 1
	return changed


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


func track_class_battle() -> void:
	var k := str(avatar)
	class_battles[k] = int(class_battles.get(k, 0)) + 1
	save_settings()


func track_class_win() -> void:
	var k := str(avatar)
	class_wins[k] = int(class_wins.get(k, 0)) + 1
	save_settings()


func buy_all_affordable(limit: int = 6) -> int:
	var bought := 0
	for slot in EQUIPMENT_SLOTS:
		if bought >= limit:
			break
		for it in ItemsDB.build_slot(str(slot)):
			if bought >= limit:
				break
			var eid := str(it["id"])
			if is_equipment_owned(eid):
				continue
			if player_level < int(it.get("req_level", 1)):
				continue
			var price: int = int(it.get("price", 0))
			if coins < price:
				continue
			if spend_coins(price):
				purchase_equipment(eid)
				bought += 1
	save_settings()
	return bought


func toggle_postfx() -> void:
	postfx_enabled = not postfx_enabled
	save_settings()


func ui_bg_color() -> Color:
	return Color(0.90, 0.92, 0.96, 1.0) if theme_light else Color(0.09, 0.08, 0.07, 1.0)


func ui_fg_color() -> Color:
	return Color(0.10, 0.12, 0.18, 1.0) if theme_light else Color(0.92, 0.94, 1.0, 1.0)


const LOCATIONS := [
	{"name": "Морские Берега", "style": "base", "levels": 5, "ep": "E1 Возвращение", "desc": "Порт и руины старого города. Отсюда начинается возвращение.", "node": "city", "bg": "res://assets/images/canon/bg-city.png", "sub": "res://assets/images/worlds/sub-city.png"},
	{"name": "Рынок Имён", "style": "cyber", "levels": 6, "ep": "E3 Рынок", "desc": "Здесь торгуют именами, а правда стоит дороже вранья.", "node": "market", "bg": "res://assets/images/canon/bg-market.png", "sub": ""},
	{"name": "Ледяной Круг", "style": "norse", "levels": 7, "ep": "E10 Выбор", "desc": "Холод хранит то, что огонь сжёг.", "node": "ice", "bg": "res://assets/images/canon/bg-ice.png", "sub": ""},
	{"name": "Кузня", "style": "imperial", "levels": 8, "ep": "E2 Кузня", "desc": "Не место оружия, а место выбора: молот бьёт, камень помнит.", "node": "forge", "bg": "res://assets/images/canon/bg-forge.png", "sub": "res://assets/images/worlds/sub-forge.png"},
	{"name": "Северные Дружины", "style": "norse", "levels": 9, "ep": "E4 Совет", "desc": "Совет, свеча и молчание, за которое платят.", "node": "citadel", "bg": "res://assets/images/canon/bg-citadel.png", "sub": ""},
	{"name": "Лесной Круг", "style": "base", "levels": 10, "ep": "E7 Союз", "desc": "Тропы, курганы и эхо двенадцати лет.", "node": "forest", "bg": "res://assets/images/canon/bg-forest.png", "sub": ""},
	{"name": "Разлом", "style": "epic", "levels": 11, "ep": "E8 Разлом", "desc": "Трещина в мире: здесь добывают шкуры и теряют память.", "node": "rift", "bg": "res://assets/images/canon/bg-rift.png", "sub": "res://assets/images/worlds/sub-rift.png"},
	{"name": "За Гранью", "style": "wuxia", "levels": 12, "ep": "E18 Второй разлом", "desc": "Пески, караваны и то, что не возвращается.", "node": "desert", "bg": "res://assets/images/canon/bg-desert.png", "sub": ""},
	{"name": "Западный Берег", "style": "base", "levels": 13, "ep": "E17 Возврат", "desc": "Шторм, маяк и возврат.", "node": "sea", "bg": "res://assets/images/canon/bg-sea.png", "sub": ""},
]


func location_levels_done(idx: int) -> int:
	return int(location_progress.get(str(idx), 0))


func location_total(idx: int) -> int:
	if idx < 0 or idx >= LOCATIONS.size():
		return 0
	return int(LOCATIONS[idx]["levels"])


func location_unlocked(idx: int) -> bool:
	if idx <= 0:
		return true
	var prev := idx - 1
	return location_levels_done(prev) >= location_total(prev)


func location_completed(idx: int) -> bool:
	return location_levels_done(idx) >= location_total(idx)


func set_location(idx: int) -> void:
	if not location_unlocked(idx):
		return
	current_location = idx
	style_pack = str(LOCATIONS[idx]["style"])
	save_settings()


func advance_location_level() -> void:
	var idx := current_location
	var done := location_levels_done(idx) + 1
	location_progress[str(idx)] = done
	save_settings()


func location_title(idx: int) -> String:
	if idx < 0 or idx >= LOCATIONS.size():
		return ""
	return str(LOCATIONS[idx]["name"])


func location_endings() -> Array:
	# две концовки на локацию: милосердие/сила — зависят от выбора
	return ["Милосердие", "Сила"]


func _load_transmedia() -> void:
	var f := FileAccess.open("res://assets/data/transmedia.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) == TYPE_DICTIONARY:
		transmedia = d
	var gf := FileAccess.open("res://assets/data/game-levels.json", FileAccess.READ)
	if gf != null:
		var gd = JSON.parse_string(gf.get_as_text())
		if typeof(gd) == TYPE_DICTIONARY:
			game_levels = gd


func _loc_field(key: String) -> String:
	if current_location < 0 or current_location >= LOCATIONS.size():
		return ""
	return str(LOCATIONS[current_location].get(key, ""))


func location_bg() -> String:
	return _loc_field("bg")


func location_sub() -> String:
	return _loc_field("sub")


func location_node() -> String:
	return _loc_field("node")


func mode_bg() -> String:
	if campaign_active >= 0:
		var cb := campaign_bg()
		if cb != "":
			return cb
	var lb := location_bg()
	if lb != "" and ResourceLoader.exists(lb):
		return lb
	return pack_asset("bg.jpg")


func reload_content() -> void:
	_catalog_loaded = false
	_catalog_cache = {}
	_levels_loaded = false
	_levels_cache = {}
	_rules_loaded = false
	_rules_cache = {}


func levels() -> Dictionary:
	if _levels_loaded:
		return _levels_cache
	_levels_loaded = true
	var f := FileAccess.open("user://levels.json", FileAccess.READ)
	if not f:
		f = FileAccess.open("res://assets/data/levels.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			_levels_cache = d
	return _levels_cache


func rules() -> Dictionary:
	if _rules_loaded:
		return _rules_cache
	_rules_loaded = true
	var f := FileAccess.open("user://rules.json", FileAccess.READ)
	if not f:
		f = FileAccess.open("res://assets/data/rules.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			_rules_cache = d
	return _rules_cache


func eval_rules(event: String, ctx: Dictionary) -> Array:
	var out: Array = []
	var rs = rules().get("rules", [])
	if not (rs is Array):
		return out
	for r in rs:
		if not (r is Dictionary):
			continue
		if str(r.get("when", "")) != event:
			continue
		var cond = r.get("cond", {})
		var ok := true
		if cond is Dictionary:
			if cond.has("min_wave") and int(ctx.get("wave", 0)) < int(cond["min_wave"]):
				ok = false
			if cond.has("min_combo") and int(ctx.get("combo", 0)) < int(cond["min_combo"]):
				ok = false
			if cond.has("hp_below") and float(ctx.get("hp_pct", 1.0)) > float(cond["hp_below"]):
				ok = false
		if ok:
			var acts = r.get("do", [])
			if acts is Array:
				for a in acts:
					if a is Dictionary:
						out.append(a)
	return out


func is_strategy_unlocked() -> bool:
	return campaign_done_count() >= 3 or max_level_reached >= 5


func dungeons() -> Dictionary:
	var f := FileAccess.open("user://dungeons.json", FileAccess.READ)
	if not f:
		f = FileAccess.open("res://assets/data/dungeons.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			return d
	return {}


func catalog() -> Dictionary:
	if _catalog_loaded:
		return _catalog_cache
	_catalog_loaded = true
	var f := FileAccess.open("user://catalog.json", FileAccess.READ)
	if not f:
		f = FileAccess.open("res://assets/data/catalog.json", FileAccess.READ)
	if f:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			_catalog_cache = d
	return _catalog_cache


func pack_asset(file: String, pack: String = "") -> String:
	var pk: String = pack if pack != "" else style_pack
	var p := "res://assets/images/packs/%s/%s" % [pk, file]
	if ResourceLoader.exists(p):
		return p
	for fb in ["imperial", "base"]:
		var q := "res://assets/images/packs/%s/%s" % [fb, file]
		if ResourceLoader.exists(q):
			return q
	return p


func campaign_level(idx: int = -1) -> Dictionary:
	var i := idx
	if i < 0:
		i = campaign_active
	if i < 0 or i >= CAMPAIGN.size():
		return {}
	var levels = game_levels.get("levels", [])
	if typeof(levels) == TYPE_ARRAY and i < levels.size():
		return levels[i]
	return CAMPAIGN[i]


func campaign_location_id(idx: int = -1) -> String:
	var e := campaign_level(idx)
	return str(e.get("location_id", e.get("loc", "")))


func campaign_bg() -> String:
	if campaign_active < 0:
		return ""
	var lid := campaign_location_id()
	if lid == "":
		return ""
	var cands := [
		"res://assets/locations/%s/scene.jpg" % lid,
		"res://assets/locations/%s/backgrounds/bg2.jpg" % lid,
		"res://assets/locations/%s/backgrounds/bg3.jpg" % lid,
	]
	var ok: Array = []
	for c in cands:
		if ResourceLoader.exists(c):
			ok.append(c)
	if ok.is_empty():
		return ""
	var idx := int(campaign_level().get("chapter", 0))
	return str(ok[idx % ok.size()])


func chapter_char_path() -> String:
	if campaign_active < 0:
		return ""
	var p := "res://assets/locations/%s/scene-char.jpg" % campaign_location_id()
	return p if ResourceLoader.exists(p) else ""


func story_for(idx: int) -> Dictionary:
	if idx < 0 or idx >= CAMPAIGN.size():
		return {}
	return CAMPAIGN[idx]


func secret_found(id: String) -> bool:
	return id in secrets_found


func grant_secret(id: String) -> Dictionary:
	var canon: Dictionary = transmedia.get("canon", {})
	var arr = canon.get("secrets", [])
	if typeof(arr) != TYPE_ARRAY:
		return {}
	for s in arr:
		if str(s.get("id", "")) != id:
			continue
		if secret_found(id):
			return {"already": true, "id": id}
		secrets_found.append(id)
		coins += int(s.get("coins", 0))
		crystals += int(s.get("crystals", 0))
		save_settings()
		coins_changed.emit(coins)
		return s
	return {}


func try_secret(code: String) -> Dictionary:
	var c := code.strip_edges().to_upper()
	if c == "":
		return {}
	var canon: Dictionary = transmedia.get("canon", {})
	var arr = canon.get("secrets", [])
	if typeof(arr) != TYPE_ARRAY:
		return {}
	for s in arr:
		if str(s.get("code", "")).to_upper() == c:
			return grant_secret(str(s.get("id", "")))
	return {}


const ENDINGS := {
	"mercy":   {"name": "Милосердие", "coins": 150, "crystals": 3, "shards": 2},
	"power":   {"name": "Сила", "coins": 250, "crystals": 1, "shards": 3},
	"neutral": {"name": "Нейтрал", "coins": 180, "crystals": 2, "shards": 2},
	"omnivore":{"name": "Всеядный", "coins": 200, "crystals": 1, "shards": 4},
	"diplomat":{"name": "Дипломат", "coins": 120, "crystals": 5, "shards": 1},
}


func difficulty_mult() -> float:
	match difficulty:
		"easy":
			return 1.0
		"hard":
			return 1.5
		"survival":
			return 1.35
	return 1.25


func ending_reward(kind: String) -> Dictionary:
	var e: Dictionary = ENDINGS.get(kind, {})
	var m := difficulty_mult()
	return {
		"coins": int(round(float(e.get("coins", 0)) * m)),
		"crystals": maxi(1, int(round(float(e.get("crystals", 0)) * m))),
		"shards": maxi(1, int(round(float(e.get("shards", 0)) * m))),
	}


func set_ending(idx: int, kind: String) -> void:
	loc_endings[str(idx)] = kind
	if idx == 0 and companion_id == 0:
		companion_id = 1
		Toast.show("Компаньон получен: СКИТ")
	var r: Dictionary = ending_reward(kind)
	add_coins(int(r["coins"]))
	crystals += int(r["crystals"])
	shards += int(r["shards"])
	save_settings()


func ending_for(idx: int) -> String:
	return str(loc_endings.get(str(idx), ""))


func ending_summary() -> String:
	var counts: Dictionary = {}
	for v in loc_endings.values():
		var k := str(v)
		counts[k] = int(counts.get(k, 0)) + 1
	if counts.is_empty():
		return ""
	var names := {"mercy": "Милосердие", "power": "Сила", "neutral": "Нейтрал",
		"omnivore": "Всеядный", "diplomat": "Дипломат"}
	var parts: Array = []
	var best := ""
	var bestn := -1
	for k in counts.keys():
		parts.append("%s %d" % [str(names.get(k, k)), int(counts[k])])
		if int(counts[k]) > bestn:
			bestn = int(counts[k])
			best = str(names.get(k, k))
	return "Империя помнит: " + ", ".join(PackedStringArray(parts)) + " → путь «%s»" % best

func evo_add(points: int) -> void:
	evo_points += maxi(1, points)
	save_settings()


func evo_unlocked(idx: int) -> bool:
	if idx < 0 or idx >= EVO.size():
		return false
	return evo_stage >= idx


func evo_can_open(idx: int) -> bool:
	if idx < 0 or idx >= EVO.size():
		return false
	return idx == evo_stage + 1 and evo_points >= int(EVO[idx]["need"])


func evo_open(idx: int) -> bool:
	if not evo_can_open(idx):
		return false
	evo_stage = idx
	save_settings()
	return true


func evo_progress(idx: int) -> float:
	if idx <= evo_stage:
		return 1.0
	var need: int = int(EVO[idx]["need"])
	if need <= 0:
		return 1.0
	return clampf(float(evo_points) / float(need), 0.0, 1.0)


const EVO := [
	{"name": "ИСКРА", "need": 0, "desc": "Рождение: первые броски и первые враги."},
	{"name": "ОРУЖИЕ", "need": 300, "desc": "Крафт и экипировка: собери свой стиль боя."},
	{"name": "ОТРЯД", "need": 900, "desc": "Гильдия и союзники: сражайся не один."},
	{"name": "ДЕРЖАВА", "need": 2000, "desc": "Локации и оборона: держи рубежи Империи."},
	{"name": "ИМПЕРИЯ", "need": 4000, "desc": "Сезоны, рейтинг и память поколений."},
]
