class_name Codex
extends ScrollContainer
## 圖鑑標本卡：圖版、標籤、生態耐受條、親代與子代、族群曲線。只讀資料。

signal picked(id: int)

var _plate := CreatureView.new()
var _no := Label.new()
var _status := PanelContainer.new()
var _status_text := Label.new()
var _name := Label.new()
var _latin := Label.new()
var _chips := HFlowContainer.new()
var _bars := VBoxContainer.new()
var _text := Label.new()
var _state_line := Label.new()  # 「現況」一行，現存綠／滅絕紅
var _kin := VBoxContainer.new()
var _trend := Control.new()
var _series := PackedFloat32Array()
var _fit := Meter.new()
var _temp := Meter.new()
var _oxy := Meter.new()
var _fit_v := Label.new()
var _temp_v := Label.new()
var _oxy_v := Label.new()
var _empty := Label.new()
var _body := VBoxContainer.new()

func _init() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	custom_minimum_size.x = 372
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	add_child(_body)
	_empty.text = "在左邊的系譜點選一個物種，\n查看牠的圖鑑。"
	_empty.add_theme_color_override("font_color", UIStyle.DIM)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(_empty)

	var head := HBoxContainer.new()
	_no.add_theme_color_override("font_color", UIStyle.DIM)
	_no.add_theme_font_size_override("font_size", 12)
	_no.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(_no)
	_status.add_child(_status_text)
	_status_text.add_theme_font_size_override("font_size", 12)
	head.add_child(_status)
	_body.add_child(head)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UIStyle.box(Color(0.937, 0.902, 0.816), 14, Color(UIStyle.ACCENT, 0.35), 0))
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_plate.custom_minimum_size = Vector2(340, 250)
	frame.add_child(_plate)
	_body.add_child(frame)

	_name.add_theme_font_size_override("font_size", 22)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(_name)
	_latin.add_theme_color_override("font_color", UIStyle.ACCENT)
	_latin.add_theme_font_size_override("font_size", 14)
	_body.add_child(_latin)
	_chips.add_theme_constant_override("h_separation", 6)
	_chips.add_theme_constant_override("v_separation", 6)
	_body.add_child(_chips)

	_section("生態與耐受")
	_bar_row("適應度", _fit, _fit_v, Color(0.55, 0.95, 0.75))
	_bar_row("最適溫度", _temp, _temp_v, UIStyle.ENV_TEMP)
	_bar_row("可忍受氧化", _oxy, _oxy_v, Color(0.45, 0.90, 0.80))
	var hint := Label.new()
	hint.text = "淡綠色帶＝可存活的範圍，白色細線＝星球目前的值"
	hint.add_theme_color_override("font_color", UIStyle.DIM)
	hint.add_theme_font_size_override("font_size", 11)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(hint)

	_section("記述")
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_color_override("font_color", Color(UIStyle.TEXT, 0.9))
	_body.add_child(_text)
	_state_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(_state_line)

	_section("親緣")
	_kin.add_theme_constant_override("separation", 6)
	_body.add_child(_kin)

	_section("族群變化")
	_trend.custom_minimum_size = Vector2(340, 84)
	_trend.draw.connect(_draw_trend)
	_body.add_child(_trend)
	_set_visible(false)

func _section(title: String) -> void:
	var l := Label.new()
	l.text = title
	l.add_theme_color_override("font_color", UIStyle.ACCENT)
	l.add_theme_font_size_override("font_size", 13)
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	_body.add_child(gap)
	_body.add_child(l)
	_body.add_child(HSeparator.new())

