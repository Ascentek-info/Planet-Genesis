class_name Game
extends Control
## P2 最小可玩星球。UI 只讀世界狀態、只用 World.intervene() 送出干預。

const SPEEDS := [0, 1, 5, 30, 200]       # 天／秒：暫停、慢、正常、快、極快
const DEFAULT_SPEED := 2                  # 正常
## 新建星球與主選單共用的順序（隨機放第一個）。
const SCENARIO_ORDER := ["random", "earth_ocean", "hot_mineral", "frozen", "ice_ocean", "sulfur_cloud", "red_dwarf", "titan"]
const CAMERA_MAX := TAU / 45.0           # 畫面上公轉最快 45 秒一圈，快轉時也不暈
const SKY_DAYS_MAX := 5.0                # 遠方行星每秒最多走幾天
const SPEED_NAMES := ["暫停", "慢", "正常", "快", "極快"]
const ENV_COLOR := {"temperature": Color(1.0, 0.55, 0.38), "solvent": Color(0.40, 0.72, 1.0), "oxidation": Color(0.45, 0.90, 0.80),
	"resource": Color(0.62, 0.88, 0.45), "radiation": Color(0.78, 0.58, 1.0)}
const STEP := 0.01  # 按住 Shift 為 5 倍
const AUTOSAVE_EVERY := 60.0             # 真實秒數

signal menu_requested                    # 要求回主選單（先存檔）
signal music_toggled(on: bool)
signal quit_requested(save_first: bool)  # 要求離開遊戲；save_first=false 代表不存檔直接離開

var autostart := true                    # 主程式會自己決定要新建還是讀檔
var autosave_enabled := false            # 只有主程式開；測試不該動到玩家的存檔
var music_ext: Music = null              # 主程式共用同一個音樂節點，標題與遊戲之間不斷音
var _autosave_t := 0.0
var _toast := Label.new()

var world: World
var speed := 1
var selected := -1
var _acc := 0.0
var _refresh_t := 0.0
var _history: Array = []                 # [tick, {id: 族群}]
var _events_seen := 0
var _chime_wait := 0.0
var _music: Music
var _planet := PlanetView.new()
var _births := BirthPanel.new()
var _season := Label.new()
var _recent := RichTextLabel.new()
var _fit := Meter.new()
var _confirm := ConfirmationDialog.new()
var _quit_confirm := ConfirmationDialog.new()
var _pending_scenario := ""
var _flash := Control.new()
var _flash_t := 9.0
var _plant_life := 0.0
var _flash_at := Vector2.ZERO
var _impact_t := 99.0
var _impact_major := false
var _banner := Label.new()
var _tabs := TabContainer.new()
var _date := Label.new()
var _summary := Label.new()
var _threat_label := Label.new()    # 這顆星球的長期威脅
var _rows := {}
var _env_bars := {}
var _log := RichTextLabel.new()
var _list := ItemList.new()
var _creature := CreatureView.new()
var _micro := MicroView.new()
var _micro_on := false
var _view_buttons: Array[Button] = []
var _info := Label.new()
var _spark := Control.new()
var _tree := TreeView.new()
var _codex := Codex.new()
var _tree_note := Label.new()
var _speed_buttons: Array[Button] = []
var _speed_icons: Array[SpeedIcon] = []

# 觀賞模式（可當螢幕保護程式）：只留星球，整個視窗拉滿
var ambient := false
var ambient_window := true                  # 測試時關掉，免得測試跑到全螢幕
var _hide_in_ambient: Array[Control] = []
var _root: VBoxContainer
var _amb_button: Button
var _amb_idle := 0.0
var _amb_prev_mode := DisplayServer.WINDOW_MODE_WINDOWED

func _ready() -> void:
	theme = UIStyle.theme()
	if music_ext != null:
		_music = music_ext
	else:
		_music = Music.new()
		add_child(_music)
	var bg := ColorRect.new()
	bg.color = UIStyle.BG
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	_root = root
	add_child(root)
	root.add_theme_constant_override("separation", 12)
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 10)
	var top := _build_top()
	_hide_in_ambient.append(top)
	root.add_child(top)
	_tabs.size_flags_vertical = SIZE_EXPAND_FILL
	_tabs.add_child(_build_planet())
	_tabs.add_child(_build_life())
	_tabs.add_child(_build_tree())
	_tabs.tab_changed.connect(func(_i): refresh())
	root.add_child(_tabs)
	if autostart:
		new_planet("earth_ocean", 1)
		if music_ext == null:
			_music.set_enabled.call_deferred(false)

