extends Node2D
## TD (T1): путь, 3 типа башен, волны, ядро, экономика.
## Ландшафт: логическое поле 1920x1080, масштаб в экран 1280x720 («отдалено», длинная тропа).

const W := 1920.0
const H := 1080.0
const CELL := 60.0
const GX := 32
const GY := 18
const CORE_HP := 20

var path: Array = []
var towers: Array = []
var mobs: Array = []
var beams: Array = []
var coins := 200
var core_hp := CORE_HP
var _skill_cd := 0.0
var wave := 0
var wave_t := 0.0
var bounty_paid_wave := 0
var spawn_left := 0
var spawn_t := 0.0
var over := false
var sel_type := 0
var worker_pos := Vector2(180, 360)
var worker_target := Vector2(180, 360)
var worker_speed := 240.0
var worker_atk_cd := 0.0
var worker_tex: Texture2D = null
var t_anim := 0.0
var tow_tex: Array = []
var core_tex: Texture2D = null
var gate_tex: Texture2D = null
var mob_td_tex: Texture2D = null
var mob_texs: Array = []
var boss_tex: Texture2D = null
var bg_tex: Texture2D = null
var prop_tex: Dictionary = {}
var replay_btn: Button
var paused := false
var _pl: CanvasLayer
var _pm: Control

const CORE_POS := Vector2(1830, 540)
var td_towers: Array = []

const TOWER_TYPES := [
	{"name": "СТРЕЛОК", "cost": 50, "dmg": 20.0, "cd": 0.55, "range": 200.0, "col": Color(0.35, 0.75, 1.0)},
	{"name": "МОРОЗ",   "cost": 70, "dmg": 11.0, "cd": 0.9,  "range": 175.0, "col": Color(0.55, 0.9, 1.0)},
	{"name": "ЭНЕРГИЯ", "cost": 90, "dmg": 50.0, "cd": 1.4,  "range": 220.0, "col": Color(1.0, 0.55, 0.9)},
	{"name": "ОГОНЬ",   "cost": 115, "dmg": 34.0, "cd": 1.05, "range": 160.0, "col": Color(1.0, 0.55, 0.2)},
	{"name": "СНАЙПЕР", "cost": 140, "dmg": 95.0, "cd": 2.2,  "range": 340.0, "col": Color(0.95, 0.82, 0.35)},
]

func _td_restore() -> void:
	if GameState.continue_mode == "td" and GameState.mode_has("td"):
		var sav: Dictionary = GameState.mode_load("td")
		wave = int(sav.get("wave", wave))
		coins = int(sav.get("coins", coins))
		core_hp = int(sav.get("core_hp", core_hp))
		Telemetry.event("td_restore", {"wave": wave})
	GameState.continue_mode = ""


func _td_checkpoint() -> void:
	GameState.mode_save("td", {"wave": wave, "coins": coins, "core_hp": core_hp})


