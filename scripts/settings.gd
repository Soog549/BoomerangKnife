extends Control

const APP_VERSION := ""
const STYLE_ORDER := ["base", "imperial", "epic", "space", "anime", "eurasia", "norse", "kids", "cyber", "dark", "icon-flat", "noir", "holiday", "wuxia", "biomech", "arcade", "imperial-2", "imperial-3", "space-2"]
var _row_values: Array = []
var style_preview_tex: TextureRect = null
const DIFF_ORDER := ["easy", "normal", "hard", "survival"]

@onready var volume_label: Label = $Center/VBox/VolumeLabel
@onready var volume_slider: HSlider = $Center/VBox/VolumeSlider
@onready var music_label: Label = $Center/VBox/MusicLabel
@onready var music_slider: HSlider = $Center/VBox/MusicSlider
@onready var sfx_label: Label = $Center/VBox/SFXLabel
@onready var sfx_slider: HSlider = $Center/VBox/SFXSlider
@onready var shake_toggle: CheckButton = $Center/VBox/ShakeToggle
@onready var particles_toggle: CheckButton = $Center/VBox/ParticlesToggle
@onready var landscape_toggle: CheckButton = $Center/VBox/LandscapeToggle
@onready var name_edit: LineEdit = $Center/VBox/NameEdit
@onready var name_hint: Label = $Center/VBox/NameHint
@onready var yandex_auth_label: Label = $Center/VBox/YandexAuthLabel
@onready var yandex_auth_button: Button = $Center/VBox/YandexAuthButton
@onready var lang_option: OptionButton = $Center/VBox/LanguageOption
@onready var avatar_option: OptionButton = $Center/VBox/AvatarRow/AvatarOption
@onready var avatar_preview: TextureRect = $Center/VBox/AvatarRow/AvatarPreview

const AVATAR_TYPES := [
	"Воин",
	"Разбойник",
	"Маг",
	"Лучник",
	"Рыцарь",
	"Берсерк",
	"Ассасин",
	"Паладин",
	"Друид",
	"Монах",
	"Пират",
	"Самурай",
	"Ниндзя",
	"Викинг",
	"Стрелок",
	"Алхимик",
	"Некромант",
	"Инженер",
	"Охотник",
	"Шаман",
	"Чемпион",
	"Принцесса",
	"Кулачный",
	"Кинетик",
	"Пиромант",
	"Криомант",
	"Псайкер",
	"Телекинетик",
	"Мастер КИ",
	"Аурат",
	"Гравитоник",
	"Симбиот",
	"Эмпат",
]
const AVATAR_PATHS := [
	"res://assets/images/avatars/avatar_0.png",
	"res://assets/images/avatars/avatar_1.png",
	"res://assets/images/avatars/avatar_2.png",
	"res://assets/images/avatars/avatar_3.png",
	"res://assets/images/avatars/avatar_4.png",
	"res://assets/images/avatars/avatar_5.png",
	"res://assets/images/avatars/avatar_6.png",
	"res://assets/images/avatars/avatar_7.png",
	"res://assets/images/avatars/avatar_8.png",
	"res://assets/images/avatars/avatar_9.png",
	"res://assets/images/avatars/avatar_10.png",
	"res://assets/images/avatars/avatar_11.png",
	"res://assets/images/avatars/avatar_12.png",
	"res://assets/images/avatars/avatar_13.png",
	"res://assets/images/avatars/avatar_14.png",
	"res://assets/images/avatars/avatar_15.png",
	"res://assets/images/avatars/avatar_16.png",
	"res://assets/images/avatars/avatar_17.png",
	"res://assets/images/avatars/avatar_18.png",
	"res://assets/images/avatars/avatar_19.png",
	"res://assets/images/avatars/avatar_20.png",
	"res://assets/images/avatars/avatar_21.png",
]

