extends Node2D

## Стратегия-прототип (RTS-lite): базы, юниты, ресурсы, ИИ.

const W := 1280.0
const H := 720.0
const MAP_W := 6400.0
const MAP_H := 3600.0

const RACE_UNITS := {
	"smith": {"hp": 95.0, "dmg": 9.0, "rate": 1.0, "spd": 70.0, "rng": 62.0, "cost": 50.0, "name": "Кузнец", "bonus": "+броня"},
	"cryo": {"hp": 55.0, "dmg": 8.0, "rate": 1.1, "spd": 75.0, "rng": 160.0, "cost": 55.0, "name": "Крио", "bonus": "замедление"},
	"berserk": {"hp": 110.0, "dmg": 14.0, "rate": 0.9, "spd": 110.0, "rng": 62.0, "cost": 85.0, "name": "Берсерк", "bonus": "прорыв"},
	"assassin": {"hp": 45.0, "dmg": 16.0, "rate": 1.0, "spd": 130.0, "rng": 62.0, "cost": 70.0, "name": "Ассасин", "bonus": "скрытность"},
	"hunter": {"hp": 60.0, "dmg": 12.0, "rate": 1.0, "spd": 95.0, "rng": 180.0, "cost": 65.0, "name": "Охотник", "bonus": "преследование"},
	"aurat": {"hp": 70.0, "dmg": 6.0, "rate": 1.3, "spd": 80.0, "rng": 130.0, "cost": 75.0, "name": "Аурат", "bonus": "лечение"},
	"shadow": {"hp": 50.0, "dmg": 13.0, "rate": 1.0, "spd": 115.0, "rng": 62.0, "cost": 70.0, "name": "Тень", "bonus": "дебаф"},
	"worker": {"hp": 35.0, "dmg": 4.0, "rate": 1.4, "spd": 85.0, "rng": 40.0, "cost": 25.0, "name": "Работник", "bonus": "добыча"},
}
const BUILD_KINDS := ["warrior", "archer", "worker", "smith", "assassin", "hero"]
const HotbarScript = preload("res://scripts/ui_hotbar.gd")

var gold := 200.0
var base_built := false
var my_base := {"x": 480.0, "y": MAP_H / 2.0, "hp": 300.0, "max": 300.0}
var enemy_base := {"x": MAP_W - 480.0, "y": MAP_H / 2.0, "hp": 300.0, "max": 300.0}
var units: Array = []
var shots: Array = []
var _fx_list: Array = []
var _shake := 0.0
var _shake_off := Vector2.ZERO
var over := false
var _hud_font: Font = null
var atk_lvl := 0
var hp_lvl := 0
var has_barrack := false
var has_forge := false
var win := false
var _ai_t := 0.0
var _ai_rest := 0.0
var _ai_spawn_gap := 3.0
var _ai_rest_base := 9.0
var _ai_wave_cnt := 0
var _net_t := 0.0
var is_client := false
var _gold_t := 0.0
var _sel := ""
var bg_tex: Texture2D = null
var prop_tex: Dictionary = {}
var selected: Array = []
var formation := "line"
var groups := {}
var _sel_start := Vector2.ZERO
var _selecting := false
var enemy_spawns: Array = []
var ai_spawn_idx := 0
var lane_points: Array = []
var _lane_flash := 0.0
var _wave_label := ""
var _hotbar: Control = null
var capture_points: Array = []
var creeps: Array = []
var _creep_t := 0.0
var _rift_t := 0.0
var _event_t := 0.0
var cam_offset := Vector2.ZERO
var zoom := 1.0
var _tpos := {}
var _pinch_prev := -1.0
var bld_tex := {}
var utex := {}
var _outro_shown := false
var rts_decor: Array = []
var map_bg_tex: Texture2D = null
var _rev: Array = []
var towers: Array = []
var enemy_towers: Array = []
var _ai_build_t := 0.0
var build_tower_mode := false
var wood := 0.0
var stone := 0.0
var _nodes: Array = []
var food_cap := 20
var _army_base := 15
var _farm_bonus := 5
var build_mine_mode := false
var build_farm_mode := false
var build_wall_mode := false
var farms: Array = []
var drops: Array = []
var pois: Array = []
var site_meta: Array = []
var _site_panel: PanelContainer = null
var _site_labels: Array = []
var _site_lbl: Label = null
var show_bag := false

func _clamp_cam() -> void:
	cam_offset.x = clampf(cam_offset.x, 0.0, maxf(0.0, MAP_W - W / zoom))
	cam_offset.y = clampf(cam_offset.y, 0.0, maxf(0.0, MAP_H - H / zoom))

func _s2w(p: Vector2) -> Vector2:
	return p / zoom + cam_offset

func _set_zoom(z: float) -> void:
	var center := cam_offset + Vector2(W, H) / (2.0 * zoom)
	zoom = clampf(z, 0.5, 1.6)
	cam_offset = center - Vector2(W, H) / (2.0 * zoom)
	_clamp_cam()

var _pan_t := 0.0
var _touch_count := 0
var prod_queue: Array = []
var prod_t := 0.0
@export var dk_mode := false
var wave_count := 0
var castle_hold := 0.0
var bosses_killed := 0
var stars := 0
var _boss_names := {}
var _chapter_race := {}
var has_trap := false
var has_treasury := false
var possessed: Dictionary = {}
var shout_cd := 0.0
var potion_cd := 0.0
var skill_cd := 0.0
var skill_use := 0
var profession := "Берсерк"


func _ready() -> void:
	GameState.reload_content()
	EventBus.battle_started.emit("rts")
	var _tun := _load_tuning()
	if _tun.has("food_cap"):
		food_cap = int(_tun["food_cap"])
	if _tun.has("army_base_cap"):
		_army_base = int(_tun["army_base_cap"])
	if _tun.has("farm_cap_bonus"):
		_farm_bonus = int(_tun["farm_cap_bonus"])
	_hud_font = UIKit.main_font()
	if _hud_font == null:
		_hud_font = ThemeDB.fallback_font
	profession = str(GameState.profession)
	skill_use = int(GameState.profession_level) * 5
	is_client = multiplayer.multiplayer_peer != null and not multiplayer.is_server()
	var bp := "res://assets/maps-web/rts-battlefield-01.png"
	if not ResourceLoader.exists(bp):
		bp = GameState.mode_bg()
	if ResourceLoader.exists(bp):
		bg_tex = load(bp)
	for _k in ["tree", "rock"]:
		var _pp := "res://assets/props-web/%s.png" % _k
		if ResourceLoader.exists(_pp):
			prop_tex[_k] = load(_pp)
	var _bt := {}
	for _i in [1, 2, 3]:
		var _tp := GameState.pack_asset("tower-%d.png" % _i)
		if ResourceLoader.exists(_tp):
			_bt[_i] = load(_tp)
	if _bt.has(3):
		bld_tex["citadel"] = _bt[3]
	if _bt.has(1):
		bld_tex["barracks"] = _bt[1]
		bld_tex["tower"] = _bt[1]
	if _bt.has(2):
		bld_tex["forge"] = _bt[2]
		bld_tex["wall"] = _bt[2]
	_load_unit_tex()
	var _rl = GameState.levels().get("rts", {})
	if _rl is Dictionary and _rl.has("enemy_spawns"):
		enemy_spawns = []
		for _e in _rl["enemy_spawns"]:
			enemy_spawns.append(Vector2(float(_e[0]), float(_e[1])))
	else:
		enemy_spawns = [Vector2(MAP_W - 480.0, MAP_H / 2.0)]
	if _rl is Dictionary and _rl.has("capture_points"):
		capture_points = []
		for _c in _rl["capture_points"]:
			var _cp2 := {"x": float(_c[0]), "y": float(_c[1]), "owner": 0, "t": 0.0}
			if _c.size() > 2 and bool(_c[2]):
				_cp2["castle"] = true
			capture_points.append(_cp2)
	else:
		capture_points = [
			{"x": MAP_W * 0.5, "y": MAP_H * 0.34, "owner": 0, "t": 0.0},
			{"x": MAP_W * 0.5, "y": MAP_H * 0.66, "owner": 0, "t": 0.0},
			{"x": MAP_W * 0.5, "y": MAP_H * 0.5, "owner": 0, "t": 0.0, "castle": true},
		]
	_tag_points()
	var _clusters: Array = []
	if _rl is Dictionary and _rl.has("creeps"):
		for _c in _rl["creeps"]:
			_clusters.append(Vector2(float(_c[0]), float(_c[1])))
	else:
		_clusters = [Vector2(MAP_W * 0.32, MAP_H * 0.3), Vector2(MAP_W * 0.52, MAP_H * 0.68), Vector2(MAP_W * 0.74, MAP_H * 0.42)]
	for _cp in _clusters:
		for _k in 3:
			_spawn_creep(_cp + Vector2(randf_range(-80.0, 80.0), randf_range(-80.0, 80.0)))
	var _rtsd = GameState.levels().get("rts", {})
	if _rtsd is Dictionary:
		rts_decor = _rtsd.get("decor", [])
		if GameState.campaign_active < 0:
			for _d in rts_decor:
				if _d is Dictionary:
					_d["x"] = clampf(float(_d.get("x", 0)) + randf_range(-260.0, 260.0), 200.0, MAP_W - 200.0)
					_d["y"] = clampf(float(_d.get("y", 0)) + randf_range(-260.0, 260.0), 200.0, MAP_H - 200.0)
		_nodes.clear()
		for d in rts_decor:
			var _k := str(d.get("kind", ""))
			var _res := "wood" if _k == "tree" else ("stone" if _k == "rock" else "")
			if _res != "":
				_nodes.append({"x": float(d.get("x", 0)), "y": float(d.get("y", 0)), "res": _res, "workers": 0})
		_nodes.append({"x": float(my_base["x"]), "y": float(my_base["y"]), "res": "gold", "workers": 0})
		pois = _rtsd.get("pois", [])
		for _p in pois:
			if str(_p.get("type", "")) == "camp":
				_spawn_creep(Vector2(float(_p["x"]), float(_p["y"])))
		var _cn := 1
		if GameState.campaign_active >= 0 and GameState.campaign_active < GameState.CAMPAIGN.size():
			_cn = int(GameState.CAMPAIGN[GameState.campaign_active].get("chapter", 1))
		var _maps = _rtsd.get("maps", [])
		var _mb := ""
		if _maps is Array and _maps.size() > 0:
			if GameState.campaign_active < 0:
				_mb = str(_maps[randi() % _maps.size()])
			else:
				_mb = str(_maps[_cn % _maps.size()])
		if _mb == "" or not ResourceLoader.exists(_mb):
			_mb = str(_rtsd.get("map_bg", ""))
		if _mb != "" and ResourceLoader.exists(_mb):
			map_bg_tex = null
	cam_offset = Vector2(float(my_base["x"]) - W / (2.0 * zoom), float(my_base["y"]) - H / (2.0 * zoom))
	_build_site_ui()
	_load_sites()
	_build_site_labels()
	_rebuild_lane()
	# Кампания: где по сюжету цитадель уже есть — оставляем; где нет — строим рабочим.
	var _story_ch := 0
	if GameState.campaign_active >= 0 and GameState.campaign_active < GameState.CAMPAIGN.size():
		_story_ch = int(GameState.CAMPAIGN[GameState.campaign_active].get("chapter", 0))
	base_built = _story_ch in [11, 23, 35]
	# --- темп: первые 5 минут без нападений, волны реже ---
	_ai_rest = 300.0
	_ai_t = 0.0
	if _story_ch > 0 and _story_ch <= 3:
		_ai_spawn_gap = 9.0
		_ai_rest_base = 35.0
	elif _story_ch <= 12:
		_ai_spawn_gap = 8.0
		_ai_rest_base = 30.0
	elif _story_ch <= 24:
		_ai_spawn_gap = 7.0
		_ai_rest_base = 25.0
	elif _story_ch > 24:
		_ai_spawn_gap = 6.0
		_ai_rest_base = 20.0
	Toast.show("ПЕРЕДЫШКА 5:00 — стройся, враг придёт позже")
	# --- стартовый отряд: герой + рабочий + лучник ---
	gold = 300.0
	wood = 120.0
	stone = 60.0
	_spawn(1, "hero", Vector2(float(my_base["x"]) - 120.0, float(my_base["y"]) + 70.0))
	_spawn(1, "worker", Vector2(float(my_base["x"]) - 60.0, float(my_base["y"]) + 120.0))
	_spawn(1, "archer", Vector2(float(my_base["x"]) - 190.0, float(my_base["y"]) + 120.0))
	_clamp_cam()
	var gl := FileAccess.open("res://assets/data/game-levels.json", FileAccess.READ)
	if gl:
		var gd = JSON.parse_string(gl.get_as_text())
		if gd is Dictionary:
			for lv in gd.get("levels", []):
				_boss_names[int(lv.get("chapter", 0))] = str(lv.get("boss_name", ""))
				_chapter_race[int(lv.get("chapter", 0))] = str(lv.get("people", ""))
	# гильд-бонус фракции (по профессии)
	match profession:
		"Работник":
			gold += 60.0
		"Кузнец":
			gold += 40.0
		"Целитель":
			pass
		_:
			pass
	set_process(true)
	_setup_hotbar()


func _setup_hotbar() -> void:
	_hotbar = HotbarScript.new()
	var pages := [
		{"name": "БОЙ", "slots": [
			{"id": "ability", "label": "СПОС"},
			{"id": "ult", "label": "УЛЬТ"},
			{"id": "potion", "label": "ЗЕЛЬЕ"},
			{"id": "militia", "label": "ОПОЛЧ"},
			{"id": "hire", "label": "НАЙМ"},
		]},
		{"name": "ПРИКАЗ", "slots": [
			{"id": "formation", "label": "СТРОЙ"},
			{"id": "stance", "label": "СТОЙКА"},
			{"id": "all", "label": "ВСЕ"},
			{"id": "recall", "label": "ОТЗВ"},
		]},
		{"name": "СУМКА", "slots": [
			{"id": "bag", "label": "СУМКА"},
			{"id": "atk", "label": "АТАКА"},
			{"id": "hp", "label": "НР"},
			{"id": "barrack", "label": "КАЗАРМА"},
			{"id": "forge", "label": "КУЗНЯ"},
		]},
	]
	_hotbar.setup(pages, 0, _hud_font)
	_hotbar.position = Vector2(300.0, H - 100.0)
	add_child(_hotbar)
	_hotbar.slot_pressed.connect(_on_hotbar_slot)


func _on_hotbar_slot(id: String) -> void:
	match id:
		"ability":
			_cast_ability()
		"ult":
			if skill_cd <= 0.0:
				skill_cd = 18.0
				_skill_effect()
		"potion":
			_use_potion()
		"militia":
			for u in selected:
				if str(u["kind"]) == "worker":
					u["dmg"] = 14.0
					u["aggro"] = 220.0
					u["militia"] = true
			Toast.show("ОПОЛЧЕНИЕ: рабочие в бой")
		"hire":
			var _tav: Variant = null
			for cp in capture_points:
				if str(cp.get("kind", "")) == "tavern" and int(cp["owner"]) == 1:
					_tav = cp
					break
			if _tav == null:
				Toast.show("Нужна таверна найма (юг карты)")
			elif gold < 40.0:
				Toast.show("Нужно 40 золота")
			else:
				gold -= 40.0
				_spawn(1, "warrior", Vector2(float(_tav["x"]) + randf_range(-30.0, 30.0), float(_tav["y"]) + randf_range(-30.0, 30.0)))
				Toast.show("Наёмник из таверны: -40 золота")
		"formation":
			var fs := ["line", "column", "wedge", "box"]
			formation = fs[(fs.find(formation) + 1) % fs.size()]
			Toast.show("Строй: " + formation)
		"stance":
			var order := ["hold", "aggr", "def"]
			for u in selected:
				var i := order.find(str(u.get("stance", "hold")))
				u["stance"] = order[(i + 1) % order.size()]
		"all":
			_select_all()
		"recall":
			_recall()
		"bag":
			show_bag = not show_bag
		"atk":
			_upgrade("atk")
		"hp":
			_upgrade("hp")
		"barrack":
			_build_structure("barrack")
		"forge":
			_build_structure("forge")


