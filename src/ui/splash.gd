class_name Splash
extends Control
## 開場品牌畫面：Ascentek.info／Curiosity & Discovery.
## 淡入、停留、淡出；按任何鍵或點一下可跳過。純文字與向量，沒有圖檔。

signal finished

const HOLD := 2.4
var _t := 0.0
var _done := false
var _spark := Control.new()

func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	z_index = 150

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.016, 0.02, 0.035)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	add_child(box)

	var wide := FontVariation.new()
	wide.base_font = get_theme_default_font()
	wide.spacing_glyph = 6
	var word := HBoxContainer.new()
	word.alignment = BoxContainer.ALIGNMENT_CENTER
	word.add_theme_constant_override("separation", 0)
	for part in [["Ascentek", Color(UIStyle.TEXT, 0.95)], [".info", UIStyle.ACCENT]]:
		var l := Label.new()
		l.text = part[0]
		l.add_theme_font_override("font", wide)
		l.add_theme_font_size_override("font_size", 54)
		l.add_theme_color_override("font_color", part[1])
		word.add_child(l)
	box.add_child(word)

	var tag := Label.new()
	tag.text = "Curiosity & Discovery."
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var thin := FontVariation.new()
	thin.base_font = get_theme_default_font()
	thin.spacing_glyph = 3
	tag.add_theme_font_override("font", thin)
	tag.add_theme_font_size_override("font_size", 16)
	tag.add_theme_color_override("font_color", Color(UIStyle.DIM, 0.9))
	box.add_child(tag)

	modulate.a = 0.0

func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	modulate.a = smoothstep(0.0, 0.9, _t) * (1.0 - smoothstep(0.9 + HOLD, 1.7 + HOLD, _t))
	if _t >= 1.7 + HOLD:
		_finish()

func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) and _t > 0.3:
		_finish()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and _t > 0.3:
		_finish()

func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	queue_free()
