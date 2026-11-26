extends Node2D

## Survival «ВЫЖИВАНИЕ-МИР»: день/ночь, голод, рассудок, сбор, крафт, лагерь.

const W := 2400.0
const H := 2400.0
const DAY_LEN := 300.0
const REAL_DAY_SECONDS := 240.0   # 1 игровые сутки = 4 реальные минуты
const DAY_HOURS := 6.0            # светлое время: 6 часов, ночь: 18 часов
const MOON_NAMES := ["новолуние", "молодой месяц", "первая четверть", "растущая луна",
	"полнолуние", "убывающая луна", "последняя четверть", "старый месяц"]
const MOON_LIGHT := [0.15, 0.35, 0.5, 0.7, 1.0, 0.7, 0.5, 0.35]
const WEATHERS := ["ясно", "облачно", "туман", "дождь", "гроза"]
const NIGHT_LEN := 180.0

var player := Vector2(1200, 1200)
var _joy := Vector2.ZERO
var target := Vector2(1200, 1200)
var has_target := false
var cam: Camera2D
var hud: Font
var bg_tex: Texture2D = null
var prop_tex: Dictionary = {}
var _ghud

var hp := 100.0
var hunger := 100.0
var sanity := 100.0
var phase := 0.0          # 0..1 внутри суток
var day := 1
var is_night := false
var dead := false

var wood := 0
var stone := 0
var berries := 0
var has_knife := false
var camp := Vector2.ZERO
var has_camp := false
var has_house := false
var has_farm := false
var structures: Array = []
var pois: Array = []
var _night_announced := false
var _base_lost := false
var _hour := 0.0
var moon_phase := 4
var weather := "ясно"
var _weather_t := 90.0
var brightness := 1.0
var level := 1
var xp := 0
var xp_next := 20
var has_camp_build := false
var has_lantern := false
var lantern_charge := 0.0
var batteries := 0
var has_accum := false
var thirst := 100.0
var dirty_water := 0
var clean_water := 0
var fire_fuel := 0.0
var warmth := 100.0
var _boil_t := 0.0

var nodes: Array = []
var shadows: Array = []
var _t := 0.0


func _ready() -> void:
	cam = Camera2D.new()
	cam.position = player
	add_child(cam)
	cam.make_current()
	cam.zoom = Vector2(0.8, 0.8)
	var _mm = load("res://scripts/minimap_draw.gd").new()
	_mm.host = self
	_mm.world = Vector2(W, H)
	var _ml := CanvasLayer.new()
	_ml.layer = 5
	add_child(_ml)
	_ml.add_child(_mm)
	var _jl := CanvasLayer.new()
	_jl.layer = 6
	add_child(_jl)
	var _js = load("res://scripts/virtual_joystick.gd").new()
	var vp_s: Vector2 = get_viewport_rect().size
	_js.zone = Rect2(0.0, vp_s.y * 0.4, vp_s.x * 0.42, vp_s.y * 0.45)
	_js.moved.connect(func(v: Vector2) -> void: _joy = v)
	_jl.add_child(_js)
	hud = UIKit.main_font()
	if hud == null:
		hud = ThemeDB.fallback_font
	for _k in ["tree", "rock", "flower", "mine"]:
		var _p := "res://assets/props-web/%s.png" % _k
		if ResourceLoader.exists(_p):
			prop_tex[_k] = load(_p)
	var bp := GameState.map_file("survival")
	if bp == "":
		bp = "res://assets/maps-web/survival-forest-01.png"
	if not ResourceLoader.exists(bp):
		bp = GameState.mode_bg()
	if ResourceLoader.exists(bp):
		bg_tex = load(bp)
	_gen_world()
	_gen_pois()
	_load_world()
	_build_ghud()
	queue_redraw()


func _gen_pois() -> void:
	pois = [
		{"pos": Vector2(220, 260), "name": "Руины", "wood": 8, "stone": 4, "berries": 0, "batteries": 1, "looted": false},
		{"pos": Vector2(W - 240, 300), "name": "Шахта", "wood": 2, "stone": 9, "berries": 0, "batteries": 2, "looted": false},
		{"pos": Vector2(W * 0.5, H - 260), "name": "Деревня", "wood": 4, "stone": 2, "berries": 4, "looted": false},
	]