func _use_potion() -> void:
	if potion_cd > 0.0:
		Toast.show("Зелье: %.0f с" % potion_cd)
		return
	potion_cd = 20.0
	for u in units:
		if int(u["side"]) == 1 and Vector2(float(u["x"]) - float(my_base["x"]), float(u["y"]) - float(my_base["y"])).length() < 320.0:
			u["hp"] = minf(float(u["max"]), float(u["hp"]) + 45.0)
	Toast.show("Зелье! +45 HP союзникам")


func _fx(at: Vector2, col: Color, big: bool = false) -> void:
	_fx_list.append({"p": at, "t": 0.0, "col": col, "r": 16.0 if big else 8.0})
	_shake = maxf(_shake, 6.0 if big else 2.5)


func _dmg_fx(tgt: Dictionary, amount: float) -> float:
	var _hp := float(tgt.get("hp", 0.0)) - amount
	_fx(Vector2(float(tgt.get("x", 0.0)), float(tgt.get("y", 0.0))), Color(1.0, 0.78, 0.45), _hp <= 0.0)
	return _hp


func _process(dt: float) -> void:
	_update_site_quests()
	_update_site_labels()
	_update_site_hover()
	_shake = maxf(0.0, _shake - 34.0 * dt)
	_shake_off = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake)) if _shake > 0.0 else Vector2.ZERO
	for _f in _fx_list:
		_f["t"] = float(_f["t"]) + dt
	_fx_list = _fx_list.filter(func(_f): return float(_f["t"]) < 0.35)
	if over:
		return
	if is_client:
		_net_t += dt
		queue_redraw()
		return
	_net_t += dt
	# ВСЕЛЕНИЕ: прямое управление одним юнитом (DK) + камера на нём
	if not possessed.is_empty():
		var pmv := Vector2.ZERO
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			pmv.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			pmv.x += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			pmv.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			pmv.y += 1.0
		if pmv != Vector2.ZERO:
			possessed["x"] = clampf(float(possessed["x"]) + pmv.normalized().x * float(possessed["spd"]) * 1.6 * dt, 0.0, MAP_W)
			possessed["y"] = clampf(float(possessed["y"]) + pmv.normalized().y * float(possessed["spd"]) * 1.6 * dt, 0.0, MAP_H)
			possessed.erase("mx")
			possessed.erase("my")
		cam_offset = cam_offset.lerp(Vector2(float(possessed["x"]) - W / 2.0, float(possessed["y"]) - H / 2.0), minf(1.0, 6.0 * dt))
	# камера: пан (WASD/стрелки) + авто-подстройка под выделенных
	var sp := 380.0 * dt
	if possessed.is_empty():
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			cam_offset.x -= sp
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			cam_offset.x += sp
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			cam_offset.y -= sp
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			cam_offset.y += sp
	if possessed.is_empty():
		var mp := get_viewport().get_mouse_position()
		var mv := Vector2.ZERO
		var edge := 46.0
		if mp.x < edge: mv.x -= 1.0
		elif mp.x > W - edge: mv.x += 1.0
		if mp.y < edge: mv.y -= 1.0
		elif mp.y > H - edge: mv.y += 1.0
		if mv != Vector2.ZERO:
			cam_offset += mv.normalized() * sp
	if possessed.is_empty() and not selected.is_empty():
		var cx := 0.0
		var cy := 0.0
		for u in selected:
			cx += u["x"]
			cy += u["y"]
		cx /= selected.size()
		cy /= selected.size()
		var scr := Vector2(cx - cam_offset.x, cy - cam_offset.y)
		# авто-подстройка только если выделенные ушли к краю кадра
		if scr.x < 90.0 or scr.x > W - 90.0 or scr.y < 90.0 or scr.y > H - 90.0:
			cam_offset = cam_offset.lerp(Vector2(cx - W / 2.0, cy - H / 2.0), minf(1.0, 3.0 * dt))
	_clamp_cam()
	if multiplayer.multiplayer_peer != null and _net_t >= 0.4:
		_net_t = 0.0
		var arr: Array = []
		for u in units:
			arr.append({"s": int(u["side"]), "k": str(u["kind"]), "x": float(u["x"]), "y": float(u["y"]),
				"h": float(u["hp"]), "m": float(u["max"])})
		rpc("sync_rts", gold, arr, my_base["hp"], enemy_base["hp"], over, win)
	_gold_t += dt
	shout_cd = maxf(0.0, shout_cd - dt)
	skill_cd = maxf(0.0, skill_cd - dt)
	_lane_flash = maxf(0.0, _lane_flash - dt)
	hero_mana = minf(hero_mana_max, hero_mana + 8.0 * dt)
	if _hotbar != null:
		_hotbar.set_cooldown("ult", skill_cd, 18.0)
		_hotbar.set_cooldown("potion", potion_cd, 20.0)
		var _acd := 0.0
		if not selected.is_empty():
			_acd = maxf(0.0, float(selected[0].get("ab_cd", 0.0)))
		_hotbar.set_cooldown("ability", _acd, 8.0)
	_ai_t += dt
	_ai_build_t += dt
	if _ai_build_t >= 22.0 and enemy_towers.size() < 3 and _ai_rest <= 0.0:
		_ai_build_t = 0.0
		enemy_towers.append({
			"x": float(enemy_base["x"]) + randf_range(-150.0, 150.0),
			"y": float(enemy_base["y"]) + randf_range(-120.0, 120.0),
			"hp": 180.0, "max": 180.0, "dmg": 14.0, "cdt": 0.0, "cd": 1.0, "range": 230.0
		})
	if _gold_t >= 1.0:
		_gold_t = 0.0
		gold += 6.0
		if dk_mode and has_treasury:
			gold += 4.0
	if _ai_rest > 0.0:
		_ai_rest -= dt
	elif _ai_t >= _ai_spawn_gap:
		_ai_t = 0.0
		ai_spawn_idx = (ai_spawn_idx + 1) % enemy_spawns.size()
		var enemy_kinds := ["smith", "cryo", "berserk", "assassin", "hunter", "shadow"]
		if _ai_wave_cnt == 0:
			var wnum := int(float(wave_count) / 4.0) + 1
			_lane_flash = 4.0
			_wave_label = ""
			_wave_lane = wnum % 3
			if wnum % 9 == 0:
				_wave_label = " · КОЧЕВНИКИ"
				_spawn_nomads()
			elif wnum % 7 == 0:
				_wave_label = " · НАБЕГ"
				_spawn_raid()
			elif wnum % 5 == 0:
				_wave_label = " · КАРАВАН"
				_spawn_bonus_wave()
			if wnum % 3 == 0:
				_wave_label += " · РАЗВЕДКА"
				var _sl := (_wave_lane + 1) % 3
				for _si in 2:
					_spawn(2, "hunter", enemy_spawns[randi() % enemy_spawns.size()], _sl)
					if not units.is_empty():
						var _sc: Dictionary = units[units.size() - 1]
						_sc["hp"] = float(_sc["hp"]) * 0.6
						_sc["max"] = float(_sc["max"]) * 0.6
						_sc["dmg"] = float(_sc["dmg"]) * 0.6
						_sc["spd"] = float(_sc["spd"]) * 1.2
						_sc["scout"] = true
			if not over:
				Toast.show("ВОЛНА %d%s · враг идёт по тракту" % [wnum, _wave_label])
		_spawn(2, enemy_kinds[randi() % enemy_kinds.size()], enemy_spawns[ai_spawn_idx], _wave_lane)
		wave_count += 1
		_ai_wave_cnt += 1
		if wave_count in [8, 16, 24, 32, 36]:
			_spawn_boss()
		if _ai_wave_cnt >= 4:
			_ai_wave_cnt = 0
			_ai_rest = _ai_rest_base
	# рифт/портал (Diablo): периодический всплеск врагов
	_rift_t += dt
	if _rift_t >= 26.0 and _ai_rest <= 0.0 and wave_count > 0:
		_rift_t = 0.0
		var rp: Vector2 = enemy_spawns[randi() % enemy_spawns.size()]
		for _i in 3:
			_spawn(2, "warrior", rp + Vector2(randf_range(-44, 44), randf_range(-44, 44)))
		wave_count += 1
		Toast.show("РАЗЛОМ! Портал выпустил волну")
	# событие миссии: золотой клад (редкий ивент)
	_event_t += dt
	if _event_t >= 40.0:
		_event_t = 0.0
		gold += 120.0
		Toast.show("СОБЫТИЕ: КЛАД! +120 имени")
	# алхимия (Skyrim): зелье лечит союзников у базы
	if Input.is_key_pressed(KEY_E) and potion_cd <= 0.0:
		potion_cd = 20.0
		for u in units:
			if int(u["side"]) == 1 and Vector2(u["x"] - my_base["x"], u["y"] - my_base["y"]).length() < 320.0:
				u["hp"] = minf(float(u["max"]), float(u["hp"]) + 45.0)
		Toast.show("Зелье! +45 HP союзникам")
	potion_cd = maxf(0.0, potion_cd - dt)
	# производство в казарме (очередь, как WC3)
	if not prod_queue.is_empty():
		prod_t += dt
		var interval := 0.9 if has_barrack else 1.6
		if prod_t >= interval:
			prod_t = 0.0
			_spawn(1, str(prod_queue.pop_front()))
	# точки захвата: чьих юнитов рядом больше — тот захватывает
	for et in enemy_towers:
		var _etx = bld_tex.get("tower", null)
		if _etx:
			draw_texture_rect(_etx, Rect2(float(et["x"]) - 36.0, float(et["y"]) - 36.0, 72.0, 72.0), false, Color(1.0, 0.55, 0.55))
		else:
			draw_rect(Rect2(float(et["x"]) - 20.0, float(et["y"]) - 20.0, 40.0, 40.0), Color(0.9, 0.35, 0.35))
		draw_rect(Rect2(float(et["x"]) - 18.0, float(et["y"]) - 32.0, 36.0 * float(et["hp"]) / float(et["max"]), 5.0), Color(0.95, 0.45, 0.45))
	for cp in capture_points:
		var mine := 0
		var theirs := 0
		for u in units:
			if Vector2(u["x"] - cp["x"], u["y"] - cp["y"]).length() < 70.0:
				if int(u["side"]) == 1:
					mine += 1
				else:
					theirs += 1
		if mine > theirs:
			cp["t"] = float(cp["t"]) + dt
		elif theirs > mine:
			cp["t"] = float(cp["t"]) - dt
		if float(cp["t"]) > 2.0 and int(cp["owner"]) != 1:
			cp["owner"] = 1
			var gift := 80.0 if bool(cp.get("castle", false)) else 40.0
			gold += gift
			cp["t"] = 0.0
			if bool(cp.get("castle", false)):
				Toast.show("ГИЛЬД-ЗАМОК захвачен! +80")
			else:
				Toast.show("Точка захвачена: +40 имени")
			var _kind := str(cp.get("kind", ""))
			if _kind == "nomad":
				Toast.show("ЛАГЕРЬ КОЧЕВНИКОВ ПРИСЯГНУЛ ИМПЕРИИ!")
				for _ni in 2:
					_spawn(1, "warrior", Vector2(float(cp["x"]) + randf_range(-40.0, 40.0), float(cp["y"]) + randf_range(-40.0, 40.0)))
			elif _kind == "tavern":
				cp["tavern"] = true
				Toast.show("ТАВЕРНА НАЙМА ОТКРЫТА — найм в хотбаре")
		elif float(cp["t"]) < -2.0 and int(cp["owner"]) != 2:
			cp["owner"] = 2
			cp["tavern"] = false
			cp["t"] = 0.0
		cp["t"] = clampf(float(cp["t"]), -3.0, 3.0)
		# гильд-война: удержание замка 30с = победа
		if bool(cp.get("castle", false)):
			if int(cp["owner"]) == 1:
				castle_hold += dt
				if castle_hold >= 30.0 and not over:
					over = true
					win = true
					GameState.campaign_win()
					Toast.show("ГИЛЬД-ЗАМОК УДЕРЖАН! Победа!")
			else:
				castle_hold = 0.0
	# лагерь кочевников: пока удерживаем — присылают воинов
	for cp in capture_points:
		if str(cp.get("kind", "")) == "nomad" and int(cp["owner"]) == 1 and _my_army() < _army_cap():
			cp["rec_t"] = float(cp.get("rec_t", 0.0)) + dt
			if float(cp["rec_t"]) >= 45.0:
				cp["rec_t"] = 0.0
				_spawn(1, "warrior", Vector2(float(cp["x"]) + randf_range(-40.0, 40.0), float(cp["y"]) + randf_range(-40.0, 40.0)))
				Toast.show("Кочевники прислали воина")
	# рабочие: авто-идут на свободный узел добычи и добывают (дерево/камень/золото)
	for u in units:
		if str(u["kind"]) == "worker" and int(u["side"]) == 1:
			if float(u.get("hold_t", 0.0)) > 0.0:
				u["hold_t"] = float(u["hold_t"]) - dt
				continue
			if u.has("repair_tw"):
				var _tw3 = u["repair_tw"]
				if _tw3 != null and float(_tw3.get("hp", 0.0)) < float(_tw3.get("max", 0.0)):
					var _dd3 := Vector2(float(_tw3["x"]) - u["x"], float(_tw3["y"]) - u["y"]).length()
					if _dd3 < 90.0:
						_tw3["hp"] = minf(float(_tw3["max"]), float(_tw3["hp"]) + 18.0 * dt)
					else:
						u["mx"] = float(_tw3["x"])
						u["my"] = float(_tw3["y"])
					continue
				else:
					u.erase("repair_tw")
			if not u.has("node_idx"):
				var best := -1
				var bd := 1e18
				for ni in _nodes.size():
					var nd = _nodes[ni]
					var dd := Vector2(float(nd["x"]) - u["x"], float(nd["y"]) - u["y"]).length() + float(nd["workers"]) * 120.0
					if dd < bd:
						bd = dd
						best = ni
				if best >= 0:
					u["node_idx"] = best
					_nodes[best]["workers"] = int(_nodes[best]["workers"]) + 1
					u["mx"] = float(_nodes[best]["x"])
					u["my"] = float(_nodes[best]["y"])
			if u.has("node_idx") and int(u["node_idx"]) < _nodes.size():
				var nd2 = _nodes[int(u["node_idx"])]
				if Vector2(float(nd2["x"]) - u["x"], float(nd2["y"]) - u["y"]).length() < 80.0:
					u["g_t"] = float(u.get("g_t", 0.0)) + dt
					if float(u["g_t"]) >= 1.0:
						u["g_t"] = 0.0
						var _amt := 4.0 if bool(nd2.get("mine", false)) else 2.0
						var rr := str(nd2["res"])
						if rr == "wood":
							wood += _amt
						elif rr == "stone":
							stone += _amt
						else:
							gold += _amt
	for u in units:
		u["t"] += dt
		u["ab_cd"] = maxf(0.0, float(u.get("ab_cd", 0.0)) - dt)
		if int(u["side"]) == 1:
			for di in range(drops.size() - 1, -1, -1):
				var _dr = drops[di]
				if Vector2(float(_dr["x"]) - u["x"], float(_dr["y"]) - u["y"]).length() < 50.0:
					_apply_drop(u, str(_dr["rar"]))
					drops.remove_at(di)
			for pi in range(pois.size() - 1, -1, -1):
				var _po = pois[pi]
				var _ty := str(_po.get("type", ""))
				if _ty != "artifact" and _ty != "quest":
					continue
				if Vector2(float(_po["x"]) - u["x"], float(_po["y"]) - u["y"]).length() < 60.0:
					if _ty == "artifact":
						_apply_drop(u, "epic")
						Toast.show("АРТЕФАКТ найден!")
					else:
						GameState.add_coins(50)
						Toast.show("КВЕСТ ВЫПОЛНЕН: +50 золота")
					pois.remove_at(pi)
		if u == possessed:
			continue
		if int(u["side"]) == 0:
			# кочевник идёт к нашей цитадели; дошёл — присягает
			var nb := Vector2(float(my_base["x"]) - u["x"], float(my_base["y"]) - u["y"])
			if nb.length() > 70.0:
				u["x"] += nb.normalized().x * float(u["spd"]) * dt
				u["y"] += nb.normalized().y * float(u["spd"]) * dt
			else:
				u["side"] = 1
				u["nomad"] = false
				u["hp"] = float(u["max"])
				if u.has("tribe"):
					Toast.show("Племя «%s» присягнуло Империи!" % str(u["tribe"]))
				else:
					Toast.show("Кочевник присягнул Империи!")
			continue
		if u.has("mx"):
			var md := Vector2(float(u["mx"]) - u["x"], float(u["my"]) - u["y"])
			if md.length() > 6.0:
				u["x"] += md.normalized().x * float(u["spd"]) * dt
				u["y"] += md.normalized().y * float(u["spd"]) * dt
				continue
			u.erase("mx")
			u.erase("my")
		var target: Dictionary = {}
		var best: float = 1e9
		for o in units:
			if int(o["side"]) != int(u["side"]) and int(o["side"]) != 0:
				var dd := Vector2(o["x"] - u["x"], o["y"] - u["y"]).length()
				if dd < best:
					best = dd
					target = o
		var aggro: float = float(u.get("aggro", 190.0))
		if int(u["side"]) != 1:
			for tw in towers:
				var dtw := Vector2(float(tw["x"]) - u["x"], float(tw["y"]) - u["y"]).length()
				if dtw < best:
					best = dtw
					target = tw
		if target.is_empty() or best > aggro:
			if int(u["side"]) != 1:
				var db := Vector2(float(my_base["x"]) - u["x"], float(my_base["y"]) - u["y"]).length()
				if db <= 240.0:
					target = my_base
				else:
					target = {}
			else:
				target = {}
		# тракт: враг без цели идёт по линии атаки к нашей цитадели
		if target.is_empty() and int(u["side"]) != 1:
			var lp := _lane_next(u)
			var ld := Vector2(lp.x - u["x"], lp.y - u["y"])
			if ld.length() > 10.0:
				var lstep := ld.normalized() * float(u["spd"]) * dt
				u["x"] += lstep.x
				u["y"] += lstep.y
				continue
		if not target.is_empty():
			var d := Vector2(target["x"] - u["x"], target["y"] - u["y"])
			if d.length() > float(u.get("rng", 62.0)):
				var step := d.normalized() * float(u["spd"]) * dt
				u["x"] += step.x
				u["y"] += step.y
			else:
				u["cd"] = float(u["cd"]) - dt
				if float(u["cd"]) <= 0.0:
					u["cd"] = float(u["rate"])
					var _dk2 := str(target.get("kind", ""))
					var _dmul := _cls_mul(_cls(str(u["kind"])), "heavy" if _dk2 == "" else _cls(_dk2))
					var _st := str(u.get("stance", "hold"))
					if _st == "aggr":
						_dmul *= 1.15
					elif _st == "def":
						_dmul *= 0.85
					if target.has("stance"):
						var _dst := str(target.get("stance", "hold"))
						if _dst == "def":
							_dmul *= 0.85
						elif _dst == "aggr":
							_dmul *= 1.10
					target["hp"] = _dmg_fx(target, float(u["dmg"]) * _dmul)
					if float(target["hp"]) <= 0.0:
						_gain_exp(u)
						if target.has("kind") and int(target.get("side", 0)) != 1:
							_maybe_drop(target)
					if str(u["kind"]) == "hero":
						shots.append({"x": float(u["x"]), "y": float(u["y"]),
							"tx": float(target["x"]), "ty": float(target["y"]), "t": 0.0})
	for s in shots:
		s["t"] += dt
	shots = shots.filter(func(s): return float(s["t"]) < 0.35)
	# герои: умение «возврат» — AoE по ближайшим врагам раз в 5с
	for u in units:
		if str(u["kind"]) == "hero" and int(u["side"]) == 1:
			u["ab_cd"] = float(u.get("ab_cd", 0.0)) - dt
			if float(u["ab_cd"]) <= 0.0:
				u["ab_cd"] = 5.0
				for o in units:
					if int(o["side"]) != 1 and Vector2(o["x"] - u["x"], o["y"] - u["y"]).length() < 140.0:
						o["hp"] = float(o["hp"]) - 25.0
	# нейтральные/агро крипы (Diablo/Skyrim): бродят, агрятся на юнитов, дают лут
	_creep_t += dt
	if _creep_t >= 1.0:
		_creep_t = 0.0
		for c in creeps:
			c["wx"] = c["x"] + randf_range(-130, 130)
			c["wy"] = c["y"] + randf_range(-130, 130)
	for c in creeps:
		var tgt: Dictionary = {}
		var bd := 140.0
		for u in units:
			var dd := Vector2(u["x"] - c["x"], u["y"] - c["y"]).length()
			if dd < bd:
				bd = dd
				tgt = u
		if not tgt.is_empty():
			var dir := Vector2(tgt["x"] - c["x"], tgt["y"] - c["y"])
			if dir.length() > 30.0:
				c["x"] += dir.normalized().x * 60.0 * dt
				c["y"] += dir.normalized().y * 60.0 * dt
			else:
				c["cd"] = float(c["cd"]) - dt
				if float(c["cd"]) <= 0.0:
					c["cd"] = 1.2
					tgt["hp"] = _dmg_fx(tgt, float(c["dmg"]))
		else:
			var wd := Vector2(c["wx"] - c["x"], c["wy"] - c["y"])
			if wd.length() > 6.0:
				c["x"] += wd.normalized().x * 24.0 * dt
				c["y"] += wd.normalized().y * 24.0 * dt
	for u in units:
		for c in creeps:
			if Vector2(u["x"] - c["x"], u["y"] - c["y"]).length() < 40.0:
				c["hp"] = _dmg_fx(c, float(u["dmg"]) * dt)
	for c in creeps:
		if float(c["hp"]) <= 0.0:
			gold += float(c["lvl"]) * (30.0 if bool(c.get("elite", false)) else 10.0)
			EventBus.gold_changed.emit(gold)
			if bool(c.get("elite", false)):
				var ch := _chapter_num()
				var rar := "rare"
				if ch > 24:
					rar = "epic"
					if randf() < 0.34:
						rar = "legend"
				elif ch > 12:
					rar = "epic"
				drops.append({"x": float(c["x"]), "y": float(c["y"]), "rar": rar})
				Toast.show("ЭЛИТА ПОВЕРЖЕНА: %s лут" % rar)
	creeps = creeps.filter(func(c): return float(c["hp"]) > 0.0)
	# герой-командир: аура лечит союзников рядом
	for u in units:
		if str(u["kind"]) == "hero" and int(u["side"]) == 1:
			for o in units:
				if o != u and int(o["side"]) == 1 and Vector2(o["x"] - u["x"], o["y"] - u["y"]).length() < 170.0:
					o["hp"] = minf(float(o["max"]), float(o["hp"]) + 6.0 * dt)
	# DK: ловушки у подземелья бьют вторженцев у базы
	if dk_mode and has_trap:
		for u in units:
			if int(u["side"]) == 2 and Vector2(u["x"] - my_base["x"], u["y"] - my_base["y"]).length() < 210.0:
				u["hp"] = _dmg_fx(u, 9.0 * dt)
	# герои: опыт за убитых врагов (WC3-уровни 1-10)
	var dead_enemies := 0
	for u in units:
		if int(u["side"]) == 2 and float(u["hp"]) <= 0.0:
			dead_enemies += 1
	if dead_enemies > 0:
		for u in units:
			if str(u["kind"]) == "hero" and int(u["side"]) == 1:
				u["xp"] = float(u.get("xp", 0.0)) + 6.0 * float(dead_enemies)
				var need := 30.0 * float(u.get("level", 1))
				if float(u["xp"]) >= need and int(u.get("level", 1)) < 10:
					u["xp"] = float(u["xp"]) - need
					u["level"] = int(u.get("level", 1)) + 1
					u["max"] = float(u["max"]) * 1.12
					u["hp"] = float(u["max"])
					u["dmg"] = float(u["dmg"]) * 1.12
					Toast.show("Герой — уровень %d!" % int(u["level"]))
	for u in units:
		if bool(u.get("boss", false)) and float(u["hp"]) <= 0.0:
			gold += 150.0
			EventBus.gold_changed.emit(gold)
			EventBus.unit_died.emit("boss", 2)
			bosses_killed += 1
			Toast.show("БОСС ПОВЕРЖЕН! +150")
	units = units.filter(func(u): return float(u["hp"]) > 0.0)
	if dk_mode and wave_count >= 8 and not over:
		over = true
		win = true
		GameState.campaign_win()
	if float(enemy_base["hp"]) <= 0.0:
		over = true
		win = true
		stars = _compute_stars()
		GameState.campaign_win()
		Toast.show("ПОБЕДА! Оценка: %d★" % stars)
	elif float(my_base["hp"]) <= 0.0:
		over = true
		win = false
	if over and not _outro_shown:
		_outro_shown = true
		EventBus.battle_over.emit(win, "rts")
		GameState.show_outro(win)
	for tw in towers:
		tw["cdt"] = float(tw["cdt"]) - dt
		if float(tw["dmg"]) <= 0.0:
			continue
		if float(tw["cdt"]) > 0.0:
			continue
		var _bd := float(tw["range"])
		var _bt: Dictionary = {}
		for u in units:
			if int(u["side"]) != 1:
				var _dd := Vector2(float(u["x"]) - float(tw["x"]), float(u["y"]) - float(tw["y"])).length()
				if _dd < _bd:
					_bd = _dd
					_bt = u
		if not _bt.is_empty():
			tw["cdt"] = float(tw["cd"])
			_bt["hp"] = _dmg_fx(_bt, float(tw["dmg"]))
	towers = towers.filter(func(t): return float(t["hp"]) > 0.0)
	for et in enemy_towers:
		et["cdt"] = float(et["cdt"]) - dt
		if float(et["cdt"]) > 0.0:
			continue
		var _ebd := float(et["range"])
		var _ebt: Dictionary = {}
		for u in units:
			if int(u["side"]) == 1:
				var _edd := Vector2(float(u["x"]) - float(et["x"]), float(u["y"]) - float(et["y"])).length()
				if _edd < _ebd:
					_ebd = _edd
					_ebt = u
		if not _ebt.is_empty():
			et["cdt"] = float(et["cd"])
			_ebt["hp"] = _dmg_fx(_ebt, float(et["dmg"]))
	enemy_towers = enemy_towers.filter(func(t): return float(t["hp"]) > 0.0)
	_sync_hp()
	queue_redraw()


