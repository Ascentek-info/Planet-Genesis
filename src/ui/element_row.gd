class_name ElementRow
extends HBoxContainer
## 一個可干預的基礎變數：元素徽章、名稱、量條、－／＋。

signal nudge(delta: float)

const STYLE := {"carbon": ["C", Color(0.72, 0.74, 0.80)], "silicon": ["Si", Color(0.75, 0.68, 0.55)],
	"hydrogen": ["H", Color(0.55, 0.80, 1.0)], "oxygen": ["O", Color(0.42, 0.90, 0.85)], "nitrogen": ["N", Color(0.66, 0.62, 1.0)],
	"sulfur": ["S", Color(0.98, 0.85, 0.35)], "phosphorus": ["P", Color(1.0, 0.62, 0.45)], "iron": ["Fe", Color(0.90, 0.50, 0.38)],
	"methane": ["CH₄", Color(0.55, 0.85, 0.72)], "ammonia": ["NH₃", Color(0.60, 0.72, 0.98)], "starlight": ["☀", Color(1.0, 0.76, 0.32)],
	"geoheat": ["♨", Color(1.0, 0.50, 0.36)], "radiation_flux": ["☢", Color(0.80, 0.55, 0.95)]}

var value_label := Label.new()
var meter := Meter.new()
var _symbol: String
var _color: Color

func _init(key: String, title: String, step: float) -> void:
	_symbol = STYLE[key][0]
	_color = STYLE[key][1]
	add_theme_constant_override("separation", 6)

	var badge := Control.new()      # 只有彩色符號，不加圓框
	badge.custom_minimum_size = Vector2(30, 28)
	badge.size_flags_vertical = SIZE_SHRINK_CENTER
	badge.draw.connect(func():
		var font := badge.get_theme_default_font()
		var w := font.get_string_size(_symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		badge.draw_string(font, Vector2((badge.size.x - w) * 0.5, 19), _symbol, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, _color))
	add_child(badge)

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 3)
	var head := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = title
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(name_label)
	UIStyle.as_value(value_label)
	head.add_child(value_label)
	mid.add_child(head)
	meter.color = _color
	mid.add_child(meter)
	add_child(mid)

	for pair in [["－", -step], ["＋", step]]:
		var b := Button.new()
		b.text = pair[0]
		b.custom_minimum_size = Vector2(28, 28)
		b.focus_mode = Control.FOCUS_NONE
		for state in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, UIStyle.box(Color(1, 1, 1, 0.0 if state == "normal" else 0.07), 4, Color(UIStyle.SOFT, 0.22 if state == "normal" else 0.55), 2))
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		var delta: float = pair[1]
		b.tooltip_text = "每次 %.2f，按住 Shift 為 %.2f" % [step, step * 5.0]
		b.pressed.connect(func(): nudge.emit(delta * (5.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)))
		add_child(b)

func show_value(v: float) -> void:
	value_label.text = "%.2f" % v
	meter.value = v