func _gen_world() -> void:
	for i in 8:
		var p := Vector2(randf_range(120, W - 120), randf_range(120, H - 120))
		nodes.append({"type": "tree", "pos": p, "hp": 2, "v": i % 3})
	for i in 8:
		var p := Vector2(randf_range(120, W - 120), randf_range(120, H - 120))
		nodes.append({"type": "stone", "pos": p, "hp": 2, "v": i % 3})
	for i in 3:
		var wp2 := Vector2(randf_range(160, W - 160), randf_range(160, H - 160))
		nodes.append({"type": "water", "pos": wp2, "hp": 99})
	for i in 7:
		var p := Vector2(randf_range(120, W - 120), randf_range(120, H - 120))
		nodes.append({"type": "berry", "pos": p, "hp": 3})
	for i in 12:
		var p := Vector2(randf_range(120, W - 120), randf_range(120, H - 120))
		nodes.append({"type": "flower", "pos": p, "hp": 1, "v": i % 3})
	for i in 4:
		var p := Vector2(randf_range(120, W - 120), randf_range(120, H - 120))
		nodes.append({"type": "mine", "pos": p, "hp": 4, "v": i % 3})


func _process(dt: float) -> void:
	if dead:
		return
	_t += dt
	if _joy.length() > 0.01:
		player += _joy * 260.0 * dt
		player.x = clampf(player.x, 0.0, W)
		player.y = clampf(player.y, 0.0, H)
	# время суток: 6 часов дня и 18 часов ночи (сутки = 4 реальные минуты)
	_hour += dt * (24.0 / REAL_DAY_SECONDS)
	if _hour >= 24.0:
		_hour -= 24.0
		day += 1
		moon_phase = (moon_phase + 1) % 8
		_save_world()
		if has_farm:
			berries += 2
		if has_camp_build:
			wood += 2
			stone += 1
		if day >= 13:
			GameState.add_coins(int(round(200.0 * GameState.narrative_mult())))
			if not GameState.route_last.is_empty():
				GameState.route_mark(str(GameState.route_last.get("point", "")), str(GameState.route_last.get("mode", "")))
			GameState.show_victory(self, "Ночей: %d" % (day - 1))
			return
	phase = _hour / 24.0
	is_night = _hour >= DAY_HOURS
	_update_weather(dt)
	brightness = _moon_brightness()
	# фонарь: ночью тратит заряд, при нуле — батарейка (если есть)
	if is_night and has_lantern and lantern_charge > 0.0:
		lantern_charge = maxf(0.0, lantern_charge - dt * 2.2)
		if lantern_charge <= 0.0 and batteries > 0:
			batteries -= 1
			lantern_charge = 60.0
			Toast.show("Свет: +60% (батарейка)")
	if has_accum and not is_night and player.distance_to(camp) < 200.0 and lantern_charge < 100.0:
		lantern_charge = minf(100.0, lantern_charge + dt * 6.0)
	# голод
	hunger = maxf(0.0, hunger - dt * (100.0 / 480.0) * GameState.codex_mult("hunger", 1.0))
	if hunger <= 0.0:
		hp -= dt * 3.0
	# жажда
	thirst = maxf(0.0, thirst - dt * (100.0 / 600.0))
	if clean_water > 0 and thirst < 75.0:
		clean_water -= 1
		thirst = minf(100.0, thirst + 35.0)
	if thirst <= 0.0:
		hp -= dt * 2.0
	# огонь и кипячение
	var fire_on := false
	if has_camp:
		if fire_fuel > 0.0:
			fire_on = true
			fire_fuel = maxf(0.0, fire_fuel - dt * (1.2 if is_night else 0.4) * GameState.codex_mult("fire", 1.0))
		if fire_on and dirty_water > 0:
			_boil_t += dt
			if _boil_t >= 3.0 * GameState.codex_mult("boil", 1.0):
				_boil_t = 0.0
				dirty_water -= 1
				clean_water += 1
	# тепло
	var warm_target := 40.0
	if is_night:
		warm_target = 15.0
	if weather == "дождь" or weather == "гроза":
		warm_target = 10.0
	if fire_on and player.distance_to(camp) < 200.0:
		warm_target = 100.0
	elif has_house and not _nearest_structure("house", player, 260.0).is_empty():
		warm_target = 85.0
	warmth = move_toward(warmth, warm_target, 6.0 * GameState.codex_mult("warmth", 1.0) * dt)
	if warmth < 25.0:
		hp -= dt * 1.2
		sanity = maxf(0.0, sanity - dt * 0.8)
	if hp <= 0.0:
		_dead()
	# рассудок ночью
	if is_night:
		sanity = maxf(0.0, sanity - dt * 1.6)
		if has_camp and player.distance_to(camp) < 180.0:
			sanity = minf(100.0, sanity + dt * 0.8)
	else:
		sanity = minf(100.0, sanity + dt * 0.5)
	# тени ночью
	var total2 := DAY_LEN + NIGHT_LEN
	if is_night and not _night_announced:
		_night_announced = true
		var wave_size := 2 + day
		for _i in wave_size:
			var ang := randf() * TAU
			shadows.append({"pos": player + Vector2(cos(ang), sin(ang)) * randf_range(420, 600), "hp": 26.0 + day * 4.0})
		if day % 4 == 0:
			var bang := randf() * TAU
			shadows.append({"pos": player + Vector2(cos(bang), sin(bang)) * 520.0,
				"hp": 260.0 + day * 20.0, "boss": true})
			Toast.show("НОЧЬ %d · БОСС ТЕНЕЙ" % day)
		else:
			Toast.show("НОЧЬ %d · тени идут (%d)" % [day, wave_size])
	elif not is_night:
		_night_announced = false
	# костёр/дом отпугивают и жгут тени
	var safe_pos := camp if has_camp else Vector2.ZERO
	for s in shadows:
		if has_camp and s["pos"].distance_to(safe_pos) < 150.0:
			s["hp"] = float(s["hp"]) - 14.0 * dt
	# цель теней: дом -> костёр -> игрок
	var focus := player
	if has_house and not structures.is_empty():
		var hs := _nearest_structure("house", player)
		if not hs.is_empty():
			focus = hs["pos"]
	elif has_camp:
		focus = camp
	for s in shadows:
		s["pos"] += (focus - s["pos"]).normalized() * (46.0 + day * 2.0) * dt
		# ближнее строение
		var st := _nearest_structure("any", s["pos"], 60.0)
		if not st.is_empty():
			s["hp"] = float(s["hp"]) - 0.0
			st["hp"] = float(st["hp"]) - 9.0 * dt
			if float(st["hp"]) <= 0.0:
				_destroy_structure(st)
			continue
		if s["pos"].distance_to(player) < 40.0:
			var lit := false
			if has_lantern and lantern_charge > 0.0:
				lit = true
			if has_camp and s["pos"].distance_to(camp) < 190.0:
				lit = true
			if has_house and not _nearest_structure("house", player, 240.0).is_empty():
				lit = true
			var dark_mult := clampf(1.6 - brightness, 0.6, 1.6)
			var base_dmg := (6.0 if lit else 12.0) if bool(s.get("boss", false)) else (4.0 if lit else 8.0)
			var dmg := base_dmg * (1.0 if lit else dark_mult)
			hp -= dt * dmg
			FX.shake(0.2, 3.0)
			sanity = maxf(0.0, sanity - dt * 1.4)
	shadows = shadows.filter(func(x): return float(x["hp"]) > 0.0)
	# движение
	if has_target:
		var d := target - player
		if d.length() > 8.0:
			player += d.normalized() * 210.0 * dt
		else:
			has_target = false
	cam.position = cam.position.lerp(player, 1.0 - pow(0.0015, dt))
	_update_ghud()
	queue_redraw()