func _button(text: String, action: Callable, parent: Node) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(44, 44)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _label(parent: Node, text: String, width := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = width
	parent.add_child(l)
	return l

func _build_top() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PANEL, 14, UIStyle.EDGE, 8))
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	panel.add_child(bar)
	bar.add_child(LogoMark.new())
	var seg := HBoxContainer.new()                 # 速度檔連成一排
	seg.add_theme_constant_override("separation", 0)
	bar.add_child(seg)
	for i in SPEEDS.size():
		var btn := _button(SPEED_NAMES[i], func(): set_speed(i), seg)
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			btn.add_theme_stylebox_override(state, UIStyle.segment(i == 0, i == SPEEDS.size() - 1, "pressed" if state.ends_with("pressed") else state))
		btn.custom_minimum_size.x = 92
		btn.toggle_mode = true
		btn.text = "　　" + SPEED_NAMES[i]          # 左邊留位置給圖示
		var icon := SpeedIcon.new(i)
		icon.position = Vector2(12, 9)
		btn.add_child(icon)
		_speed_icons.append(icon)
		_speed_buttons.append(btn)
	_date.size_flags_horizontal = SIZE_EXPAND_FILL
	_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_date.add_theme_font_size_override("font_size", 19)
	_date.add_theme_font_override("font", UIStyle.mono())
	bar.add_child(_date)
	var sound := _button("♪ 音樂", func(): pass, bar)
	sound.custom_minimum_size.x = 84
	sound.toggle_mode = true
	sound.set_pressed_no_signal(music_ext != null and music_ext.enabled)
	sound.toggled.connect(func(on):
		_music.set_enabled(on)
		music_toggled.emit(on))
	var gap := Control.new()
	gap.custom_minimum_size.x = 36
	bar.add_child(gap)
	var menu := MenuButton.new()
	menu.text = "⋯ 選單"
	menu.flat = false
	menu.custom_minimum_size = Vector2(108, 44)
	menu.modulate = Color(1, 1, 1, 0.7)
	bar.add_child(menu)
	var scenarios: Array = SCENARIO_ORDER.filter(func(k): return World.load_rules().scenarios.has(k))
	var popup := menu.get_popup()
	popup.add_item("存檔", 100)
	popup.add_item("回主選單", 101)
	popup.add_separator("開新星球")
	for i in scenarios.size():
		popup.add_item(World.load_rules().scenarios[scenarios[i]].label, i)
	popup.add_separator()
	popup.add_item("存檔後退出", 102)
	popup.add_item("退出（不存檔）", 103)
	popup.id_pressed.connect(func(id):
		if id == 100:
			save(true)
		elif id == 101:
			menu_requested.emit()
		elif id == 102:
			quit_requested.emit(true)
		elif id == 103:
			_quit_confirm.popup_centered()
		else:
			ask_new_planet(scenarios[id]))
	_confirm.title = "開新星球"
	_confirm.ok_button_text = "開新星球"
	_confirm.cancel_button_text = "取消"
	_confirm.confirmed.connect(func(): new_planet(_pending_scenario, randi() % 100000))
	add_child(_confirm)
	_quit_confirm.title = "退出"
	_quit_confirm.dialog_text = "不存檔直接退出？\n上一次存檔之後的進度會遺失。"
	_quit_confirm.ok_button_text = "不存檔退出"
	_quit_confirm.cancel_button_text = "取消"
	_quit_confirm.confirmed.connect(func(): quit_requested.emit(false))
	add_child(_quit_confirm)
	return panel

func ask_new_planet(scenario: String) -> void:
	_pending_scenario = scenario
	_confirm.dialog_text = "要開「%s」的新星球嗎？\n目前這顆星球會被取代；\n存檔會在下一次自動存檔時被新星球覆蓋。" % World.load_rules().scenarios[scenario].label
	_confirm.popup_centered()

