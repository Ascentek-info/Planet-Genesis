class_name TreeView
extends Control
## 單親系譜：橫軸時間、每個物種一列；博物學圖鑑畫法。

signal picked(id: int)

const ROW := 22.0
const INK := Color(0.19, 0.14, 0.11)

var species: Array = []
var now := 0
var selected := -1
var _rows := {}
var _order: Array = []

func clear() -> void:
	species = []
	_order = []
	_rows = {}
	selected = -1
	custom_minimum_size.y = 0
	queue_redraw()

func refresh(list: Array, tick: int) -> void:
	now = tick
	if list.size() != species.size() or list != species:
		species = list
		var children := {}
		for s in species:
			children.get_or_add(s.parent_id, []).append(s)
		_order = []
		_rows = {}
		var stack: Array = children.get(-1, []).duplicate()
		stack.reverse()
		while not stack.is_empty():
			var s: Dictionary = stack.pop_back()
			_rows[s.id] = _order.size()
			_order.append(s)
			var kids: Array = children.get(s.id, []).duplicate()
			kids.reverse()
			stack.append_array(kids)
		custom_minimum_size.y = 56 + _order.size() * ROW
	queue_redraw()

func _x(tick: int) -> float:
	return 24.0 + (size.x - 300.0) * tick / maxf(now, 365.0)

func _draw() -> void:
	var font := get_theme_default_font()
	if _order.is_empty():
		draw_string(font, Vector2(30, 40), "尚無生命。讓時間前進，或改變星球條件。", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UIStyle.DIM)
		return
	var step := maxi(1, now / 365 / 10)
	for year in range(0, now / 365 + 1, step):
		draw_line(Vector2(_x(year * 365), 24), Vector2(_x(year * 365), size.y), Color(1, 1, 1, 0.05))
		draw_string(font, Vector2(_x(year * 365) + 4, 15), "第 %d 年" % (year + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(UIStyle.DIM, 0.8))
	for s in _order:
		var y: float = 38 + _rows[s.id] * ROW
		var dead: bool = s.status == "extinct"
		var x0 := _x(s.origin_tick)
		var x1 := _x(s.extinction_tick if dead else now)
		var hue: float = s.genome.hue
		var c := Color.from_hsv(hue, 0.5, 0.95, 0.38 if dead else 1.0)
		if _rows.has(s.parent_id):
			# 分化處用圓角折線接回親代，顏色取親代的色相
			var py: float = 38 + _rows[s.parent_id] * ROW
			var pc := Color.from_hsv(species[s.parent_id - 1].genome.hue, 0.5, 0.95, 0.35)
			draw_polyline(PackedVector2Array([Vector2(x0, py), Vector2(x0, y - 6), Vector2(x0 + 6, y)]), pc, 1.5, true)
		if s.id == selected:
			draw_rect(Rect2(0, y - ROW / 2, size.x, ROW), Color(UIStyle.ACCENT, 0.09))
			draw_rect(Rect2(0, y - ROW / 2, 3, ROW), UIStyle.ACCENT)
		if not dead:
			draw_line(Vector2(x0, y), Vector2(x1, y), Color(c, 0.18), 9.0, true)    # 現存的線帶一圈光暈
		draw_line(Vector2(x0, y), Vector2(x1, y), c, 3.0 if not dead else 2.0, true)
		draw_circle(Vector2(x0, y), 3.5, c)
		if dead:
			var k := Color(0.95, 0.52, 0.5, 0.75)
			draw_line(Vector2(x1 - 3.5, y - 3.5), Vector2(x1 + 3.5, y + 3.5), k, 1.5, true)
			draw_line(Vector2(x1 - 3.5, y + 3.5), Vector2(x1 + 3.5, y - 3.5), k, 1.5, true)
		else:
			draw_circle(Vector2(x1, y), 4.0, Color(1, 1, 1, 0.9))
		var label := Texts.species(s)
		var col := Color(UIStyle.TEXT, 0.5) if dead else UIStyle.TEXT
		draw_string(font, Vector2(x1 + 10, y + 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
		if s.id == selected:
			draw_string(font, Vector2(x1 + 14 + font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, y + 4), Texts.names.latin(s.id), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(UIStyle.ACCENT, 0.8))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var row := int((event.position.y - 38 + ROW / 2) / ROW)
		if row >= 0 and row < _order.size():
			selected = _order[row].id
			queue_redraw()
			picked.emit(selected)
