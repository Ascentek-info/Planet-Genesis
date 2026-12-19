class_name UIStyle
extends RefCounted
## 全部介面的配色與樣式集中在這裡。深空底、半透明面板、青色重點色。

const BG := Color(0.031, 0.039, 0.063)
const PANEL := Color(0.060, 0.075, 0.108, 0.86)
const RAISED := Color(0.118, 0.149, 0.208)
const EDGE := Color(0.62, 0.72, 0.82, 0.16)
const ACCENT := Color(0.38, 0.86, 0.82)      # 只用在「生命、狀態」
const SOFT := Color(0.66, 0.76, 0.88)        # 一般互動（懸停、選取、細線）用的中性灰藍
const TEXT := Color(0.86, 0.90, 0.95)
const DIM := Color(0.55, 0.63, 0.74)
const ENV_TEMP := Color(1.0, 0.55, 0.38)
const EVENT := {"origin": Color(0.55, 0.95, 0.75), "speciation": Color(0.55, 0.78, 1.0), "extinction": Color(0.95, 0.52, 0.5),
	"impact": Color(1.0, 0.72, 0.38), "threat": Color(1.0, 0.84, 0.30), "intervention": Color(0.80, 0.70, 1.0)}

static func box(fill: Color, radius := 10, border := Color.TRANSPARENT, margin := 10.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(maxi(2, int(radius * 0.3)))   # 儀器面板般的小圓角，不做膠囊與大圓角
	s.set_content_margin_all(margin)
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(1)
	s.anti_aliasing = true
	return s

static func theme() -> Theme:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft JhengHei UI", "Microsoft JhengHei", "PingFang TC", "Noto Sans CJK TC", "sans-serif"])
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 14
	t.set_color("font_color", "Label", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 14, EDGE, 12))

	for type in ["Button", "MenuButton"]:
		t.set_stylebox("normal", type, box(RAISED, 10, EDGE, 8))
		t.set_stylebox("hover", type, box(RAISED.lightened(0.08), 10, Color(SOFT, 0.5), 8))
		t.set_stylebox("pressed", type, box(Color(SOFT, 0.16), 10, Color(SOFT, 0.8), 8))
		t.set_stylebox("hover_pressed", type, box(Color(SOFT, 0.22), 10, Color(SOFT, 0.9), 8))
		t.set_stylebox("disabled", type, box(Color(RAISED, 0.4), 10, Color.TRANSPARENT, 8))
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, TEXT)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, Color.WHITE)
		t.set_color("font_hover_pressed_color", type, Color.WHITE)
		t.set_color("font_disabled_color", type, Color(DIM, 0.45))
	var track := box(Color(1, 1, 1, 0.12), 4, Color.TRANSPARENT, 0)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := box(Color(ACCENT, 0.8), 4, Color.TRANSPARENT, 0)
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_stylebox("focus", "CheckButton", StyleBoxEmpty.new())
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		t.set_stylebox(state, "CheckButton", StyleBoxEmpty.new())

	t.set_stylebox("panel", "TabContainer", StyleBoxEmpty.new())
	var selected := box(PANEL, 10, EDGE, 8)
	selected.content_margin_left = 18
	selected.content_margin_right = 18
	selected.border_color = SOFT
	selected.set_border_width_all(0)
	selected.border_width_bottom = 2
	var idle := selected.duplicate()
	idle.bg_color = Color.TRANSPARENT
	idle.border_width_bottom = 0
	t.set_stylebox("tab_selected", "TabContainer", selected)
	t.set_stylebox("tab_unselected", "TabContainer", idle)
	t.set_stylebox("tab_hovered", "TabContainer", idle)
	t.set_stylebox("tab_focus", "TabContainer", StyleBoxEmpty.new())
	t.set_stylebox("tabbar_background", "TabContainer", StyleBoxEmpty.new())
	t.set_color("font_selected_color", "TabContainer", Color.WHITE)
	t.set_color("font_unselected_color", "TabContainer", DIM)
	t.set_color("font_hovered_color", "TabContainer", TEXT)
	t.set_constant("side_margin", "TabContainer", 0)

	t.set_stylebox("panel", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("focus", "ItemList", StyleBoxEmpty.new())
	t.set_stylebox("selected", "ItemList", box(Color(SOFT, 0.14), 8, Color(SOFT, 0.5), 4))
	t.set_stylebox("selected_focus", "ItemList", box(Color(SOFT, 0.14), 8, Color(SOFT, 0.5), 4))
	t.set_stylebox("hovered", "ItemList", box(RAISED, 8, Color.TRANSPARENT, 4))
	t.set_constant("v_separation", "ItemList", 8)

	t.set_stylebox("panel", "PopupMenu", box(RAISED, 10, EDGE, 8))
	t.set_stylebox("hover", "PopupMenu", box(Color(SOFT, 0.2), 6, Color.TRANSPARENT, 4))
	t.set_constant("v_separation", "PopupMenu", 12)
	t.set_stylebox("panel", "AcceptDialog", box(PANEL, 0, Color.TRANSPARENT, 16))
	var line := StyleBoxLine.new()
	line.color = EDGE
	t.set_stylebox("separator", "HSeparator", line)
	for bar in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, box(Color(1, 1, 1, 0.03), 4, Color.TRANSPARENT, 3))
		t.set_stylebox("grabber", bar, box(Color(SOFT, 0.28), 4, Color.TRANSPARENT, 3))
		t.set_stylebox("grabber_highlight", bar, box(Color(SOFT, 0.45), 4, Color.TRANSPARENT, 3))
		t.set_stylebox("grabber_pressed", bar, box(SOFT, 4, Color.TRANSPARENT, 3))
	return t