func _column_box(width: float) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = width
	col.add_theme_constant_override("separation", 10)
	return col

## 右下角一組很淡的 ＋／－，滑鼠移上去才變清楚；滾輪一樣可以縮放。
func _zoom_control() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 14)
	box.grow_horizontal = GROW_DIRECTION_BEGIN
	box.grow_vertical = GROW_DIRECTION_BEGIN
	box.modulate.a = 0.35
	box.mouse_entered.connect(func(): box.modulate.a = 1.0)
	box.mouse_exited.connect(func(): box.modulate.a = 0.35)
	for pair in [["＋", 1.15], ["－", 1.0 / 1.15]]:
		var b := Button.new()
		b.text = pair[0]
		b.custom_minimum_size = Vector2(30, 30)
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = "拉近／拉遠（也可用滾輪）"
		for state in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, UIStyle.box(Color(0.05, 0.08, 0.13, 0.55 if state == "normal" else 0.8), 15, UIStyle.EDGE, 4))
		var factor: float = pair[1]
		b.pressed.connect(func(): _planet.zoom_by(factor))
		b.mouse_entered.connect(func(): box.modulate.a = 1.0)
		b.mouse_exited.connect(func(): box.modulate.a = 0.35)
		box.add_child(b)
	return box

## 右上角一顆很淡的按鈕：進入／離開觀賞模式（F11 或 Esc 也可以）。
func _ambient_button() -> Control:
	_amb_button = Button.new()
	_amb_button.text = "⛶"
	_amb_button.custom_minimum_size = Vector2(34, 30)
	_amb_button.focus_mode = Control.FOCUS_NONE
	_amb_button.tooltip_text = "觀賞模式：只留星球並全螢幕（F11；Esc 離開）"
	_amb_button.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 14)
	_amb_button.grow_horizontal = GROW_DIRECTION_BEGIN
	_amb_button.modulate.a = 0.35
	_amb_button.mouse_entered.connect(func(): _amb_button.modulate.a = 1.0)
	_amb_button.mouse_exited.connect(func(): _amb_button.modulate.a = 0.35)
	for state in ["normal", "hover", "pressed"]:
		_amb_button.add_theme_stylebox_override(state, UIStyle.box(Color(0.05, 0.08, 0.13, 0.55 if state == "normal" else 0.8), 15, UIStyle.EDGE, 4))
	_amb_button.pressed.connect(func(): set_ambient(not ambient))
	return _amb_button

func set_ambient(on: bool) -> void:
	if on == ambient:
		return
	ambient = on
	_tabs.current_tab = 0
	_tabs.tabs_visible = not on
	for c in _hide_in_ambient:
		c.visible = not on
	var margin := 0 if on else 10
	_root.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, margin)
	_amb_button.text = "✕" if on else "⛶"
	_amb_idle = 0.0
	if not on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if ambient_window and DisplayServer.get_name() != "headless":
		if on:
			_amb_prev_mode = DisplayServer.window_get_mode()
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(_amb_prev_mode)
	if on:
		_say("觀賞模式　Esc 或 F11 離開")

func _input(event: InputEvent) -> void:
	if ambient and (event is InputEventMouseMotion or event is InputEventMouseButton):
		_amb_idle = 0.0
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_F11:
		set_ambient(not ambient)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE and ambient:
		set_ambient(false)
		get_viewport().set_input_as_handled()

func _note(parent: Node, text: String) -> void:
	var l := _label(parent, text)
	l.add_theme_color_override("font_color", UIStyle.DIM)
	l.add_theme_font_size_override("font_size", 12)