func _ready() -> void:
	GameState.reload_content()
	_td_restore()
	td_towers = _load_towers()
	PauseUI.normalize(get_node_or_null("UI/PauseMenu"))
	var _hb := get_node_or_null("UI/HomeButton")
	if _hb != null:
		_hb.visible = false
	for idx in range(3):
		var pp := "res://assets/images/packs/%s/tower-%d.png" % [GameState.style_pack, idx + 1]
		var p := "res://assets/images/td/tower-%s.png" % ["arrow", "frost", "energy"][idx]
		if ResourceLoader.exists(pp):
			tow_tex.append(load(pp))
		elif ResourceLoader.exists(p):
			tow_tex.append(load(p))
	if ResourceLoader.exists("res://assets/images/td/core.png"):
		core_tex = load("res://assets/images/td/core.png")
	var _gp := GameState.pack_asset("tower-3.png")
	if ResourceLoader.exists(_gp):
		gate_tex = load(_gp)
	if ResourceLoader.exists("res://assets/images/arena/mob-runner-1.png"):
		mob_td_tex = load("res://assets/images/arena/mob-runner-1.png")
	for i in range(1, 4):
		var smp := "res://assets/images/packs/%s/mob-%d.png" % [GameState.style_pack, i]
		if ResourceLoader.exists(smp):
			mob_texs.append(load(smp))
	var bmp := "res://assets/images/packs/%s/boss-front.png" % GameState.style_pack
	if ResourceLoader.exists(bmp):
		boss_tex = load(bmp)
	var _race := "svarghi"
	var _idx := GameState.campaign_active
	if _idx >= 0 and _idx < GameState.CAMPAIGN.size():
		var _cn := int(GameState.CAMPAIGN[_idx].get("chapter", 1))
		var _gl := FileAccess.open("res://assets/data/game-levels.json", FileAccess.READ)
		if _gl:
			var _gd = JSON.parse_string(_gl.get_as_text())
			if _gd is Dictionary:
				for _lv in _gd.get("levels", []):
					if int(_lv.get("chapter", 0)) == _cn:
						_race = str(_lv.get("people", _race))
						break
	var _cbp := "res://assets/rts/bosses/%s.jpg" % _race
	if ResourceLoader.exists(_cbp):
		boss_tex = load(_cbp)
	var _ccp := GameState.chapter_char_path()
	if _ccp != "":
		boss_tex = load(_ccp)
	var _tbgs := ["res://assets/maps-web/td-battlefield-01.png"]
	var pbg: String = str(_tbgs[randi() % _tbgs.size()])
	if not ResourceLoader.exists(pbg):
		pbg = GameState.mode_bg()
	if ResourceLoader.exists(pbg):
		bg_tex = load(pbg)
	elif ResourceLoader.exists("res://assets/images/arena/arena-bg.png"):
		bg_tex = load("res://assets/images/arena/arena-bg.png")
	for _k in ["tree", "rock"]:
		var _pp := "res://assets/props-web/%s.png" % _k
		if ResourceLoader.exists(_pp):
			prop_tex[_k] = load(_pp)
	if ResourceLoader.exists("res://assets/images/classes/engineer.png"):
		worker_tex = load("res://assets/images/classes/engineer.png")
	worker_pos = Vector2(float(W) * 0.12, float(H) * 0.5)
	worker_target = worker_pos
	path = _path_variant(randi() % 3)
	position.y = 0.0
	scale = Vector2(1280.0 / W, 720.0 / H)
	replay_btn = Button.new()
	replay_btn.text = tr("ПОВТОР")
	replay_btn.position = Vector2(W / 2 - 180.0, H * 0.5 + 100.0)
	replay_btn.size = Vector2(360, 84)
	replay_btn.visible = false
	replay_btn.pressed.connect(func() -> void:
		core_hp = CORE_HP
		coins = 200
		wave = 0
		mobs.clear()
		towers.clear()
		beams.clear()
		over = false
		path = _path_variant(randi() % 3)
		_start_wave())
	add_child(replay_btn)
	_start_wave()
	_build_pause()

func _load_towers() -> Array:
	var cat: Dictionary = GameState.catalog()
	var bs = cat.get("buildings", []) if cat is Dictionary else []
	if bs is Array and bs.size() > 0:
		var arr: Array = []
		for b in bs:
			var c: Array = b.get("color", [0.5, 0.5, 0.5])
			arr.append({
				"name": str(b.get("name", "")),
				"cost": int(b.get("cost", 50)),
				"dmg": float(b.get("dmg", 20.0)),
				"cd": float(b.get("cd", 1.0)),
				"range": float(b.get("range", 200.0)),
				"col": Color(float(c[0]), float(c[1]), float(c[2])),
			})
		if arr.size() > 0:
			return arr
	return TOWER_TYPES.duplicate(true)


func _path_variant(v: int) -> Array:
	# Плавная боевая дорога по новой карте (не атлас)
	return [
		Vector2(-40, 560), Vector2(240, 560), Vector2(470, 500),
		Vector2(700, 560), Vector2(930, 620), Vector2(1160, 560),
		Vector2(1390, 500), Vector2(1620, 560), Vector2(1830, 560)
	]