## 帶小標題的面板；回傳放內容的 VBox（面板本體是它的父節點）。
## 小標籤：淡底、同色字與細框。
static func chip(text: String, color: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color(color, 0.14), 9, Color(color, 0.55), 4))
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", color.lightened(0.25))
	p.add_child(l)
	return p

## 一排連在一起的按鈕（速度檔）中的一格：只有頭尾有圓角，被選中的用重點色。
static func segment(first: bool, last: bool, state: String) -> StyleBoxFlat:
	var fill := RAISED
	var edge := EDGE
	if state == "hover":
		fill = RAISED.lightened(0.08)
		edge = Color(SOFT, 0.5)
	elif state == "pressed":
		fill = Color(ACCENT, 0.20)
		edge = Color(ACCENT, 0.85)
	var s := box(fill, 10, edge, 8)
	s.corner_radius_top_left = 4 if first else 0
	s.corner_radius_bottom_left = 4 if first else 0
	s.corner_radius_top_right = 4 if last else 0
	s.corner_radius_bottom_right = 4 if last else 0
	if not last:
		s.border_width_right = 0
	return s

static func card(parent: Node, title := "") -> VBoxContainer:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	panel.add_child(body)
	if title != "":
		var head := Label.new()
		head.text = title
		head.add_theme_color_override("font_color", Color(DIM, 0.95))
		head.add_theme_font_size_override("font_size", 12)
		var fv := FontVariation.new()
		fv.base_font = ThemeDB.fallback_font if Engine.is_editor_hint() else _base_font()
		fv.spacing_glyph = 3                                   # 加寬字距，像儀器面板上的標籤
		head.add_theme_font_override("font", fv)
		body.add_child(head)
		var rule := ColorRect.new()                            # 標題下的細線
		rule.custom_minimum_size.y = 1
		rule.color = Color(SOFT, 0.22)
		body.add_child(rule)
	return body

## 數值專用的等寬字體：數字上下對齊、跳動時不會左右晃，是儀器面板最明顯的特徵。
static var _mono_font: Font

static func mono() -> Font:
	if _mono_font == null:       # 系統字體查找很貴，只建一次
		var font := SystemFont.new()
		font.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Menlo", "DejaVu Sans Mono", "monospace"])
		_mono_font = font
	return _mono_font

## 把一個 Label 改成數值樣式（等寬、略小、偏灰藍）。
static func as_value(l: Label) -> void:
	l.add_theme_font_override("font", mono())
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(SOFT, 0.95))

static func _base_font() -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft JhengHei UI", "Microsoft JhengHei", "PingFang TC", "Noto Sans CJK TC", "sans-serif"])
	return font
