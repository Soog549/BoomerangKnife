extends Control

## НОВЫЙ МАГАЗИН: Рынок (бесплатно) · Лавка (платно) · Кузня.
## Только реальные товары: герои/скины, оружие/щиты, расходники, валюта, наборы.

var _tab := 0
var _owned: Dictionary = {}
var _rewarded: Dictionary = {}
var _content: VBoxContainer
var _tab_buttons: Array = []
var _vp := Vector2(1280, 720)

const GOLD := Color(0.83, 0.66, 0.26)
const TEAL := Color(0.35, 0.86, 0.82)
const CREAM := Color(0.95, 0.9, 0.8)
const DARK := Color(0.04, 0.05, 0.08, 0.94)


func _ready() -> void:
	theme = UIStyle.make_theme()
	if GameState.mode_has("shop_owned"):
		var _d = GameState.mode_load("shop_owned")
		if _d is Dictionary:
			_owned = _d.get("owned", {})
			_rewarded = _d.get("rewarded", {})
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_vp = get_viewport_rect().size
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.07)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var title := Label.new()
	title.text = "ПОКУПКИ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 14)
	title.size = Vector2(_vp.x, 42)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", GOLD)
	add_child(title)

	var wallet := Label.new()
	wallet.text = "МОНЕТЫ %d · КРИСТАЛЛЫ %d · ОСКОЛКИ %d · ТОКЕНЫ %d" % [GameState.coins, GameState.crystals, GameState.shards, GameState.revive_tokens]
	wallet.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wallet.position = Vector2(0, 54)
	wallet.size = Vector2(_vp.x, 24)
	wallet.add_theme_font_size_override("font_size", 14)
	wallet.add_theme_color_override("font_color", CREAM)
	add_child(wallet)

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.position = Vector2(0, 84)
	tabs.size = Vector2(_vp.x, 42)
	tabs.add_theme_constant_override("separation", 12)
	add_child(tabs)
	var names := ["РЫНОК", "ЛАВКА", "КУЗНЯ"]
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.custom_minimum_size = Vector2(180, 40)
		b.add_theme_font_size_override("font_size", 16)
		var idx: int = i
		b.pressed.connect(func() -> void: _tab = idx; _refresh_tabs(); _build())
		tabs.add_child(b)
		_tab_buttons.append(b)

	var sc := ScrollContainer.new()
	sc.position = Vector2((_vp.x - minf(980.0, _vp.x - 80.0)) * 0.5, 136)
	sc.size = Vector2(minf(980.0, _vp.x - 80.0), _vp.y - 250)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	_content = VBoxContainer.new()
	_content.custom_minimum_size = Vector2(minf(980.0, _vp.x - 80.0), 0)
	_content.add_theme_constant_override("separation", 10)
	sc.add_child(_content)

	var back := Button.new()
	back.text = "НАЗАД"
	back.custom_minimum_size = Vector2(200, 52)
	back.position = Vector2((_vp.x - 200.0) * 0.5, _vp.y - 92.0)
	back.pressed.connect(func() -> void:
		AudioManager.play("click")
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	add_child(back)

	_refresh_tabs()
	_build()


func _refresh_tabs() -> void:
	for i in _tab_buttons.size():
		var b: Button = _tab_buttons[i]
		b.modulate = Color(1, 1, 1, 1) if i == _tab else Color(0.55, 0.55, 0.6, 1)


func _clear() -> void:
	for c in _content.get_children():
		c.queue_free()


func _section(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", GOLD)
	_content.add_child(l)


func _note(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.65, 0.85, 0.8))
	_content.add_child(l)


func _card(title: String, sub: String, price: String, btn: String, soon: bool = false, cost: int = 0, cur: String = "", equip_idx: int = -1, equip_id: String = "") -> void:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = DARK
	sb.border_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 16)
	t.add_theme_color_override("font_color", CREAM)
	v.add_child(t)
	var sl := Label.new()
	sl.text = sub
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sl.add_theme_font_size_override("font_size", 12)
	sl.add_theme_color_override("font_color", Color(0.7, 0.76, 0.85))
	v.add_child(sl)
	var pr := Label.new()
	pr.text = price
	pr.add_theme_font_size_override("font_size", 13)
	pr.add_theme_color_override("font_color", GOLD)
	v.add_child(pr)
	var b := Button.new()
	var _is_owned: bool = _owned.has(title)
	var _eq_owned: bool = equip_id != "" and GameState.is_equipment_owned(equip_id)
	var _eq_slot := ""
	if equip_id != "":
		_eq_slot = str(Economy.find_equipment(equip_id).get("slot", ""))
	var _eq_equipped: bool = _eq_owned and str(GameState.equipped.get(_eq_slot, "")) == equip_id
	var _can_equip: bool = (_is_owned and equip_idx >= 0 and GameState.avatar != equip_idx) or (_eq_owned and not _eq_equipped)
	var _owned_any: bool = _is_owned or _eq_owned
	b.text = "ВЫБРАТЬ" if _can_equip else ("ВЫБРАНО" if (_eq_equipped or (_is_owned and equip_idx >= 0 and GameState.avatar == equip_idx)) else ("КУПЛЕНО" if _owned_any else btn))
	b.custom_minimum_size = Vector2(140, 44)
	b.disabled = soon or (_owned_any and not _can_equip)
	if soon:
		b.text = "СКОРО"
	elif _can_equip:
		if equip_id != "":
			b.pressed.connect(func() -> void: _equip_item(equip_id, title))
		else:
			b.pressed.connect(func() -> void: _equip(title, equip_idx))
	elif not _owned_any:
		if equip_id != "":
			b.pressed.connect(func() -> void: _buy_item(title, equip_id, cost))
		else:
			b.pressed.connect(func() -> void: _buy(title, cost, cur))
	h.add_child(b)
	_content.add_child(p)