func _on_path(pos: Vector2) -> bool:
	for i in range(path.size() - 1):
		var a: Vector2 = path[i]
		var b: Vector2 = path[i + 1]
		var seg := b - a
		var rel := pos - a
		if abs(rel.x) < 44.0 and abs(rel.y) < 44.0:
			return true
		if seg.length() > 1.0 and abs((rel.cross(seg.normalized()))) < 44.0 and rel.dot(seg.normalized()) > -44.0 and rel.dot(seg.normalized()) < seg.length() + 44.0:
			return true
	return false

func _start_wave() -> void:
	wave += 1
	var max_waves := 5
	if GameState.campaign_active >= 0:
		max_waves = int(GameState.campaign_level().get("waves", 5))
	if wave >= max_waves:
		GameState.show_victory(self, "Волн: %d" % wave)
		return
	_td_checkpoint()
	if wave > GameState.max_level_reached:
		GameState.max_level_reached = wave
		GameState.save_settings()
	AudioManager.play("level")
	spawn_left = 2 + wave * 2
	spawn_t = 0.0
	if wave % 5 == 0 and bounty_paid_wave != wave:
		bounty_paid_wave = wave
		GameState.add_coins(10 + 5 * int(wave))
		GameState.save_settings()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		_toggle_pause()
		return
	if e is InputEventKey and e.pressed and e.keycode == KEY_T:
		if _skill_cd <= 0.0 and not over:
			_skill_cd = 20.0
			core_hp = mini(CORE_HP, core_hp + 5)
			Toast.show("НАВЫК: ядро +5")
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
		worker_target = to_local((e as InputEventMouseButton).position)
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = to_local((e as InputEventMouseButton).position)
		if over:
			core_hp = CORE_HP
			coins = 200
			wave = 0
			bounty_paid_wave = 0
			mobs.clear()
			towers.clear()
			beams.clear()
			over = false
			path = _path_variant(randi() % 3)
			_start_wave()
			return
		if p.y > float(H) - 150.0:
			var _n: int = td_towers.size()
			var _bw: float = (W - 48.0 - 12.0 * float(_n - 1)) / float(_n)
			for i in _n:
				var r := Rect2(24.0 + float(i) * (_bw + 12.0), float(H) - 138.0, _bw, 114.0)
				if r.has_point(p):
					sel_type = i
					return
			return
		for tw in towers:
			if Vector2(float(tw["x"]), float(tw["y"])).distance_to(p) < 40.0:
				var lvl: int = int(tw.get("lvl", 1))
				if lvl < 3:
					var ttu: Dictionary = td_towers[int(tw["type"])]
					var cost: int = int(float(ttu["cost"]) * 0.6 * float(lvl))
					if coins >= cost:
						coins -= cost
						tw["lvl"] = lvl + 1
				return
		var cell := Vector2(floor(p.x / CELL) * CELL + CELL * 0.5, floor(p.y / CELL) * CELL + CELL * 0.5)
		if _on_path(cell) or p.y > float(H) - 150.0:
			return
		for tw in towers:
			if Vector2(tw["x"], tw["y"]).distance_to(cell) < 28.0:
				return
		if cell.distance_to(worker_pos) > 260.0:
			Toast.show("Рабочий далеко — подойди ближе")
			return
		var tt: Dictionary = td_towers[sel_type]
		if coins >= int(tt["cost"]):
			coins -= int(tt["cost"])
			towers.append({"x": cell.x, "y": cell.y, "type": sel_type, "cd": 0.0, "lvl": 1})