func _sync_hp() -> void:
	for u in units:
		for o in units:
			if o == u:
				continue
			if int(o["side"]) != int(u["side"]) and Vector2(o["x"] - u["x"], o["y"] - u["y"]).length() < 40.0:
				u["hp"] = float(u["hp"]) - 0.4


func _load_unit_tex() -> void:
	var files := {
		"warrior": "res://assets/images/classes/warrior.png",
		"worker": "res://assets/images/classes/engineer.png",
		"smith": "res://assets/images/classes/alchemist.png",
		"tank": "res://assets/images/classes/berserker.png",
		"assassin": "res://assets/images/classes/assassin.png",
		"archer": "res://assets/images/classes/archer.png",
	}
	for k in files:
		var p := str(files[k])
		if ResourceLoader.exists(p):
			utex[k] = load(p)
		else:
			var q := GameState.pack_asset("mob-1.png")
			if ResourceLoader.exists(q):
				utex[k] = load(q)
	var hp := GameState.pack_asset("hero-front.png")
	if ResourceLoader.exists(hp):
		utex["hero"] = load(hp)
	var ep := GameState.pack_asset("mob-3.png")
	if ResourceLoader.exists(ep):
		utex["enemy"] = load(ep)
		utex["creep"] = load(ep)
	var bp2 := GameState.pack_asset("boss-front.png")
	if ResourceLoader.exists(bp2):
		utex["boss"] = load(bp2)


func _spawn_creep(pos: Vector2) -> void:
	var ch := _chapter_num()
	var lvl := randi_range(1, 1 + int(clampf(float(ch) / 9.0, 0.0, 3.0)))
	var elite := randf() < clampf(0.06 + 0.004 * float(ch), 0.06, 0.22)
	var hp := 60.0 * lvl * (2.5 if elite else 1.0)
	creeps.append({
		"x": pos.x, "y": pos.y, "hp": hp, "max": hp,
		"dmg": (5.0 + 2.0 * lvl) * (1.6 if elite else 1.0), "cd": 0.0, "lvl": lvl, "elite": elite,
		"wx": pos.x + randf_range(-100, 100), "wy": pos.y + randf_range(-100, 100),
	})


func _spawn_boss() -> void:
	var cn := 1
	var idx := GameState.campaign_active
	if idx >= 0 and idx < GameState.CAMPAIGN.size():
		cn = int(GameState.CAMPAIGN[idx].get("chapter", 1))
	var bname := str(_boss_names.get(cn, ""))
	if bname == "":
		bname = "MVP-БОСС"
	var rp: Vector2 = enemy_spawns[randi() % enemy_spawns.size()]
	_spawn(2, "hero", rp, _wave_lane)
	if not units.is_empty():
		var b = units[units.size() - 1]
		b["hp"] = float(b["hp"]) * 2.5
		b["max"] = float(b["max"]) * 2.5
		b["dmg"] = float(b["dmg"]) * 1.5
		b["boss"] = true
		b["bname"] = bname
		var race := str(_chapter_race.get(cn, ""))
		var tex_path := "res://assets/rts/bosses/%s.jpg" % race
		if race != "" and ResourceLoader.exists(tex_path):
			b["tex"] = load(tex_path)
	Toast.show(bname + " вышел на поле!")


func _spawn_bonus_wave() -> void:
	var mid := Vector2(MAP_W * 0.5, MAP_H * 0.5)
	if lane_points.size() >= 2:
		mid = lanes[1][1] if lanes.size() > 1 else lane_points[1]
	var ch := _chapter_num()
	var rar := "rare"
	if ch > 24:
		rar = "legend" if randf() < 0.25 else "epic"
	elif ch > 12:
		rar = "epic"
	drops.append({"x": mid.x + randf_range(-50.0, 50.0), "y": mid.y + randf_range(-50.0, 50.0), "rar": rar})
	gold += 40.0 + 10.0 * float(ch)
	EventBus.gold_changed.emit(gold)
	Toast.show("КАРАВАН: бонус на тракте (%s)" % rar)