func _ready() -> void:
	theme = UIStyle.make_theme()
	_apply_style_bg()
	_normalize_layout()
	_add_personal_rows()
	_add_extra_rows()
	_add_reset_row()
	_add_footer()
	# Убираем дубль выбора класса (старая пара Label+OptionButton) — оставлен один ряд «КЛАСС».
	for n in ["AvatarLabel", "AvatarRow"]:
		var node := find_child(n, true, false)
		if node is CanvasItem:
			(node as CanvasItem).visible = false
	_wrap_in_scroll()
	_bottom_spacer()
	_bring_back_to_front()

func _normalize_layout() -> void:
	var center := get_node_or_null("Center")
	if center is Control:
		(center as Control).position = Vector2((UIKit.W - 720.0) * 0.5, 36)
		(center as Control).size = Vector2(720.0, UIKit.H - 72.0 - 64.0)
	var vb := get_node_or_null("Center/VBox")
	if vb is Control:
		(vb as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bb := get_node_or_null("Center/VBox/BackButton")
	if bb is Button:
		var b := bb as Button
		b.reparent(self)
		b.position = Vector2(UIKit.M, UIKit.H - UIKit.M - UIKit.BTN_H)
		b.size = Vector2(200.0, UIKit.BTN_H)


func _add_personal_rows() -> void:
	_row_values.clear()
	var vb := get_node_or_null("Center/VBox")
	if vb == null:
		return
	vb.add_child(_prow(tr("КЛАСС"), AVATAR_TYPES[clampi(GameState.avatar, 0, AVATAR_TYPES.size() - 1)], _cycle_class))
	vb.add_child(_prow(tr("СТИЛЬ"), GameState.style_pack.to_upper(), _cycle_style))
	vb.add_child(_style_preview())
	vb.add_child(_prow(tr("СЛОЖНОСТЬ"), tr(GameState.difficulty.to_upper()), _cycle_diff))
	vb.add_child(_prow(tr("УПРАВЛЕНИЕ"), tr(GameState.control_mode.to_upper()), _cycle_mode))
	vb.add_child(_prow(tr("АВТОПРИЦЕЛ"), tr("ВКЛ") if GameState.auto_aim else tr("ВЫКЛ"), _cycle_aim))
	vb.add_child(_prow(tr("ДРОП"), tr("ВКЛ") if GameState.arena_drops else tr("ВЫКЛ"), _cycle_drop))
	vb.add_child(_prow(tr("ВЫЖИВАНИЕ"), tr("ВКЛ") if GameState.survival_mode else tr("ВЫКЛ"), _cycle_surv))
	vb.add_child(_prow(tr("КНОПКИ"), tr("СПРАВА") if GameState.btn_side == "right" else tr("СЛЕВА"), _cycle_btn_side))
	vb.add_child(_prow(tr("СКИН"), str(GameState.current_skin().get("label", "—")), _cycle_skin))
	vb.add_child(_skin_preview_row())
	vb.add_child(_prow(tr("ВИБРАЦИЯ"), tr(_haptics_name()), _cycle_haptics))
	vb.add_child(_profile_row())


func _profile_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var exp_b := Button.new()
	exp_b.text = tr("СОХРАНИТЬ ПРОФИЛЬ")
	exp_b.custom_minimum_size = Vector2(0, 44)
	exp_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exp_b.pressed.connect(func() -> void:
		var p := GameState.export_profile_to_downloads()
		var msg := tr("Профиль сохранён") if p != "" else tr("Не удалось сохранить")
		_show_toast(msg + ((": " + p) if p != "" else "")))
	row.add_child(exp_b)
	var imp_b := Button.new()
	imp_b.text = tr("ЗАГРУЗИТЬ")
	imp_b.custom_minimum_size = Vector2(0, 44)
	imp_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	imp_b.pressed.connect(func() -> void:
		var dl := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
		var path := dl.path_join("boomerangknife_profile.cfg") if dl != "" else "user://bk_profile_backup.cfg"
		if GameState.import_profile(path):
			_show_toast(tr("Профиль загружен"))
			get_tree().reload_current_scene()
		else:
			_show_toast(tr("Файл профиля не найден")))
	row.add_child(imp_b)
	return row


func _show_toast(txt: String) -> void:
	var l := Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.offset_top = -120
	l.offset_bottom = -40
	l.offset_left = -400
	l.offset_right = 400
	add_child(l)
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		if is_instance_valid(l):
			l.queue_free())