func _bar_row(label: String, meter: Meter, value: Label, color: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 86
	l.add_theme_font_size_override("font_size", 13)
	row.add_child(l)
	meter.color = color
	meter.custom_minimum_size = Vector2(120, 10)
	row.add_child(meter)
	value.custom_minimum_size.x = 44
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_font_size_override("font_size", 13)
	row.add_child(value)
	_body.add_child(row)

func _set_visible(on: bool) -> void:
	for c in _body.get_children():
		c.visible = on
	_empty.visible = not on

## species：全部物種；history：[tick, {id: 族群}]。
func show_species(s: Dictionary, species: Array, env: Dictionary, rules: Dictionary, history: Array) -> void:
	if s.is_empty():
		_set_visible(false)
		return
	_set_visible(true)
	_empty.visible = false
	var g: Dictionary = s.genome
	var alive: bool = s.status == "alive"
	_plate.show_scale = true
	_plate.set_creature(g, 1)
	_no.text = "圖版 № %03d" % s.id
	var tone := UIStyle.ACCENT if alive else Color(0.95, 0.52, 0.5)
	_status.add_theme_stylebox_override("panel", UIStyle.box(Color(tone, 0.18), 10, Color(tone, 0.7), 4))
	_status_text.text = "現存" if alive else "已滅絕"
	_status_text.add_theme_color_override("font_color", tone)
	_name.text = Texts.names.chinese(s.id)
	_latin.text = Texts.names.latin(s.id)
	for c in _chips.get_children():
		c.queue_free()
	for t in _traits(g):
		_chips.add_child(UIStyle.chip(t[0], t[1]))

	var fit := EvolutionEngine.fitness(g, env, rules)
	_fit.value = fit
	_fit_v.text = "%.2f" % fit
	_temp.value = g.thermal_optimum
	_temp.zone = Vector2(clampf(g.thermal_optimum - g.thermal_tolerance, 0.0, 1.0), clampf(g.thermal_optimum + g.thermal_tolerance, 0.0, 1.0))
	_temp.mark = env.temperature
	_temp_v.text = "%.2f" % g.thermal_optimum
	_oxy.value = g.oxidation_tolerance
	_oxy.zone = Vector2(0.0, g.oxidation_tolerance)
	_oxy.mark = env.oxidation
	_oxy_v.text = "%.2f" % g.oxidation_tolerance

	var parent: Dictionary = species[s.parent_id - 1] if s.parent_id > 0 else {}
	var lines := PackedStringArray()
	for line in Texts.describe(s, parent).split("\n"):
		if line.begins_with("現況"):
			_state_line.text = line
			_state_line.add_theme_color_override("font_color", Texts.status_color(s))
		elif not line.begins_with("生態"):
			lines.append(line)
	_text.text = "\n".join(lines)

	for c in _kin.get_children():
		c.queue_free()
	if parent.is_empty():
		_kin.add_child(_dim("始祖：自無生命的環境中出現"))
	else:
		_kin.add_child(_link("親代", parent))
	var kids := species.filter(func(x): return x.parent_id == s.id)
	if kids.is_empty():
		_kin.add_child(_dim("尚無後代"))
	else:
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 6)
		row.add_theme_constant_override("v_separation", 6)
		var cap := _dim("後代 %d 種" % kids.size())
		_kin.add_child(cap)
		_kin.add_child(row)
		for k in kids.slice(0, 8):
			row.add_child(_kin_button(k))
		if kids.size() > 8:
			row.add_child(_dim("…還有 %d 種" % (kids.size() - 8)))

	_series = PackedFloat32Array()
	for h in history:
		_series.append(h[1].get(s.id, 0.0))
	_trend.queue_redraw()

func _traits(g: Dictionary) -> Array:
	var out: Array = []
	out.append([Metabolism.label(g.metabolism_type), Metabolism.color(g.metabolism_type)])
	out.append([Texts.SHAPE[Genome.family(g)], Color(0.55, 0.78, 1.0)])
	var um: Vector2 = Phenotype.build(g).size_um
	out.append(["≈ %d μm" % roundi(maxf(um.x, um.y)), Color(0.80, 0.85, 0.60)])
	if g.shell:
		out.append(["外殼", Color(0.80, 0.70, 0.55)])
	if g.luminescence > 0.6:
		out.append(["發光", Color(0.55, 0.95, 0.9)])
	if g.dormancy > 0.5:
		out.append(["孢子", Color(0.70, 0.78, 0.55)])
	if g.symbiosis > 0.5:
		out.append(["共生", Color(0.95, 0.80, 0.55)])
	if g.solvent != "water":
		out.append([{"ammonia": "氨溶劑", "methane": "甲烷溶劑"}[g.solvent], Color(0.60, 0.80, 0.98)])
	if g.transparency > 0.55:
		out.append(["半透明", Color(0.75, 0.85, 0.95)])
	if g.appendage_count > 12:
		out.append(["纖毛", Color(0.9, 0.7, 0.8)])
	elif g.appendage_count > 0:
		out.append(["鞭毛", Color(0.9, 0.7, 0.8)])
	return out

func _dim(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", UIStyle.DIM)
	l.add_theme_font_size_override("font_size", 13)
	return l

func _kin_button(s: Dictionary) -> Button:
	var b := Button.new()
	b.text = Texts.names.chinese(s.id) + ("" if s.status == "alive" else " ✕")
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color.from_hsv(s.genome.hue, 0.35, 1.0, 1.0 if s.status == "alive" else 0.55))
	b.pressed.connect(func(): picked.emit(s.id))
	return b

func _link(prefix: String, s: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_dim(prefix))
	row.add_child(_kin_button(s))
	return row

func _draw_trend() -> void:
	var r := Rect2(Vector2.ZERO, _trend.size)
	_trend.draw_style_box(UIStyle.box(Color(1, 1, 1, 0.04), 8, Color.TRANSPARENT, 0), r)
	var top := 1.0
	for v in _series:
		top = maxf(top, v)
	var pts := PackedVector2Array()
	for i in _series.size():
		pts.append(Vector2(r.size.x * i / maxf(1, _series.size() - 1), r.size.y - 6 - _series[i] / top * (r.size.y - 26)))
	if pts.size() > 1:
		var fill := PackedVector2Array(pts)
		fill.append(Vector2(r.size.x, r.size.y))
		fill.append(Vector2(0, r.size.y))
		_trend.draw_colored_polygon(fill, Color(0.5, 0.95, 0.85, 0.12))
		_trend.draw_polyline(pts, Color(0.5, 0.95, 0.85), 2.0, true)
	else:
		_trend.draw_string(_trend.get_theme_default_font(), Vector2(10, r.size.y / 2 + 4), "還沒有足夠的紀錄", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UIStyle.DIM)
	_trend.draw_string(_trend.get_theme_default_font(), Vector2(8, 15), "最高 %.0f" % top, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.55))