func _dead() -> void:
	if dead:
		return
	dead = true
	shadows.clear()
	FX.shake(0.6, 7.0)
	FX.flash(0.25, Color(1.0, 0.2, 0.2, 0.5))
	GameState.show_outro(false)
	Toast.show("Смерть. День потерян (был %d)" % day)


func _unhandled_input(e: InputEvent) -> void:
	if dead:
		return
	if e is InputEventScreenTouch and e.pressed:
		var wp: Vector2 = get_global_mouse_position()
		# кнопки внизу экрана
		var vp: Vector2 = get_viewport_rect().size
		var top_left: Vector2 = cam.position - vp * 0.5
		var local: Vector2 = wp - top_left
		# точки интереса (одноразовый лут)
		for poi in pois:
			if bool(poi.get("looted", false)):
				continue
			if wp.distance_to(poi["pos"]) < 120.0:
				poi["looted"] = true
				batteries += int(poi.get("batteries", 0))
				wood += int(poi.get("wood", 0))
				stone += int(poi.get("stone", 0))
				berries += int(poi.get("berries", 0))
				Toast.show(str(poi.get("name", "Находка")) + " обыскана")
				AudioManager.play("coin")
				return
		# подкинуть дров в костёр
		if has_camp and wp.distance_to(camp) < 90.0:
			if wood >= 1:
				wood -= 1
				fire_fuel = minf(100.0, fire_fuel + 25.0)
				Toast.show("Огонь +25 · туши до холода")
				AudioManager.play("click")
			return
		# удар / сбор
		var nearest: Dictionary = {}
		var nd := 90.0
		for n in nodes:
			if int(n["hp"]) <= 0:
				continue
			var d: float = wp.distance_to(n["pos"])
			if d < nd:
				nd = d
				nearest = n
		if not nearest.is_empty():
			if str(nearest["type"]) == "tree":
				wood += 1
			elif str(nearest["type"]) == "stone":
				stone += 1
			elif str(nearest["type"]) == "water":
				dirty_water += 1
				Toast.show("Грязная вода: кипятить 1 минуту")
			else:
				berries += 1
			nearest["hp"] = int(nearest["hp"]) - 1
			_add_xp(1)
			AudioManager.play("click")
			return
		if has_knife:
			for s in shadows:
				if wp.distance_to(s["pos"]) < 110.0:
					s["hp"] = float(s["hp"]) - (12.0 + level * 3.0)
					FX.impact("crit")
					if float(s["hp"]) <= 0.0:
						_add_xp(8)
			shadows = shadows.filter(func(x): return float(x["hp"]) > 0.0)
		target = wp
		has_target = false
	elif e is InputEventScreenDrag:
		target = get_global_mouse_position()
		has_target = false


