extends CanvasLayer

## Постоянная HUD-навигация. Скрывается в боевых сценах.

var _root: Control
var _bar: HBoxContainer
var _last_visible := true

const ROUTES := [
	["МЕНЮ", "res://scenes/main_menu.tscn"],
	["ГЕРОЙ", "res://scenes/character_hub.tscn"],
	["ИНВЕНТАРЬ", "res://scenes/inventory.tscn"],
	["ПОКУПКИ", "res://scenes/shop.tscn"],
	["НАСТРОЙКИ", "res://scenes/settings.tscn"],
]

const BATTLE := ["mob_arena", "td.tscn", "rts.tscn", "survival", "adventure", "game.tscn", "duel_arena", "endless", "mission", "dungeons", "quiz", "net_"]


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UIStyle.make_theme()
	add_child(_root)
	_bar = HBoxContainer.new()
	_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar.position = Vector2(0, 6)
	_bar.size = Vector2(1280, 40)
	_bar.add_theme_constant_override("separation", 6)
	_root.add_child(_bar)
	for r in ROUTES:
		var b := Button.new()
		b.text = str(r[0])
		b.custom_minimum_size = Vector2(120, 32)
		b.size = Vector2(120, 32)
		b.add_theme_font_size_override("font_size", 13)
		b.focus_mode = Control.FOCUS_NONE
		var path := str(r[1])
		b.pressed.connect(func() -> void:
			AudioManager.play("click")
			get_tree().change_scene_to_file(path))
		_bar.add_child(b)
	_call_update()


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


func _process(_dt: float) -> void:
	_call_update()
	if _root.visible:
		var vp := get_viewport().get_visible_rect().size
		_bar.position = Vector2((vp.x - _bar.size.x) * 0.5, 6)
		_bar.size = Vector2(_bar.get_combined_minimum_size().x, 40)