func _prow(title: String, value: String, cb: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l := Label.new()
	l.text = title
	l.custom_minimum_size = Vector2(180, 0)
	row.add_child(l)
	var prev_b := Button.new()
	prev_b.text = "<"
	prev_b.custom_minimum_size = Vector2(56, 44)
	prev_b.pressed.connect(func() -> void: cb.call(-1))
	row.add_child(prev_b)
	var v := Label.new()
	v.text = value
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var next_b := Button.new()
	next_b.text = ">"
	next_b.custom_minimum_size = Vector2(56, 44)
	next_b.pressed.connect(func() -> void: cb.call(1))
	row.add_child(next_b)
	_row_values.append(v)
	return row


func _cycle_class(d: int) -> void:
	var total: int = AVATAR_TYPES.size()
	if total <= 0:
		return
	GameState.avatar = (GameState.avatar + d + total) % total
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _cycle_style(d: int) -> void:
	var i: int = STYLE_ORDER.find(GameState.style_pack)
	GameState.style_pack = STYLE_ORDER[(i + d + STYLE_ORDER.size()) % STYLE_ORDER.size()]
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _style_preview() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	style_preview_tex = TextureRect.new()
	style_preview_tex.custom_minimum_size = Vector2(180, 130)
	style_preview_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(style_preview_tex)
	var info := Label.new()
	info.text = tr("Предпросмотр стиля: фон, моб, нож, щит")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 13)
	info.add_theme_color_override("font_color", Color(0.7, 0.75, 0.85))
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	_refresh_style_preview()
	return row


func _refresh_style_preview() -> void:
	if style_preview_tex == null:
		return
	var p := "res://assets/images/packs/%s/hero-front.png" % GameState.style_pack
	if ResourceLoader.exists(p):
		style_preview_tex.texture = load(p)
	elif ResourceLoader.exists("res://assets/images/packs/%s/knife-1.png" % GameState.style_pack):
		style_preview_tex.texture = load("res://assets/images/packs/%s/knife-1.png" % GameState.style_pack)


func _cycle_diff(d: int) -> void:
	var i: int = DIFF_ORDER.find(GameState.difficulty)
	GameState.difficulty = DIFF_ORDER[(i + d + DIFF_ORDER.size()) % DIFF_ORDER.size()]
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _cycle_skin(d: int) -> void:
	var n: int = GameState.SKINS.size()
	if n <= 0:
		return
	GameState.selected_skin = (GameState.selected_skin + d + n) % n
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _cycle_btn_side(d: int) -> void:
	GameState.btn_side = "right" if GameState.btn_side == "left" else "left"
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _rebuild_settings() -> void:
	if _row_values.size() >= 9:
		_row_values[0].text = AVATAR_TYPES[clampi(GameState.avatar, 0, AVATAR_TYPES.size() - 1)]
		_row_values[1].text = GameState.style_pack.to_upper()
		_refresh_style_preview()
		_row_values[2].text = tr(GameState.difficulty.to_upper())
		_row_values[3].text = GameState.control_mode.to_upper()
		_row_values[4].text = tr("ВКЛ") if GameState.auto_aim else tr("ВЫКЛ")
		_row_values[5].text = tr("ВКЛ") if GameState.arena_drops else tr("ВЫКЛ")
		_row_values[6].text = tr("ВКЛ") if GameState.survival_mode else tr("ВЫКЛ")
		_row_values[7].text = tr("СПРАВА") if GameState.btn_side == "right" else tr("СЛЕВА")
		_row_values[8].text = str(GameState.current_skin().get("label", "—"))