func _update_weather(dt: float) -> void:
	_weather_t -= dt
	if _weather_t > 0.0:
		return
	_weather_t = randf_range(70.0, 160.0)
	weather = WEATHERS[randi() % WEATHERS.size()]


## Яркость ночи: фаза луны минус погода. Днём — 1.0.
func _moon_brightness() -> float:
	if not is_night:
		return 1.0
	var b: float = float(MOON_LIGHT[clampi(moon_phase, 0, 7)])
	match weather:
		"облачно":
			b *= 0.8
		"туман":
			b *= 0.7
		"дождь":
			b *= 0.6
		"гроза":
			b *= 0.45
	return clampf(b, 0.08, 1.0)


func _add_xp(n: int) -> void:
	xp += n
	while xp >= xp_next:
		xp -= xp_next
		level += 1
		xp_next = int(xp_next * 1.35)
		hp = minf(100.0 + (level - 1) * 10.0, hp + 20.0)
		Toast.show("УРОВЕНЬ %d · +HP" % level)


func _open_codex() -> void:
	_save_world()
	get_tree().change_scene_to_file("res://scenes/codex.tscn")


func _craft(slot: int) -> void:
	match slot:
		0:  # костёр
			if has_camp:
				Toast.show("Костёр уже есть")
				return
			if wood < 10:
				Toast.show("Нужно 10 дерева")
				return
			wood -= 10
			has_camp = true
			camp = player
			Toast.show("Костёр разведён")
		1:  # стена
			if wood < 5 or stone < 2:
				Toast.show("Нужно 5 дерева и 2 камня")
				return
			wood -= 5
			stone -= 2
			_add_structure("wall", 70.0)
			Toast.show("Стена поставлена")
			_add_xp(4)
		2:  # дом (ядро базы)
			if has_house:
				Toast.show("Дом уже стоит")
				return
			if wood < 25 or stone < 12:
				Toast.show("Нужно 25 дерева и 12 камня")
				return
			wood -= 25
			stone -= 12
			has_house = true
			_add_structure("house", 220.0)
			Toast.show("Дом построен — база держится")
			_add_xp(12)
		3:  # ферма
			if has_farm:
				Toast.show("Ферма уже есть")
				return
			if wood < 15 or berries < 2:
				Toast.show("Нужно 15 дерева и 2 ягоды")
				return
			wood -= 15
			berries -= 2
			has_farm = true
			_add_structure("farm", 90.0)
			Toast.show("Ферма заложена (+2 ягоды в день)")
		4:  # лагерь (производство)
			if has_camp_build:
				Toast.show("Лагерь уже есть")
				return
			if wood < 12 or stone < 6:
				Toast.show("Нужно 12 дерева и 6 камня")
				return
			wood -= 12
			stone -= 6
			has_camp_build = true
			_add_structure("camp", 120.0)
			Toast.show("Лагерь: +2 дерева и +1 камень в день")
		5:  # фонарь (свет)
			if has_lantern:
				Toast.show("Фонарь уже есть")
				return
			if wood < 8 or stone < 4:
				Toast.show("Нужно 8 дерева и 4 камня")
				return
			wood -= 8
			stone -= 4
			has_lantern = true
			lantern_charge = 80.0
			Toast.show("Фонарь собран (80%)")
		6:  # нож
			if has_knife:
				Toast.show("Нож уже есть")
				return
			if wood < 5 or stone < 3:
				Toast.show("Нужно 5 дерева и 3 камня")
				return
			wood -= 5
			stone -= 3
			has_knife = true
			Toast.show("Нож скрафчен")
		_:  # еда
			if berries <= 0:
				Toast.show("Нет ягод")
				return
			berries -= 1
			hunger = minf(100.0, hunger + 25.0)


func _add_structure(kind: String, hp: float) -> void:
	var off := Vector2(cos(structures.size() * 1.9), sin(structures.size() * 1.9)) * 70.0
	structures.append({"type": kind, "pos": player + off, "hp": hp, "max": hp})