func _build_planet() -> Control:
	var h := HBoxContainer.new()
	h.name = "星球"
	h.add_theme_constant_override("separation", 10)
	var rules := World.load_rules()

	var left := _column_box(286)
	var elements := UIStyle.card(left, "元素")
	var energy := UIStyle.card(left, "能量")
	for key in rules.base_variables:
		var row := ElementRow.new(key, Texts.VARS[key], STEP)
		row.nudge.connect(func(d): intervene(key, d))
		_rows[key] = row
		(energy if key in rules.energy_variables else elements).add_child(row)
	_note(energy, "每次 ±0.01，按住 Shift 為 ±0.05\n按下後，下一天開始生效")
	var left_scroll := ScrollContainer.new()
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_scroll.custom_minimum_size.x = 300
	left_scroll.add_child(left)
	h.add_child(left_scroll)
	_hide_in_ambient.append(left_scroll)

	var center := _column_box(0)
	center.size_flags_horizontal = SIZE_EXPAND_FILL
	_planet.size_flags_vertical = SIZE_EXPAND_FILL
	center.add_child(_planet)
	_flash.mouse_filter = MOUSE_FILTER_IGNORE
	_flash.set_anchors_preset(PRESET_FULL_RECT)
	_flash.draw.connect(_draw_flash)
	_planet.add_child(_flash)
	# 季節只留一行淡淡的字，不加框。
	_season.position = Vector2(16, 12)
	_season.mouse_filter = MOUSE_FILTER_IGNORE
	_season.add_theme_font_size_override("font_size", 12)
	_season.add_theme_color_override("font_color", Color(UIStyle.TEXT, 0.5))
	_planet.add_child(_season)
	_planet.add_child(_zoom_control())
	_planet.add_child(_ambient_button())
	_toast.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 14)
	_toast.grow_horizontal = GROW_DIRECTION_BOTH
	_toast.grow_vertical = GROW_DIRECTION_BEGIN
	_toast.mouse_filter = MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	_toast.add_theme_stylebox_override("normal", UIStyle.box(Color(0, 0, 0, 0.55), 10, UIStyle.EDGE, 8))
	_planet.add_child(_toast)
	_banner.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_banner.offset_top = 14
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 13)
	_banner.add_theme_color_override("font_color", Color(1.0, 0.86, 0.7, 0.8))
	_banner.mouse_filter = MOUSE_FILTER_IGNORE
	_banner.visible = false
	_planet.add_child(_banner)
	_births.born.connect(_on_born)
	_births.picked.connect(func(id):
		select(id, true)
		_tabs.current_tab = 1)
	var guide := PanelContainer.new()
	guide.add_child(_births)
	center.add_child(guide)
	_hide_in_ambient.append(guide)
	h.add_child(center)

	var right := _column_box(322)
	var env := UIStyle.card(right, "環境")
	var o: Dictionary = rules.origin
	var zones := {"temperature": Vector2(o.min_temperature, o.max_temperature), "solvent": Vector2(o.min_water, 1),
		"resource": Vector2(o.min_resource, 1), "radiation": Vector2(0, o.max_radiation)}
	for key in Texts.ENV:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_label(row, Texts.ENV[key], 80)
		var meter := Meter.new()
		meter.color = ENV_COLOR[key]
		meter.zone = zones.get(key, Vector2(-1, -1))
		row.add_child(meter)
		var num := _label(row, "", 36)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UIStyle.as_value(num)
		_env_bars[key] = [meter, num]
		env.add_child(row)
	_note(env, "淡綠色區段＝生命起源適宜範圍")
	env.add_child(HSeparator.new())
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	env.add_child(_summary)
	_threat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_threat_label.add_theme_font_size_override("font_size", 12)
	_threat_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.40))
	env.add_child(_threat_label)

	var events := UIStyle.card(right, "事件")
	events.get_parent().size_flags_vertical = SIZE_EXPAND_FILL
	_recent.fit_content = true
	_recent.scroll_active = false
	_recent.add_theme_constant_override("line_separation", 4)
	events.add_child(_recent)
	_log.visible = false
	_log.size_flags_vertical = SIZE_EXPAND_FILL
	_log.scroll_following = true
	events.add_child(_log)
	var spacer := Control.new()
	spacer.size_flags_vertical = SIZE_EXPAND_FILL
	events.add_child(spacer)
	var more := _button("全部事件紀錄", func(): pass, events)
	more.toggle_mode = true
	more.toggled.connect(func(on):
		_log.visible = on
		spacer.visible = not on
		_recent.visible = not on)
	h.add_child(right)
	_hide_in_ambient.append(right)
	return h

