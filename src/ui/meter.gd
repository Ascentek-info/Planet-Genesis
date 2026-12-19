class_name Meter
extends Control
## 0–1 的量條。zone 是「生命起源適宜範圍」，畫成底下的淡色區。

var color := UIStyle.ACCENT
var zone := Vector2(-1, -1)
var mark := -1.0:                # 細白線：目前的值（例如星球現在的溫度）
	set(v):
		mark = v
		queue_redraw()
var value := 0.0:
	set(v):
		if not is_equal_approx(v, value):
			value = v
			queue_redraw()

func _init() -> void:
	custom_minimum_size = Vector2(60, 8)
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_SHRINK_CENTER

func _draw() -> void:
	_pill(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.07))
	if zone.x >= 0.0:
		_pill(Rect2(size.x * zone.x, -2, size.x * (zone.y - zone.x), size.y + 4), Color(0.55, 0.95, 0.75, 0.16))
	if value > 0.005:
		_pill(Rect2(0, 0, maxf(size.y, size.x * value), size.y), color)
		draw_circle(Vector2(maxf(size.y, size.x * value) - size.y * 0.5, size.y * 0.5), size.y * 0.34, Color(1, 1, 1, 0.75))
	_draw_mark()

func _draw_mark() -> void:
	if mark >= 0.0:
		var x := size.x * clampf(mark, 0.0, 1.0)
		draw_line(Vector2(x, -3), Vector2(x, size.y + 3), Color(1, 1, 1, 0.9), 1.5)

func _pill(rect: Rect2, fill: Color) -> void:
	draw_style_box(UIStyle.box(fill, int(rect.size.y / 2.0), Color.TRANSPARENT, 0), rect)
