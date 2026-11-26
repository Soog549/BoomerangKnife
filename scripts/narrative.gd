extends Control
## Текстовый сюжетный слой: комикс по кадру, строки, выборы, эффекты.
## Запуск: GameState.narrative_node = "<id>"; GameState.pending_scene = "res://scenes/..."
## Затем change_scene_to_file("res://scenes/narrative.tscn").

const DATA := "res://assets/data/narrative.json"
const STATE := "user://narrative_state.json"

var _nodes: Dictionary = {}
var _node: Dictionary = {}
var _lines: Array = []
var _idx := 0
var _speaker: Label
var _text: Label
var _choices: VBoxContainer
var _hint: Label
var _panel: TextureRect
var _panel_btns: HBoxContainer
var _panels: Array = []
var _panel_idx := 0
var _in_panels := false
var _busy := false

func _ready() -> void:
	get_tree().paused = false
	_nodes = _load_json(DATA).get("nodes", {})
	var id := str(GameState.narrative_node)
	if id == "" or not _nodes.has(id):
		id = "ch01_start"
	_node = _nodes.get(id, {})
	_lines = _node.get("lines", [])
	_panels = _node.get("panels", [])
	_build()
	if not _panels.is_empty():
		_show_panel()
	else:
		_show_line()

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var title := Label.new()
	title.text = str(_node.get("title", ""))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.95, 0.83, 0.45))
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 24.0
	title.offset_bottom = 66.0
	add_child(title)

	_panel = TextureRect.new()
	_panel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_panel.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.offset_top = 72.0
	_panel.offset_bottom = -140.0
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)

	_speaker = Label.new()
	_speaker.add_theme_font_size_override("font_size", 18)
	_speaker.add_theme_color_override("font_color", Color(0.55, 0.85, 0.9))
	_speaker.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_speaker.offset_left = 48.0
	_speaker.offset_right = -48.0
	_speaker.offset_top = -300.0
	_speaker.offset_bottom = -270.0
	add_child(_speaker)

	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 24)
	_text.add_theme_color_override("font_color", Color(0.93, 0.92, 0.88))
	_text.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_text.offset_left = 48.0
	_text.offset_right = -48.0
	_text.offset_top = -266.0
	_text.offset_bottom = -150.0
	add_child(_text)

	_choices = VBoxContainer.new()
	_choices.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_choices.offset_left = 64.0
	_choices.offset_right = -64.0
	_choices.offset_top = -140.0
	_choices.offset_bottom = -24.0
	_choices.add_theme_constant_override("separation", 8)
	add_child(_choices)

	_panel_btns = HBoxContainer.new()
	_panel_btns.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_panel_btns.offset_left = -320.0
	_panel_btns.offset_top = -70.0
	_panel_btns.offset_right = -24.0
	_panel_btns.offset_bottom = -20.0
	_panel_btns.add_theme_constant_override("separation", 12)
	_panel_btns.visible = false
	add_child(_panel_btns)

	_hint = Label.new()
	_hint.text = tr("коснись — дальше")
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 14)
	_hint.add_theme_color_override("font_color", Color(0.55, 0.6, 0.6))
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -32.0
	_hint.offset_bottom = -8.0
	add_child(_hint)

func _show_panel() -> void:
	_in_panels = true
	_panel.visible = true
	_speaker.visible = false
	_text.visible = false
	_choices.visible = false
	_hint.visible = false
	_panel_btns.visible = true
	_panel.texture = load(str(_panels[_panel_idx]))
	for c in _panel_btns.get_children():
		c.queue_free()
	var next := Button.new()
	next.text = tr("ДАЛЕЕ →")
	next.custom_minimum_size = Vector2(170, 48)
	next.pressed.connect(_next_panel)
	_panel_btns.add_child(next)
	var skip := Button.new()
	skip.text = tr("ПРОПУСК")
	skip.custom_minimum_size = Vector2(140, 48)
	skip.pressed.connect(_skip_panels)
	_panel_btns.add_child(skip)