func _add_footer() -> void:
	var vb := get_node_or_null("Center/VBox")
	if vb == null:
		return
	var sup := Button.new()
	sup.text = tr("ПОДДЕРЖКА")
	sup.custom_minimum_size = Vector2(0, 48)
	sup.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/support.tscn"))
	vb.add_child(sup)
	var diag := Button.new()
	diag.text = tr("ДИАГНОСТИКА")
	diag.custom_minimum_size = Vector2(0, 48)
	diag.visible = false
	diag.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/diagnostics.tscn"))
	vb.add_child(diag)
	var ver := Label.new()
	var vstr: String = str(ProjectSettings.get_setting("application/config/version", "dev"))
	ver.text = tr("Версия %s") % vstr
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver.add_theme_font_size_override("font_size", 14)
	ver.add_theme_color_override("font_color", Color(0.6, 0.65, 0.75))
	vb.add_child(ver)

	AudioManager.play("click")
	volume_slider.value = GameState.volume * 100.0
	music_slider.value = GameState.music_volume * 100.0
	sfx_slider.value = GameState.sfx_volume * 100.0
	shake_toggle.button_pressed = GameState.shake_enabled
	particles_toggle.button_pressed = GameState.particles_enabled
	landscape_toggle.button_pressed = GameState.landscape_mode
	# Переключение ориентации доступно только на Android (на десктопе/вебе — скрыто)
	landscape_toggle.visible = OS.get_name() == "Android"
	volume_label.text = tr("Общая: %d") % int(volume_slider.value)
	music_label.text = tr("Музыка: %d") % int(music_slider.value)
	sfx_label.text = tr("Звуки: %d") % int(sfx_slider.value)
	name_edit.text = GameState.player_name
	# Яндекс Игры: вход только по кнопке, гость — по умолчанию
	yandex_auth_label.visible = YandexSDK.is_web
	yandex_auth_button.visible = YandexSDK.is_web and not YandexSDK.is_signed_in()
	YandexSDK.player_refreshed.connect(_on_player_refreshed)
	_update_auth_status()
	for pair in L10N.LANGS:
		lang_option.add_item(pair[1])
	lang_option.selected = L10N.index_of(GameState.locale)
	for i in AVATAR_TYPES.size():
		avatar_option.add_item(tr(AVATAR_TYPES[i]))
	avatar_option.selected = GameState.avatar
	_update_avatar_preview()

func _on_player_refreshed(name: String, signed_in: bool) -> void:
	_update_auth_status()
	if signed_in and (GameState.player_name == tr("Игрок") or GameState.player_name.is_empty()):
		name_edit.text = GameState.player_name

func _update_auth_status() -> void:
	yandex_auth_button.visible = YandexSDK.is_web and not YandexSDK.is_signed_in()
	if YandexSDK.is_signed_in():
		yandex_auth_label.text = tr("Вошли как: %s") % GameState.player_name
	else:
		yandex_auth_label.text = tr("Гость")

func _on_yandex_auth_pressed() -> void:
	AudioManager.play("click")
	YandexSDK.request_login()

func _on_language_selected(index: int) -> void:
	AudioManager.play("click")
	L10N.apply_locale(L10N.LANGS[index][0])

func _update_avatar_preview() -> void:
	var idx := clampi(GameState.avatar, 0, AVATAR_PATHS.size() - 1)
	avatar_preview.texture = load(AVATAR_PATHS[idx])

func _on_avatar_selected(index: int) -> void:
	AudioManager.play("click")
	GameState.avatar = index
	GameState.save_settings()
	_update_avatar_preview()

func _on_volume_changed(value: float) -> void:
	GameState.volume = value / 100.0
	GameState.save_settings()
	volume_label.text = tr("Общая: %d") % int(value)
	AudioManager.update_volumes()
	AudioManager.play("click")

func _on_music_changed(value: float) -> void:
	GameState.music_volume = value / 100.0
	GameState.save_settings()
	music_label.text = tr("Музыка: %d") % int(value)
	AudioManager.update_volumes()

func _on_sfx_changed(value: float) -> void:
	GameState.sfx_volume = value / 100.0
	GameState.save_settings()
	sfx_label.text = tr("Звуки: %d") % int(value)
	AudioManager.update_volumes()
	AudioManager.play("click")

