extends Control

## Главное меню: общий список разделов, внутри — под-кнопки.
## Разделы: ИГРАТЬ / ПЕРСОНАЖ / ЛИДЕРЫ И НАГРАДЫ / ПОКУПКИ / НАСТРОЙКИ.

const MENU_VIEWS := {
	"root": [
		["go", "res://scenes/campaign.tscn", "◆ КАМПАНИЯ"],
		["go", "res://scenes/training.tscn", "◆ ТРЕНИРОВКА"],
		["go", "res://scenes/archive.tscn", "◆ СЕКРЕТЫ ВЕРНА"],
		["go", "res://scenes/shop.tscn", "ПОКУПКИ"],
		["go", "res://scenes/settings.tscn", "◆ НАСТРОЙКИ"],
		["quit", "", "ВЫХОД"],
	],
	"character": [
		["go", "res://scenes/profile.tscn", "◆ ПРОФИЛЬ"],
		["go", "res://scenes/loadout.tscn", "◆ ЭКИПИРОВКА"],
		["go", "res://scenes/inventory.tscn", "◆ ИНВЕНТАРЬ"],
		["go", "res://scenes/glyphs.tscn", "◆ ГЛИФЫ"],
		["back", "", "НАЗАД"],
	],
	"rewards": [
		["go", "res://scenes/leaderboard.tscn", "◆ ЛИДЕРЫ И ТУРНИР"],
		["go", "res://scenes/achievements.tscn", "◆ ДОСТИЖЕНИЯ"],
		["go", "res://scenes/objectives.tscn", "◆ ЦЕЛИ"],
		["go", "res://scenes/daily_rewards.tscn", "◆ ЕЖЕДНЕВНАЯ НАГРАДА"],
		["go", "res://scenes/stats.tscn", "◆ СТАТИСТИКА"],
		["back", "", "НАЗАД"],
	],
}

@onready var high_score_label: Label = $HighScoreLabel
@onready var wallet_label: Label = $WalletLabel
@onready var menu_list: VBoxContainer = $MenuList

var _view := "root"
var _root_board: Control = null
static var _daily_autoshown := false


func _on_coins_changed(total: int) -> void:
	if is_instance_valid(wallet_label):
		wallet_label.text = tr("Монеты: %d") % total


func _on_stats_changed() -> void:
	if is_instance_valid(high_score_label):
		high_score_label.text = tr("РЕКОРД: %d") % GameState.high_score


func _ready() -> void:
	theme = UIStyle.make_theme()
	_apply_style_bg()
	if not GameState.onboarding_done:
		get_tree().call_deferred("change_scene_to_file", "res://scenes/onboarding.tscn")
		return
	AudioManager.play("click")
	_apply_pack_bg()
	_show_splash()
	_build_profile_panel()
	_add_shop_corner()
	_add_menu_diorama()
	AudioManager.play_for_style(GameState.style_pack)
	Achievements.check_all()
	GameState.apply_orientation()
	# Яндекс Игры: кнопка «выход» не работает в iframe — прячем на web
	_build_view("root")
	high_score_label.text = tr("РЕКОРД: %d") % GameState.high_score
	wallet_label.text = tr("Монеты: %d") % GameState.coins
	GameState.coins_changed.connect(_on_coins_changed)
	GameState.stats_changed.connect(_on_stats_changed)
	AdService.hide_banner()
	# Яндекс Игры: LoadingAPI.ready() — главное меню готово к взаимодействию
	YandexSDK.mark_ready()
	# Автопоказ ежедневной награды (если доступна) — дружелюбное напоминание
	if false and GameState.can_claim_daily():
		_daily_autoshown = true
		get_tree().call_deferred("change_scene_to_file", "res://scenes/daily_rewards.tscn")
	if is_instance_valid(high_score_label):
		high_score_label.visible = false
		high_score_label.text = ""
	if is_instance_valid(wallet_label):
		wallet_label.visible = false
		wallet_label.text = ""