func _nearest_structure(kind: String, from: Vector2, radius: float = 1e9) -> Dictionary:
	var best: Dictionary = {}
	var bd := radius
	for st in structures:
		if kind != "any" and str(st["type"]) != kind:
			continue
		var d: float = from.distance_to(st["pos"])
		if d < bd:
			bd = d
			best = st
	return best


func _destroy_structure(st: Dictionary) -> void:
	structures.erase(st)
	if str(st["type"]) == "house":
		has_house = false
		_base_lost = true
		Toast.show("ДОМ РАЗРУШЕН")
	elif str(st["type"]) == "farm":
		has_farm = false
	FX.shake(0.4, 5.0)


func _draw() -> void:
	var night := is_night
	var bg := Color(0.05, 0.06, 0.10) if night else Color(0.12, 0.16, 0.14)
	draw_rect(Rect2(-400, -400, W + 800, H + 800), bg)
	if bg_tex != null:
		var tint := Color(0.30, 0.34, 0.46) if night else Color(0.62, 0.66, 0.72)
		draw_texture_rect(bg_tex, Rect2(0, 0, W, H), false, tint)
	# сетка земли
	for x in range(0, int(W), 200):
		for y in range(0, int(H), 200):
			var par: int = int(x / 200) + int(y / 200)
			var c := Color(1, 1, 1, 0.03) if par % 2 == 0 else Color(0, 0, 0, 0.03)
			draw_rect(Rect2(x, y, 198, 198), c)
	# лагерь
	if has_camp:
		var fk := clampf(fire_fuel / 100.0, 0.0, 1.0)
		draw_circle(camp, 34.0, Color(1.0, 0.55 + 0.2 * fk, 0.2, 0.45 + 0.45 * fk))
		draw_circle(camp, 62.0, Color(1.0, 0.7, 0.3, 0.05 + 0.1 * fk))
	# строения базы
	for st in structures:
		var sp: Vector2 = st["pos"]
		var kind := str(st["type"])
		if kind == "house":
			draw_rect(Rect2(sp.x - 34, sp.y - 40, 68, 52), Color(0.32, 0.22, 0.14, 0.95))
			draw_colored_polygon(PackedVector2Array([sp + Vector2(-42, -40), sp + Vector2(0, -74), sp + Vector2(42, -40)]), Color(0.55, 0.18, 0.14))
			draw_rect(Rect2(sp.x - 8, sp.y - 6, 16, 18), Color(0.12, 0.08, 0.06))
		elif kind == "wall":
			draw_rect(Rect2(sp.x - 26, sp.y - 16, 52, 26), Color(0.42, 0.30, 0.18, 0.95))
			draw_rect(Rect2(sp.x - 26, sp.y - 16, 52, 6), Color(0.55, 0.40, 0.24))
		elif kind == "farm":
			draw_rect(Rect2(sp.x - 30, sp.y - 14, 60, 30), Color(0.30, 0.20, 0.12, 0.9))
			for _fx in 3:
				for _fy in 2:
					draw_circle(Vector2(sp.x - 18 + _fx * 18, sp.y - 2 + _fy * 14), 5.0, Color(0.35, 0.65, 0.28))
		elif kind == "camp":
			draw_rect(Rect2(sp.x - 32, sp.y - 26, 64, 40), Color(0.24, 0.20, 0.14, 0.95))
			draw_colored_polygon(PackedVector2Array([sp + Vector2(-38, -26), sp + Vector2(0, -56), sp + Vector2(38, -26)]), Color(0.45, 0.35, 0.20))
			draw_rect(Rect2(sp.x - 6, sp.y - 6, 12, 16), Color(0.12, 0.08, 0.06))
		var ratio: float = clampf(float(st["hp"]) / float(st["max"]), 0.0, 1.0)
		if ratio < 0.999:
			draw_rect(Rect2(sp.x - 28, sp.y - 62, 56, 5), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(sp.x - 28, sp.y - 62, 56 * ratio, 5), Color(0.4, 0.85, 0.5))
	# точки интереса
	for poi in pois:
		var pp: Vector2 = poi["pos"]
		var col := Color(0.35, 0.75, 0.9, 0.9) if not bool(poi.get("looted", false)) else Color(0.4, 0.4, 0.4, 0.6)
		draw_colored_polygon(PackedVector2Array([pp + Vector2(0, -16), pp + Vector2(16, 0), pp + Vector2(0, 16), pp + Vector2(-16, 0)]), col)
		draw_string(hud, pp + Vector2(-10, 34), str(poi.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.75))
	# ресурсы
	for n in nodes:
		if int(n["hp"]) <= 0:
			continue
		var p: Vector2 = n["pos"]
		var v: int = int(n.get("v", 0))
		var _pt = prop_tex.get(str(n["type"]))
		if _pt != null:
			var _sz := 54.0
			if str(n["type"]) == "tree": _sz = 84.0
			elif str(n["type"]) == "flower": _sz = 34.0
			elif str(n["type"]) == "mine": _sz = 56.0
			var _tint := Color(1, 1, 1, 1)
			if v == 1: _tint = Color(0.88, 1.0, 0.95, 1.0)
			elif v == 2: _tint = Color(0.95, 0.86, 1.0, 1.0)
			draw_texture_rect(_pt, Rect2(p.x - _sz * 0.5, p.y - _sz * 0.8, _sz, _sz), false, _tint)
			continue
		match str(n["type"]):
			"tree":
				draw_circle(p + Vector2(6, 2), 22.0, Color(0, 0, 0, 0.18))
				draw_rect(Rect2(p.x - 7, p.y - 44, 14, 46), Color(0.40, 0.26, 0.16))
				draw_rect(Rect2(p.x - 7, p.y - 44, 6, 46), Color(0.30, 0.19, 0.11))
				var leaf1 := Color(0.10, 0.36, 0.42)
				var leaf2 := Color(0.14, 0.48, 0.52)
				var leaf3 := Color(0.24, 0.62, 0.58)
				if v == 1:
					leaf1 = Color(0.30, 0.38, 0.14); leaf2 = Color(0.42, 0.50, 0.18); leaf3 = Color(0.60, 0.66, 0.24)
				elif v == 2:
					leaf1 = Color(0.28, 0.20, 0.44); leaf2 = Color(0.40, 0.28, 0.56); leaf3 = Color(0.56, 0.40, 0.70)
				draw_circle(p + Vector2(0, -54), 26.0, leaf1)
				draw_circle(p + Vector2(-14, -44), 18.0, leaf2)
				draw_circle(p + Vector2(14, -44), 18.0, leaf2)
				draw_circle(p + Vector2(0, -64), 16.0, leaf3)
			"stone":
				draw_circle(p + Vector2(4, 5), 20.0, Color(0, 0, 0, 0.18))
				var rock := PackedVector2Array([
					p + Vector2(-18, 6), p + Vector2(-10, -14), p + Vector2(6, -18),
					p + Vector2(18, -6), p + Vector2(16, 12), p + Vector2(0, 18),
					p + Vector2(-14, 14)])
				var sc := Color(0.38, 0.34, 0.28)
				if v == 1: sc = Color(0.30, 0.32, 0.40)
				elif v == 2: sc = Color(0.44, 0.28, 0.20)
				draw_colored_polygon(rock, sc)
				draw_circle(p + Vector2(-6, -6), 6.0, Color(0.86, 0.72, 0.42))
			"water":
				draw_circle(p, 26.0, Color(0.18, 0.42, 0.72, 0.9))
				draw_circle(p, 19.0, Color(0.32, 0.58, 0.88, 0.8))
			"berry":
				draw_circle(p, 16.0, Color(0.24, 0.44, 0.28))
				for bi in 5:
					var ba: float = TAU * float(bi) / 5.0 + 0.4
					draw_circle(p + Vector2(cos(ba), sin(ba)) * 8.0, 4.5, Color(0.95, 0.72, 0.25))
				draw_circle(p, 4.0, Color(1.0, 0.86, 0.45))
			"flower":
				draw_line(p + Vector2(0, 8), p + Vector2(0, -10), Color(0.20, 0.55, 0.55), 3.0)
				var fc := Color(0.95, 0.82, 0.40)
				if v == 1: fc = Color(0.35, 0.85, 0.85)
				elif v == 2: fc = Color(0.90, 0.45, 0.75)
				for fi in 6:
					var fa: float = TAU * float(fi) / 6.0
					draw_circle(p + Vector2(cos(fa), sin(fa)) * 8.0, 5.0, fc)
				draw_circle(p, 4.0, Color(0.30, 0.85, 0.85))
			"mine":
				draw_circle(p + Vector2(4, 8), 20.0, Color(0, 0, 0, 0.18))
				for mi in 3:
					var ma: float = -PI / 2.0 + (float(mi) - 1.0) * 0.6
					var tip := p + Vector2(cos(ma), sin(ma)) * 26.0
					var mc := Color(0.35, 0.75, 0.78)
					if v == 1: mc = Color(0.85, 0.62, 0.20)
					elif v == 2: mc = Color(0.62, 0.40, 0.85)
					draw_line(p, tip, mc, 8.0)
					draw_circle(tip, 5.0, Color(0.95, 0.82, 0.40))
	# тени
	for s in shadows:
		var sr := 34.0 if bool(s.get("boss", false)) else 24.0
		draw_circle(s["pos"], sr, Color(0.15, 0.05, 0.25, 0.9))
		if bool(s.get("boss", false)):
			draw_arc(s["pos"], sr + 6.0, 0, TAU, 28, Color(0.9, 0.4, 0.9, 0.8), 3.0)
		draw_circle(s["pos"] + Vector2(-8, -4), 4.0, Color(0.9, 0.3, 0.9))
	# игрок — человечек
	draw_circle(player + Vector2(0, 14), 16.0, Color(0, 0, 0, 0.25))
	draw_circle(player + Vector2(0, 4), 13.0, GameState.accent())
	draw_circle(player + Vector2(0, -14), 9.0, Color(0.96, 0.85, 0.72))
	draw_circle(player + Vector2(0, -16), 3.0, Color(0.15, 0.15, 0.2))
	# HUD
	var vp: Vector2 = get_viewport_rect().size
	var tl: Vector2 = cam.position - vp * 0.5
	# HUD рисует компонент GameHUD (см. _build_ghud/_update_ghud)
	# нижняя панель строительства — компонент GameHUD
	if dead:
		draw_rect(Rect2(tl.x, tl.y, vp.x, vp.y), Color(0, 0, 0, 0.7))
		draw_string(hud, tl + Vector2(vp.x * 0.5 - 150, vp.y * 0.45), "ДЕНЬ ПОТЕРЯН", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 0.6, 0.5))