func _on_shake_toggled(on: bool) -> void:
	GameState.shake_enabled = on
	GameState.save_settings()
	AudioManager.play("click")

func _on_particles_toggled(on: bool) -> void:
	GameState.particles_enabled = on
	GameState.save_settings()
	AudioManager.play("click")

func _on_landscape_toggled(on: bool) -> void:
	GameState.landscape_mode = on
	GameState.save_settings()
	GameState.apply_orientation()
	AudioManager.play("click")

func _on_name_submitted(new_text: String) -> void:
	var trimmed := new_text.strip_edges()
	if trimmed.is_empty():
		trimmed = tr("Игрок")
	GameState.player_name = trimmed
	name_edit.text = trimmed
	name_hint.text = tr("Имя сохранено!")
	GameState.save_settings()
	AudioManager.play("click")

func _on_name_focus_exited() -> void:
	_on_name_submitted(name_edit.text)

func _on_back_pressed() -> void:
	_on_name_submitted(name_edit.text)
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _cycle_mode(d: int) -> void:
	var modes := ["auto", "touch", "keyboard"]
	var i: int = modes.find(GameState.control_mode)
	GameState.control_mode = str(modes[(i + d + modes.size()) % modes.size()])
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _cycle_aim(d: int) -> void:
	GameState.auto_aim = not GameState.auto_aim
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _cycle_drop(d: int) -> void:
	GameState.arena_drops = not GameState.arena_drops
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _cycle_surv(d: int) -> void:
	GameState.survival_mode = not GameState.survival_mode
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _wrap_in_scroll() -> void:
	var center := get_node_or_null("Center")
	var vb := get_node_or_null("Center/VBox")
	if vb == null or center == null:
		return
	if get_node_or_null("Scroll") != null:
		return
	var sc := ScrollContainer.new()
	sc.name = "Scroll"
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.offset_left = (UIKit.W - 720.0) * 0.5
	sc.offset_right = -(UIKit.W - 720.0) * 0.5
	sc.offset_top = 96.0
	sc.offset_bottom = -100.0
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	vb.reparent(sc)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.visible = false


func _add_reset_row() -> void:
	var vb := get_node_or_null("Center/VBox")
	if vb == null:
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var bm := Button.new()
	bm.text = tr("СБРОСИТЬ ТОЛЬКО РЕЖИМЫ")
	bm.custom_minimum_size = Vector2(0, 44)
	bm.add_theme_font_size_override("font_size", 13)
	bm.pressed.connect(func() -> void:
		GameState.reset_modes_only()
		AudioManager.play("click")
		Toast.show(tr("Прогресс режимов сброшен")))
	row.add_child(bm)
	var b := Button.new()
	b.text = tr("СБРОСИТЬ ПРОГРЕСС")
	b.custom_minimum_size = Vector2(0, 48)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_color_override("font_color", Color(1.0, 0.6, 0.55))
	row.add_child(b)
	vb.add_child(row)

	var dlg := ConfirmationDialog.new()
	dlg.title = tr("Сброс прогресса")
	dlg.dialog_text = tr("Удалить весь прогресс: монеты, уровни, снаряжение, сейвы режимов? Отменить будет нельзя.")
	dlg.ok_button_text = tr("СБРОСИТЬ")
	dlg.cancel_button_text = tr("Отмена")
	add_child(dlg)
	dlg.confirmed.connect(func() -> void:
		GameState.reset_all()
		AudioManager.play("click")
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	b.pressed.connect(func() -> void:
		AudioManager.play("click")
		dlg.popup_centered())


func _haptics_name() -> String:
	match GameState.haptics_level:
		0:
			return "ВЫКЛ"
		1:
			return "СЛАБАЯ"
		2:
			return "СРЕДНЯЯ"
	return "СИЛЬНАЯ"


func _cycle_haptics(_d: int) -> void:
	GameState.haptics_level = (GameState.haptics_level + 1) % 4
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _bottom_spacer() -> void:
	var vb := get_node_or_null("Center/VBox")
	if vb == null:
		return
	if vb.get_node_or_null("BottomSpacer") != null:
		return
	var sp := Control.new()
	sp.name = "BottomSpacer"
	sp.custom_minimum_size = Vector2(0, 170)
	vb.add_child(sp)


func _bring_back_to_front() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var back: Control = null
	for n in get_children():
		if n is Button and str((n as Button).text).find("НАЗАД") != -1:
			back = n as Control
			break
	if back == null:
		var found := find_child("BackButton", true, false)
		if found is Button:
			back = found as Control
	if back == null:
		return
	back.set_anchors_preset(Control.PRESET_TOP_LEFT)
	back.position = Vector2(36.0, vp.y - 96.0)
	_dock_back = back
	_dock_back_y = back.position.y
	back.size = Vector2(200.0, 52.0)
	back.z_index = 50
	back.move_to_front()


const SKIN_FILES := [
	"knife_gold", "knife_neon", "knife_ice", "knife_ruby", "knife_shadow", "knife_elektro",
	"knife_toxic", "knife_cosmos", "knife_zona", "knife_desert", "knife_retro", "knife_empire",
]


func _skin_preview_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var idx: int = clampi(GameState.selected_skin, 0, SKIN_FILES.size() - 1)
	var tex := TextureRect.new()
	tex.custom_minimum_size = Vector2(48, 48)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var path := "res://assets/images/knives/%s.png" % SKIN_FILES[idx]
	if ResourceLoader.exists(path):
		tex.texture = load(path)
	row.add_child(tex)
	var info := Label.new()
	info.text = tr("Скин меняет вид ножа и его цвет в бою")
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 13)
	info.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	return row


