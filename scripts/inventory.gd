extends Control
## Экран инвентаря на едином UI-каркасе (компактные строки, отступы, переносы).

@onready var wallet_label: Label = $WalletLabel
@onready var rows: VBoxContainer = $Scroll/Rows
@onready var armed_label: Label = $ArmedLabel

var _detail_text := ""


func _ready() -> void:
	theme = UIStyle.make_theme()
	AudioManager.play("click")
	_fix_layout()
	_rebuild()
	GameState.economy_changed.connect(_rebuild)
	GameState.coins_changed.connect(func(t: int) -> void:
		wallet_label.text = tr("Монеты: %d • Кристаллы: %d") % [t, GameState.crystals])


func _fix_layout() -> void:
	var sc := get_node_or_null("Scroll")
	if sc != null:
		sc.position = Vector2(UIKit.M, 112)
		sc.size = Vector2(UIKit.W - UIKit.M * 2.0, 918)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var hint := get_node_or_null("HintLabel")
	if hint != null:
		hint.position = Vector2(UIKit.M, 1042)
	var spots := {
		"ShopButton": Vector2(UIKit.M, 1152),
		"ClearButton": Vector2(UIKit.M + 216, 1152),
		"GlyphsBtn": Vector2(UIKit.M + 432, 1152),
		"BackButton": Vector2(UIKit.M, 1204),
	}
	var sizes := {
		"ShopButton": Vector2(200, 40),
		"ClearButton": Vector2(200, 40),
		"GlyphsBtn": Vector2(200, 40),
		"BackButton": Vector2(UIKit.W - UIKit.M * 2.0, 44),
	}
	for n in spots:
		var b := get_node_or_null(n)
		if b != null:
			b.anchor_left = 0.0
			b.anchor_top = 0.0
			b.anchor_right = 0.0
			b.anchor_bottom = 0.0
			b.position = spots[n]
			b.size = sizes[n]


func _rebuild() -> void:
	wallet_label.text = tr("Монеты: %d • Кристаллы: %d") % [GameState.coins, GameState.crystals]
	armed_label.text = tr("В лоадауте: %s") % _armed_name()
	for child in rows.get_children():
		child.queue_free()
	_build_boosters()
	_build_consumables()
	_build_equipment()
	_build_glyphs()


func _build_boosters() -> void:
	var any := false
	for b: Dictionary in Economy.BOOSTER_ITEMS:
		if GameState.booster_count(b.id) > 0:
			any = true
	if not any:
		return
	UIKit.section(rows, tr("БУСТЕРЫ"))
	for b: Dictionary in Economy.BOOSTER_ITEMS:
		var cnt := GameState.booster_count(b.id)
		if cnt <= 0:
			continue
		var txt := "%s — %s  (x%d)" % [tr(b.label), tr(b.desc), cnt]
		UIKit.item(rows, txt, tr("В ЛОАДАУТ"), func() -> void:
			GameState.armed_booster = b.id
			GameState.save_settings()
			AudioManager.play("click")
			_rebuild())


func _build_consumables() -> void:
	var any := false
	for c: Dictionary in Economy.CONSUMABLE_ITEMS:
		if GameState.consumable_count(c.id) > 0:
			any = true
	if not any:
		return
	UIKit.section(rows, tr("ПРЕДМЕТЫ"))
	for c: Dictionary in Economy.CONSUMABLE_ITEMS:
		var cnt := GameState.consumable_count(c.id)
		if cnt <= 0:
			continue
		var txt := "%s — %s  (x%d)" % [tr(c.label), tr(c.desc), cnt]
		UIKit.item(rows, txt, tr("ИСПОЛЬЗОВАТЬ"), func() -> void:
			AudioManager.play("click"))