func _process(dt: float) -> void:
	_skill_cd = maxf(0.0, _skill_cd - dt)
	if replay_btn != null:
		replay_btn.visible = over
	if over:
		queue_redraw()
		return
	t_anim += dt
	var _mv := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): _mv.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): _mv.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): _mv.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): _mv.y += 1.0
	if _mv != Vector2.ZERO:
		worker_pos += _mv.normalized() * worker_speed * dt
		worker_target = worker_pos
	else:
		worker_pos = worker_pos.move_toward(worker_target, worker_speed * dt)
	worker_pos.x = clampf(worker_pos.x, 20.0, float(W) - 20.0)
	worker_pos.y = clampf(worker_pos.y, 20.0, float(H) - 160.0)
	# рабочая помощь: ремонт ядра + удар по ближнему врагу
	if worker_pos.distance_to(CORE_POS) < 220.0 and core_hp < CORE_HP:
		core_hp = mini(CORE_HP, core_hp + int(2.0 * dt) + (1 if randf() < dt * 2.0 else 0))
	worker_atk_cd = maxf(0.0, worker_atk_cd - dt)
	if worker_atk_cd <= 0.0:
		for m in mobs:
			if float(m.get("hp", 0.0)) <= 0.0:
				continue
			var _mp: Vector2 = _mob_pos(m)
			if _mp.distance_to(worker_pos) < 170.0:
				m["hp"] = float(m["hp"]) - 12.0
				beams.append({"a": worker_pos, "b": _mp, "col": Color(0.35, 0.9, 0.85)})
				worker_atk_cd = 0.8
				break
	if spawn_left <= 0 and mobs.is_empty():
		wave_t += dt
		if wave_t > 1.6:
			wave_t = 0.0
			_start_wave()
	if spawn_left > 0:
		spawn_t += dt
		if spawn_t > 0.55:
			spawn_t = 0.0
			spawn_left -= 1
			var is_boss: bool = (wave % 5 == 0) and (spawn_left == 0)
			var hp: float = 22.0 + float(wave) * 8.0
			var spd: float = 17.0 + float(wave) * 0.7
			var rr_m: float = 38.0
			if is_boss:
				hp *= 5.0
				spd *= 0.6
				rr_m = 64.0
			# элита: перенос из арены/RTS — реже, толще, дороже
			var elite := false
			if not is_boss:
				var _ch := 1
				if GameState.campaign_active >= 0:
					_ch = int(GameState.campaign_level().get("chapter", 1))
				var _ec := clampf(0.06 + 0.008 * float(wave) + 0.003 * float(_ch), 0.06, 0.30)
				elite = randf() < _ec
				if elite:
					hp *= 2.2
					rr_m *= 1.12
			mobs.append({"t": 0.0, "hp": hp, "max": hp, "speed": spd, "r": rr_m, "boss": is_boss, "elite": elite, "v": randi() % 3})
	var keep_m: Array = []
	for m in mobs:
		m["t"] = float(m["t"]) + float(m["speed"]) * dt / 10.0
		if float(m["t"]) >= float(path.size() - 1):
			core_hp -= 1
			FX.flash(0.15, Color(1.0, 0.3, 0.3, 0.4))
			if core_hp <= 0:
				core_hp = 0
				if not over:
					Telemetry.event("td_end", {"wave": wave, "hp": core_hp})
					AudioManager.play("defeat")
					GameState.add_coins(10 + 5 * int(wave))
					GameState.save_settings()
				over = true
				GameState.mode_clear("td")
				GameState.show_outro(false)
			continue
		keep_m.append(m)
	mobs = keep_m
	for tw in towers:
		tw["cd"] = float(tw["cd"]) - dt
		if float(tw["cd"]) > 0.0:
			continue
		var tt: Dictionary = td_towers[int(tw["type"])]
		var lvl: int = int(tw.get("lvl", 1))
		var rng: float = float(tt["range"]) + 24.0 * float(lvl - 1)
		var dmg: float = float(tt["dmg"]) * 0.9 * (1.0 + 0.6 * float(lvl - 1))
		var best: Dictionary = {}
		var bd: float = 1e9
		for m in mobs:
			var mp := _mob_pos(m)
			var d: float = Vector2(float(tw["x"]) - mp.x, float(tw["y"]) - mp.y).length()
			if d < bd and d <= rng:
				bd = d
				best = m
		if not best.is_empty():
			tw["cd"] = float(tt["cd"])
			best["hp"] = float(best["hp"]) - dmg
			beams.append({"a": Vector2(tw["x"], tw["y"]), "b": _mob_pos(best), "t": 0.12, "col": tt["col"]})
			if float(best["hp"]) <= 0.0:
				var _gain := 10
				if bool(best.get("elite", false)):
					_gain = 30
					Toast.show("ЭЛИТА ПОВЕРЖЕНА: +30")
				coins += _gain
				AudioManager.play("coin")
				mobs.erase(best)
	var keep_b: Array = []
	for b in beams:
		b["t"] = float(b["t"]) - dt
		if float(b["t"]) > 0.0:
			keep_b.append(b)
	beams = keep_b
	queue_redraw()