func _spawn_raid() -> void:
	var ch := _chapter_num()
	var n := 3 + int(clampf(float(ch) / 12.0, 0.0, 2.0))
	for i in n:
		var edge := randi() % 4
		var p := Vector2.ZERO
		match edge:
			0:
				p = Vector2(randf_range(100.0, MAP_W - 100.0), 80.0)
			1:
				p = Vector2(randf_range(100.0, MAP_W - 100.0), MAP_H - 80.0)
			2:
				p = Vector2(80.0, randf_range(100.0, MAP_H - 100.0))
			_:
				p = Vector2(MAP_W - 80.0, randf_range(100.0, MAP_H - 100.0))
		_spawn(3, "berserk" if randf() < 0.5 else "shadow", p)
		if not units.is_empty():
			var u: Dictionary = units[units.size() - 1]
			u["spd"] = float(u["spd"]) * 1.25
			u["raider"] = true
	Toast.show("НАБЕГ: рейдеры бьют всех — и нас, и бота")


func _spawn_nomads() -> void:
	var tribes := ["Волки", "Степняки", "Клинки Пустоши", "Дети Ветра"]
	var tribe: String = tribes[randi() % tribes.size()]
	var kinds := ["warrior", "archer", "smith"]
	for i in 2:
		var p := Vector2(randf_range(MAP_W * 0.25, MAP_W * 0.75), randf_range(120.0, MAP_H - 120.0))
		_spawn(0, kinds[randi() % kinds.size()], p)
		if not units.is_empty():
			var u: Dictionary = units[units.size() - 1]
			u["nomad"] = true
			u["tribe"] = tribe
			u["spd"] = float(u["spd"]) * 1.1
	Toast.show("КОЧЕВНИКИ: племя «%s» идёт к цитадели — примите в армию" % tribe)


func _build_site_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	_site_panel = PanelContainer.new()
	_site_panel.position = Vector2(20, 142)
	_site_panel.size = Vector2(430, 92)
	_site_panel.visible = false
	_site_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_site_panel.add_theme_stylebox_override("panel", UIStyle.level2_style())
	layer.add_child(_site_panel)
	_site_lbl = Label.new()
	_site_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_site_lbl.add_theme_font_size_override("font_size", 13)
	_site_lbl.add_theme_color_override("font_color", Color(0.88, 0.92, 0.85))
	_site_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_site_panel.add_child(_site_lbl)


func _update_site_hover() -> void:
	if _site_panel == null:
		return
	var mp := get_viewport().get_mouse_position()
	var wp := _s2w(mp)
	var best = null
	var bd := 150.0
	for sm in site_meta:
		var d := wp.distance_to(sm["pos"])
		if d < bd:
			bd = d
			best = sm
	_site_panel.visible = best != null
	if best != null:
		_site_lbl.text = "%s · риск %d (%s)\nЗолото %d · Дерево %d · Камень %d" % [str(best["name"]), int(best["risk"]), str(best["mobs"]), int(best["gold"]), int(best["wood"]), int(best["stone"])]


func _choose_bot_site() -> void:
	if site_meta.is_empty():
		return
	var best = site_meta[0]
	var best_score := -999999.0
	var me := Vector2(float(my_base["x"]), float(my_base["y"]))
	for sm in site_meta:
		var d := me.distance_to(sm["pos"]) / MAP_W
		var score := float(sm["gold"]) * 10.0 + float(sm["wood"]) * 4.0 + float(sm["stone"]) * 4.0 - float(sm["risk"]) * 12.0 + d * 30.0
		if d < 0.35:
			score -= 80.0
		if score > best_score:
			best_score = score
			best = sm
	enemy_base["x"] = best["pos"].x
	enemy_base["y"] = best["pos"].y
	enemy_spawns = [Vector2(best["pos"].x, best["pos"].y)]
	_rebuild_lane()
	Toast.show("Бот ищет площадку: " + str(best["name"]))


var lanes: Array = []
var _wave_lane := 1


func _tag_points() -> void:
	if capture_points.is_empty():
		return
	var arr: Array = capture_points.duplicate()
	arr.sort_custom(func(a, b): return float(a["y"]) < float(b["y"]))
	for cp in capture_points:
		cp.erase("kind")
	arr[0]["kind"] = "nomad"
	arr[arr.size() - 1]["kind"] = "tavern"
	if arr.size() >= 3:
		arr[1]["kind"] = "castle"
		arr[1]["castle"] = true
	# у таверны — крипы-охрана
	var tav: Dictionary = arr[arr.size() - 1]
	_spawn_creep(Vector2(float(tav["x"]) + 90.0, float(tav["y"]) + 50.0))
	_spawn_creep(Vector2(float(tav["x"]) - 90.0, float(tav["y"]) - 50.0))


func _rebuild_lane() -> void:
	lanes.clear()
	if enemy_spawns.is_empty():
		return
	var e: Vector2 = enemy_spawns[0]
	var m := Vector2(float(my_base["x"]), float(my_base["y"]))
	var mids: Array = []
	var castle: Variant = null
	for cp in capture_points:
		var c := Vector2(float(cp["x"]), float(cp["y"]))
		if bool(cp.get("castle", false)):
			castle = c
		mids.append(c)
	mids.sort_custom(func(a, b): return a.y < b.y)
	# 3 тракта: север (разведка), центр (бой), юг (обход)
	if mids.size() >= 3:
		lanes = [[e, mids[0], m], [e, mids[1], m], [e, mids[2], m]]
	elif mids.size() == 2:
		lanes = [[e, mids[0], m], [e, (mids[0] + mids[1]) * 0.5, m], [e, mids[1], m]]
	elif mids.size() == 1:
		var c0: Vector2 = mids[0]
		lanes = [
			[e, c0 + Vector2(0, -140), m],
			[e, c0, m],
			[e, c0 + Vector2(0, 140), m],
		]
	else:
		var mid := e.lerp(m, 0.5)
		lanes = [[e, mid + Vector2(0, -140), m], [e, mid, m], [e, mid + Vector2(0, 140), m]]
	if castle is Vector2:
		lanes[1][1] = castle


func _lane_next(u: Dictionary) -> Vector2:
	var lid := clampi(int(u.get("lane_id", 1)), 0, lanes.size() - 1) if not lanes.is_empty() else 0
	if lanes.is_empty() or lanes[lid].size() < 2:
		return Vector2(float(my_base["x"]), float(my_base["y"]))
	var pts: Array = lanes[lid]
	var i := clampi(int(u.get("lane_i", 0)), 0, pts.size() - 1)
	var p: Vector2 = pts[i]
	if Vector2(p.x - float(u["x"]), p.y - float(u["y"])).length() < 46.0 and i < pts.size() - 1:
		i += 1
		u["lane_i"] = i
		p = pts[i]
	var off := float(u.get("lane_off", 0.0))
	if i < pts.size() - 1:
		var dir: Vector2 = (pts[i + 1] - p).normalized()
		p += Vector2(-dir.y, dir.x) * off
	return p


func _build_site_labels() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 7
	add_child(layer)
	for sm in site_meta:
		var l := Label.new()
		l.text = "%s · риск %d" % [str(sm["name"]), int(sm["risk"])]
		l.add_theme_font_size_override("font_size", 11)
		var risk := int(sm["risk"])
		var col := Color(0.55, 0.95, 0.8)
		if risk >= 4:
			col = Color(1.0, 0.55, 0.45)
		elif risk >= 2:
			col = Color(1.0, 0.85, 0.45)
		l.add_theme_color_override("font_color", col)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(l)
		_site_labels.append(l)


func _update_site_labels() -> void:
	if _site_labels.is_empty():
		return
	var vp := get_viewport_rect().size
	for i in mini(_site_labels.size(), site_meta.size()):
		var l: Label = _site_labels[i]
		var sp: Vector2 = site_meta[i]["pos"]
		var screen := (sp - cam_offset) * zoom
		l.position = screen + Vector2(-52, -16)
		l.visible = screen.x > -80 and screen.x < vp.x + 80 and screen.y > 50 and screen.y < vp.y - 220


func _update_site_quests() -> void:
	if site_meta.is_empty():
		return
	for sm in site_meta:
		if bool(sm.get("scouted", false)):
			continue
		for u in units:
			if int(u["side"]) != 1:
				continue
			if Vector2(float(u["x"]) - float(sm["pos"].x), float(u["y"]) - float(sm["pos"].y)).length() < 170.0:
				sm["scouted"] = true
				var rew := 20 + int(sm["risk"]) * 10
				gold += rew
				GameState.add_player_xp(10 + int(sm["risk"]) * 2)
				Toast.show("Разведано: %s · +%d золота" % [str(sm["name"]), rew])
				break


func _load_sites() -> void:
	var f := FileAccess.open("res://assets/data/rts-sites.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary):
		return
	for st in d.get("sites", []):
		var pos := Vector2(float(st["pos"][0]) * MAP_W, float(st["pos"][1]) * MAP_H)
		var risk := int(st.get("risk", 1))
		var ptype := "farm"
		if risk >= 5:
			ptype = "warp"
		elif risk == 4:
			ptype = "camp"
		elif risk == 3:
			ptype = "mine"
		elif risk == 2:
			ptype = "quest"
		pois.append({"x": pos.x, "y": pos.y, "type": ptype})
		site_meta.append({"pos": pos, "name": str(st.get("name", "Площадка")), "risk": risk, "mobs": str(st.get("mobs", "low")), "gold": int(st.get("gold", 0)), "wood": int(st.get("wood", 0)), "stone": int(st.get("stone", 0)), "scouted": false})
		for i in int(st.get("gold", 0)):
			_nodes.append({"x": pos.x + randf_range(-90.0, 90.0), "y": pos.y + randf_range(-90.0, 90.0), "res": "gold", "workers": 0})
		for i in int(st.get("wood", 0)):
			_nodes.append({"x": pos.x + randf_range(-90.0, 90.0), "y": pos.y + randf_range(-90.0, 90.0), "res": "wood", "workers": 0})
		for i in int(st.get("stone", 0)):
			_nodes.append({"x": pos.x + randf_range(-90.0, 90.0), "y": pos.y + randf_range(-90.0, 90.0), "res": "stone", "workers": 0})
		var mc := 1
		match str(st.get("mobs", "low")):
			"medium": mc = 2
			"high": mc = 3
			"elite": mc = 4
		var _ci := creeps.size()
		for i in mc:
			_spawn_creep(pos + Vector2(randf_range(-160.0, 160.0), randf_range(-160.0, 160.0)))
		var _mult := 1.0 + 0.12 * float(risk)
		for j in range(_ci, creeps.size()):
			creeps[j]["hp"] = float(creeps[j]["hp"]) * _mult
			creeps[j]["max"] = float(creeps[j]["max"]) * _mult
			creeps[j]["dmg"] = float(creeps[j]["dmg"]) * _mult
	_choose_bot_site()


func _spawn(side: int, kind: String, at: Vector2 = Vector2(-1, -1), lane_id: int = -1) -> void:
	var base: Dictionary = my_base if side == 1 else enemy_base
	var px := float(base["x"]) if at.x < 0 else at.x
	var py := float(base["y"]) if at.y < 0 else at.y
	var stats := {"hp": 60.0, "dmg": 8.0, "rate": 0.9, "spd": 90.0, "rng": 62.0}
	if RACE_UNITS.has(kind):
		var r: Dictionary = RACE_UNITS[kind]
		stats = {"hp": r["hp"], "dmg": r["dmg"], "rate": r["rate"], "spd": r["spd"], "rng": r["rng"]}
	elif kind == "archer":
		stats = {"hp": 40.0, "dmg": 11.0, "rate": 1.2, "spd": 80.0, "rng": 62.0}
	elif kind == "tank":
		stats = {"hp": 130.0, "dmg": 7.0, "rate": 1.1, "spd": 60.0, "rng": 62.0}
	elif kind == "hero":
		stats = {"hp": 220.0, "dmg": 18.0, "rate": 0.8, "spd": 110.0, "rng": 230.0}
	var hp_mult: float = 1.0 + 0.2 * float(hp_lvl) if side == 1 else 1.0
	var dmg_mult: float = (1.0 + 0.2 * float(atk_lvl)) * (1.15 if has_forge else 1.0) if side == 1 else 1.0
	if side == 2:
		# ранние главы мягче, поздние — как есть
		var _ch2 := _chapter_num()
		var _es := 1.0
		if _ch2 <= 3:
			_es = 0.75
		elif _ch2 <= 12:
			_es = 0.85
		elif _ch2 <= 24:
			_es = 0.95
		hp_mult *= _es
		dmg_mult *= _es
	if side == 1 and kind == "hero":
		dmg_mult *= GameState.equipment_mult("dmg")
		hp_mult *= GameState.equipment_mult("hp")
	units.append({
		"side": side, "kind": kind, "x": px, "y": py,
		"hp": float(stats["hp"]) * hp_mult, "max": float(stats["hp"]) * hp_mult,
		"dmg": float(stats["dmg"]) * dmg_mult,
		"rate": stats["rate"], "spd": stats["spd"], "rng": stats["rng"], "cd": 0.0, "t": 0.0,
		"xp": 0.0, "level": 1,
		"lane_off": randf_range(-56.0, 56.0) if side != 1 else 0.0,
		"lane_id": lane_id if lane_id >= 0 else 1,
	})


func _slots(count: int, center: Vector2, f: String) -> Array:
	var slots: Array = []
	match f:
		"column":
			for i in count:
				slots.append(center + Vector2(0.0, i * 52.0))
		"wedge":
			var row := 0
			var placed := 0
			while placed < count:
				var w := row + 1
				for j in w:
					if placed >= count:
						break
					var x := (j - (w - 1) / 2.0) * 60.0
					slots.append(center + Vector2(x, row * 48.0))
					placed += 1
				row += 1
		"box":
			var side := int(ceil(sqrt(count)))
			for i in count:
				slots.append(center + Vector2((i % side) * 60.0, floor(i / side) * 60.0))
		_:
			for i in count:
				slots.append(center + Vector2((i - (count - 1) / 2.0) * 60.0, 0.0))
	return slots


func _cmd_move(target: Vector2) -> void:
	var slots: Array = _slots(selected.size(), target, formation)
	for i in selected.size():
		var u: Dictionary = selected[i]
		if str(u["kind"]) == "worker":
			# ручной приказ важнее авто-добычи: снять узел и дать 8 секунд свободы
			if u.has("node_idx"):
				var _ni := int(u["node_idx"])
				if _ni >= 0 and _ni < _nodes.size():
					_nodes[_ni]["workers"] = maxi(0, int(_nodes[_ni]["workers"]) - 1)
				u.erase("node_idx")
			u["hold_t"] = 8.0
		u["mx"] = slots[i].x
		u["my"] = slots[i].y


func _box_select(rect: Rect2, add: bool = false) -> void:
	if not add:
		selected.clear()
	for u in units:
		if int(u["side"]) == 1 and rect.has_point(Vector2(u["x"], u["y"])):
			selected.append(u)


func _res_label() -> String:
	return "ДУШИ" if dk_mode else "ЗОЛОТО"


func _unit_label(kind: String) -> String:
	if dk_mode:
		var dk := {"warrior": "Скелет", "archer": "Костяной", "worker": "Бес", "smith": "Горн", "assassin": "Тень", "hero": "Владыка"}
		return str(dk.get(kind, kind))
	if RACE_UNITS.has(kind):
		return str(RACE_UNITS[kind]["name"])
	var imp := {"warrior": "Воин", "archer": "Лучник", "tank": "Танк", "hero": "Герой"}
	return str(imp.get(kind, kind))


func _minimap_rect() -> Rect2:
	var c := Vector2(64.0, H - 74.0)
	return Rect2(c - Vector2(46.0, 46.0), Vector2(92.0, 92.0))

func _minimap_scale() -> float:
	return 92.0 / MAP_W


func _minimap_tap(p: Vector2) -> bool:
	var c := Vector2(110.0, H - 104.0)
	var r := 72.0
	if Rect2(c + Vector2(-r, -r), Vector2(24, 24)).has_point(p):
		mm_zoom = clampf(mm_zoom * 1.25, 1.0, 4.0)
		return true
	if Rect2(c + Vector2(r - 24.0, -r), Vector2(24, 24)).has_point(p):
		mm_zoom = clampf(mm_zoom / 1.25, 1.0, 4.0)
		return true
	if p.distance_to(c) > r:
		return false
	var base := Vector2(float(my_base["x"]), float(my_base["y"]))
	var sx := MAP_W / mm_zoom
	var sy := MAP_H / mm_zoom
	var rel := (p - c) / (2.0 * r)
	var wp := base + Vector2(rel.x * sx, rel.y * sy)
	cam_offset = wp - Vector2(W, H) / (2.0 * zoom)
	_clamp_cam()
	return true


func _draw_minimap() -> void:
	var c := Vector2(110.0, H - 104.0)
	var r := 72.0
	draw_circle(c, r, Color(0.05, 0.06, 0.09, 0.95))
	var dia := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0), c + Vector2(0, -r)])
	draw_polyline(dia, Color(0.83, 0.66, 0.26, 0.9), 2.0)
	draw_arc(c, r, 0.0, TAU, 40, Color(0.5, 0.6, 0.7, 0.5), 1.0)
	draw_string(_hud_font, c + Vector2(-r + 4, -r + 15), "-", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.9, 0.6))
	draw_string(_hud_font, c + Vector2(r - 14, -r + 15), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.9, 0.6))
	var base := Vector2(float(my_base["x"]), float(my_base["y"]))
	var sx := MAP_W / mm_zoom
	var sy := MAP_H / mm_zoom
	var k := 2.0 * r
	var _plot := func(w: Vector2, col: Color, rad: float) -> void:
		var rel := Vector2((w.x - base.x) / sx, (w.y - base.y) / sy)
		var p := c + rel * k
		if p.distance_to(c) <= r - 2.0:
			draw_circle(p, rad, col)
	_plot.call(base, Color(0.35, 0.85, 0.75), 3.0)
	var ep := Vector2(float(enemy_base["x"]), float(enemy_base["y"]))
	if _seen(ep):
		_plot.call(ep, Color(0.9, 0.35, 0.35), 3.0)
	for u in units:
		var up := Vector2(float(u["x"]), float(u["y"]))
		if int(u["side"]) != 1 and not _seen(up):
			continue
		var uc := Color(0.4, 0.9, 0.8) if int(u["side"]) == 1 else Color(1.0, 0.45, 0.4)
		_plot.call(up, uc, 1.6)
	for cp in capture_points:
		_plot.call(Vector2(float(cp["x"]), float(cp["y"])), Color(0.9, 0.8, 0.4), 2.0)
	var vc := cam_offset + Vector2(W, H) / (2.0 * zoom)
	var relv := Vector2((vc.x - base.x) / sx, (vc.y - base.y) / sy)
	var pv := c + relv * k
	if pv.distance_to(c) <= r:
		draw_circle(pv, 2.0, Color(1, 1, 1, 0.85))


