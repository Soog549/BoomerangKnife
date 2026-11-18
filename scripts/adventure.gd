extends Node2D

## Adventure 2.5D: камера-слежение, NPC с диалогами, квест, мобы.

const WORLD := Vector2(2400, 2400)

var player := Vector2(1200, 1200)
var p_speed := 260.0
var target := Vector2(1200, 1200)
var has_target := false

var npcs: Array = [
	{"name": "Кузнец", "pos": Vector2(1080, 1120), "line": "Нож вернётся, если помнишь, кто хозяин.", "quest": true},
	{"name": "Страж", "pos": Vector2(1360, 1180), "line": "Дальше — Разлом. Не ходи туда без памяти.", "quest": false},
	{"name": "Торговка", "pos": Vector2(1180, 1320), "line": "Память покупаю. Дороже, чем империя.", "quest": false},
]
var mobs: Array = []
var quest_state := 0   # 0 нет, 1 взято, 2 выполнено
var quest_killed := 0
var bubble := ""
var bubble_t := 0.0
var cam: Camera2D
var _hud_font: Font = null
var _comp_t := 0.0
var remote: Dictionary = {}
var net_mobs: Dictionary = {}
var _net_t := 0.0
var comp_pos := Vector2(1240, 1240)
var road_nodes: Dictionary = {}
var road_edges: Array = []
var road_wp: Dictionary = {}
var path_pts: Array = []
var path_i := 0
var road_pois: Array = []
var map_tex: Texture2D = null
var sub_tex: Texture2D = null
var loc_bg_tex: Texture2D = null
var npc_lines: Dictionary = {}
var talk_i := 0
var secret_spots: Array = [
	{"id": "echo", "pos": Vector2(720, 840)},
	{"id": "rift", "pos": Vector2(1720, 1120)},
	{"id": "ice", "pos": Vector2(1240, 1760)},
]
const SUBMAPS := {1: "sub-city", 3: "sub-forge", 5: "sub-rift", 7: "sub-arena"}
const LOC_NODE := {0: "forest", 1: "city", 2: "ice", 3: "forge", 4: "forest", 5: "rift", 6: "desert", 7: "rift"}


func _ready() -> void:
	_hud_font = UIKit.main_font()
	if _hud_font == null:
		_hud_font = ThemeDB.fallback_font
	cam = Camera2D.new()
	cam.position = player
	add_child(cam)
	cam.make_current()
	cam.zoom = Vector2(0.6, 0.6)
	var _mm = load("res://scripts/minimap_draw.gd").new()
	_mm.host = self
	_mm.world = WORLD
	var _ml := CanvasLayer.new()
	_ml.layer = 5
	add_child(_ml)
	_ml.add_child(_mm)
	_load_roads()
	_load_maps()
	_load_npc()
	for p in road_pois:
		if str(p["type"]) == "danger":
			_spawn_mob(p["pos"])
	for i in 3:
		_spawn_mob(Vector2(1500 + i * 140, 900 + i * 90))
	var _ks: Array = road_nodes.keys()
	for i in 8:
		if not _ks.is_empty():
			var _np: Vector2 = road_nodes[_ks[randi() % _ks.size()]]
			_spawn_mob(_np + Vector2(randf_range(-140, 140), randf_range(-140, 140)))
	_build_hud()
	queue_redraw()


func _spawn_mob(p: Vector2) -> void:
	mobs.append({"pos": p, "hp": 3, "alive": true, "t": randf() * 6.0})