func _item_card(it: Dictionary, slot: String) -> void:
	var eid := str(it.get("id", ""))
	if eid == "":
		return
	var nm := str(it.get("name", eid))
	var price := int(it.get("price", 0))
	var lvl := GameState.item_level(eid)
	_card(nm, "%s · ур.%d" % [slot.to_upper(), lvl], "%d монет" % price, "КУПИТЬ", false, price, "item:" + eid, -1, eid)


func _slot_label(slot: String) -> String:
	match slot:
		"weapon": return "ОРУЖИЕ"
		"shield": return "ЩИТ"
		"helmet": return "ШЛЕМ"
		"armor": return "БРОНЯ"
		"boots": return "САПОГИ"
		"ring": return "КОЛЬЦО"
	return slot.to_upper()


func _buy_item(title: String, eid: String, price: int) -> void:
	AudioManager.play("click")
	if GameState.coins < price:
		Toast.show("Не хватает монет")
		return
	GameState.spend_coins(price)
	GameState.purchase_equipment(eid)
	GameState.equip_item(eid)
	GameState.save_settings()
	Toast.show("Куплено и надето: " + title)
	_build()


func _equip_item(eid: String, title: String) -> void:
	AudioManager.play("click")
	GameState.equip_item(eid)
	GameState.save_settings()
	Toast.show("Надето: " + title)
	_build()


func _build() -> void:
	_clear()
	if _tab == 0:
		_section("РЫНОК · БЕСПЛАТНО")
		_note("Игру можно пройти без покупок. Только реальные товары: герои/скины, оружие/щиты, расходники, валюта, наборы. Стили не продаются.")
		_section("ГЕРОИ / СКИНЫ")
		_card("Инженер", "Скин героя-рабочего", "900 монет", "КУПИТЬ", false, 900, "coins", 17)
		_card("Рыцарь", "Классический скин", "900 монет", "КУПИТЬ", false, 900, "coins", 4)
		_card("Лучник", "Скин дальнего боя", "900 монет", "КУПИТЬ", false, 900, "coins", 3)
		_section("ОРУЖИЕ / ЩИТЫ")
		for _slot in ["weapon", "shield"]:
			var _arr := ItemsDB.build_slot(_slot)
			for _i in mini(2, _arr.size()):
				_item_card(_arr[_i], _slot)
		_section("РАСХОДНИКИ")
		_card("Токен возрождения", "Один раз за забег", "1200 монет", "КУПИТЬ", false, 1200, "revive")
		_card("Бустер сердца", "+1 сердце на забег", "300 монет", "КУПИТЬ", false, 300, "booster:heart")
		_section("ВАЛЮТА")
		_card("100 монет", "За просмотр рекламы", "бесплатно", "ПОЛУЧИТЬ", false, -1, "free")
		_card("10 кристаллов", "За просмотр рекламы", "бесплатно", "ПОЛУЧИТЬ", false, -1, "free")
		_section("НАБОРЫ")
		_card("Стартовый", "Скин + оружие + 300 монет", "300 кристаллов", "СКОРО", true)
		_card("Боевой", "Возрождение + XP-бустер", "150 кристаллов", "СКОРО", true)
	elif _tab == 1:
		_center_block("ЛАВКА", "ТЕХ РАБОТЫ", "Платные наборы, кристаллы и подписка появятся после запуска. Без pay-to-win: только косметика и удобство.")
	else:
		_section("КУЗНЯ · ПЕРЕПЛАВКА")
		_note("Осколки — из дублей и наград. Обменивай на монеты/кристаллы; ковка оружия и апгрейд щитов — скоро.")
		_card("50 монет", "Переплавка осколков", "3 осколка", "ПЕРЕПЛАВИТЬ", false, 3, "craft")
		_card("10 кристаллов", "Переплавка осколков", "20 осколков", "ПЕРЕПЛАВИТЬ", false, 20, "craft")
		_section("ЗАТОЧКА СНАРЯЖЕНИЯ")
		for _slot in ["weapon", "shield"]:
			var _eid := str(GameState.equipped.get(_slot, ""))
			if _eid == "":
				_card(("Оружие не экипировано" if _slot == "weapon" else "Щит не экипирован"), "Сначала выбери в профиле/снаряжении", "—", "СКОРО", true)
			else:
				var _it := Economy.find_equipment(_eid)
				var _nm := str(_it.get("name", _eid))
				var _lvl := GameState.item_level(_eid)
				var _uc := GameState.upgrade_cost(_eid)
				var _q := str(_it.get("quality_name", ""))
				var _maxed: bool = _lvl >= 10
				_card("Заточка: " + _nm, "%s · ур.%d/%d" % [_q, _lvl, 10], "МАКС" if _maxed else "%d монет" % _uc, "МАКС" if _maxed else "УЛУЧШИТЬ", _maxed, 0, "equip:" + _eid)