func _orb(center: Vector2, r: float, frac: float, col: Color, label: String) -> void:
	draw_circle(center, r, Color(0.03, 0.04, 0.06, 0.95))
	draw_circle(center, r - 3.0, Color(0.08, 0.09, 0.12, 0.95))
	var f := clampf(frac, 0.0, 1.0)
	if f > 0.0:
		draw_arc(center, r - 8.0, -PI / 2.0, -PI / 2.0 + TAU * f, 40, col, 12.0)
		draw_circle(center, (r - 14.0) * f * 0.35, Color(col.r, col.g, col.b, 0.25))
	draw_arc(center, r - 1.0, 0.0, TAU, 40, Color(col.r, col.g, col.b, 0.9), 2.0)
	draw_string(_hud_font, center + Vector2(-16, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.9, 0.95, 1.0))


func _dst_bar(x: float, y: float, w: float, label: String, frac: float, col: Color) -> void:
	draw_string(_hud_font, Vector2(x, y + 9), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.85, 0.9, 1.0))
	var bx := x + 58.0
	var bw := w - 58.0
	draw_rect(Rect2(bx, y, bw, 12), Color(0, 0, 0, 0.55))
	var seg := 12
	var f := clampf(frac, 0.0, 1.0)
	for i in seg:
		var sw := (bw - float(seg - 1) * 2.0) / float(seg)
		var sx := bx + float(i) * (sw + 2.0)
		var on := float(i) / float(seg) < f
		draw_rect(Rect2(sx, y, sw, 12), col if on else Color(0.15, 0.17, 0.22, 0.9))
	draw_rect(Rect2(bx, y, bw, 12), Color(1, 1, 1, 0.15), false, 1.0)


var cmd_tab := 0
var mm_zoom := 1.0
var hero_mana := 100.0
var hero_mana_max := 100.0
var pending_build := ""
var pending_pos := Vector2.ZERO


func _cmd_tab_rect(t: int) -> Rect2:
	return Rect2(880.0 + float(t) * 80.0, H - 146.0, 76.0, 20.0)


func _cmd_cell_rect(i: int) -> Rect2:
	var col := i % 4
	var row := i / 4
	return Rect2(880.0 + float(col) * 78.0, H - 122.0 + float(row) * 50.0, 74.0, 46.0)


func _cmd_entries() -> Array:
	var out: Array = []
	if cmd_tab == 0:
		for k in BUILD_KINDS:
			var c := 40
			if RACE_UNITS.has(k):
				c = int(RACE_UNITS[k]["cost"])
			elif k == "archer":
				c = 55
			elif k == "tank":
				c = 80
			elif k == "hero":
				c = 120
			out.append({"t": "unit", "k": k, "c": c, "n": _unit_label(k)})
	elif cmd_tab == 1:
		out.append({"t": "build", "k": "citadel", "c": 0, "n": "ЦИТАДЕЛЬ"})
		out.append({"t": "build", "k": "tower", "c": 60, "n": "БАШНЯ"})
		out.append({"t": "build", "k": "farm", "c": 50, "n": "ФЕРМА"})
		out.append({"t": "build", "k": "mine", "c": 40, "n": "РУДНИК"})
		out.append({"t": "build", "k": "wall", "c": 30, "n": "СТЕНА"})
	else:
		out.append({"t": "ability", "k": "ult", "c": 0, "n": "УЛЬТ"})
		out.append({"t": "ability", "k": "militia", "c": 0, "n": "ОПОЛЧЕНИЕ"})
	return out


func _cmd_exec(e: Dictionary) -> void:
	var t := str(e["t"])
	if t == "unit":
		_build(str(e["k"]))
	elif t == "build":
		match str(e["k"]):
			"citadel":
				pending_build = "citadel"
			"tower":
				build_tower_mode = not build_tower_mode
			"farm":
				build_farm_mode = true
			"mine":
				build_mine_mode = true
			"wall":
				build_wall_mode = true
	elif t == "ability":
		if str(e["k"]) == "ult":
			if skill_cd <= 0.0:
				skill_cd = 18.0
				_skill_effect()
		elif str(e["k"]) == "militia":
			for u in selected:
				if str(u["kind"]) == "worker":
					u["dmg"] = 14.0
					u["aggro"] = 220.0
					u["militia"] = true


func _hud_click(p: Vector2) -> bool:
	for _ti in 3:
		if _cmd_tab_rect(_ti).has_point(p):
			cmd_tab = _ti
			return true
	var _ents := _cmd_entries()
	for _ci in _ents.size():
		if _cmd_cell_rect(_ci).has_point(p):
			_cmd_exec(_ents[_ci])
			return true
	return false


func _select_all() -> void:
	selected.clear()
	for u in units:
		if int(u["side"]) == 1:
			selected.append(u)
	_sel = ""


func _recall() -> void:
	var who: Array = selected if not selected.is_empty() else units.filter(func(u): return int(u["side"]) == 1)
	var tx := float(my_base["x"]) + 140.0
	var ty := float(my_base["y"]) - 60.0
	var idx := 0
	for u in who:
		if int(u["side"]) == 1:
			u["mx"] = tx + float(idx % 4) * 40.0
			u["my"] = ty + float(idx / 4) * 40.0
			idx += 1


var _tap_pos := Vector2.ZERO
var _tap_ms := 0


func _handle_tap(p: Vector2) -> void:
	if _hud_click(p):
		return
	if _minimap_tap(p):
		return
	var wp := _s2w(p)
	if pending_build != "":
		if wp.distance_to(pending_pos) < 70.0:
			_commit_build()
		else:
			pending_pos = wp
		return
	var hit: Variant = null
	for u in units:
		if int(u["side"]) == 1 and Vector2(float(u["x"]) - wp.x, float(u["y"]) - wp.y).length() < 34.0:
			hit = u
			break
	if hit != null:
		selected = [hit]
		return
	if not selected.is_empty():
		_cmd_move(wp)
	else:
		selected.clear()


func _unhandled_input(e: InputEvent) -> void:
	if over:
		return
	if e is InputEventScreenTouch:
		if e.pressed:
			_touch_count += 1
			_tpos[e.index] = e.position
			_tap_pos = e.position
			_tap_ms = Time.get_ticks_msec()
		else:
			_touch_count = maxi(0, _touch_count - 1)
			_tpos.erase(e.index)
			if _tpos.size() < 2:
				_pinch_prev = -1.0
			# тап: короткий и без сдвига -> выбор/приказ
			if Time.get_ticks_msec() - _tap_ms < 450 and e.position.distance_to(_tap_pos) < 22.0:
				_handle_tap(e.position)
				get_viewport().set_input_as_handled()
		return
	if e is InputEventScreenDrag:
		_tpos[e.index] = e.position
		if _touch_count >= 2 and _tpos.size() >= 2:
			var _keys: Array = _tpos.keys()
			var _d: float = (_tpos[_keys[0]] as Vector2).distance_to(_tpos[_keys[1]] as Vector2)
			if _pinch_prev > 1.0 and _d > 1.0:
				_set_zoom(zoom * (_d / _pinch_prev))
			_pinch_prev = _d
			cam_offset -= e.relative / zoom
			_clamp_cam()
		elif _touch_count == 1:
			# панорамирование одним пальцем
			cam_offset -= e.relative / zoom
			_clamp_cam()
		return
	if e is InputEventMouseButton:
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom(zoom * 1.12)
			return
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom(zoom / 1.12)
			return
		if e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
			if _minimap_tap(e.position):
				return
			if _hud_click(e.position):
				return
			var _wp := _s2w(e.position)
			if pending_build != "":
				if _wp.distance_to(pending_pos) < 70.0:
					_commit_build()
				else:
					pending_pos = _wp
				return
			if build_tower_mode:
				pending_build = "tower"; pending_pos = _wp; build_tower_mode = false; return
			if build_mine_mode:
				pending_build = "mine"; pending_pos = _wp; build_mine_mode = false; return
			if build_farm_mode:
				pending_build = "farm"; pending_pos = _wp; build_farm_mode = false; return
			if build_wall_mode:
				pending_build = "wall"; pending_pos = _wp; build_wall_mode = false; return
			_sel_start = e.position
			_selecting = true
		elif e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			_selecting = false
			var r := Rect2(_s2w(_sel_start), (e.position - _sel_start) / zoom).abs()
			if r.size.length() > 16.0:
				_box_select(r, e.shift_pressed or e.ctrl_pressed)
			else:
				var _wp2 := _s2w(e.position)
				var _hit: Variant = null
				for u in units:
					if int(u["side"]) == 1 and Vector2(float(u["x"]) - _wp2.x, float(u["y"]) - _wp2.y).length() < 26.0:
						_hit = u
						break
				if _hit != null:
					if e.shift_pressed or e.ctrl_pressed:
						selected.append(_hit)
					else:
						selected = [_hit]
				elif not (e.shift_pressed or e.ctrl_pressed):
					selected.clear()
		elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
			_cmd_move(_s2w(e.position))
			return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F:
			var fs := ["line", "column", "wedge", "box"]
			formation = fs[(fs.find(formation) + 1) % fs.size()]
			Toast.show("Строй: " + formation)
		elif e.keycode == KEY_Q:
			_cast_ability()
		elif e.keycode == KEY_E:
			var _order2 := ["hold", "aggr", "def"]
			for u in selected:
				var _i3: int = _order2.find(str(u.get("stance", "hold")))
				u["stance"] = _order2[(_i3 + 1) % _order2.size()]
			Toast.show("Стойка")
		elif e.keycode >= KEY_1 and e.keycode <= KEY_9:
			var g: int = int(e.keycode) - int(KEY_1) + 1
			if e.ctrl_pressed:
				groups[g] = selected.duplicate()
				Toast.show("Группа %d: %d юнитов" % [g, selected.size()])
			else:
				selected = groups.get(g, []).duplicate()
				Toast.show("Группа %d выбрана" % g)
		elif e.keycode == KEY_R:
			# ралли: союзники идут к выделенному герою-командиру
			var hero := {}
			for u in selected:
				if str(u["kind"]) == "hero":
					hero = u
					break
			if not hero.is_empty():
				for o in units:
					if int(o["side"]) == 1 and o != hero:
						o["mx"] = float(hero["x"]) + randf_range(-44, 44)
						o["my"] = float(hero["y"]) + randf_range(-44, 44)
				Toast.show("Ралли к герою!")
			else:
				Toast.show("Выдели героя для ралли")
		elif e.keycode == KEY_P:
			if not possessed.is_empty():
				possessed = {}
				Toast.show("Выход из вселения")
			elif selected.size() == 1:
				possessed = selected[0]
				Toast.show("Вселение! WASD — управление, P — выход")
			else:
				Toast.show("Выдели одного юнита для вселения (P)")
		elif e.keycode == KEY_Q:
			# крик героя — мощный AoE с кулдауном
			if shout_cd > 0.0:
				Toast.show("Крик на кулдауне: %.0f" % shout_cd)
			else:
				var h := {}
				for u in selected:
					if str(u["kind"]) == "hero":
						h = u
						break
				if h.is_empty():
					Toast.show("Выдели героя для крика (Q)")
				else:
					shout_cd = 15.0
					for o in units:
						if int(o["side"]) != 1 and Vector2(o["x"] - h["x"], o["y"] - h["y"]).length() < 260.0:
							o["hp"] = float(o["hp"]) - 60.0
					Toast.show("КРИК ИМЕНИ! AoE 60")
		elif e.keycode == KEY_T:
			# навык профессии: AoE-урон у базы
			if skill_cd > 0.0:
				Toast.show("Навык на кулдауне: %.0f" % skill_cd)
			else:
				skill_cd = 18.0
				skill_use += 1
				GameState.profession_level = skill_use / 5
				GameState.save_settings()
				_skill_effect()
	if is_client:
		if e is InputEventScreenTouch and e.pressed:
			var cp: Vector2 = e.position
			if cp.y > H - 210.0 and cp.y < H - 130.0:
				var uslot: int = int((cp.x - 12) / 176)
				rpc_id(1, "cmd_upgrade", uslot)
			elif cp.y > H - 90.0 and cp.y < H - 10.0:
				var bslot: int = int((cp.x - 12) / 176)
				rpc_id(1, "cmd_upgrade", 100 + bslot)
			return
		return
	if e is InputEventScreenTouch and e.pressed:
		var p: Vector2 = e.position
		if _touch_count >= 2:
			# 2+ пальца = пан, не выделяем
			_selecting = false
			return
		if _minimap_tap(p):
			return
		var pw := _s2w(p)
		if pending_build != "":
			if pw.distance_to(pending_pos) < 70.0:
				_commit_build()
			else:
				pending_pos = pw
			return
		if build_tower_mode:
			pending_build = "tower"
			pending_pos = pw
			build_tower_mode = false
			return
		if build_mine_mode:
			pending_build = "mine"
			pending_pos = pw
			build_mine_mode = false
			return
		if build_farm_mode:
			pending_build = "farm"
			pending_pos = pw
			build_farm_mode = false
			return
		if build_wall_mode:
			pending_build = "wall"
			pending_pos = pw
			build_wall_mode = false
			return
		for tw in towers:
			if Vector2(float(tw["x"]) - pw.x, float(tw["y"]) - pw.y).length() < 40.0:
				var _dmgd := float(tw["hp"]) < float(tw["max"])
				var _hasw := false
				for u in selected:
					if str(u["kind"]) == "worker":
						_hasw = true
				if _dmgd and _hasw:
					for u in selected:
						if str(u["kind"]) == "worker":
							u["repair_tw"] = tw
							u.erase("node_idx")
					Toast.show("РЕМОНТ")
					return
				if not selected.is_empty() and int(tw.get("garr", 0)) < 4:
					for u in selected.duplicate():
						if int(tw.get("garr", 0)) >= 4:
							break
						units.erase(u)
						tw["garr"] = int(tw.get("garr", 0)) + 1
						tw["dmg"] = float(tw["dmg"]) + 6.0
					selected.clear()
					Toast.show("ГАРНИЗОН %d/4 (+урон)" % int(tw.get("garr", 0)))
				elif int(tw.get("garr", 0)) > 0:
					var _g := int(tw["garr"])
					tw["garr"] = 0
					for _k in _g:
						_spawn(1, "warrior", Vector2(float(tw["x"]) + randf_range(-40, 40), float(tw["y"]) + randf_range(-40, 40)))
				elif gold >= 50.0:
					gold -= 50.0
					tw["dmg"] = float(tw["dmg"]) + 8.0
					tw["range"] = float(tw["range"]) + 20.0
				return
		if Vector2(pw - Vector2(my_base["x"], my_base["y"])).length() < 70.0:
			if float(my_base["hp"]) < float(my_base["max"]):
				for u in selected:
					if str(u["kind"]) == "worker":
						u["repair_tw"] = my_base
						u.erase("node_idx")
			_sel = "base"
			selected.clear()
			return
		if p.y > H - 80.0 and p.y < H - 12.0:
			var slot: int = int((p.x - 12) / 176)
			if slot == 0:
				_upgrade("atk")
			elif slot == 1:
				_upgrade("hp")
			elif slot == 2:
				_build_structure("barrack")
			elif slot == 3:
				_build_structure("forge")
			return
		for u in units:
			if int(u["side"]) == 1 and Vector2(pw - Vector2(u["x"], u["y"])).length() < 28.0:
				if u in selected:
					selected.erase(u)
				else:
					selected.append(u)
				_sel = ""
				return
		if _sel == "base":
			_build("warrior")
		elif not selected.is_empty():
			_cmd_move(pw)
		else:
			_sel_start = p
			_selecting = true
			_sel = ""
	elif e is InputEventScreenTouch and not e.pressed and _selecting:
		_selecting = false
		var r := Rect2(_s2w(_sel_start), (e.position - _sel_start) / zoom).abs()
		if r.size.length() > 20.0:
			_box_select(r)