func _add_extra_rows() -> void:
	var vb := get_node_or_null("Center/VBox")
	if vb == null:
		return
	vb.add_child(_prow(tr("АКЦЕНТ"), _accent_name(), _cycle_accent))
	vb.add_child(_prow(tr("ТЕМА"), tr("СВЕТЛАЯ") if GameState.theme_light else tr("ТЁМНАЯ"), _toggle_theme))
	vb.add_child(_prow(tr("ЦИФРЫ УРОНА"), tr("ВКЛ") if GameState.damage_numbers else tr("ВЫКЛ"), _toggle_damage_numbers))
	vb.add_child(_prow(tr("СВАЙП"), tr(GameState.swipe_name()), _cycle_swipe))
	vb.add_child(_prow(tr("ЦВЕТ БРОНИ"), _armor_name(), _cycle_armor))
	vb.add_child(_prow(tr("РАЗМЕР КНОПОК"), _btn_scale_name(), _cycle_btn_scale))
	vb.add_child(_prow(tr("ПРОЗРАЧНОСТЬ"), "%d%%" % int(round(GameState.ui_alpha * 100.0)), _cycle_alpha))
	vb.add_child(_prow(tr("КРУПНЫЙ ТЕКСТ"), tr("ВКЛ") if GameState.big_text else tr("ВЫКЛ"), _toggle_big))
	vb.add_child(_prow(tr("КИНО-ЭФФЕКТ"), tr("ВКЛ") if GameState.postfx_enabled else tr("ВЫКЛ"), _toggle_postfx))
	vb.add_child(_prow(tr("КОНТРАСТ"), tr("ВКЛ") if GameState.high_contrast else tr("ВЫКЛ"), _toggle_contrast))

	var how := Button.new()
	how.text = tr("КАК ИГРАТЬ")
	how.custom_minimum_size = Vector2(0, 46)
	how.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/how_to_play.tscn"))
	vb.add_child(how)
	var ab := Button.new()
	ab.text = tr("ОБ ИГРЕ")
	ab.custom_minimum_size = Vector2(0, 46)
	ab.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/about.tscn"))
	vb.add_child(ab)
	var sup := Button.new()
	sup.text = tr("ПОДДЕРЖКА")
	sup.custom_minimum_size = Vector2(0, 46)
	sup.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/support.tscn"))
	vb.add_child(sup)
	var netb := Button.new()
	netb.text = tr("СЕТЕВАЯ ИГРА")
	netb.custom_minimum_size = Vector2(0, 46)
	netb.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/network.tscn"))
	vb.add_child(netb)
	var head := Label.new()
	head.text = tr("ПРЕСЕТЫ")
	head.add_theme_font_size_override("font_size", 14)
	head.add_theme_color_override("font_color", Color(1.0, 0.86, 0.45))
	vb.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for pr in [["НОВИЧОК", 0], ["ХАРДКОР", 1], ["ЛЕВША", 2], ["ЭКОНОМ", 3]]:
		var b := Button.new()
		b.text = tr(str(pr[0]))
		b.custom_minimum_size = Vector2(0, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 12)
		var key: int = int(pr[1])
		b.pressed.connect(func() -> void: _apply_preset(key))
		row.add_child(b)
	vb.add_child(row)