func _build_ghud() -> void:
	_ghud = preload("res://scripts/game_hud.gd").new()
	add_child(_ghud)
	_ghud.setup({
		"title": tr("ВЫЖИВАНИЕ"),
		"objective": tr("Построй базу и переживи 12 ночей · исследуй руины/шахту/деревню"),
		"chips": ["day", "time", "moon", "weather", "lvl", "hp", "hunger", "thirst", "warmth", "fire", "sanity", "wood", "stone", "berries", "light", "base"],
	})
	_ghud.pause_pressed.connect(_toggle_pause)
	_ghud.exit_pressed.connect(_exit_to_hub)
	var acts: Array = []
	for i in 8:
		var ci := _craft_info(i)
		acts.append({"t": str(ci["name"]), "cb": _craft.bind(i)})
	acts.append({"t": tr("СПРАВОЧНИК"), "cb": _open_codex})
	_ghud.set_actions(acts)
	_update_ghud()


func _update_ghud() -> void:
	if _ghud == null:
		return
	_ghud.chip("day", ("НОЧЬ %d" if is_night else "ДЕНЬ %d") % day)
	var hh := int(_hour)
	var mm := int((_hour - hh) * 60.0)
	_ghud.chip("time", "%02d:%02d" % [hh, mm])
	_ghud.chip("moon", tr(MOON_NAMES[clampi(moon_phase, 0, 7)]).to_upper())
	_ghud.chip("weather", tr(weather).to_upper())
	_ghud.chip("light", "СВЕТ %d%%" % int(lantern_charge) if has_lantern else "СВЕТ —")
	_ghud.chip("lvl", "LVL %d · XP %d/%d" % [level, xp, xp_next])
	_ghud.chip("hp", "HP %d" % int(hp))
	_ghud.chip("hunger", "ЕДА %d" % int(hunger))
	_ghud.chip("thirst", "ВОДА %d (чит.%d/гряз.%d)" % [int(thirst), clean_water, dirty_water])
	_ghud.chip("warmth", "ТЕПЛО %d%%" % int(warmth))
	_ghud.chip("fire", "ОГОНЬ %d%%" % int(fire_fuel))
	_ghud.chip("sanity", "РАССУДОК %d" % int(sanity))
	_ghud.chip("wood", "ДЕРЕВО %d" % wood)
	_ghud.chip("stone", "КАМЕНЬ %d" % stone)
	_ghud.chip("berries", "ЯГОДЫ %d" % berries)
	if has_house:
		var hs := _nearest_structure("house", player)
		var pct := 0
		if not hs.is_empty():
			pct = int(round(100.0 * float(hs["hp"]) / float(hs["max"])))
		_ghud.chip("base", "ДОМ %d%%" % pct)
	else:
		_ghud.chip("base", "ДОМ —")