func _build_profile_panel() -> void:
	notch_shift()
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 54)
	panel.custom_minimum_size = Vector2(420, 150)
	add_child(panel)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	panel.add_child(hb)
	var av := TextureRect.new()
	var cfiles: Array = ["warrior", "rogue", "mage", "archer", "knight", "berserker", "assassin", "paladin", "druid", "monk", "pirate", "samurai", "ninja", "viking", "gunslinger", "alchemist", "necromancer", "engineer", "bounty_hunter", "shaman", "champion", "princess", "fist", "kinetic", "pyro", "cryo", "psion", "telekinetic", "kimaster", "aurate", "graviton", "symbiote", "empath"]
	var cf: String = str(cfiles[clampi(GameState.avatar, 0, cfiles.size() - 1)])
	var p := "res://assets/images/classes/%s.png" % cf
	if not ResourceLoader.exists(p):
		p = "res://assets/images/avatars/avatar_%d.png" % GameState.avatar
	if ResourceLoader.exists(p):
		av.texture = load(p)
	av.custom_minimum_size = Vector2(68, 68)
	av.mouse_filter = Control.MOUSE_FILTER_STOP
	av.tooltip_text = tr("ПРОФИЛЬ / ИНВЕНТАРЬ")
	av.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			AudioManager.play("click")
			get_tree().change_scene_to_file("res://scenes/profile.tscn"))
	av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hb.add_child(av)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	hb.add_child(vb)
	var lvl := Label.new()
	lvl.text = "УРОВЕНЬ %d" % GameState.player_level
	lvl.add_theme_font_size_override("font_size", 18)
	vb.add_child(lvl)
	var bar := ProgressBar.new()
	bar.max_value = 100
	bar.value = GameState.player_xp % 100
	bar.custom_minimum_size = Vector2(0, 8)
	bar.show_percentage = false
	vb.add_child(bar)
	var cls := Label.new()
	cls.text = "ГЕРОЙ: " + GameState.HERO_NAME
	cls.add_theme_font_size_override("font_size", 14)
	vb.add_child(cls)
	if GameState.login_streak > 1:
		var st := Label.new()
		st.text = "СЕРИЯ: %d дн." % GameState.login_streak
		st.add_theme_font_size_override("font_size", 14)
		st.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
		vb.add_child(st)
	var coins_l := Label.new()
	coins_l.text = "МОНЕТЫ %d" % GameState.coins
	coins_l.add_theme_font_size_override("font_size", 14)
	coins_l.add_theme_color_override("font_color", Color(1.0, 0.86, 0.4))
	vb.add_child(coins_l)
	var ready: int = GameState.daily_ready_count()
	if ready > 0:
		var dot := Label.new()
		dot.text = "● " + tr("Испытания: %d готово") % ready
		dot.add_theme_font_size_override("font_size", 13)
		dot.add_theme_color_override("font_color", Color(0.55, 0.95, 0.65))
		vb.add_child(dot)

func _show_splash() -> void:
	var p := GameState.pack_asset("splash.jpg")
	if not ResourceLoader.exists(p):
		p = "res://assets/images/ui/splash-hd-1440x2560.png"
	if not ResourceLoader.exists(p):
		return
	var s := TextureRect.new()
	s.texture = load(p)
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(s)
	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_property(s, "modulate:a", 0.0, 0.6)
	tw.tween_callback(s.queue_free)

func _build_view(view: String) -> void:
	_view = view
	if _root_board != null:
		_root_board.queue_free()
		_root_board = null
	if view == "root":
		menu_list.visible = false
		_build_root_board()
		return
	menu_list.visible = true
	for child in menu_list.get_children():
		child.queue_free()
	# DEDUPE_NAV — эти разделы уже есть в нижней панели
	var bottom_nav_labels := ["ИМПЕРИЯ", "ПОКУПКИ", "КОЛЛЕКЦИЯ", "НАСТРОЙКИ"]
	var items: Array = MENU_VIEWS.get(view, [])
	if items.is_empty():
		return
	for item: Array in items:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 64)
		btn.text = item[2]
		match item[0]:
			"sub":
				var target: String = item[1]
				btn.pressed.connect(func(): _build_view(target))
			"go":
				var path: String = item[1]
				btn.pressed.connect(func(): _go(path))
			"back":
				btn.pressed.connect(func(): _build_view("root"))
			"quit":
				btn.pressed.connect(_on_quit_pressed)
				if YandexSDK.is_web:
					btn.visible = false
		menu_list.add_child(btn)