func _food_of(kind: String) -> int:
	if kind == "hero":
		return 3
	if kind == "assassin":
		return 2
	return 1


func _unit_short(kind: String) -> String:
	if RACE_UNITS.has(kind):
		var nm := str(RACE_UNITS[kind].get("name", kind))
		return nm.substr(0, 6)
	match kind:
		"archer":
			return "ЛУК"
		"tank":
			return "ТАНК"
		"hero":
			return "ГЕРОЙ"
		_:
			return "МЕЧ"


func _load_tuning() -> Dictionary:
	var f := FileAccess.open("res://assets/data/rts-tuning.json", FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		return d
	return {}


func _my_army() -> int:
	var n := 0
	for u in units:
		if int(u["side"]) == 1:
			n += 1
	return n


func _army_cap() -> int:
	return _army_base + farms.size() * _farm_bonus


func _food_used() -> int:
	var s := 0
	for u in units:
		if int(u["side"]) == 1:
			s += _food_of(str(u["kind"]))
	for k in prod_queue:
		s += _food_of(str(k))
	return s


func _chapter_num() -> int:
	if GameState.campaign_active >= 0 and GameState.campaign_active < GameState.CAMPAIGN.size():
		return int(GameState.CAMPAIGN[GameState.campaign_active].get("chapter", 1))
	return 1


func _loot_tier(ch: int) -> float:
	# 0..1: насколько щедр дроп. S1-S5 (главы 1-36) — сдержанно, растёт с главой.
	return clampf(float(ch - 1) / 35.0, 0.0, 1.0)


func _maybe_drop(t: Dictionary) -> void:
	if randf() > 0.3:
		return
	var ch := _chapter_num()
	var tier := _loot_tier(ch)
	var lvl := int(t.get("lvl", 1))
	var elite := bool(t.get("elite", false))
	# шанс дропа: базовый + уровень моба + элита, без «щедрот» в начале саги
	if randf() > 0.18 + 0.12 * float(lvl) + (0.25 if elite else 0.0):
		return
	var r := randf()
	var rar := "common"
	var rare_cut := 0.72 - 0.12 * tier
	var epic_cut := 0.94 - 0.16 * tier
	var legend_cut := 0.995 - 0.02 * tier
	if elite:
		rare_cut -= 0.15
		epic_cut -= 0.12
	if r > legend_cut:
		rar = "legend"
	elif r > epic_cut:
		rar = "epic"
	elif r > rare_cut:
		rar = "rare"
	drops.append({"x": float(t["x"]), "y": float(t["y"]), "rar": rar})


func _apply_drop(u: Dictionary, rar: String) -> void:
	var dm := 2.0
	var hm := 6.0
	match rar:
		"rare":
			dm = 4.0
			hm = 10.0
		"epic":
			dm = 7.0
			hm = 16.0
		"legend":
			dm = 12.0
			hm = 24.0
	# сила лута растёт с главой (уровень/сложность), без «щедрот» в начале саги
	var _sc := 1.0 + 0.03 * float(maxi(0, _chapter_num() - 1))
	dm = dm * _sc
	hm = hm * _sc
	u["dmg"] = float(u["dmg"]) + dm
	u["max"] = float(u["max"]) + hm
	u["hp"] = float(u["max"])
	Toast.show("ЛУТ %s: +%d урон, +%d HP" % [rar, int(dm), int(hm)])


func _cls(kind: String) -> String:
	if kind == "warrior" or kind == "tank" or kind == "hero" or kind == "smith":
		return "heavy"
	if kind == "archer":
		return "pierce"
	return "light"


func _cls_mul(a: String, d: String) -> float:
	if a == d:
		return 1.0
	if (a == "heavy" and d == "light") or (a == "light" and d == "pierce") or (a == "pierce" and d == "heavy"):
		return 1.25
	return 0.85


func _gain_exp(u: Dictionary) -> void:
	if str(u["kind"]) == "hero":
		return
	u["exp"] = int(u.get("exp", 0)) + 12
	var lvl := int(u.get("level", 1))
	if lvl < 5 and int(u["exp"]) >= lvl * 30:
		u["exp"] = int(u["exp"]) - lvl * 30
		u["level"] = lvl + 1
		u["max"] = float(u["max"]) + 8.0
		u["hp"] = float(u["max"])
		u["dmg"] = float(u["dmg"]) + 2.0


func _build(kind: String) -> void:
	if not base_built:
		Toast.show("Сначала заложи цитадель")
		return
	var cost := 40.0
	if RACE_UNITS.has(kind):
		cost = float(RACE_UNITS[kind]["cost"])
	elif kind == "archer":
		cost = 55.0
	elif kind == "tank":
		cost = 80.0
	elif kind == "hero":
		cost = 120.0
	if has_barrack:
		cost *= 0.8
	if gold < cost:
		Toast.show("Не хватает монет")
		return
	var _cap := _army_cap()
	if _my_army() >= _cap:
		Toast.show("Лимит армии %d — построй ферму (+5)" % _cap)
		return
	if _food_used() + _food_of(kind) > food_cap:
		Toast.show("НЕТ ЕДЫ (лимит %d)" % food_cap)
		return
	gold -= cost
	prod_queue.append(kind)
	AudioManager.play("level")


func _draw() -> void:
	_build_rev()
	draw_set_transform(Vector2(-cam_offset.x * zoom + _shake_off.x, -cam_offset.y * zoom + _shake_off.y), 0.0, Vector2(zoom, zoom))
	if bg_tex != null:
		draw_texture_rect(bg_tex, Rect2(0, 0, MAP_W, MAP_H), false, Color(0.78, 0.8, 0.88))
	else:
		draw_rect(Rect2(0, 0, MAP_W, MAP_H), Color(0.07, 0.08, 0.13))
	if map_bg_tex:
		draw_texture_rect(map_bg_tex, Rect2(0, 0, MAP_W, MAP_H), false)
	# поле (карта больше вьюпорта — пан камерой)
	for x in range(0, int(MAP_W), 90):
		draw_line(Vector2(x, 0), Vector2(x, MAP_H), Color(1, 1, 1, 0.04))
	for y in range(0, int(MAP_H), 90):
		draw_line(Vector2(0, y), Vector2(MAP_W, y), Color(1, 1, 1, 0.04))
	# три тракта: север (разведка), центр (бой), юг (таверна)
	if not lanes.is_empty() and not over:
		var _cols := [Color(1.0, 0.85, 0.35), Color(0.95, 0.4, 0.32), Color(0.7, 0.5, 1.0)]
		for _li in lanes.size():
			var _pts: Array = lanes[_li]
			if _pts.size() < 2:
				continue
			var _c: Color = _cols[_li % _cols.size()]
			var _la := (0.20 if _li != _wave_lane else 0.34) + (0.28 if _lane_flash > 0.0 else 0.0)
			for _pi in range(_pts.size() - 1):
				var a: Vector2 = _pts[_pi]
				var b: Vector2 = _pts[_pi + 1]
				var _steps := maxi(1, int(a.distance_to(b) / 46.0))
				for _si in _steps:
					var t0 := float(_si) / float(_steps)
					var t1 := minf(1.0, t0 + 0.5 / float(_steps))
					draw_line(a.lerp(b, t0), a.lerp(b, t1), Color(_c.r, _c.g, _c.b, _la), 6.0)
			var _tip: Vector2 = _pts[_pts.size() - 1]
			var _prev: Vector2 = _pts[_pts.size() - 2]
			var _d := (_tip - _prev).normalized()
			var _n := Vector2(-_d.y, _d.x)
			draw_colored_polygon(PackedVector2Array([
				_tip + _d * 24.0,
				_tip - _d * 8.0 + _n * 14.0,
				_tip - _d * 8.0 - _n * 14.0,
			]), Color(_c.r, _c.g, _c.b, _la + 0.22))
	for d in rts_decor:
		var dx := float(d.get("x", 0))
		var dy := float(d.get("y", 0))
		var ds := float(d.get("scale", 1.0))
		var _pt = prop_tex.get(str(d.get("kind", "")))
		if _pt != null:
			var _ps := 96.0 * ds
			draw_texture_rect(_pt, Rect2(dx - _ps * 0.5, dy - _ps * 0.8, _ps, _ps), false, Color(1, 1, 1, 0.95))
			continue
		if str(d.get("kind", "")) == "tree":
			draw_rect(Rect2(dx - 3.0 * ds, dy - 2.0 * ds, 6.0 * ds, 14.0 * ds), Color(0.35, 0.25, 0.15))
			draw_circle(Vector2(dx, dy - 6.0 * ds), 16.0 * ds, Color(0.2, 0.45, 0.22))
			draw_circle(Vector2(dx - 6.0 * ds, dy - 2.0 * ds), 12.0 * ds, Color(0.24, 0.5, 0.26))
			draw_circle(Vector2(dx + 6.0 * ds, dy - 2.0 * ds), 12.0 * ds, Color(0.24, 0.5, 0.26))
		else:
			draw_colored_polygon(PackedVector2Array([Vector2(dx - 14.0 * ds, dy + 6.0 * ds), Vector2(dx - 8.0 * ds, dy - 8.0 * ds), Vector2(dx + 6.0 * ds, dy - 10.0 * ds), Vector2(dx + 14.0 * ds, dy + 4.0 * ds), Vector2(dx + 4.0 * ds, dy + 10.0 * ds)]), Color(0.42, 0.42, 0.46))
	for _p in pois:
		var _pp := Vector2(float(_p.get("x", 0)), float(_p.get("y", 0)))
		if _seen(_pp):
			var _pc := Color(1, 0.85, 0.2)
			match str(_p.get("type", "")):
				"mine":
					_pc = Color(0.95, 0.8, 0.3)
				"farm":
					_pc = Color(0.5, 0.9, 0.4)
				"camp":
					_pc = Color(0.95, 0.35, 0.35)
				"artifact":
					_pc = Color(0.35, 0.9, 0.95)
				"quest":
					_pc = Color(1.0, 0.9, 0.3)
				"warp":
					_pc = Color(0.8, 0.4, 1.0)
			draw_circle(_pp, 14.0, _pc)
			draw_arc(_pp, 20.0, 0.0, TAU, 20, Color(_pc.r, _pc.g, _pc.b, 0.7), 2.0)
	for _f in _fx_list:
		var _k := float(_f["t"]) / 0.35
		var _p: Vector2 = _f["p"]
		var _c: Color = _f["col"]
		draw_arc(_p, float(_f["r"]) + 26.0 * _k, 0.0, TAU, 20, Color(_c.r, _c.g, _c.b, 1.0 - _k), 3.0)
	if base_built:
		_draw_base(my_base, Color(0.35, 0.85, 0.75))
	else:
		draw_arc(Vector2(float(my_base["x"]), float(my_base["y"])), 74.0, 0.0, TAU, 32, Color(0.83, 0.66, 0.26, 0.8), 3.0)
		draw_string(_hud_font, Vector2(float(my_base["x"]) - 110.0, float(my_base["y"]) - 90.0), "ЗАЛОЖИ ЦИТАДЕЛЬ", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.83, 0.66, 0.26))
	if _seen(Vector2(float(enemy_base["x"]), float(enemy_base["y"]))):
		_draw_base(enemy_base, Color(0.9, 0.35, 0.35))
	if base_built:
		_draw_structures()
	for _dr in drops:
		var _dc := Color(0.8, 0.8, 0.85)
		match str(_dr["rar"]):
			"rare":
				_dc = Color(0.3, 0.6, 1.0)
			"epic":
				_dc = Color(0.75, 0.4, 1.0)
			"legend":
				_dc = Color(1.0, 0.8, 0.2)
		draw_circle(Vector2(float(_dr["x"]), float(_dr["y"])), 10.0, _dc)
	for _f in farms:
		var _ftx = bld_tex.get("forge", null)
		if _ftx:
			draw_texture_rect(_ftx, Rect2(float(_f["x"]) - 40.0, float(_f["y"]) - 40.0, 80.0, 80.0), false)
		else:
			draw_rect(Rect2(float(_f["x"]) - 24.0, float(_f["y"]) - 24.0, 48.0, 48.0), Color(0.8, 0.7, 0.3))
	for tw in towers:
		var _ttx = bld_tex.get("wall" if bool(tw.get("wall", false)) else "tower", null)
		if _ttx:
			draw_texture_rect(_ttx, Rect2(float(tw["x"]) - 36.0, float(tw["y"]) - 36.0, 72.0, 72.0), false)
		else:
			draw_rect(Rect2(float(tw["x"]) - 20.0, float(tw["y"]) - 20.0, 40.0, 40.0), Color(0.4, 0.7, 1.0))
		draw_rect(Rect2(float(tw["x"]) - 18.0, float(tw["y"]) - 30.0, 36.0 * float(tw["hp"]) / float(tw["max"]), 5.0), Color(0.85, 0.85, 0.4))
		if int(tw.get("garr", 0)) > 0:
			draw_string(_hud_font, Vector2(float(tw["x"]) - 12.0, float(tw["y"]) + 32.0), "▲%d" % int(tw["garr"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.9, 0.5))
	for cp in capture_points:
		if int(cp["owner"]) == 2 and not _seen(Vector2(float(cp["x"]), float(cp["y"]))):
			continue
		var cc := Color(0.5, 0.5, 0.55)
		if int(cp["owner"]) == 1:
			cc = Color(0.35, 0.85, 0.75)
		elif int(cp["owner"]) == 2:
			cc = Color(0.9, 0.35, 0.35)
		draw_circle(Vector2(cp["x"], cp["y"]), 20.0, cc.darkened(0.3))
		draw_arc(Vector2(cp["x"], cp["y"]), 26.0, 0.0, TAU, 24, cc, 2.0)
		if bool(cp.get("castle", false)):
			# эмблема/флаг гильд-замка
			draw_line(Vector2(cp["x"], cp["y"] - 22), Vector2(cp["x"], cp["y"] - 58), Color(0.83, 0.66, 0.26), 3.0)
			draw_colored_polygon(PackedVector2Array([Vector2(cp["x"], cp["y"] - 58), Vector2(cp["x"] + 26, cp["y"] - 50), Vector2(cp["x"], cp["y"] - 40)]), cc)
		var _pk := str(cp.get("kind", ""))
		if _pk == "nomad":
			draw_string(_hud_font, Vector2(float(cp["x"]) - 70.0, float(cp["y"]) - 36.0), "ЛАГЕРЬ КОЧЕВНИКОВ", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.85, 0.45))
			if int(cp["owner"]) == 1:
				draw_string(_hud_font, Vector2(float(cp["x"]) - 40.0, float(cp["y"]) + 42.0), "+ВОИНЫ", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.5, 0.95, 0.7))
		elif _pk == "tavern":
			draw_string(_hud_font, Vector2(float(cp["x"]) - 52.0, float(cp["y"]) - 36.0), "ТАВЕРНА НАЙМА", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.8, 0.4))
			if bool(cp.get("tavern", false)):
				draw_string(_hud_font, Vector2(float(cp["x"]) - 30.0, float(cp["y"]) + 42.0), "НАЙМ", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.5, 0.95, 0.7))
	for sp in enemy_spawns:
		draw_arc(sp, 14.0, 0.0, TAU, 16, Color(1.0, 0.45, 0.4, 0.6), 2.0)
	for c in creeps:
		if not _seen(Vector2(float(c["x"]), float(c["y"]))):
			continue
		var cr := 12.0 * float(c["lvl"])
		var ecol := Color(0.62, 0.46, 0.78)
		if bool(c.get("elite", false)):
			ecol = Color(1.0, 0.82, 0.3)
			cr *= 1.4
		if utex.has("creep"):
			var csz: float = (46.0 if bool(c.get("elite", false)) else 34.0) * (1.0 + 0.15 * float(int(c["lvl"]) - 1))
			draw_circle(Vector2(c["x"], c["y"]), csz * 0.4, Color(0, 0, 0, 0.32))
			draw_texture_rect(utex["creep"], Rect2(c["x"] - csz * 0.5, c["y"] - csz * 0.5, csz, csz), false)
		else:
			draw_circle(Vector2(c["x"], c["y"]), cr, ecol)
			draw_arc(Vector2(c["x"], c["y"]), cr + 3.0, 0.0, TAU, 18, Color(ecol.r, ecol.g, ecol.b, 0.85), 2.0)
		draw_rect(Rect2(c["x"] - 14, c["y"] - 22, 28, 4), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(c["x"] - 14, c["y"] - 22, 28.0 * float(c["hp"]) / float(c["max"]), 4), ecol)
	for u in units:
		var side1 := int(u["side"]) == 1
		if not side1 and not _seen(Vector2(float(u["x"]), float(u["y"]))):
			continue
		var kind := str(u["kind"])
		var boss := bool(u.get("boss", false))
		var tx: Texture2D = utex.get("boss", null) if boss else (utex.get(kind, null) if utex.has(kind) else (utex.get("enemy", null) if not side1 else null))
		var rad: float = 34.0 if boss else (24.0 if kind == "hero" else 14.0)
		if tx:
			var sz: float = 100.0 if boss else (68.0 if kind == "hero" else 48.0)
			draw_circle(Vector2(u["x"], u["y"]), sz * 0.42, Color(0, 0, 0, 0.32))
			draw_texture_rect(tx, Rect2(u["x"] - sz * 0.5, u["y"] - sz * 0.5, sz, sz), false)
			rad = sz * 0.5
		else:
			var col := Color(0.4, 0.9, 0.8) if side1 else Color(1.0, 0.45, 0.4)
			if kind == "hero":
				col = Color(1.0, 0.82, 0.35)
			if boss:
				col = Color(0.75, 0.45, 1.0)
			draw_circle(Vector2(u["x"], u["y"]), rad, col)
		if selected.has(u):
			draw_arc(Vector2(u["x"], u["y"]), rad + 6.0, 0.0, TAU, 32, Color(0.35, 0.95, 0.75, 0.9), 2.0)
		if bool(u.get("nomad", false)):
			draw_arc(Vector2(u["x"], u["y"]), rad + 4.0, 0.0, TAU, 24, Color(0.95, 0.85, 0.35, 0.9), 2.0)
		elif bool(u.get("raider", false)):
			draw_arc(Vector2(u["x"], u["y"]), rad + 4.0, 0.0, TAU, 24, Color(1.0, 0.25, 0.2, 0.9), 3.0)
		draw_rect(Rect2(u["x"] - 18, u["y"] - 28, 36, 5), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(u["x"] - 18, u["y"] - 28, 36.0 * float(u["hp"]) / float(u["max"]), 5), Color(0.9, 0.9, 0.4))
		if selected.has(u) or boss or kind == "hero":
			var _lbl := _unit_short(kind)
			var _bw := 6.0 * float(_lbl.length()) + 8.0
			var _bx := float(u["x"]) - _bw * 0.5
			var _by := float(u["y"]) - 46.0
			draw_rect(Rect2(_bx, _by, _bw, 14.0), Color(0, 0, 0, 0.62))
			draw_string(_hud_font, Vector2(_bx + 4.0, _by + 11.0), _lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.9, 0.95, 1.0))
		if int(u.get("level", 1)) > 1:
			draw_string(_hud_font, Vector2(u["x"] - 12, u["y"] - 34), "Lv%d" % int(u["level"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.85, 0.4))
	# снаряды героя
	for s in shots:
		var k: float = clampf(float(s["t"]) / 0.35, 0.0, 1.0)
		var sp := Vector2(float(s["x"]), float(s["y"])).lerp(Vector2(float(s["tx"]), float(s["ty"])), k)
		draw_circle(sp, 7.0, Color(1.0, 0.9, 0.5))
		draw_line(Vector2(float(s["x"]), float(s["y"])), sp, Color(1.0, 0.85, 0.4, 0.35), 2.0)
	if pending_build != "":
		var _gc := Color(0.4, 0.9, 0.6, 0.85)
		if pending_build == "wall":
			_gc = Color(0.8, 0.8, 0.85, 0.85)
		draw_circle(pending_pos, 34.0, Color(_gc.r, _gc.g, _gc.b, 0.25))
		draw_arc(pending_pos, 34.0, 0.0, TAU, 24, _gc, 2.0)
		if pending_build == "tower":
			draw_arc(pending_pos, 220.0, 0.0, TAU, 40, Color(0.5, 0.8, 1.0, 0.5), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _selecting:
		var r := Rect2(_sel_start, get_viewport().get_mouse_position() - _sel_start).abs()
		draw_rect(r, Color(0.35, 0.95, 0.75, 0.15))
		draw_rect(r, Color(0.35, 0.95, 0.75, 0.7), false, 2.0)
	# ===== НИЖНЯЯ ПАНЕЛЬ: ИНФО (слева) =====
	var _p0 := H - 214.0
	HUDKit.deck(self, Rect2(0, _p0, W, H - 8.0 - _p0))
	var _cn := 1
	var _idx := GameState.campaign_active
	if _idx >= 0 and _idx < GameState.CAMPAIGN.size():
		_cn = int(GameState.CAMPAIGN[_idx].get("chapter", 1))
	var _g: Dictionary = {"svarghi": "Каменный Союз", "divyi": "Лист", "stepnye": "Табун", "ponti": "Прилив", "auraty": "Свет", "navi": "Дверь", "kriosy": "Иней", "klinki": "Клинки"}
	var _eg := str(_g.get(str(_chapter_race.get(_cn, "")), ""))
	var _hp_pct := int(100.0 * clampf(float(my_base["hp"]) / maxf(1.0, float(my_base["max"])), 0.0, 1.0))
	var _fd_pct := int(100.0 * clampf(float(_food_used()) / maxf(1.0, float(food_cap)), 0.0, 1.0))
	var _ck_pct := int(100.0 * clampf(float(castle_hold) / 30.0, 0.0, 1.0))
	_dst_bar(10.0, H - 142.0, 210.0, "ЗАМОК", clampf(float(my_base["hp"]) / maxf(1.0, float(my_base["max"])), 0.0, 1.0), Color(0.85, 0.7, 0.35))
	_dst_bar(10.0, H - 126.0, 210.0, "ЕДА", clampf(float(_food_used()) / maxf(1.0, float(food_cap)), 0.0, 1.0), Color(0.3, 0.8, 0.75))
	draw_string(_hud_font, Vector2(10, H - 106.0), "HP %d%% · ЕДА %d%% · ЗАМОК %d%%  |  ЗОЛ %d · ДЕР %d · КАМ %d · АРМИЯ %d/%d · БОСС %d · НАВЫК %s" % [_hp_pct, _fd_pct, _ck_pct, int(gold), int(wood), int(stone), _my_army(), _army_cap(), bosses_killed, ("ГОТОВ" if skill_cd <= 0.0 else "%.0fс" % skill_cd)], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.9, 0.9, 0.8))
	var by := H - 150.0
	if _sel == "base":
		draw_string(_hud_font, Vector2(24, by - 16), "База выбрана: коснись поля, чтобы построить юнита", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.8, 0.9, 1))
	# командная карта WC3 3×4 с вкладками
	var _tab_names := ["ЮНИТЫ", "СТРОЙКИ", "СПОСОБ"]
	for _ti in 3:
		var _tr := _cmd_tab_rect(_ti)
		draw_rect(_tr, Color(0.22, 0.28, 0.36, 0.98) if _ti == cmd_tab else Color(0.10, 0.12, 0.17, 0.95))
		draw_rect(_tr, Color(0.85, 0.7, 0.35, 0.9), false, 1.5)
		draw_string(_hud_font, _tr.position + Vector2(6, 16), _tab_names[_ti], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 0.95, 0.8))
	var _ents := _cmd_entries()
	for _ci in _ents.size():
		var _cr := _cmd_cell_rect(_ci)
		var _e: Dictionary = _ents[_ci]
		var _act := false
		if str(_e["t"]) == "build":
			match str(_e["k"]):
				"tower":
					_act = build_tower_mode
				"farm":
					_act = build_farm_mode
				"mine":
					_act = build_mine_mode
				"wall":
					_act = build_wall_mode
		draw_rect(_cr, Color(0.09, 0.11, 0.16, 0.96))
		draw_rect(_cr, Color(0.45, 0.9, 0.6, 0.95) if _act else Color(0.5, 0.62, 0.8, 0.6), false, 2.0)
		var _ic2 := _cr.grow(-8.0)
		var _txi = null
		if str(_e["t"]) == "unit":
			_txi = utex.get(str(_e["k"]), null)
		if _txi:
			draw_texture_rect(_txi, _ic2, false)
		else:
			draw_string(_hud_font, _ic2.position + Vector2(6, _ic2.size.y * 0.6), str(_e["n"]).substr(0, 2), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.85, 0.95, 0.9))
		var _aff := int(_e["c"]) <= 0 or gold >= float(int(_e["c"]))
		draw_string(_hud_font, _cr.position + Vector2(6, _cr.size.y - 6), str(_e["n"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1) if _aff else Color(1.0, 0.45, 0.4))
		if int(_e["c"]) > 0:
			var _cc2 := Vector2(_cr.position.x + _cr.size.x - 16.0, _cr.position.y + 16.0)
			draw_circle(_cc2, 12.0, Color(1.0, 0.85, 0.4, 0.95) if _aff else Color(0.85, 0.2, 0.2, 0.95))
			draw_string(_hud_font, _cc2 + Vector2(-9, 5), str(_e["c"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.12, 0.09, 0.05))
		if str(_e["t"]) == "ability" and str(_e["k"]) == "ult" and skill_cd > 0.0:
			draw_rect(_cr, Color(0, 0, 0, 0.55))
			draw_string(_hud_font, _cr.position + Vector2(8, _cr.size.y * 0.55), "%.0f" % skill_cd, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.8, 0.4))
	if show_bag:
		var _bp := Rect2(W * 0.5 - 280.0, H * 0.5 - 210.0, 560.0, 420.0)
		draw_rect(_bp, Color(0.06, 0.08, 0.12, 0.96))
		draw_rect(_bp, Color(0.85, 0.7, 0.3, 0.9), false, 3.0)
		var _lines := [
			"РЮКЗАК ИМПЕРИИ",
			"Золото %d · Дерево %d · Камень %d · Еда %d/%d" % [int(gold), int(wood), int(stone), _food_used(), food_cap],
			"Юнитов %d · Башен %d · Ферм %d" % [units.size(), towers.size(), farms.size()],
			"Точек захвата %d · Лут на карте %d" % [capture_points.size(), drops.size()],
			"POI осталось %d" % pois.size(),
			"(тап по РЮКЗАК — закрыть)",
		]
		for _li in _lines.size():
			draw_string(_hud_font, _bp.position + Vector2(24, 48 + _li * 40), str(_lines[_li]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18 if _li > 0 else 22, Color(0.95, 0.85, 0.4) if _li == 0 else Color(0.85, 0.9, 1.0))
	var _hero = null
	for _u in selected:
		if str(_u["kind"]) == "hero":
			_hero = _u
			break
	if _hero == null:
		for _u in units:
			if int(_u["side"]) == 1 and str(_u["kind"]) == "hero":
				_hero = _u
				break
	if _hero != null:
		# портрет Верна — в нижний HUD, рядом с орбами
		var _ir := Rect2(232.0, H - 86.0, 52.0, 52.0)
		draw_rect(_ir.grow(2.0), Color(0.05, 0.06, 0.09, 0.9))
		draw_rect(_ir, Color(0.85, 0.7, 0.3, 0.9), false, 2.0)
		var _htx = utex.get("hero", null)
		if _htx:
			draw_texture_rect(_htx, _ir.grow(-4.0), false)
		draw_rect(Rect2(_ir.position.x, _ir.end.y + 2.0, 64.0, 6.0), Color(0.15, 0.1, 0.1))
		draw_rect(Rect2(_ir.position.x, _ir.end.y + 2.0, 64.0 * clampf(float(_hero["hp"]) / float(_hero["max"]), 0.0, 1.0), 6.0), Color(0.3, 0.85, 0.5))
		draw_string(_hud_font, Vector2(_ir.position.x, _ir.end.y + 22.0), "ВЕРН Lv%d" % int(_hero.get("level", 1)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.95, 0.85, 0.4))
	if over:
		draw_string(_hud_font, Vector2(W * 0.5 - 140, H * 0.45), "ПОБЕДА" if win else "ПОРАЖЕНИЕ", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 0.9, 0.6))
	if pending_build != "":
		draw_string(_hud_font, Vector2(12, H - 236), "ТАП ПО КАРТЕ — МЕСТО · ПОВТОРНЫЙ ТАП — ПОДТВЕРДИТЬ", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.85, 0.4))
	# телеграф волны: номер и время до следующей
	if not over:
		var _wnext := _ai_rest if _ai_rest > 0.0 else maxf(0.0, _ai_spawn_gap - _ai_t)
		var _wtxt := ("ИДЁТ ВОЛНА %d%s" % [int(float(wave_count) / 4.0) + 1, _wave_label]) if _lane_flash > 0.0 else ("ВОЛНА %d · %.0f с" % [int(float(wave_count) / 4.0) + 1, _wnext])
		if wave_count == 0 and _ai_rest > 0.0:
			var _gsec := int(ceil(_ai_rest))
			_wtxt = "ПЕРЕДЫШКА %d:%02d" % [int(_gsec / 60), _gsec % 60]
		var _wc := Color(1.0, 0.55, 0.45, 0.95) if _wnext < 4.0 or _lane_flash > 0.0 else Color(0.8, 0.88, 1.0, 0.8)
		draw_string(_hud_font, Vector2(12.0, 34.0), _wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, _wc)
	# Diablo-сферы: HP героя (или базы) и мана
	var _hero_o: Variant = null
	for _u in units:
		if str(_u["kind"]) == "hero" and int(_u["side"]) == 1:
			_hero_o = _u
			break
	_draw_minimap()
	var _hp_frac := float(my_base["hp"]) / maxf(1.0, float(my_base["max"]))
	if _hero_o != null:
		_hp_frac = float(_hero_o["hp"]) / maxf(1.0, float(_hero_o["max"]))
	_orb(Vector2(150.0, H - 52.0), 28.0, _hp_frac, Color(0.8, 0.2, 0.2), "HP")
	_orb(Vector2(204.0, H - 50.0), 20.0, hero_mana / maxf(1.0, hero_mana_max), Color(0.25, 0.45, 0.95), "MP")


