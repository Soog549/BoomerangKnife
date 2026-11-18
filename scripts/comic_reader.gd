extends Control

var chapter := 1
var pages: Array = []
var idx := 0
var _zoom := 1.0
var _tex: TextureRect
var _lbl: Label

func _ready() -> void:
	chapter = clampi(int(GameState.comic_chapter), 1, 36)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_tex = TextureRect.new()
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tex.offset_bottom = -72.0
	_tex.pivot_offset = Vector2(get_viewport_rect().size.x * 0.5, (get_viewport_rect().size.y - 72.0) * 0.5)
	add_child(_tex)
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -64.0
	bar.offset_left = 16.0
	bar.offset_right = -16.0
	bar.add_theme_constant_override("separation", 12)
	add_child(bar)
	var prev := _mkbtn("◀")
	prev.pressed.connect(_prev)
	bar.add_child(prev)
	_lbl = Label.new()
	_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(_lbl)
	var nxt := _mkbtn("▶")
	nxt.pressed.connect(_next)
	bar.add_child(nxt)
	var back := _mkbtn("НАЗАД")
	back.pressed.connect(_back)
	bar.add_child(back)
	var zout := _mkbtn("－")
	zout.pressed.connect(func() -> void: _set_zoom(_zoom / 1.5))
	bar.add_child(zout)
	var zin := _mkbtn("＋")
	zin.pressed.connect(func() -> void: _set_zoom(_zoom * 1.5))
	bar.add_child(zin)
	var topnav := HBoxContainer.new()
	topnav.set_anchors_preset(Control.PRESET_TOP_WIDE)
	topnav.offset_left = 16.0
	topnav.offset_right = -16.0
	topnav.offset_top = 12.0
	topnav.offset_bottom = 60.0
	add_child(topnav)
	var pch := _mkbtn("◀ ГЛАВА")
	pch.pressed.connect(func() -> void: _go_chapter(-1))
	topnav.add_child(pch)
	var spc := Control.new()
	spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topnav.add_child(spc)
	var nch := _mkbtn("ГЛАВА ▶")
	nch.pressed.connect(func() -> void: _go_chapter(1))
	topnav.add_child(nch)
	_load_pages()
	_show()

func _mkbtn(t: String) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(96, 52)
	return b

func _load_pages() -> void:
	pages.clear()
	for p in range(1, 21):
		var path := "res://assets/comic/all/ch%02d-%02d.jpg" % [chapter, p]
		if not ResourceLoader.exists(path):
			path = "res://assets/story-web/ch%02d-%02d.jpg" % [chapter, p]
		if ResourceLoader.exists(path):
			pages.append(path)

func _show() -> void:
	if pages.is_empty():
		_lbl.text = "КОМИКС S1 · глава %d — нет страниц" % chapter
		_tex.texture = null
		return
	_tex.texture = load(pages[idx])
	_lbl.text = "Глава %d · %d / %d" % [chapter, idx + 1, pages.size()]

func _go_chapter(d: int) -> void:
	chapter = clampi(chapter + d, 1, 36)
	idx = 0
	_tex.position = Vector2.ZERO
	_load_pages()
	_show()


func _set_zoom(z: float) -> void:
	_zoom = clampf(z, 1.0, 3.5)
	_tex.scale = Vector2(_zoom, _zoom)
	if _zoom <= 1.0:
		_tex.position = Vector2.ZERO


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(_zoom * 1.15)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(_zoom / 1.15)
	if _zoom <= 1.0:
		return
	if e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_tex.position += e.relative
	elif e is InputEventScreenDrag:
		_tex.position += e.relative


func _next() -> void:
	if idx < pages.size() - 1:
		idx += 1
		_show()

func _prev() -> void:
	if idx > 0:
		idx -= 1
		_show()

func _back() -> void:
	get_tree().change_scene_to_file("res://scenes/archive.tscn")