func _mob_pos(m: Dictionary) -> Vector2:
	var i: int = int(m["t"])
	var f: float = float(m["t"]) - float(i)
	var a: Vector2 = path[mini(i, path.size() - 1)]
	var b: Vector2 = path[mini(i + 1, path.size() - 1)]
	return a.lerp(b, f)

func _road_band(pts: Array, hw: float) -> PackedVector2Array:
	var left: Array = []
	var right: Array = []
	var n: int = pts.size()
	for i in n:
		var p: Vector2 = pts[i]
		var nrm: Vector2
		if i == 0:
			nrm = (pts[1] - pts[0]).normalized().orthogonal()
		elif i == n - 1:
			nrm = (pts[i] - pts[i - 1]).normalized().orthogonal()
		else:
			var n0: Vector2 = (pts[i] - pts[i - 1]).normalized().orthogonal()
			var n1: Vector2 = (pts[i + 1] - pts[i]).normalized().orthogonal()
			var m: Vector2 = n0 + n1
			if m.length() < 0.001:
				nrm = n0
			else:
				m = m.normalized()
				nrm = m / maxf(0.2, m.dot(n0))
		left.append(p + nrm * hw)
		right.append(p - nrm * hw)
	var poly := PackedVector2Array()
	for v in left:
		poly.append(v)
	for i in range(right.size() - 1, -1, -1):
		poly.append(right[i])
	return poly