func _load_roads() -> void:
	var f := FileAccess.open("res://assets/data/roads.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	var nodes: Dictionary = d.get("nodes", {})
	for k in nodes.keys():
		var n: Dictionary = nodes[k]
		road_nodes[str(k)] = Vector2(float(n["x"]) * WORLD.x, float(n["y"]) * WORLD.y)
	for e in d.get("edges", []):
		road_edges.append([str(e["a"]), str(e["b"]), str(e.get("kind", "artery"))])
	var w: Dictionary = d.get("waypoints", {})
	for k in w.keys():
		var arr: Array = []
		for p in w[k]:
			arr.append(Vector2(float(p[0]) * WORLD.x, float(p[1]) * WORLD.y))
		road_wp[str(k)] = arr
	for p in d.get("pois", []):
		road_pois.append({"pos": Vector2(float(p["x"]) * WORLD.x, float(p["y"]) * WORLD.y),
			"type": str(p.get("type", "")), "label": str(p.get("label", ""))})


func _load_maps() -> void:
	var mp := "res://assets/maps-web/adventure-valley-01.png"
	if ResourceLoader.exists(mp):
		map_tex = load(mp)
	var lb := "res://assets/maps-web/adventure-valley-01.png"
	if lb != "" and ResourceLoader.exists(lb):
		loc_bg_tex = load(lb)
	var sp := GameState.location_sub()
	if sp != "" and ResourceLoader.exists(sp):
		sub_tex = load(sp)


func _load_npc() -> void:
	var f := FileAccess.open("res://assets/data/npc-dialogue.json", FileAccess.READ)
	if f == null:
		return
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) == TYPE_DICTIONARY:
		var s = d.get("situations", {})
		if typeof(s) == TYPE_DICTIONARY:
			npc_lines = s


func _npc_line(n: Dictionary) -> String:
	var sit := "greeting"
	if bool(n.get("quest", false)) and quest_state == 0:
		sit = "quest"
	elif str(n.get("name", "")) == "Торговка":
		sit = "trade"
	elif str(n.get("name", "")) == "Страж":
		sit = "battle"
	var arr = npc_lines.get(sit, [])
	if typeof(arr) != TYPE_ARRAY or arr.is_empty():
		return str(n.get("line", ""))
	talk_i += 1
	return str(arr[talk_i % arr.size()])


func _nearest_node(p: Vector2) -> String:
	var best := ""
	var bd := 1e18
	for k in road_nodes.keys():
		var dd: float = (road_nodes[k] as Vector2).distance_squared_to(p)
		if dd < bd:
			bd = dd
			best = str(k)
	return best


func _road_path(a: String, b: String) -> Array:
	if a == "" or b == "" or a == b:
		return []
	var adj: Dictionary = {}
	for e in road_edges:
		var x: String = e[0]
		var y: String = e[1]
		if not adj.has(x):
			adj[x] = []
		if not adj.has(y):
			adj[y] = []
		adj[x].append(y)
		adj[y].append(x)
	var q: Array = [a]
	var prev: Dictionary = {a: ""}
	var found := false
	while q.size() > 0:
		var u: String = q.pop_front()
		if u == b:
			found = true
			break
		for v in adj.get(u, []):
			if not prev.has(v):
				prev[v] = u
				q.append(v)
	if not found:
		return []
	var seq: Array = []
	var u2 := b
	while u2 != "":
		seq.push_front(u2)
		u2 = prev.get(u2, "")
	var pts: Array = []
	for i in range(seq.size() - 1):
		var a1: String = seq[i]
		var b1: String = seq[i + 1]
		var wps: Array = road_wp.get(a1 + "-" + b1, [])
		if wps.is_empty():
			wps = road_wp.get(b1 + "-" + a1, [])
		var seg: Array = [road_nodes[a1]]
		seg.append_array(wps)
		seg.append(road_nodes[b1])
		if i > 0:
			seg.remove_at(0)
		pts.append_array(seg)
	return pts