func _build_rev() -> void:
	_rev.clear()
	_rev.append(Vector2(float(my_base["x"]), float(my_base["y"])))
	for u in units:
		if int(u["side"]) == 1:
			_rev.append(Vector2(float(u["x"]), float(u["y"])))
	for cp in capture_points:
		if int(cp["owner"]) == 1:
			_rev.append(Vector2(float(cp["x"]), float(cp["y"])))


func _seen(p: Vector2) -> bool:
	for r in _rev:
		if r.distance_to(p) < 520.0:
			return true
	return false


func _draw_base(b: Dictionary, col: Color) -> void:
	var bx := float(b["x"])
	var by := float(b["y"])
	if bld_tex.has("citadel"):
		var tint: Color = col.lerp(Color(1, 1, 1, 1), 0.65)
		draw_texture_rect(bld_tex["citadel"], Rect2(bx - 110.0, by - 90.0, 220.0, 180.0), false, tint)
	else:
		draw_rect(Rect2(bx - 50, by - 34, 100, 68), col.darkened(0.35))
		draw_rect(Rect2(bx - 50, by - 34, 100, 68), col, false, 3.0)
	draw_rect(Rect2(bx - 50, by - 50, 100, 10), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(bx - 50, by - 50, 100.0 * float(b["hp"]) / float(b["max"]), 10), col)