func _build_life() -> Control:
	var h := HBoxContainer.new()
	h.name = "生命觀察"
	h.add_theme_constant_override("separation", 10)
	var left := _column_box(286)
	var living := UIStyle.card(left, "現存物種（依族群排序）")
	living.get_parent().size_flags_vertical = SIZE_EXPAND_FILL
	_list.size_flags_vertical = SIZE_EXPAND_FILL
	_list.item_selected.connect(func(i): select(_list.get_item_metadata(i), true))
	living.add_child(_list)
	h.add_child(left)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 6)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 0)
	for i in 2:
		var mb := Button.new()
		mb.text = ["個體", "顯微視野（族群）"][i]
		mb.toggle_mode = true
		mb.focus_mode = Control.FOCUS_NONE
		mb.custom_minimum_size = Vector2(0, 30)
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			mb.add_theme_stylebox_override(state, UIStyle.segment(i == 0, i == 1, "pressed" if state.ends_with("pressed") else state))
		mb.pressed.connect(func(): _set_micro(i == 1))
		modes.add_child(mb)
		_view_buttons.append(mb)
	mid.add_child(modes)
	var stack := Control.new()
	stack.size_flags_vertical = SIZE_EXPAND_FILL
	stack.clip_contents = true
	for v in [_creature, _micro]:
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stack.add_child(v)
	_creature.clicked.connect(func(): _chime(selected))
	_micro.species_clicked.connect(func(id): select(id, true))
	mid.add_child(stack)
	h.add_child(mid)
	_set_micro(false)
	var right := _column_box(322)
	var data := UIStyle.card(right, "觀察紀錄")
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	data.add_child(_info)
	_note(data, "目前環境的適應度")
	_fit.color = Color(0.55, 0.95, 0.75)
	data.add_child(_fit)
	var trend := UIStyle.card(right, "族群變化")
	_spark.custom_minimum_size = Vector2(290, 130)
	_spark.draw.connect(_draw_spark)
	trend.add_child(_spark)
	h.add_child(right)
	return h

func _build_tree() -> Control:
	var h := HBoxContainer.new()
	h.name = "演化樹・圖鑑"
	h.add_theme_constant_override("separation", 10)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	_tree_note.add_theme_color_override("font_color", UIStyle.DIM)
	_tree_note.add_theme_font_size_override("font_size", 13)
	left.add_child(_tree_note)
	var frame := PanelContainer.new()
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", UIStyle.box(Color(UIStyle.PANEL, 0.85), 14, UIStyle.EDGE, 4))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tree.size_flags_horizontal = SIZE_EXPAND_FILL
	_tree.size_flags_vertical = SIZE_EXPAND_FILL
	_tree.picked.connect(func(id): select(id, true))
	scroll.add_child(_tree)
	frame.add_child(scroll)
	left.add_child(frame)
	h.add_child(left)
	var right := PanelContainer.new()
	right.add_child(_codex)
	_codex.picked.connect(func(id): select(id, true))
	h.add_child(right)
	return h

# ── 動作 ──
func new_planet(scenario: String, seed_value: int) -> void:
	world = World.new(seed_value, scenario)
	_reset_ui(seed_value)
	set_speed(DEFAULT_SPEED)
	refresh()

## 換一顆星球（新建或讀檔）時，把所有畫面狀態清乾淨。
func _reset_ui(seed_value: int) -> void:
	_acc = 0.0
	_planet.stop_impact()
	_history.clear()
	_events_seen = 0
	selected = -1
	_log.clear()
	_births.clear()
	Texts.names = Taxonomy.new()
	_flash_t = 9.0
	_impact_t = 99.0
	_banner.visible = false
	_tree.clear()
	_planet.set_seed(seed_value)

# ── 存檔 ──
func to_save() -> Dictionary:
	return {"world": world.to_save(), "history": _history, "speed": speed, "speed_rate": SPEEDS[speed], "saved_at": int(Time.get_unix_time_from_system())}

func save(announce := false) -> bool:
	if world == null:
		return false
	var ok := SaveStore.write(to_save())
	if announce or not ok:
		_say("已存檔" if ok else "存檔失敗，請確認磁碟空間")
	return ok