func _process(dt: float) -> void:
	_update_hud()
	if path_pts.size() > 0:
		var tp: Vector2 = path_pts[path_i]
		var dd := tp - player
		if dd.length() > 6.0:
			player += dd.normalized() * p_speed * dt
		else:
			path_i += 1
			if path_i >= path_pts.size():
				path_pts.clear()
				path_i = 0
	elif has_target:
		var d := target - player
		if d.length() > 6.0:
			player += d.normalized() * p_speed * dt
		else:
			has_target = false
	cam.position = cam.position.lerp(player, 1.0 - pow(0.001, dt))
	bubble_t = maxf(0.0, bubble_t - dt)
	_comp_t += dt
	_net_t += dt
	if multiplayer.multiplayer_peer != null and _net_t >= 0.4:
		_net_t = 0.0
		if multiplayer.is_server():
			var arr: Array = []
			for i in range(mobs.size()):
				var m: Dictionary = mobs[i]
				arr.append({"i": i, "x": float(m["pos"].x), "y": float(m["pos"].y), "a": bool(m["alive"])})
			rpc("sync_mobs", arr)
	if multiplayer.multiplayer_peer != null:
		rpc("sync_pos", player.x, player.y)
	if GameState.companion_id > 0:
		var follow := player + Vector2(-56, 34)
		comp_pos = comp_pos.lerp(follow, 1.0 - pow(0.002, dt))
		if _comp_t >= 1.2:
			_comp_t = 0.0
			var nearest: Dictionary = {}
			var nd := 1e9
			for m in mobs:
				if m["alive"] and comp_pos.distance_to(m["pos"]) < 220.0:
					var dd: float = comp_pos.distance_to(m["pos"])
					if dd < nd:
						nd = dd
						nearest = m
			if not nearest.is_empty():
				nearest["alive"] = false
				if quest_state == 1:
					quest_killed += 1
					if quest_killed >= 3:
						quest_state = 2
						GameState.show_victory(self, "Убито: %d" % quest_killed)
						_say("Кузнец", "Вернись к кузнецу — он ждёт.")
	for m in mobs:
		if m["alive"]:
			m["t"] += dt
			var slow_field: float = 1.0
			if GameState.companion_id == 3 and comp_pos.distance_to(m["pos"]) < 220.0:
				slow_field = 0.45
			m["pos"] += Vector2(cos(m["t"]), sin(m["t"] * 1.3)) * 22.0 * slow_field * dt
			if player.distance_to(m["pos"]) < 70.0:
				m["alive"] = false
				if quest_state == 1:
					quest_killed += 1
					if quest_killed >= 3:
						quest_state = 2
						GameState.show_victory(self, "Убито: %d" % quest_killed)
						_say("Кузнец", "Вернись к кузнецу — он ждёт.")
	queue_redraw()


func _say(who: String, text: String) -> void:
	bubble = "%s: %s" % [who, text]
	bubble_t = 4.0


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.pressed:
		var wp := get_global_mouse_position()
		for h in secret_spots:
			if GameState.secret_found(str(h["id"])):
				continue
			if wp.distance_to(h["pos"]) < 70.0:
				var r: Dictionary = GameState.grant_secret(str(h["id"]))
				if not r.is_empty():
					_say("Память", "Искра: %s · +%d монет" % [str(r.get("title", "")), int(r.get("coins", 0))])
				return
		for n in npcs:
			if wp.distance_to(n["pos"]) < 60.0:
				_say(str(n["name"]), _npc_line(n))
				if bool(n["quest"]) and quest_state == 0:
					quest_state = 1
					_say(str(n["name"]), "Принеси три шкуры из Разлома — и я дам тебе силу.")
				elif quest_state == 2 and bool(n["quest"]):
					_say(str(n["name"]), "Ты справился. Сила — твоя.")
					GameState.evo_add(50)
					GameState.save_settings()
					quest_state = 3
					if GameState.companion_id < 2:
						GameState.companion_id = 2
						GameState.save_settings()
						_say("АВРОРА", "Теперь я пойду с тобой. Не спорь.")
				return
		var from := _nearest_node(player)
		var to := _nearest_node(wp)
		var rpts := _road_path(from, to)
		if rpts.size() >= 2:
			path_pts = rpts
			path_pts.append(wp)
			path_i = 0
			has_target = false
		else:
			target = wp
			has_target = true
	elif e is InputEventScreenDrag:
		target = get_global_mouse_position()
		has_target = true


