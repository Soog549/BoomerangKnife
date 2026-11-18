extends Control
## Тренировка: все режимы по отдельности + LAN.

const MODES := [
	["АРЕНА", "res://scenes/mob_arena.tscn"],
	["ОБОРОНА (TD)", "res://scenes/td.tscn"],
	["СТРАТЕГИЯ (RTS)", "res://scenes/rts.tscn"],
	["МИШЕНЬ", "res://scenes/game.tscn"],
	["ВЫЖИВАНИЕ", "res://scenes/survival.tscn"],
	["ПРИКЛЮЧЕНИЕ", "res://scenes/adventure.tscn"],
	["КВИЗ", "res://scenes/quiz.tscn"],
	["ДУЭЛЬ", "res://scenes/duel.tscn"],
	["LAN (СЕТЬ)", "res://scenes/net_screen.tscn"],
	["РЕДАКТОР", "res://scenes/editor.tscn"],
	["ПОДЗЕМЕЛЬЯ", "res://scenes/dungeons.tscn"],
]

func _ready() -> void:
	AudioManager.play("click")
	var vp: Vector2 = get_viewport_rect().size
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.04, 0.08)
	bg.size = vp
	add_child(bg)
	var t := Label.new()
	t.text = "ТРЕНИРОВКА · ВСЕ РЕЖИМЫ"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.position = Vector2(0, 26)
	t.size = Vector2(vp.x, 40)
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", Color(0.83, 0.66, 0.26))
	add_child(t)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.position = Vector2(40, 100)
	grid.size = Vector2(vp.x - 80, vp.y - 220)
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 16)
	add_child(grid)
	for m in MODES:
		var b := Button.new()
		b.text = str(m[0])
		b.custom_minimum_size = Vector2(0, 108)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 18)
		var path := str(m[1])
		var _maint := ["editor.tscn", "duel.tscn", "dungeons.tscn", "quiz.tscn", "survival.tscn", "adventure.tscn"]
		var _rework := ["target.tscn", "adventure.tscn", "survival.tscn"]
		var _is_m := false
		for _mx in _maint:
			if path.find(_mx) >= 0:
				_is_m = true
		if _is_m:
			b.text = b.text + " ⚙ ТЕХ.РАБОТЫ"
			b.disabled = true
		else:
			b.text = b.text + " ⚙ доработки"
		b.pressed.connect(func() -> void:
			AudioManager.play("click")
			if path.find("game.tscn") >= 0:
				GameState.skip_intro = true
				ScreenFlow.mark_training_done()
			get_tree().change_scene_to_file(path))
		grid.add_child(b)
	var _rows := int(ceil(float(grid.get_child_count()) / 3.0))
	var _ch := _rows * 108.0 + (_rows - 1) * 16.0
	grid.position.y = maxf(96.0, (vp.y - _ch) * 0.5 - 6.0)