func _build_root_board() -> void:
	_root_board = Control.new()
	_root_board.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root_board)
	var vp := get_viewport_rect().size
	var spots := [
		Vector2(0.50, 0.26), Vector2(0.24, 0.43), Vector2(0.76, 0.43),
		Vector2(0.24, 0.63), Vector2(0.76, 0.63), Vector2(0.50, 0.80)
	]
	var items: Array = MENU_VIEWS.get("root", [])
	for i in items.size():
		var item: Array = items[i]
		var btn := Button.new()
		btn.text = item[2]
		btn.custom_minimum_size = Vector2(300, 62)
		btn.size = Vector2(300, 62)
		btn.position = Vector2(vp.x * spots[i].x - 150.0, vp.y * spots[i].y - 31.0)
		btn.add_theme_font_size_override("font_size", 18)
		match item[0]:
			"sub":
				var target: String = item[1]
				btn.pressed.connect(func(): _build_view(target))
			"go":
				var path: String = item[1]
				btn.pressed.connect(func(): _go(path))
			"back":
				btn.pressed.connect(func(): _build_view("root"))
			"quit":
				btn.pressed.connect(_on_quit_pressed)
				if YandexSDK.is_web:
					btn.visible = false
		_root_board.add_child(btn)


const MODE_SCENES := ["game", "endless", "duel", "mob_arena", "td"]

func _go(path: String) -> void:
	AudioManager.play("click")
	for m in MODE_SCENES:
		if path.ends_with("/%s.tscn" % m):
			GameState.last_mode_scene = path
			GameState.save_settings()
			break
	get_tree().change_scene_to_file(path)

func _on_quit_pressed() -> void:
	AudioManager.play("click")
	if YandexSDK.is_web:
		return
	get_tree().quit()

func notch_shift() -> void:
	COINS_TABLO_build()
	for n in ["HighScoreLabel", "WalletLabel"]:
		var l := get_node_or_null(n)
		if l != null:
			l.visible = false
	return

	for n in ["HighScoreLabel", "WalletLabel"]:
		var l := get_node_or_null(n)
		if l != null:
			l.position.y += 40.0

func COINS_TABLO_build() -> void:
	return  # отключено: дубль статов
	var lvl := Label.new()
	lvl.name = "TABLO"
	lvl.position = Vector2(360, 54)
	lvl.size = Vector2(344, 84)
	lvl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lvl.add_theme_font_size_override("font_size", 18)
	lvl.text = "Монеты: %d\nРекорд: %d\nУровень: %d" % [GameState.coins, GameState.high_score, GameState.player_level]
	add_child(lvl)

func _apply_pack_bg() -> void:
	var bg := get_node_or_null("Background")
	var p := GameState.pack_asset("bg.jpg")
	if bg != null and ResourceLoader.exists(p):
		bg.texture = load(p)
		if bg is TextureRect:
			bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED


func _add_tv_corner() -> void:
	if has_node("TvCorner"):
		return
	var b := Button.new()
	b.name = "TvCorner"
	b.text = "ВИДЕО"
	b.custom_minimum_size = Vector2(64, 56)
	b.position = Vector2(UIKit.W - UIKit.M - 140.0, UIKit.M)
	b.tooltip_text = "ТВ-ролик"
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(func() -> void:
		AudioManager.play("click")
		get_tree().change_scene_to_file("res://scenes/media_choice.tscn"))
	add_child(b)


func _add_menu_diorama() -> void:
	var vp := get_viewport_rect().size
	var map := TextureRect.new()
	var mp := "res://assets/maps-web/campaign-field-01.png"
	if ResourceLoader.exists(mp):
		map.texture = load(mp)
	map.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	map.position = Vector2(vp.x * 0.015, vp.y * 0.50)
	map.size = Vector2(vp.x * 0.30, vp.y * 0.44)
	map.modulate = Color(1, 1, 1, 0.16)
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map)
	move_child(map, 1)
	var hp := "res://assets/images/packs/%s/hero-front.png" % GameState.style_pack
	if not ResourceLoader.exists(hp):
		hp = "res://assets/images/classes_full/warrior.png"
	var hero := TextureRect.new()
	if ResourceLoader.exists(hp):
		hero.texture = load(hp)
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hero.position = Vector2(vp.x * 0.39, vp.y * 0.28)
	hero.size = Vector2(vp.x * 0.24, vp.y * 0.62)
	hero.modulate = Color(1, 1, 1, 0.42)
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hero)
	move_child(hero, 1)
	var t := Label.new()
	t.text = "ИМПЕРИЯ · ВОЗВРАЩЕНИЕ"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.position = Vector2(0, vp.y * 0.025)
	t.size = Vector2(vp.x, 32)
	t.add_theme_font_size_override("font_size", 18)
	t.add_theme_color_override("font_color", Color(0.83, 0.66, 0.26, 0.75))
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)


