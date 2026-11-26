extends CanvasLayer

## Постоянная HUD-навигация — единый хаб по всей игре.
## Верхняя панель разделов; у разделов с подпунктами открывается подменю.
## В боевых сценах панель скрывается, чтобы не мешать управлению.

const GROUPS := [
	{"t": "МЕНЮ", "p": "res://scenes/main_menu.tscn"},
	{"t": "КАМПАНИЯ", "p": "res://scenes/campaign.tscn"},
	{"t": "ТРЕНИРОВКА", "p": "res://scenes/training.tscn"},
	{"t": "КАРТА МИРА", "p": "res://scenes/world_map.tscn"},
	{"t": "ЦИНАТЕХ", "p": "res://scenes/city.tscn"},
	{"t": "ГЕРОЙ", "p": "res://scenes/profile.tscn"},
	{"t": "НАГРАДЫ", "p": "res://scenes/rewards.tscn"},
	{"t": "МАГАЗИН", "p": "res://scenes/shop.tscn"},
	{"t": "АРХИВ", "p": "res://scenes/archive.tscn"},
	{"t": "НАСТРОЙКИ", "p": "res://scenes/settings.tscn"},
]

const BATTLE := [
	"mob_arena", "td.tscn", "rts.tscn", "survival", "adventure", "game.tscn",
	"duel_arena", "duel_pvp", "endless", "mission", "dungeons", "quiz", "net_",
	"onboarding", "cutscene", "chapter_intro", "chapter_outro", "comic_reader", "tv_cutscene", "narrative",
]

var _root: Control
var _bar: HBoxContainer
var _panel: VBoxContainer
var _open := -1
var _last_visible := true


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.name = "HudNavRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UIStyle.make_theme()
	add_child(_root)
	_bar = HBoxContainer.new()
	_bar.name = "HudNavBar"
	_bar.position = Vector2(0, 6)
	_bar.add_theme_constant_override("separation", 6)
	_root.add_child(_bar)
	for i in GROUPS.size():
		_bar.add_child(_make_button(i))
	_panel = VBoxContainer.new()
	_panel.name = "HudNavPanel"
	_panel.visible = false
	_panel.add_theme_constant_override("separation", 4)
	_root.add_child(_panel)
	_call_update()


func _make_button(idx: int) -> Button:
	var g: Dictionary = GROUPS[idx]
	var b := Button.new()
	var has_items := g.has("items")
	b.text = str(g["t"])
	b.custom_minimum_size = Vector2(112, 40)
	b.add_theme_font_size_override("font_size", 13)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void: _on_pressed(idx))
	return b


func _make_sub_button(text: String, path: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240, 38)
	b.add_theme_font_size_override("font_size", 14)
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func() -> void:
		AudioManager.play("click")
		_close_panel()
		get_tree().change_scene_to_file(path))
	return b


func _on_pressed(idx: int) -> void:
	AudioManager.play("click")
	var g: Dictionary = GROUPS[idx]
	if g.has("items"):
		if _open == idx:
			_close_panel()
		else:
			_open_panel(idx)
		return
	_close_panel()
	get_tree().change_scene_to_file(str(g["p"]))


func _open_panel(idx: int) -> void:
	for c in _panel.get_children():
		c.queue_free()
	_open = idx
	_panel.visible = true
	for it in GROUPS[idx]["items"]:
		_panel.add_child(_make_sub_button(str(it[0]), str(it[1])))
	_layout()


func _close_panel() -> void:
	_open = -1
	_panel.visible = false


func _battle(path: String) -> bool:
	for k in BATTLE:
		if path.find(k) >= 0:
			return true
	return false


func _call_update() -> void:
	var cs := get_tree().current_scene
	var path := "" if cs == null else cs.scene_file_path
	var show := path != "" and not _battle(path)
	if show == _last_visible:
		return
	_last_visible = show
	_root.visible = show
	var pn := get_node_or_null("/root/Panels")
	if pn != null:
		pn.set_nav_visible(show)
	if not show:
		_close_panel()


func _process(_dt: float) -> void:
	_call_update()
	if not _root.visible:
		return
	_layout()


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	_bar.size = _bar.get_combined_minimum_size()
	var bx: float = clampf((vp.x - _bar.size.x) * 0.5, 8.0, maxf(8.0, vp.x - _bar.size.x - 8.0))
	var by: float = vp.y - _bar.size.y - 8.0
	_bar.position = Vector2(bx, by)
	if _panel.visible:
		_panel.size = _panel.get_combined_minimum_size()
		var w: float = maxf(240.0, _panel.size.x)
		_panel.size = Vector2(w, _panel.size.y)
		_panel.position = Vector2(clampf(bx, 8.0, maxf(8.0, vp.x - w - 8.0)), by - _panel.size.y - 6.0)