func _accent_name() -> String:
	return ["БИРЮЗА", "СИНИЙ", "ФИОЛЕТ", "КОРАЛЛ", "ЗОЛОТО", "ЗЕЛЁНЫЙ", "РОЗА", "СЕРЫЙ"][clampi(GameState.accent_index, 0, 7)]


func _btn_scale_name() -> String:
	match GameState.btn_scale_index:
		0:
			return tr("МАЛЫЕ")
		1:
			return tr("СРЕДНИЕ")
	return tr("КРУПНЫЕ")


func _cycle_accent(_d: int) -> void:
	GameState.accent_index = (GameState.accent_index + 1) % 8
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _cycle_btn_scale(_d: int) -> void:
	GameState.btn_scale_index = (GameState.btn_scale_index + 1) % 3
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _cycle_alpha(_d: int) -> void:
	GameState.ui_alpha = clampf(GameState.ui_alpha + 0.1, 0.35, 1.0)
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _toggle_big(_d: int) -> void:
	GameState.big_text = not GameState.big_text
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _toggle_contrast(_d: int) -> void:
	GameState.high_contrast = not GameState.high_contrast
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _apply_preset(key: int) -> void:
	match key:
		0:
			GameState.difficulty = "easy"
			GameState.btn_scale_index = 2
			GameState.ui_alpha = 0.9
			GameState.big_text = true
			GameState.btn_side = "right"
		1:
			GameState.difficulty = "hard"
			GameState.btn_scale_index = 0
			GameState.ui_alpha = 0.55
			GameState.big_text = false
			GameState.btn_side = "right"
		2:
			GameState.btn_side = "left"
			GameState.btn_scale_index = 1
		3:
			GameState.shake_enabled = false
			GameState.particles_enabled = false
			GameState.ui_alpha = 0.7
	AudioManager.play("level")
	GameState.save_settings()
	_rebuild_settings()


func _armor_name() -> String:
	return ["СТАЛЬ", "ТЕПЛО", "ЛЁД", "ХВОЯ"][clampi(GameState.armor_palette, 0, 3)]


func _cycle_armor(_d: int) -> void:
	GameState.armor_palette = (GameState.armor_palette + 1) % 4
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _cycle_swipe(_d: int) -> void:
	GameState.swipe_sens = (GameState.swipe_sens + 1) % 3
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _toggle_damage_numbers(_d: int) -> void:
	GameState.damage_numbers = not GameState.damage_numbers
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild_settings()


func _toggle_theme(_d: int) -> void:
	GameState.theme_light = not GameState.theme_light
	GameState.save_settings()
	AudioManager.play("click")
	get_tree().reload_current_scene()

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


func _toggle_postfx(_d: int) -> void:
	GameState.toggle_postfx()
	if has_node("/root/PostFX"):
		get_node("/root/PostFX").call("_apply")
	AudioManager.play("click")
	_rebuild_settings()

var _dock_back: Button = null
var _dock_back_y := 0.0


func set_dock_inset(px: float) -> void:
	if _dock_back != null and is_instance_valid(_dock_back):
		_dock_back.position.y = _dock_back_y - px