func _draw() -> void:
	draw_rect(Rect2(-400, -400, WORLD.x + 800, WORLD.y + 800), Color(0.06, 0.08, 0.12))
	if loc_bg_tex != null:
		draw_texture_rect(loc_bg_tex, Rect2(0, 0, WORLD.x, WORLD.y), false, Color(0.62, 0.66, 0.72))
		draw_rect(Rect2(0, 0, WORLD.x, WORLD.y), Color(0.03, 0.05, 0.07, 0.30))
	else:
		# плитка земли
		for x in range(0, int(WORLD.x), 160):
			for y in range(0, int(WORLD.y), 160):
				var parity: int = int(x / 160) + int(y / 160)
				var c := Color(0.10, 0.13, 0.18) if parity % 2 == 0 else Color(0.09, 0.12, 0.16)
				draw_rect(Rect2(x, y, 158, 158), c)
	# дороги и тропы
	for e in road_edges:
		var key: String = str(e[0]) + "-" + str(e[1])
		var kind: String = str(e[2]) if e.size() > 2 else "artery"
		var wps: Array = road_wp.get(key, [])
		if wps.is_empty():
			wps = road_wp.get(str(e[1]) + "-" + str(e[0]), [])
		var seg: Array = [road_nodes[str(e[0])]]
		seg.append_array(wps)
		seg.append(road_nodes[str(e[1])])
		var pa := PackedVector2Array(seg)
		if kind == "trail":
			draw_polyline(pa, Color(0.20, 0.17, 0.12), 12.0)
			draw_polyline(pa, Color(0.34, 0.28, 0.18), 7.0)
		elif kind == "ring":
			draw_polyline(pa, Color(0.24, 0.20, 0.15), 26.0)
			draw_polyline(pa, Color(0.44, 0.34, 0.20), 17.0)
		else:
			draw_polyline(pa, Color(0.24, 0.16, 0.12), 34.0)
			draw_polyline(pa, Color(0.56, 0.26, 0.16), 23.0)
			draw_polyline(pa, Color(0.72, 0.42, 0.22), 10.0)
	for k in road_nodes.keys():
		draw_circle(road_nodes[k], 16.0, Color(0.98, 0.80, 0.35, 0.9))
	var poi_col := {
		"danger": Color(0.80, 0.25, 0.22), "fish": Color(0.27, 0.55, 0.75),
		"hunt": Color(0.38, 0.63, 0.33), "trade": Color(0.83, 0.66, 0.26),
		"arena": Color(0.78, 0.36, 0.56), "lore": Color(0.16, 0.83, 0.78)
	}
	for p in road_pois:
		var c: Color = poi_col.get(str(p["type"]), Color(0.7, 0.7, 0.7))
		var pp: Vector2 = p["pos"]
		draw_circle(pp, 14.0, Color(0, 0, 0, 0.25))
		draw_circle(pp, 10.0, c)
		draw_string(_hud_font, pp + Vector2(14, 5), str(p["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.95, 0.85))
	for h in secret_spots:
		if GameState.secret_found(str(h["id"])):
			continue
		var hp2: Vector2 = h["pos"]
		draw_circle(hp2, 22.0, Color(0.17, 0.83, 0.78, 0.18))
		var dp := PackedVector2Array([hp2 + Vector2(0, -11), hp2 + Vector2(9, 0), hp2 + Vector2(0, 11), hp2 + Vector2(-9, 0)])
		draw_colored_polygon(dp, Color(0.17, 0.83, 0.78, 0.92))
	if path_pts.size() > 1:
		var hp: Array = [player]
		for i in range(path_i, path_pts.size()):
			hp.append(path_pts[i])
		draw_polyline(PackedVector2Array(hp), Color(0.16, 0.83, 0.78, 0.85), 8.0)
	# NPC
	for n in npcs:
		var p: Vector2 = n["pos"]
		var ncol: Color = Color(0.95, 0.8, 0.4) if n["quest"] else Color(0.55, 0.7, 0.95)
		draw_circle(p + Vector2(0, 20), 20.0, Color(0, 0, 0, 0.22))
		draw_circle(p + Vector2(0, 8), 18.0, ncol)
		draw_circle(p + Vector2(0, -12), 11.0, Color(0.96, 0.85, 0.72))
		draw_string(_hud_font, p + Vector2(-40, -34), str(n["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1))
		if bool(n["quest"]) and quest_state == 0:
			draw_circle(p + Vector2(0, -60), 8.0, Color(1.0, 0.85, 0.3))
	# мобы
	for m in mobs:
		if m["alive"]:
			draw_circle(m["pos"] + Vector2(0, 14), 16.0, Color(0, 0, 0, 0.22))
			draw_circle(m["pos"], 20.0, Color(0.8, 0.22, 0.28))
			draw_circle(m["pos"] + Vector2(-7, -4), 4.0, Color(1, 0.9, 0.4))
			draw_circle(m["pos"] + Vector2(7, -4), 4.0, Color(1, 0.9, 0.4))
	if GameState.companion_id > 0:
		var ccol := Color(0.25, 0.9, 0.8)
		if GameState.companion_id == 2:
			ccol = Color(1.0, 0.75, 0.35)
		elif GameState.companion_id == 3:
			ccol = Color(0.65, 0.45, 1.0)
		draw_circle(comp_pos + Vector2(0, 16), 16.0, Color(0, 0, 0, 0.22))
		draw_circle(comp_pos + Vector2(0, 4), 14.0, ccol)
		draw_circle(comp_pos + Vector2(0, -12), 9.0, Color(0.96, 0.85, 0.72))
	_draw_net_mobs()
	_draw_remote()
	# игрок — человечек
	draw_circle(player + Vector2(0, 20), 20.0, Color(0, 0, 0, 0.25))
	draw_circle(player + Vector2(0, 6), 17.0, GameState.accent())
	draw_circle(player + Vector2(0, -14), 11.0, Color(0.96, 0.85, 0.72))
	draw_circle(player + Vector2(0, -16), 3.5, Color(0.15, 0.15, 0.2))
	# квест-трекер (экранный)
	var vp: Vector2 = get_viewport_rect().size
	var top_left: Vector2 = cam.position - vp * 0.5
	draw_string(_hud_font, top_left + Vector2(20, 40), "КВЕСТ: %s" % _quest_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.86, 0.45))
	draw_string(_hud_font, top_left + Vector2(20, 64), tr("Тап по NPC — говорить · тап по земле — идти"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.6, 0.8, 0.75, 0.9))
	_draw_minimap(top_left, vp)
	if bubble_t > 0.0:
		draw_rect(Rect2(top_left + Vector2(20, vp.y - 160), Vector2(vp.x - 40, 70)), Color(0, 0, 0, 0.75))
		draw_string(_hud_font, top_left + Vector2(34, vp.y - 118), bubble, HORIZONTAL_ALIGNMENT_LEFT, vp.x - 70, 15, Color(1, 1, 1))


func _draw_minimap(tl: Vector2, vp: Vector2) -> void:
	if map_tex == null and sub_tex == null:
		return
	var sz := Vector2(236, 236) if sub_tex == null else Vector2(236, 180)
	var pos := tl + Vector2(vp.x - sz.x - 20, 18)
	draw_rect(Rect2(pos - Vector2(6, 6), sz + Vector2(12, 12)), Color(0.04, 0.06, 0.09, 0.88))
	draw_rect(Rect2(pos - Vector2(6, 6), sz + Vector2(12, 12)), Color(0.17, 0.83, 0.78, 0.85), false, 2.0)
	if sub_tex != null:
		draw_texture_rect(sub_tex, Rect2(pos, sz), false)
		var nm := ""
		if GameState.current_location >= 0 and GameState.current_location < GameState.LOCATIONS.size():
			nm = str(GameState.LOCATIONS[GameState.current_location]["name"])
		draw_string(_hud_font, pos + Vector2(6, sz.y + 17), nm, HORIZONTAL_ALIGNMENT_LEFT, sz.x - 12, 12, Color(1, 0.9, 0.7))
	elif map_tex != null:
		draw_texture_rect(map_tex, Rect2(pos, sz), false)
		var nk: String = GameState.location_node()
		if nk == "":
			nk = str(LOC_NODE.get(GameState.current_location, "market"))
		if road_nodes.has(nk):
			var mp: Vector2 = road_nodes[nk]
			var pp := pos + Vector2(mp.x / WORLD.x, mp.y / WORLD.y) * sz
			draw_circle(pp, 9.0, Color(1, 0.85, 0.3, 0.35))
			draw_circle(pp, 5.0, Color(1, 0.85, 0.3))
		draw_string(_hud_font, pos + Vector2(6, sz.y + 17), "КАРТА ИМПЕРИИ", HORIZONTAL_ALIGNMENT_LEFT, sz.x - 12, 12, Color(1, 0.9, 0.7))


func _quest_text() -> String:
	match quest_state:
		1:
			return "Убей 3 мобов (%d/3)" % quest_killed
		2:
			return "Вернись к кузнецу"
		3:
			return "Выполнено"
	return "Поговори с кузнецом"


@rpc("any_peer", "call_remote", "unreliable_ordered")
func sync_pos(rx: float, ry: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not remote.has(id):
		remote[id] = Vector2(rx, ry)
	else:
		remote[id] = (remote[id] as Vector2).lerp(Vector2(rx, ry), 0.5)


func _draw_remote() -> void:
	for id in remote.keys():
		var p: Vector2 = remote[id]
		draw_circle(p, 26.0, Color(1.0, 0.55, 0.45))
		draw_string(_hud_font, p + Vector2(-24, -38), "Игрок", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.9, 0.9))


@rpc("authority", "call_remote", "unreliable_ordered")
func sync_mobs(arr: Array) -> void:
	net_mobs.clear()
	for e in arr:
		net_mobs[int(e["i"])] = {"pos": Vector2(float(e["x"]), float(e["y"])), "alive": bool(e["a"])}


@rpc("any_peer", "call_remote", "reliable")
func req_hit(idx: int) -> void:
	if not multiplayer.is_server():
		return
	if idx < 0 or idx >= mobs.size():
		return
	var m: Dictionary = mobs[idx]
	if not m["alive"]:
		return
	var near := player.distance_to(m["pos"]) < 130.0
	for pid in remote.keys():
		if (remote[pid] as Vector2).distance_to(m["pos"]) < 130.0:
			near = true
	if near:
		m["alive"] = false
		if quest_state == 1:
			quest_killed += 1
			if quest_killed >= 3:
				quest_state = 2


func _draw_net_mobs() -> void:
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		return
	for k in net_mobs.keys():
		var e: Dictionary = net_mobs[k]
		if not bool(e["alive"]):
			continue
		draw_circle(e["pos"], 22.0, Color(0.9, 0.3, 0.35))


var _hud_lbl: Label = null
var _hud_sub: Label = null


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 180.0
	panel.offset_right = -180.0
	panel.offset_top = -92.0
	panel.offset_bottom = -10.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.08, 0.92)
	sb.border_color = Color(0.83, 0.66, 0.26, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)
	_hud_lbl = Label.new()
	_hud_lbl.add_theme_font_size_override("font_size", 18)
	_hud_lbl.add_theme_color_override("font_color", Color(0.95, 0.9, 0.75))
	_hud_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_hud_lbl)
	_hud_sub = Label.new()
	_hud_sub.add_theme_font_size_override("font_size", 14)
	_hud_sub.add_theme_color_override("font_color", Color(0.55, 0.85, 0.9))
	_hud_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_sub.text = "ТАП — идти · СОБЕРИ МОРЫ · ДОЙДИ ДО ЦЕЛИ"
	vb.add_child(_hud_sub)


func _update_hud() -> void:
	if _hud_lbl == null:
		return
	var total: int = maxi(1, path_pts.size())
	var prog: int = int(clampf(float(path_i) / float(total), 0.0, 1.0) * 100.0)
	var qs := "цель" if quest_state == 0 else ("в пути" if quest_state == 1 else "выполнено")
	_hud_lbl.text = "ПУТЬ %d%% · МОРЫ %d · %s" % [prog, quest_killed, qs]