func _toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	if _ghud != null:
		_ghud.set_objective(tr("ПАУЗА — нажми II, чтобы продолжить") if get_tree().paused else tr("Собери ресурсы, доживи до утра · тап по земле — идти"))


func _exit_to_hub() -> void:
	get_tree().paused = false
	if not GameState.route_last.is_empty():
		get_tree().change_scene_to_file("res://scenes/campaign.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/training.tscn")


func _craft_info(i: int) -> Dictionary:
	match i:
		0:
			var ok := (not has_camp) and wood >= 10
			return {"name": "КОСТЁР", "cost": "10 Д · есть %d" % wood, "ok": ok,
				"need": "" if ok else ("уже есть" if has_camp else "не хватает дерева")}
		1:
			var ok := wood >= 5 and stone >= 2
			return {"name": "СТЕНА", "cost": "5 Д + 2 К · есть %d/%d" % [wood, stone], "ok": ok,
				"need": "" if ok else "не хватает ресурсов"}
		2:
			var ok := (not has_house) and wood >= 25 and stone >= 12
			return {"name": "ДОМ", "cost": "25 Д + 12 К", "ok": ok,
				"need": "" if ok else ("уже есть" if has_house else "не хватает ресурсов")}
		3:
			var ok := (not has_farm) and wood >= 15 and berries >= 2
			return {"name": "ФЕРМА", "cost": "15 Д + 2 Я", "ok": ok,
				"need": "" if ok else ("уже есть" if has_farm else "не хватает ресурсов")}
		4:
			var ok := (not has_camp_build) and wood >= 12 and stone >= 6
			return {"name": "ЛАГЕРЬ", "cost": "12 Д + 6 К", "ok": ok,
				"need": "" if ok else ("уже есть" if has_camp_build else "не хватает ресурсов")}
		5:
			var ok := (not has_lantern) and wood >= 8 and stone >= 4
			return {"name": "ФОНАРЬ", "cost": "8 Д + 4 К", "ok": ok,
				"need": "" if ok else ("уже есть" if has_lantern else "не хватает ресурсов")}
		6:
			var ok := (not has_knife) and wood >= 5 and stone >= 3
			return {"name": "НОЖ", "cost": "5 Д + 3 К", "ok": ok,
				"need": "" if ok else ("уже есть" if has_knife else "не хватает ресурсов")}
		_:
			var ok := berries >= 1
			return {"name": "ЕДА (+25)", "cost": "1 Я", "ok": ok,
				"need": "" if ok else "нет ягод"}