func _draw() -> void:
	if bg_tex:
		draw_texture_rect(bg_tex, Rect2(0, 0, W, H), false)
	else:
		draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.06, 0.10))
	for x in range(GX + 1):
		draw_line(Vector2(x * CELL, 0), Vector2(x * CELL, GY * CELL), Color(1, 1, 1, 0.045))
	for y in range(GY + 1):
		draw_line(Vector2(0, y * CELL), Vector2(W, y * CELL), Color(1, 1, 1, 0.045))
	var _road_pts: Array = path.duplicate()
	_road_pts.append(CORE_POS)
	draw_colored_polygon(_road_band(_road_pts, 59.0), Color(0.04, 0.05, 0.07, 0.98))
	for _pt in _road_pts:
		draw_circle(_pt, 59.0, Color(0.04, 0.05, 0.07, 0.98))
	draw_colored_polygon(_road_band(_road_pts, 42.0), Color(0.30, 0.26, 0.18))
	for _pt in _road_pts:
		draw_circle(_pt, 42.0, Color(0.30, 0.26, 0.18))
	for i in range(_road_pts.size() - 1):
		draw_line(_road_pts[i], _road_pts[i + 1], Color(0.95, 0.80, 0.38, 0.75), 3.0)
		draw_line(_road_pts[i], _road_pts[i + 1], Color(0.30, 0.80, 0.80, 0.35), 1.2)

	for _i in 8:
		var _dp := Vector2(50.0 + float((_i * 163) % int(W - 100)), 80.0 + float((_i * 227) % int(H - 300)))
		var _dt = prop_tex.get("tree" if _i % 2 == 0 else "rock")
		if _dt != null:
			draw_texture_rect(_dt, Rect2(_dp.x - 34.0, _dp.y - 58.0, 68.0, 68.0), false, Color(1, 1, 1, 0.9))
	if worker_tex != null:
		draw_texture_rect(worker_tex, Rect2(worker_pos.x - 30.0, worker_pos.y - 76.0, 60.0, 76.0), false)
	else:
		draw_circle(worker_pos, 16.0, Color(0.35, 0.85, 0.8))
	for tw in towers:
		var tt: Dictionary = td_towers[int(tw["type"])]
		var c := Vector2(float(tw["x"]), float(tw["y"]))
		var lvl: int = int(tw.get("lvl", 1))
		if not tow_tex.is_empty():
			var tx: Texture2D = tow_tex[int(tw["type"]) % tow_tex.size()]
			var tsz: float = 80.0 + 9.0 * float(lvl - 1)
			draw_texture_rect(tx, Rect2(c.x - tsz * 0.5, c.y - tsz * 0.5, tsz, tsz), false)
		else:
			draw_circle(c, 32.0 + 4.0 * float(lvl - 1), tt["col"])
			draw_circle(c, 17.0, Color(1, 1, 1, 0.85))
		for k in lvl:
			draw_circle(c + Vector2(-14.0 + 14.0 * float(k), 34.0), 4.0, Color(1.0, 0.9, 0.4))
	for b in beams:
		draw_line(b["a"], b["b"], Color(1, 1, 1, 0.8), 4.0)
		draw_line(b["a"], b["b"], b["col"], 2.0)
	for m in mobs:
		var mp := _mob_pos(m)
		var mr: float = float(m.get("r", 20.0))
		var mc := Color(0.9, 0.25, 0.35) if bool(m.get("boss", false)) else Color(0.9, 0.3, 0.4)
		if not mob_texs.is_empty() or boss_tex != null or mob_td_tex:
			var msz: float = minf(mr * 3.2, W * 0.16)
			var mtex: Texture2D = mob_td_tex
			if bool(m.get("boss", false)) and boss_tex != null:
				mtex = boss_tex
			elif not mob_texs.is_empty():
				mtex = mob_texs[int(m.get("v", 0)) % mob_texs.size()]
			if mtex:
				draw_texture_rect(mtex, Rect2(mp.x - msz * 0.5, mp.y - msz * 0.5, msz, msz), false)
		else:
			draw_circle(mp, mr, mc)
			if bool(m.get("boss", false)):
				draw_circle(mp, mr * 0.55, Color(1.0, 0.8, 0.25))
		if bool(m.get("elite", false)):
			draw_arc(mp, mr + 6.0, 0.0, TAU, 24, Color(1.0, 0.82, 0.3, 0.95), 3.0)
		var w: float = mr * 2.0 * (float(m["hp"]) / float(m["max"]))
		draw_rect(Rect2(mp.x - mr, mp.y - mr - 12.0, w, 6.0), Color(1, 0.4, 0.4))
	var core: Vector2 = CORE_POS
	if gate_tex:
		draw_texture_rect(gate_tex, Rect2(core.x - 130.0, core.y - 150.0, 260.0, 300.0), false)
	draw_rect(Rect2(core.x - 156.0, core.y - 100.0, 22, 200), Color(0.85, 0.70, 0.30))
	draw_rect(Rect2(core.x + 134.0, core.y - 100.0, 22, 200), Color(0.85, 0.70, 0.30))
	if core_tex:
		draw_texture_rect(core_tex, Rect2(core.x - 64.0, core.y - 64.0, 128.0, 128.0), false)
	else:
		draw_circle(core, 56.0, Color(0.2, 0.85, 0.5))
		draw_circle(core, 36.0, Color(0.75, 1.0, 0.85))
	draw_string(ThemeDB.fallback_font, Vector2(minf(core.x - 220.0, W - 440.0), core.y - 104.0), tr("ЯДРО %d/%d") % [core_hp, CORE_HP], HORIZONTAL_ALIGNMENT_CENTER, 440.0, 30, Color(1, 1, 1))
	HUDKit.deck(self, Rect2(0.0, float(H) - 150.0, float(W), 150.0))
	var _n: int = td_towers.size()
	var _bw: float = (W - 48.0 - 12.0 * float(_n - 1)) / float(_n)
	for i in _n:
		var tt: Dictionary = td_towers[i]
		var sel: bool = i == sel_type
		var r := Rect2(24.0 + float(i) * (_bw + 12.0), float(H) - 138.0, _bw, 114.0)
		var accent: Color = tt["col"]
		draw_rect(Rect2(r.position + Vector2(0, 5), r.size), Color(0, 0, 0, 0.35))
		draw_rect(r, Color(0.10, 0.12, 0.18, 0.92))
		draw_rect(Rect2(r.position, Vector2(9.0, r.size.y)), accent)
		draw_rect(r, accent if sel else Color(accent.r, accent.g, accent.b, 0.45), false, 4.0 if sel else 3.0)
		draw_string(ThemeDB.fallback_font, Vector2(r.position.x + 24.0, r.position.y + 42.0),
			tr(str(tt["name"])), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1))
		draw_circle(Vector2(r.position.x + 32.0, r.position.y + 78.0), 9.0, Color(0.95, 0.78, 0.25))
		draw_string(ThemeDB.fallback_font, Vector2(r.position.x + 50.0, r.position.y + 86.0),
			"%d" % int(tt["cost"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1.0, 0.88, 0.55))
		draw_string(ThemeDB.fallback_font, Vector2(r.position.x + 200.0, r.position.y + 86.0),
			tr("ВЫБРАН") if sel else "", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.95, 0.7, 0.9))
	draw_string(ThemeDB.fallback_font, Vector2(0, float(H) - 156.0), tr("Выбери башню и коснись поля · коснись башни — апгрейд"), HORIZONTAL_ALIGNMENT_CENTER, W, 24, Color(0.85, 0.88, 0.95))
	draw_rect(Rect2(0, 0, W, 66), Color(0, 0, 0, 0.5))
	draw_string(ThemeDB.fallback_font, Vector2(28, 44), tr("ОБОРОНА  ВОЛНА %d  МОНЕТЫ %d") % [wave, coins], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1))

	if over:
		draw_rect(Rect2(0, H * 0.5 - 135.0, W, 270), Color(0, 0, 0, 0.75))
		draw_string(ThemeDB.fallback_font, Vector2(0, H * 0.5 - 30.0), tr("ЯДРО ПАЛО"), HORIZONTAL_ALIGNMENT_CENTER, W, 66, Color(1, 0.35, 0.35))
		draw_string(ThemeDB.fallback_font, Vector2(0, H * 0.5 + 45.0), tr("Клик - рестарт"), HORIZONTAL_ALIGNMENT_CENTER, W, 33, Color(1, 1, 1))

