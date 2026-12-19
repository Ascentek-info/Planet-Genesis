class_name LogoMark
extends Control
## 頂欄的標誌：「PLANET GENESIS」的 G 裡面住著一顆小行星（條紋會慢慢飄）。
## 純向量繪製，沒有圖檔。

const TEXT := "PLANET GENESIS"
const FONT_SIZE := 19
const G_SCALE := 1.7

var _phase := 0.0
var _fs := FONT_SIZE
var _stacked := false
var _font: Font = null

## stacked = true 時是封面用的兩行版；font 可換成加了字距的字型。
func _init(font_size := FONT_SIZE, stacked := false, font: Font = null) -> void:
	_fs = font_size
	_stacked = stacked
	_font = font
	custom_minimum_size = Vector2(214, 44) if not stacked else Vector2(font_size * 8.2, font_size * 2.5)
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_SHRINK_CENTER

func _process(delta: float) -> void:
	_phase = fposmod(_phase + delta * 0.35, TAU)
	queue_redraw()

func _ring_pt(t: float, rx: float, ry: float, tilt: float) -> Vector2:
	var p := Vector2(cos(t) * rx, sin(t) * ry)
	return p.rotated(tilt)

func _ring_arc(c: Vector2, from: float, to: float, rx: float, ry: float, tilt: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	var n := 28
	for i in n + 1:
		pts.append(c + _ring_pt(lerpf(from, to, float(i) / n), rx, ry, tilt))
	draw_polyline(pts, col, w, true)

func _draw() -> void:
	var font: Font = _font if _font != null else get_theme_default_font()
	var acc := UIStyle.ACCENT
	var big := int(_fs * G_SCALE)
	var gw := font.get_string_size("G", HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var x0 := 6.0
	var gx: float
	var base: float
	if _stacked:
		# 封面：PLANET 一行，下面一行是放大的 G + ENESIS
		var l1 := size.y * 0.5 - _fs * 0.35
		draw_string(font, Vector2(x0, l1), "PLANET", HORIZONTAL_ALIGNMENT_LEFT, -1, _fs, Color(UIStyle.TEXT, 0.95))
		base = size.y - 6.0
		gx = x0
	else:
		base = size.y * 0.5 + 8.0
		var hw := font.get_string_size("PLANET ", HORIZONTAL_ALIGNMENT_LEFT, -1, _fs).x
		draw_string(font, Vector2(x0, base), "PLANET ", HORIZONTAL_ALIGNMENT_LEFT, -1, _fs, acc)
		gx = x0 + hw
	# G 放大，行星住在它的圓心（字形的中空處）
	draw_string(font, Vector2(gx, base), "G", HORIZONTAL_ALIGNMENT_LEFT, -1, big, acc)
	draw_string(font, Vector2(gx + gw + 1.0, base), "ENESIS", HORIZONTAL_ALIGNMENT_LEFT, -1, _fs, acc)
	var cap := big * 0.72
	_planet(Vector2(gx + gw * 0.5, base - cap * 0.5), cap * 0.25, acc)

func _planet(c: Vector2, r: float, acc: Color) -> void:
	draw_circle(c, r, Color(0.10, 0.30, 0.34))
	var bands := [[-0.62, 0.16, Color(0.20, 0.62, 0.60)], [-0.2, 0.2, Color(0.30, 0.74, 0.66)],
			[0.25, 0.14, Color(0.18, 0.52, 0.58)], [0.6, 0.15, Color(0.26, 0.66, 0.62)]]
	var drift := sin(_phase) * 0.03
	for b in bands:
		var y0: float = clampf(b[0] + drift - b[1] * 0.5, -0.98, 0.98)
		var y1: float = clampf(b[0] + drift + b[1] * 0.5, -0.98, 0.98)
		var w0 := sqrt(1.0 - y0 * y0) * r
		var w1 := sqrt(1.0 - y1 * y1) * r
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-w0, y0 * r), c + Vector2(w0, y0 * r),
			c + Vector2(w1, y1 * r), c + Vector2(-w1, y1 * r)]), b[2])
	var shade := PackedVector2Array()
	for i in 21:
		var a := lerpf(-PI * 0.5, PI * 0.5, float(i) / 20.0)
		shade.append(c + Vector2(cos(a), sin(a)) * r)
	for i in 21:
		var a2 := lerpf(PI * 0.5, -PI * 0.5, float(i) / 20.0)
		shade.append(c + Vector2(cos(a2) * r * 0.35, sin(a2) * r))
	draw_colored_polygon(shade, Color(0.02, 0.05, 0.09, 0.62))
	draw_arc(c, r, 0, TAU, 32, Color(acc, 0.7), 1.0, true)