func _bar(pos: Vector2, w: float, v: float, col: Color) -> void:
	draw_rect(Rect2(pos, Vector2(w, 12)), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(pos, Vector2(w * clampf(v, 0.0, 1.0), 12)), col)


func _save_world() -> void:
	GameState.mode_save("survival_world", {
		"day": day, "hp": hp, "hunger": hunger, "sanity": sanity,
		"wood": wood, "stone": stone, "berries": berries,
		"has_knife": has_knife, "has_camp": has_camp,
		"camp_x": camp.x, "camp_y": camp.y,
		"has_house": has_house, "has_farm": has_farm,
		"structures": structures, "pois": pois,
		"level": level, "xp": xp, "xp_next": xp_next, "has_camp_build": has_camp_build,
		"hour": _hour, "moon": moon_phase, "weather": weather,
		"has_lantern": has_lantern, "lantern_charge": lantern_charge, "batteries": batteries, "has_accum": has_accum,
		"thirst": thirst, "dirty_water": dirty_water, "clean_water": clean_water, "fire_fuel": fire_fuel, "warmth": warmth,
	})


func _load_world() -> void:
	if not GameState.mode_has("survival_world"):
		return
	var s: Dictionary = GameState.mode_load("survival_world")
	day = int(s.get("day", 1))
	hp = float(s.get("hp", 100.0))
	hunger = float(s.get("hunger", 100.0))
	sanity = float(s.get("sanity", 100.0))
	wood = int(s.get("wood", 0))
	stone = int(s.get("stone", 0))
	berries = int(s.get("berries", 0))
	has_knife = bool(s.get("has_knife", false))
	has_camp = bool(s.get("has_camp", false))
	if has_camp:
		camp = Vector2(float(s.get("camp_x", player.x)), float(s.get("camp_y", player.y)))
	has_house = bool(s.get("has_house", false))
	has_farm = bool(s.get("has_farm", false))
	structures = s.get("structures", [])
	level = int(s.get("level", 1))
	xp = int(s.get("xp", 0))
	xp_next = int(s.get("xp_next", 20))
	has_camp_build = bool(s.get("has_camp_build", false))
	_hour = float(s.get("hour", 8.0))
	moon_phase = int(s.get("moon", 4))
	weather = str(s.get("weather", "ясно"))
	has_lantern = bool(s.get("has_lantern", false))
	lantern_charge = float(s.get("lantern_charge", 0.0))
	batteries = int(s.get("batteries", 0))
	has_accum = bool(s.get("has_accum", false))
	thirst = float(s.get("thirst", 100.0))
	dirty_water = int(s.get("dirty_water", 0))
	clean_water = int(s.get("clean_water", 0))
	fire_fuel = float(s.get("fire_fuel", 0.0))
	warmth = float(s.get("warmth", 100.0))
	var pl = s.get("pois", [])
	if pl is Array and not pl.is_empty():
		pois = pl
	Toast.show("Лагерь восстановлен: день %d" % day)