func _draw_structures() -> void:
	var mx := float(my_base["x"])
	var my := float(my_base["y"])
	var ex := float(enemy_base["x"])
	var ey := float(enemy_base["y"])
	if bld_tex.has("tower"):
		draw_texture_rect(bld_tex["tower"], Rect2(mx - 140.0, my - 150.0, 120.0, 120.0), false)
		draw_texture_rect(bld_tex["tower"], Rect2(ex + 130.0, ey - 70.0, 120.0, 120.0), false)
	if bld_tex.has("wall"):
		draw_texture_rect(bld_tex["wall"], Rect2(mx + 112.0, my - 96.0, 52.0, 192.0), false)
		draw_texture_rect(bld_tex["wall"], Rect2(ex - 164.0, ey - 96.0, 52.0, 192.0), false)
	if has_barrack and bld_tex.has("barracks"):
		draw_texture_rect(bld_tex["barracks"], Rect2(mx + 156.0, my - 170.0, 140.0, 116.0), false)
	if has_forge and bld_tex.has("forge"):
		draw_texture_rect(bld_tex["forge"], Rect2(mx + 156.0, my + 46.0, 140.0, 116.0), false)


@rpc("any_peer", "call_remote", "reliable")
func cmd_upgrade(code: int) -> void:
	if not multiplayer.is_server():
		return
	if code >= 100:
		var bs: int = code - 100
		if bs == 0:
			_build("warrior")
		elif bs == 1:
			_build("archer")
		elif bs == 2:
			_build("tank")
		elif bs == 3:
			_build("hero")
		return
	if code == 0:
		_upgrade("atk")
	elif code == 1:
		_upgrade("hp")
	elif code == 2:
		_build_structure("barrack")
	elif code == 3:
		_build_structure("forge")


func _upgrade(kind: String) -> void:
	var cost: int = 60 + (40 * atk_lvl if kind == "atk" else 40 * hp_lvl)
	if gold < float(cost):
		Toast.show("Не хватает монет")
		return
	gold -= float(cost)
	if kind == "atk":
		atk_lvl += 1
	else:
		hp_lvl += 1
	AudioManager.play("level")


func _compute_stars() -> int:
	var s := 1
	var hp_pct := float(my_base["hp"]) / maxf(1.0, float(my_base["max"]))
	if hp_pct > 0.75:
		s += 1
	if bosses_killed > 0:
		s += 1
	return clampi(s, 1, 3)


func _cast_ability() -> void:
	if hero_mana < 15.0:
		Toast.show("МАЛО МАНЫ")
		return
	var _cast := false
	for u in selected:
		if int(u["side"]) != 1:
			continue
		if float(u.get("ab_cd", 0.0)) > 0.0:
			continue
		u["ab_cd"] = 8.0
		_cast = true
		var k := str(u["kind"])
		if k == "archer":
			var cnt := 0
			for o in units:
				if int(o["side"]) != 1 and Vector2(float(o["x"]) - u["x"], float(o["y"]) - u["y"]).length() < 300.0:
					o["hp"] = float(o["hp"]) - float(u["dmg"]) * 1.5
					cnt += 1
					if cnt >= 3:
						break
		elif k == "assassin":
			var bt: Dictionary = {}
			var bdd := 1e9
			for o in units:
				if int(o["side"]) != 1:
					var dd := Vector2(float(o["x"]) - u["x"], float(o["y"]) - u["y"]).length()
					if dd < bdd:
						bdd = dd
						bt = o
			if not bt.is_empty():
				u["x"] = float(bt["x"])
				u["y"] = float(bt["y"]) - 50.0
				bt["hp"] = float(bt["hp"]) - float(u["dmg"]) * 2.0
		elif k == "warrior" or k == "tank":
			for o in units:
				if int(o["side"]) != 1 and Vector2(float(o["x"]) - u["x"], float(o["y"]) - u["y"]).length() < 110.0:
					o["hp"] = float(o["hp"]) - float(u["dmg"]) * 1.2
		elif k == "smith":
			u["stance"] = "def"
			u["hp"] = minf(float(u["max"]), float(u["hp"]) + 20.0)
		elif k == "hero":
			_skill_effect()
	if _cast:
		hero_mana -= 15.0


func _skill_effect() -> void:
	if hero_mana < 45.0:
		Toast.show("МАЛО МАНЫ ДЛЯ УЛЬТЫ")
		return
	hero_mana -= 45.0
	var mult := 1.0 + 0.2 * float(skill_use / 5)
	var lvl := skill_use / 5
	match profession:
		"Целитель":
			var hp := 60.0 * mult
			for u in units:
				if int(u["side"]) == 1:
					u["hp"] = minf(float(u["max"]), float(u["hp"]) + hp)
			Toast.show("ИСЦЕЛЕНИЕ! +%d (ур.%d)" % [int(hp), lvl])
		"Работник":
			var gr := 80.0 * mult
			gold += gr
			Toast.show("ДОБЫЧА! +%d (ур.%d)" % [int(gr), lvl])
		"Криомант":
			var kd := 30.0 * mult
			for o in units:
				if int(o["side"]) != 1:
					o["hp"] = float(o["hp"]) - kd
					o["spd"] = float(o["spd"]) * 0.5
			Toast.show("ЗАМОРОЗКА! урон+замедление (ур.%d)" % lvl)
		"Ассасин":
			var best: Dictionary = {}
			var bd := INF
			for o in units:
				if int(o["side"]) != 1:
					var dd := Vector2(o["x"] - my_base["x"], o["y"] - my_base["y"]).length()
					if dd < bd:
						bd = dd
						best = o
			if not best.is_empty():
				best["hp"] = float(best["hp"]) - 120.0 * mult
			Toast.show("УДАР В СПИНУ! %d (ур.%d)" % [int(120 * mult), lvl])
		"Охотник":
			var hd := 40.0 * mult
			for o in units:
				if int(o["side"]) != 1:
					o["hp"] = float(o["hp"]) - hd
			Toast.show("МЕТКА! %d (ур.%d)" % [int(hd), lvl])
		"Лучник":
			var ld := 35.0 * mult
			for o in units:
				if int(o["side"]) != 1:
					o["hp"] = float(o["hp"]) - ld
			Toast.show("ЗАЛП! %d (ур.%d)" % [int(ld), lvl])
		"Тень":
			for o in units:
				if int(o["side"]) != 1:
					o["dmg"] = float(o["dmg"]) * 0.6
			Toast.show("ПРОКЛЯТИЕ! -40%% урона (ур.%d)" % lvl)
		"Кузнец":
			var kh := 40.0 * mult
			for u in units:
				if int(u["side"]) == 1:
					u["hp"] = minf(float(u["max"]), float(u["hp"]) + kh)
					u["dmg"] = float(u["dmg"]) * 1.15
			Toast.show("ЗАКАЛКА! +%d HP +урон (ур.%d)" % [int(kh), lvl])
		_:
			var dmg := 45.0 * mult
			for o in units:
				if int(o["side"]) != 1 and Vector2(o["x"] - my_base["x"], o["y"] - my_base["y"]).length() < 320.0:
					o["hp"] = float(o["hp"]) - dmg
			Toast.show("НАВЫК! AoE %d, ур.%d" % [int(dmg), lvl])


func _commit_build() -> void:
	var pw := pending_pos
	var _worker_ok := false
	for u in units:
		if int(u["side"]) == 1 and str(u["kind"]) == "worker" and Vector2(float(u["x"]) - pw.x, float(u["y"]) - pw.y).length() < 240.0:
			_worker_ok = true
			break
	if not _worker_ok:
		Toast.show("Нужен рабочий рядом")
		pending_build = ""
		return
	match pending_build:
		"citadel":
			if not base_built:
				base_built = true
				my_base["x"] = pw.x
				my_base["y"] = pw.y
				my_base["hp"] = 300.0
				my_base["max"] = 300.0
				Toast.show("ЦИТАДЕЛЬ ЗАЛОЖЕНА")
		"tower":
			if gold >= 60.0:
				gold -= 60.0
				towers.append({"x": pw.x, "y": pw.y, "hp": 200.0, "max": 200.0, "dmg": 18.0, "cdt": 0.0, "cd": 0.8, "range": 220.0, "garr": 0})
		"wall":
			if gold >= 30.0:
				gold -= 30.0
				towers.append({"x": pw.x, "y": pw.y, "hp": 300.0, "max": 300.0, "dmg": 0.0, "cdt": 1.0, "cd": 1.0, "range": 0.0, "garr": 0, "wall": true})
		"farm":
			if gold >= 50.0:
				gold -= 50.0
				food_cap += 10
				farms.append({"x": pw.x, "y": pw.y})
				Toast.show("ФЕРМА: еда +10")
		"mine":
			var bn := -1
			var bd := 150.0
			for ni in _nodes.size():
				var ndm = _nodes[ni]
				if not bool(ndm.get("mine", false)):
					var dd := Vector2(float(ndm["x"]) - pw.x, float(ndm["y"]) - pw.y).length()
					if dd < bd:
						bd = dd
						bn = ni
			if bn >= 0 and gold >= 40.0:
				gold -= 40.0
				_nodes[bn]["mine"] = true
				Toast.show("РУДНИК: добыча ×2")
	pending_build = ""


func _build_structure(kind: String) -> void:
	if dk_mode:
		if kind == "barrack":
			if has_trap:
				return
			if gold < 150.0:
				Toast.show("Нужно 150 душ")
				return
			gold -= 150.0
			has_trap = true
			Toast.show("Ловушка: бьёт вторженцев у базы")
		else:
			if has_treasury:
				return
			if gold < 200.0:
				Toast.show("Нужно 200 душ")
				return
			gold -= 200.0
			has_treasury = true
			Toast.show("Сокровищница: +души")
		AudioManager.play("level")
		return
	if kind == "barrack":
		if has_barrack:
			return
		if gold < 150.0:
			Toast.show("Нужно 150 золота")
			return
		gold -= 150.0
		has_barrack = true
		Toast.show("Казарма: юниты дешевле на 20%")
	else:
		if has_forge:
			return
		if gold < 200.0:
			Toast.show("Нужно 200 золота")
			return
		gold -= 200.0
		has_forge = true
		Toast.show("Кузня: урон +15%")
	AudioManager.play("level")


@rpc("authority", "call_remote", "unreliable_ordered")
func sync_rts(g: float, arr: Array, my_hp: float, en_hp: float, is_over: bool, is_win: bool) -> void:
	gold = g
	my_base["hp"] = my_hp
	enemy_base["hp"] = en_hp
	over = is_over
	win = is_win
	units.clear()
	for u in arr:
		units.append({"side": int(u["s"]), "kind": str(u["k"]), "x": float(u["x"]), "y": float(u["y"]),
			"hp": float(u["h"]), "max": float(u["m"]), "dmg": 0.0, "rate": 1.0, "spd": 0.0,
			"rng": 62.0, "cd": 0.0, "t": 0.0})