## 讀回存檔；事件紀錄補齊，但不重放音效、撞擊與誕生閃光。
func load_save(d: Dictionary) -> bool:
	if not d.has("world") or not World.valid_save(d.world):
		return false
	world = World.from_save(d.world)
	_reset_ui(int(world.state.seed))
	_history = d.get("history", []).duplicate()
	Texts.names.update(world.state.species)      # 事件文字要用到物種名稱
	for e in world.state.events:
		_add_event(_log, e)
	_events_seen = world.state.events.size()
	var newest := 0
	for s in world.state.species:
		newest = maxi(newest, s.id)
	_births.mark_seen(newest)
	var year: float = world.rules.orbit.year_days
	_view_angle = TAU * fposmod(world.state.tick, year) / year
	_sky_days = world.state.tick
	# 速度檔位改過：優先用「每秒幾天」還原；沒有這欄的舊存檔，依舊的四檔（5／30／200）換算。
	var rate: int = int(d.speed_rate) if d.has("speed_rate") else [0, 5, 30, 200][clampi(int(d.get("speed", 1)), 0, 3)]
	var idx := SPEEDS.find(rate)
	set_speed(clampi(idx if idx >= 0 else DEFAULT_SPEED, 1, SPEEDS.size() - 1))
	refresh()
	return true

func _say(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.6)

func set_speed(i: int) -> void:
	speed = i
	for k in _speed_buttons.size():
		_speed_buttons[k].set_pressed_no_signal(k == i)
		_speed_icons[k].active = k == i

func intervene(key: String, delta: float) -> void:
	world.intervene(key, delta)
	if speed == 0:          # 暫停時只排隊，畫面註明
		_log.add_text("（已排定：%s%s，時間前進後生效）\n" % [Texts.VARS[key], "增加" if delta > 0 else "減少"])

## 固定 tick 推進；紀錄族群歷史供圖表使用。
func advance(ticks: int) -> void:
	for i in ticks:
		world.step()
		if world.state.tick % 30 == 0:
			var pop := {}
			for s in world.alive():
				pop[s.id] = s.population
			_history.append([world.state.tick, pop])
			if _history.size() > 240:
				_history.pop_front()

func _set_micro(on: bool) -> void:
	_micro_on = on
	for i in _view_buttons.size():
		_view_buttons[i].button_pressed = (i == 1) == on
	_creature.visible = not on and selected > 0 and world != null and _find(selected).size() > 0
	_micro.visible = on
	if on and world != null:
		_micro.sync(world.alive())

func select(id: int, sound := false) -> void:
	selected = id
	_tree.selected = id
	var s := _find(id)
	if s.is_empty():
		return
	_creature.set_creature(s.genome, 0)
	_micro.selected = id
	if sound:
		_chime(id)
	refresh()

func _chime(id: int) -> void:
	var s := _find(id)
	if not s.is_empty():
		_music.play_motif(Genome.motif(s.genome))

func _find(id: int) -> Dictionary:
	return world.state.species[id - 1] if id > 0 and id <= world.state.species.size() else {}

func _process(delta: float) -> void:
	if world == null:
		return
	if ambient:                                  # 滑鼠停 3 秒就藏起來
		_amb_idle += delta
		if _amb_idle > 3.0 and ambient_window and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	if autosave_enabled:
		_autosave_t += delta
		if _autosave_t >= AUTOSAVE_EVERY:
			_autosave_t = 0.0
			save()
	_chime_wait -= delta
	if SPEEDS[speed] > 0:
		_acc += SPEEDS[speed] * minf(delta, 0.1)
		var n := int(_acc)
		_acc -= n
		advance(n)
	_update_orbit(delta)
	if _flash_t < 1.6:
		_flash_t += delta
		_flash.queue_redraw()
	if _impact_t < 6.0:
		_impact_t += delta
		_banner.visible = _impact_t >= 0.9 and _impact_t < 6.0
		_banner.modulate.a = smoothstep(0.9, 1.6, _impact_t) * (1.0 - smoothstep(4.6, 6.0, _impact_t))   # 淡入淡出，不跳出來
		_flash.queue_redraw()
	_refresh_t += delta
	if _refresh_t >= 0.25:
		_refresh_t = 0.0
		refresh()

# ── 呈現 ──
var _view_angle := 0.0
var _view_t := -1.0
var _sky_days := 0.0

