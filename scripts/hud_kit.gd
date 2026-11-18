class_name HUDKit
extends RefCounted

## Единый HUD-каркас: плита → вставка → золотая рамка + уголки.

const GOLD := Color(0.83, 0.66, 0.26)
const TEAL := Color(0.33, 0.84, 0.80)


static func deck(ci: CanvasItem, rect: Rect2, accent: Color = GOLD) -> void:
	# ур.1 — плита
	ci.draw_rect(rect, Color(0.035, 0.045, 0.065, 0.94))
	# ур.2 — вставка
	ci.draw_rect(rect.grow(-4.0), Color(0.02, 0.03, 0.045, 0.96), false, 1.0)
	# ур.3 — рамка
	ci.draw_rect(rect, Color(accent.r, accent.g, accent.b, 0.90), false, 2.0)
	# уголки
	var c := 14.0
	var col := Color(accent.r, accent.g, accent.b, 0.95)
	for p in [rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), rect.end]:
		var sx := 1.0 if p.x < rect.get_center().x else -1.0
		var sy := 1.0 if p.y < rect.get_center().y else -1.0
		ci.draw_line(p, p + Vector2(c * sx, 0), col, 2.0)
		ci.draw_line(p, p + Vector2(0, c * sy), col, 2.0)


static func status(ci: CanvasItem, pos: Vector2, width: float, text: String, col: Color = GOLD) -> void:
	ci.draw_rect(Rect2(pos, Vector2(width, 34)), Color(0.035, 0.045, 0.065, 0.88))
	ci.draw_rect(Rect2(pos, Vector2(width, 2)), Color(col.r, col.g, col.b, 0.9))