func _add_shop_corner() -> void:
	var b := Button.new()
	b.name = "ShopCorner"
	b.text = "◆"
	b.custom_minimum_size = Vector2(64, 56)
	b.position = Vector2(UIKit.W - UIKit.M - 64.0, UIKit.M)
	b.tooltip_text = tr("ПОКУПКИ")
	b.pressed.connect(func() -> void:
		AudioManager.play("click")
		get_tree().change_scene_to_file("res://scenes/shop.tscn"))
	add_child(b)


func _continue_mode(mode: String) -> void:
	GameState.continue_mode = mode
	match mode:
		"campaign":
			_go("res://scenes/game.tscn")
		"td":
			_go("res://scenes/td.tscn")
		"duel":
			_go("res://scenes/duel.tscn")
		"survival_world":
			_go("res://scenes/survival.tscn")
		_:
			GameState.frontier_mode = mode == "frontier"
			GameState.rush_mode = mode == "rush"
			GameState.survival_arena = mode == "survival"
			GameState.last_mode_scene = "res://scenes/mob_arena.tscn"
			_go("res://scenes/mob_arena.tscn")


func _add_bottom_nav() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var items := [
		["КАМПАНИЯ", "res://scenes/campaign.tscn"],
		["ТРЕНИРОВКА", "res://scenes/training.tscn"],
		["СЮЖЕТ", "res://scenes/cutscene_ch01.tscn"],
		["ГЕРОЙ", "res://scenes/profile.tscn"],
		["СКИЛЫ", "res://scenes/skills.tscn"],
		["ГИЛЬДИИ", "res://scenes/guilds.tscn"],
		["ПОКУПКИ", "res://scenes/shop.tscn"],
		["ЕЩЁ", "res://scenes/settings.tscn"],
	]
	var gap := 8.0
	var left := 10.0
	var bw: float = (vp.x - left * 2.0 - gap * float(items.size() - 1)) / float(items.size())
	for i in items.size():
		var b := Button.new()
		b.name = "Nav%s" % str(i)
		b.text = tr(str(items[i][0]))
		b.position = Vector2(left + i * (bw + gap), vp.y - 92.0)
		b.size = Vector2(bw, 72.0)
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 13)
		var path: String = str(items[i][1])
		b.pressed.connect(func() -> void:
			AudioManager.play("click")
			get_tree().change_scene_to_file(path))
		add_child(b)
		if str(items[i][0]) == "ПОКУПКИ" and GameState.daily_ready_count() > 0:
			var dot := Label.new()
			dot.text = "●"
			dot.add_theme_font_size_override("font_size", 18)
			dot.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
			dot.position = b.position + Vector2(bw - 20.0, -6.0)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(dot)

func _apply_style_bg() -> void:
	var p := GameState.pack_asset("bg.jpg")
	if not ResourceLoader.exists(p):
		return
	var tr := TextureRect.new()
	tr.texture = load(p)
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)
	move_child(tr, 0)
	hide_legacy_bg()


func hide_legacy_bg() -> void:
	for c in get_children():
		if c is TextureRect and c != null:
			var nm := str(c.name).to_lower()
			if nm.contains("bg") or nm.contains("background"):
				(c as TextureRect).visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F10:
		_go("res://scenes/tv_cutscene.tscn")


var _menu_base_y := 0.0


func set_dock_inset(px: float) -> void:
	if menu_list == null:
		return
	if _menu_base_y == 0.0:
		_menu_base_y = menu_list.position.y
	menu_list.position.y = _menu_base_y - px