## 每幀更新軌道與光照；含未滿一天的小數，移動才平滑。
func _update_orbit(delta := 0.0) -> void:
	var t: float = world.state.tick + _acc
	var angle: float = TAU * fposmod(t, world.rules.orbit.year_days) / world.rules.orbit.year_days
	# 畫面公轉有速度上限（只影響鏡頭，模擬照常）；暫停中時間跳動就直接對齊。
	if SPEEDS[speed] == 0:
		if t != _view_t:
			_view_angle = angle
			_sky_days = t
	else:
		var rate: float = TAU * SPEEDS[speed] / world.rules.orbit.year_days
		var gap := fposmod(angle - _view_angle, TAU)
		if rate <= CAMERA_MAX and gap > TAU - 0.05:
			gap = 0.0
		_view_angle += CAMERA_MAX * delta if rate > CAMERA_MAX else minf(gap, CAMERA_MAX * delta)
		_sky_days += minf(SPEEDS[speed], SKY_DAYS_MAX) * delta
	_view_t = t
	_planet.set_orbit(_view_angle, _sky_days)
	var s := EnvironmentModel.season(t, world.rules)
	var name := "歲月流轉" if TAU * SPEEDS[speed] / world.rules.orbit.year_days > CAMERA_MAX or absf(angle_difference(_view_angle, angle)) > 0.3 else "暖季" if s > 0.7 else "寒季" if s < -0.7 else "轉暖" if cos(angle) > 0.0 else "轉涼"
	_season.text = name
	_planet.show_world(world.state.environment, _plant_life, world.state.dust)

func refresh() -> void:
	var st: Dictionary = world.state
	var alive := world.alive()
	Texts.names.update(st.species)
	_date.text = Texts.date(st.tick)
	var photo := 0.0
	var total := 0.0
	for s in alive:
		total += s.population
		if s.genome.metabolism_type == "photo":
			photo += s.population
	_plant_life = clampf(photo / 24000.0, 0, 1)
	_update_orbit()
	for key in _rows:
		_rows[key].show_value(st.base[key])
	for key in _env_bars:
		_env_bars[key][0].value = st.environment[key]
		_env_bars[key][1].text = "%.2f" % st.environment[key]
	if alive.is_empty():
		_summary.text = "目前沒有生命。" if st.species.is_empty() else "生命已全部滅絕（系譜仍保留）。"
	else:
		_summary.text = "現存 %d 種，總族群 %.0f。" % [alive.size(), total]
	if st.life_ticks > 0:
		_summary.text += "\n生命已延續 %d 年，最多同時 %d 種。" % [st.life_ticks / int(world.rules.orbit.year_days), st.peak_alive]
	var threat: Dictionary = Threats.spec(st, world.rules)
	_threat_label.text = ("⚠ 星球威脅：" + threat.note) if threat.has("note") else ""
	_threat_label.visible = threat.has("note")
	while _events_seen < st.events.size():
		var e: Dictionary = st.events[_events_seen]
		_add_event(_log, e)
		if e.type in ["origin", "speciation"] and _chime_wait <= 0.0:
			_chime(e.species_id)
			_chime_wait = 2.5
		if e.type == "impact":
			_impact_major = e.reason_codes[0] == "major"
			_impact_t = 0.0
			_planet.start_impact(_impact_major)
			var lost: int = st.events.filter(func(x): return x.type == "extinction" and x.tick == e.tick and x.reason_codes[0] == "impact").size()
			_banner.text = ("巨大隕石撞擊" if _impact_major else "隕石撞擊") + ("・%d 種滅絕" % lost if lost > 0 else "") + "・帶來%s" % Texts.VARS[e.reason_codes[1]]
		_events_seen += 1
	_recent.clear()
	for e in st.events.slice(maxi(0, st.events.size() - 5)):
		_add_event(_recent, e)
	_births.sync(st, world.rules)
	if selected < 0 and not alive.is_empty():
		select(alive[0].id)
		return
	match _tabs.current_tab:
		1: _refresh_life(alive)
		2:
			_tree.refresh(st.species, st.tick)
			_tree_note.text = "共出現 %d 種　現存 %d　滅絕 %d　（點選物種查看圖鑑）" % [st.species.size(), alive.size(), st.species.size() - alive.size()]
	_refresh_info()