func _build_pause() -> void:
	_pl = CanvasLayer.new()
	_pl.layer = 10
	_pl.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pl)
	_pm = Control.new()
	_pm.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pm.process_mode = Node.PROCESS_MODE_ALWAYS
	_pm.visible = false
	_pl.add_child(_pm)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pm.add_child(dim)
	var vb := VBoxContainer.new()
	vb.position = Vector2(W * 0.5 - 225.0, H * 0.36)
	vb.size = Vector2(450.0, 300.0)
	_pm.add_child(vb)
	var b1 := Button.new()
	b1.text = tr("ПРОДОЛЖИТЬ")
	b1.custom_minimum_size = Vector2(450, 90)
	b1.pressed.connect(_toggle_pause)
	vb.add_child(b1)
	var b2 := Button.new()
	b2.text = tr("В МЕНЮ")
	b2.custom_minimum_size = Vector2(450, 90)
	b2.pressed.connect(_to_menu)
	vb.add_child(b2)
	var pb := Button.new()
	pb.text = "II"
	pb.position = Vector2(W - 126.0, 30.0)
	pb.size = Vector2(84, 66)
	pb.process_mode = Node.PROCESS_MODE_ALWAYS
	pb.pressed.connect(_toggle_pause)
	add_child(pb)

func _toggle_pause() -> void:
	paused = not paused
	get_tree().paused = paused
	_pm.visible = paused

func _to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(GameState.exit_target())