func _next_panel() -> void:
	_panel_idx += 1
	if _panel_idx >= _panels.size():
		_end_panels()
		return
	_show_panel()

func _skip_panels() -> void:
	_end_panels()

func _end_panels() -> void:
	_in_panels = false
	_panel.visible = false
	_panel_btns.visible = false
	_speaker.visible = true
	_text.visible = true
	_choices.visible = true
	_show_line()

func _show_line() -> void:
	if _idx >= _lines.size():
		_show_choices()
		return
	var ln: Dictionary = _lines[_idx]
	_speaker.text = str(ln.get("speaker", ""))
	_text.text = str(ln.get("text", ""))
	_hint.visible = true

func _advance() -> void:
	if _busy or _in_panels:
		return
	_idx += 1
	_show_line()

func _show_choices() -> void:
	var arr: Array = _node.get("choices", [])
	if arr.is_empty():
		_finish()
		return
	_hint.visible = false
	for c in arr:
		var b := Button.new()
		b.text = str(c.get("text", ""))
		b.custom_minimum_size = Vector2(0, 52)
		b.pressed.connect(_on_choice.bind(c))
		_choices.add_child(b)

func _on_choice(choice: Dictionary) -> void:
	if _busy:
		return
	_busy = true
	_apply(choice.get("effects", {}))
	_finish()

func _finish() -> void:
	var nxt := str(_node.get("next", ""))
	if nxt != "" and _nodes.has(nxt):
		_node = _nodes[nxt]
		_lines = _node.get("lines", [])
		_panels = _node.get("panels", [])
		_idx = 0
		_panel_idx = 0
		for c in _choices.get_children():
			c.queue_free()
		_busy = false
		if not _panels.is_empty():
			_show_panel()
		else:
			_show_line()
		return
	var target := str(GameState.pending_scene)
	GameState.narrative_node = ""
	GameState.pending_scene = ""
	if target != "":
		get_tree().change_scene_to_file(target)
	else:
		get_tree().change_scene_to_file("res://scenes/campaign.tscn")

func _unhandled_input(e: InputEvent) -> void:
	if _in_panels:
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		_advance()
	elif e is InputEventScreenTouch and e.pressed:
		_advance()
	elif e is InputEventKey and e.pressed and (e.keycode == KEY_SPACE or e.keycode == KEY_ENTER):
		_advance()

func _apply(effects: Dictionary) -> void:
	var st := _state()
	var vars: Dictionary = st.get("vars", {})
	for k in effects.keys():
		var v = effects[k]
		match str(k):
			"crystals":
				var n := int(v)
				if n >= 0:
					GameState.add_crystals(n)
				else:
					GameState.spend_crystals(-n)
			"flag":
				var fl: Dictionary = st.get("flags", {})
				fl[str(v)] = true
				st["flags"] = fl
			"item":
				var it: Dictionary = st.get("items", {})
				it[str(v)] = true
				st["items"] = it
			_:
				if str(k).begins_with("trust_"):
					var tr: Dictionary = st.get("trust", {})
					tr[str(k)] = int(tr.get(str(k), 0)) + int(v)
					st["trust"] = tr
				else:
					vars[str(k)] = v
	st["vars"] = vars
	_save_state(st)

func _state() -> Dictionary:
	var d := _load_json(STATE)
	if not d.has("flags"):
		d["flags"] = {}
	if not d.has("items"):
		d["items"] = {}
	if not d.has("trust"):
		d["trust"] = {}
	if not d.has("vars"):
		d["vars"] = {}
	return d

func _save_state(st: Dictionary) -> void:
	var f := FileAccess.open(STATE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(st, "  "))
		f.close()

func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var s := f.get_as_text()
	f.close()
	var d = JSON.parse_string(s)
	return d if d is Dictionary else {}

func has_flag(name: String) -> bool:
	return bool(_state().get("flags", {}).get(name, false))

func trust(who: String) -> int:
	return int(_state().get("trust", {}).get("trust_" + who, 0))

func route_mult() -> float:
	return float(_state().get("vars", {}).get("reward_mult", 1.0))