func _build_equipment() -> void:
	var owned_items: Array = []
	for slot in ItemsDB.SLOTS:
		for it in ItemsDB.build_slot(str(slot)):
			if GameState.is_equipment_owned(str(it["id"])):
				owned_items.append(it)
	UIKit.section(rows, tr("СНАРЯЖЕНИЕ"))
	if owned_items.is_empty():
		UIKit.item(rows, tr("Пока пусто — загляни в магазин"), tr("МАГАЗИН"), func() -> void:
			AudioManager.play("click")
			get_tree().change_scene_to_file("res://scenes/shop.tscn"), true)
		return
	var counts: Dictionary = GameState.equipment_set_counts()
	if not counts.is_empty():
		var best_set := ""
		var best := 0
		for k in counts:
			if int(counts[k]) > best:
				best = int(counts[k])
				best_set = str(k)
		UIKit.item(rows, tr("Сет «%s»: %d/6") % [best_set, best], "+", func() -> void: pass, true)
	if _detail_text != "":
		var dl := Label.new()
		dl.text = _detail_text
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6))
		dl.add_theme_font_size_override("font_size", 14)
		rows.add_child(dl)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	rows.add_child(grid)
	for it in owned_items:
		var eq_id: String = str(it["id"])
		var slot: String = str(it["slot"])
		var equipped: bool = GameState.equipped_in(slot) == eq_id
		var col: Color = it.get("color", Color(0.7, 0.7, 0.8))
		var nm := str(it.get("name", ""))
		var sub := "%s · ур.%d · %s" % [str(it.get("quality_name", "")), int(it.get("req_level", 1)), str(it.get("stats_text", ""))]
		var b := Button.new()
		b.custom_minimum_size = Vector2(92, 92)
		b.text = nm.substr(0, 10)
		b.add_theme_font_size_override("font_size", 11)
		b.add_theme_color_override("font_color", col.lerp(Color(1, 1, 1), 0.25))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(col.r * 0.12, col.g * 0.12, col.b * 0.12, 0.95)
		sb.border_color = Color(1.0, 0.86, 0.45) if equipped else Color(col.r, col.g, col.b, 0.85)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		b.add_theme_stylebox_override("normal", sb)
		b.tooltip_text = "%s\n%s\n%s" % [nm, sub, tr("надето") if equipped else tr("тап — надеть")]
		b.pressed.connect(func() -> void:
			AudioManager.play("click")
			if GameState.equipped_in(slot) == eq_id:
				GameState.unequip_slot(slot)
				_detail_text = "%s — %s · %s" % [nm, sub, tr("снято")]
			else:
				GameState.equip_item(eq_id)
				_detail_text = "%s — %s · %s" % [nm, sub, tr("надето")]
			_rebuild())
		grid.add_child(b)

func _build_glyphs() -> void:
	UIKit.section(rows, tr("ГЛИФЫ"))
	for g: Dictionary in Economy.GLYPHS:
		var active := GameState.glyph_active(g.id)
		var txt := "%s — %s" % [tr(g.label), tr(g.desc)]
		if active:
			txt += tr("  (активен)")
		UIKit.item(rows, txt, tr("АКТИВЕН") if active else tr("В МАГАЗИН"),
			func() -> void:
				AudioManager.play("click")
				get_tree().change_scene_to_file("res://scenes/shop.tscn"),
			active)


func _armed_name() -> String:
	if GameState.armed_booster == "":
		return tr("— (не выбран)")
	for b: Dictionary in Economy.BOOSTER_ITEMS:
		if b.id == GameState.armed_booster:
			return str(b.label)
	return GameState.armed_booster


func _on_clear_pressed() -> void:
	GameState.armed_booster = ""
	GameState.save_settings()
	AudioManager.play("click")
	_rebuild()


func _on_shop_pressed() -> void:
	AudioManager.play("click")
	get_tree().change_scene_to_file("res://scenes/shop.tscn")


func _on_glyphs_pressed() -> void:
	AudioManager.play("click")
	get_tree().change_scene_to_file("res://scenes/glyphs.tscn")


func _on_back_pressed() -> void:
	AudioManager.play("click")
	get_tree().change_scene_to_file("res://scenes/profile.tscn")