func _buy(title: String, cost: int, cur: String) -> void:
	AudioManager.play("click")
	if cur == "revive":
		if GameState.coins < cost:
			Toast.show("Не хватает монет")
			return
		GameState.spend_coins(cost)
		GameState.revive_tokens += 1
		GameState.save_settings()
		Toast.show("Токен возрождения +1")
		_build()
		return
	if cur.begins_with("booster:"):
		if GameState.coins < cost:
			Toast.show("Не хватает монет")
			return
		GameState.spend_coins(cost)
		GameState.add_booster(cur.substr(8), 1)
		GameState.save_settings()
		Toast.show("Бустер +1")
		_build()
		return
	if cur.begins_with("equip:"):
		var _eid2 := cur.substr(6)
		if GameState.item_level(_eid2) >= 10:
			Toast.show("Максимальный уровень")
			_build()
			return
		if GameState.upgrade_item(_eid2):
			Toast.show("Улучшено: " + title)
		else:
			Toast.show("Нужно %d монет" % GameState.upgrade_cost(_eid2))
		_build()
		return
	if cur == "craft":
		if GameState.shards < cost:
			Toast.show("Не хватает осколков")
			return
		GameState.shards -= cost
		if title.find("монет") >= 0:
			GameState.coins += 50
		elif title.find("кристалл") >= 0:
			GameState.crystals += 10
		GameState.save_settings()
		GameState.mode_save("shop_owned", {"owned": _owned, "rewarded": _rewarded})
		Toast.show("Создано: " + title)
		_build()
		return
	if cost < 0:
		if _rewarded.has(title):
			Toast.show("Уже получено")
			return
		_rewarded[title] = true
		if title.find("монет") >= 0:
			GameState.coins += 100
		elif title.find("кристалл") >= 0:
			GameState.crystals += 10
		GameState.save_settings()
		GameState.mode_save("shop_owned", {"owned": _owned, "rewarded": _rewarded})
		Toast.show("Получено: " + title)
		_build()
		return
	if _owned.has(title):
		return
	if cur == "coins":
		if GameState.coins < cost:
			Toast.show("Не хватает монет")
			return
		GameState.coins -= cost
	elif cur == "crystals":
		if GameState.crystals < cost:
			Toast.show("Не хватает кристаллов")
			return
		GameState.crystals -= cost
	_owned[title] = true
	GameState.save_settings()
	GameState.mode_save("shop_owned", {"owned": _owned, "rewarded": _rewarded})
	Toast.show("Куплено: " + title)
	_build()


func _equip(title: String, idx: int) -> void:
	AudioManager.play("click")
	GameState.avatar = idx
	GameState.save_settings()
	Toast.show("Выбрано: " + title)
	_build()


func _center_block(title: String, big: String, note: String) -> void:
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 28)
	t.add_theme_color_override("font_color", GOLD)
	_content.add_child(t)
	var b := Label.new()
	b.text = big
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_size_override("font_size", 44)
	b.add_theme_color_override("font_color", TEAL)
	_content.add_child(b)
	var n := Label.new()
	n.text = note
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.add_theme_font_size_override("font_size", 15)
	n.add_theme_color_override("font_color", CREAM)
	_content.add_child(n)