func _refresh_life(alive: Array) -> void:
	_micro.sync(alive)
	alive.sort_custom(func(a, b): return a.population > b.population or (a.population == b.population and a.id < b.id))
	_list.clear()
	for s in alive:
		var i := _list.add_item("%s　%.0f" % [Texts.species(s), s.population])
		_list.set_item_metadata(i, s.id)
		_list.set_item_custom_fg_color(i, Color.from_hsv(s.genome.hue, 0.4, 1.0))
		if s.id == selected:
			_list.select(i)
	_spark.queue_redraw()

func _refresh_info() -> void:
	var s := _find(selected)
	if s.is_empty():
		_info.text = "尚無生命可觀察。"
		_creature.visible = false
		_micro.selected = -1
		_fit.value = 0.0
		_codex.show_species({}, [], {}, {}, [])
		return
	_creature.visible = not _micro_on
	var g: Dictionary = s.genome
	var env: Dictionary = world.state.environment
	var f := EvolutionEngine.fitness(g, env, world.rules)
	var state: String = "現存　族群 %.0f" % s.population if s.status == "alive" else "已於%s滅絕" % Texts.date(s.extinction_tick)
	var limit := EvolutionEngine.worst_factor(g, env, world.rules)
	var text := "%s\n%s\n%s\n起源：%s%s\n最高族群：%.0f\n\n適應度 %.2f%s\n偏好溫度 %.2f（目前 %.2f）\n溫度耐受 %.2f\n氧化耐受 %.2f（目前 %.2f）\n外殼：%s　節數：%d　附肢：%d" % [
		Texts.species(s), Texts.names.latin(s.id), state, Texts.date(s.origin_tick), "" if s.parent_id < 0 else "\n親代：" + Texts.names.chinese(s.parent_id), s.peak,
		f, "" if limit == "outcompeted" else "（主要限制：%s）" % Texts.REASONS[limit],
		g.thermal_optimum, env.temperature, g.thermal_tolerance, g.oxidation_tolerance, env.oxidation,
		"有" if g.shell else "無", g.segment_count, g.appendage_count]
	_info.text = text
	_codex.show_species(s, world.state.species, env, world.rules, _history)
	_fit.value = f

## 事件前面加一個依類型上色的圓點。
func _add_event(target: RichTextLabel, e: Dictionary) -> void:
	target.push_color(UIStyle.EVENT[e.type])
	target.add_text("● ")
	target.pop()
	target.add_text(Texts.event(e) + "\n")

## 誕生時在星球表面閃一圈光；位置由物種編號決定，純視覺。
func _on_born(id: int) -> void:
	_flash_at = Vector2.from_angle(id * 2.399) * (0.25 + 0.5 * fposmod(id * 0.618, 1.0))
	_flash_t = 0.0

func _draw_flash() -> void:
	if _flash_t >= 1.6:
		return
	var radius := _planet.body_radius()
	var at := _planet.body_center() + _flash_at * radius
	var k := _flash_t / 1.6
	for i in 3:
		var r := 4.0 + radius * 0.22 * maxf(0.0, k - i * 0.15)
		_flash.draw_arc(at, r, 0, TAU, 48, Color(0.6, 1.0, 0.9, (1.0 - k) * (0.9 - i * 0.25)), 2.0, true)
	_flash.draw_circle(at, 4.0, Color(0.85, 1.0, 0.95, 1.0 - k))

func _draw_spark() -> void:
	_spark.draw_rect(Rect2(Vector2.ZERO, _spark.size), Color(1, 1, 1, 0.04))
	var pts := PackedVector2Array()
	var top := 1.0
	for h in _history:
		top = maxf(top, h[1].get(selected, 0.0))
	for i in _history.size():
		var v: float = _history[i][1].get(selected, 0.0)
		pts.append(Vector2(_spark.size.x * i / maxf(1, _history.size() - 1), _spark.size.y - 4 - v / top * (_spark.size.y - 22)))
	if pts.size() > 1:
		_spark.draw_polyline(pts, Color(0.5, 0.95, 0.85), 2.0, true)
	_spark.draw_string(UIStyle.mono(), Vector2(4, 14), "最高 %.0f" % top, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UIStyle.SOFT, 0.7))
