class_name TitleScreen
extends Control
## 主選單：背景是會慢慢公轉的星球（有存檔時就是玩家自己的那顆）。
## 繼續／新建／設置／關於／離開；新建與設置、關於用置中的浮動面板。

signal continue_game
signal new_game(scenario: String)
signal setting_changed(key: String, value: Variant)
signal delete_save
signal quit_game

const SCENARIO_NOTES := {
	"earth_ocean": "溫和的水世界。最容易孕育生命，適合第一次。",
	"random": "元素與能量隨機抽取，每次都是未知的星球。",
	"hot_mineral": "高能量、富含硫與鐵的熱泉星球，化能生命的搖籃。",
	"frozen": "能量極低、整顆冰封。要想辦法讓它暖起來。",
	"ice_ocean": "地表是厚冰，冰下靠內部的熱撐著一片黑暗的海。生命只能在深處。",
	"sulfur_cloud": "又熱又酸、硫與二氧化碳濃厚。生命漂浮在雲層裡。",
	"titan": "極冷的衛星，水是岩石一樣硬，但有液態甲烷與氨的湖。生命要用另一種溶劑活著（虛構）。",
	"red_dwarf": "昏暗但輻射猛烈的風暴世界。想活下去要躲、要擋，或乾脆吃輻射。",
}

var settings: Dictionary = {}
var _bg := PlanetView.new()
var _angle := 0.9
var _days := 0.0
var _continue := Button.new()
var _continue_note := Label.new()
var _overlay := Control.new()
var _panel := PanelContainer.new()
var _panel_body := VBoxContainer.new()
var _confirm := ConfirmationDialog.new()
var _info: Dictionary = {}

func _ready() -> void:
	theme = UIStyle.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var base := ColorRect.new()
	base.color = UIStyle.BG
	base.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(base)
	_bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_bg)
	_bg.zoom = 1.25
	_bg._zoom_to = 1.25
	_bg.meteors = settings.get("meteors", true)

	# 左側壓暗，字才讀得清楚
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(UIStyle.BG, 0.88), Color(UIStyle.BG, 0.4), Color(UIStyle.BG, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.2, 0.36])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0.5)
	tex.fill_to = Vector2(1, 0.5)
	var shade := TextureRect.new()
	shade.texture = tex
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(shade)

	var menu := VBoxContainer.new()
	menu.add_theme_constant_override("separation", 6)
	menu.set_anchors_preset(PRESET_LEFT_WIDE)
	menu.anchor_right = 0.0
	menu.offset_left = 96
	menu.offset_right = 96 + 360
	menu.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(menu)

	var wide := FontVariation.new()
	wide.base_font = get_theme_default_font()
	wide.spacing_glyph = 10
	menu.add_child(LogoMark.new(60, true, wide))
	var sub := Label.new()
	sub.text = "行星創世紀"
	var spaced := FontVariation.new()
	spaced.base_font = get_theme_default_font()
	spaced.spacing_glyph = 6
	sub.add_theme_font_override("font", spaced)
	sub.add_theme_font_size_override("font_size", 17)
	sub.add_theme_color_override("font_color", UIStyle.DIM)
	menu.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size.y = 36
	menu.add_child(gap)

	_menu_button(menu, "繼續", func(): continue_game.emit(), _continue)
	_continue_note.add_theme_font_size_override("font_size", 12)
	_continue_note.add_theme_color_override("font_color", UIStyle.DIM)
	_continue_note.custom_minimum_size.x = 340
	_continue_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var note_box := MarginContainer.new()
	note_box.add_theme_constant_override("margin_left", 20)
	note_box.add_theme_constant_override("margin_bottom", 8)
	note_box.add_child(_continue_note)
	menu.add_child(note_box)
	_menu_button(menu, "新建", _open_new)
	_menu_button(menu, "設置", _open_settings)
	_menu_button(menu, "關於", _open_about)
	_menu_button(menu, "離開", func(): quit_game.emit())

	var ver := Label.new()
	ver.text = "Ascentek.info　·　v%s　原型" % ProjectSettings.get_setting("application/config/version", "0")
	ver.add_theme_font_size_override("font_size", 12)
	ver.add_theme_color_override("font_color", Color(UIStyle.DIM, 0.6))
	ver.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, 24)
	add_child(ver)

	# 浮動面板
	_overlay.visible = false
	_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: _close())
	_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	_overlay.add_child(center)
	_panel.custom_minimum_size.x = 560
	_panel.add_theme_stylebox_override("panel", UIStyle.box(Color(UIStyle.PANEL, 0.97), 18, Color(UIStyle.ACCENT, 0.3), 26))
	_panel_body.add_theme_constant_override("separation", 12)
	_panel.add_child(_panel_body)
	center.add_child(_panel)
	add_child(_overlay)

	_confirm.title = "刪除存檔"
	_confirm.ok_button_text = "刪除"
	_confirm.cancel_button_text = "取消"
	_confirm.dialog_text = "確定要刪除目前的存檔嗎？\n這顆星球和牠的演化歷史就永遠消失了。"
	_confirm.confirmed.connect(func():
		delete_save.emit()
		_open_settings())
	add_child(_confirm)
	set_continue(_info)

func _menu_button(parent: Node, text: String, action: Callable, into: Button = null) -> Button:
	var b := into if into != null else Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(340, 54)
	b.add_theme_font_size_override("font_size", 21)
	var none := StyleBoxFlat.new()
	none.bg_color = Color.TRANSPARENT
	none.set_content_margin_all(0)
	none.content_margin_left = 20
	none.border_width_left = 3
	none.border_color = Color.TRANSPARENT
	var hover := none.duplicate()
	hover.bg_color = Color(UIStyle.ACCENT, 0.10)
	hover.border_color = UIStyle.ACCENT
	hover.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", none)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("disabled", none)
	b.add_theme_stylebox_override("focus", none)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

## info：SaveStore.info()；空字典 = 沒有存檔。
func set_continue(info: Dictionary) -> void:
	_info = info
	if not is_node_ready():
		return
	_continue.disabled = info.is_empty() or info.has("legacy")
	if info.is_empty():
		_continue_note.text = "尚無存檔"
	elif info.has("legacy"):
		_continue_note.text = "舊存檔使用規則 %s，和目前的新規則不相容，無法繼續（檔案仍保留）。" % info.legacy
	else:
		var ago := int(Time.get_unix_time_from_system()) - int(info.saved_at)
		_continue_note.text = "%s　%s　現存 %d 種　存於%s" % [info.scenario, Texts.date(info.tick), info.alive, _ago(ago)]

static func _ago(sec: int) -> String:
	if sec < 90:
		return "剛剛"
	if sec < 5400:
		return "%d 分鐘前" % int(sec / 60.0)
	if sec < 129600:
		return "%d 小時前" % int(sec / 3600.0)
	return "%d 天前" % int(sec / 86400.0)

## 背景星球：有存檔就用那顆，沒有就用預設的類地海洋。
func set_backdrop(seed_value: int, env: Dictionary, life: float) -> void:
	_bg.set_seed(seed_value)
	_bg.show_world(env, life)

func _process(delta: float) -> void:
	_angle += delta * 0.045
	_days += delta * 3.0
	_bg.set_orbit(_angle, _days)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _overlay.visible:
		_close()
		get_viewport().set_input_as_handled()

# ── 面板 ──
func _open(title: String) -> void:
	for c in _panel_body.get_children():
		c.queue_free()
	var head := HBoxContainer.new()
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", UIStyle.ACCENT)
	t.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(t)
	var back := Button.new()
	back.text = "✕"
	back.custom_minimum_size = Vector2(40, 40)
	back.pressed.connect(_close)
	head.add_child(back)
	_panel_body.add_child(head)
	_panel_body.add_child(HSeparator.new())
	_overlay.visible = true

func _close() -> void:
	_overlay.visible = false

func _open_new() -> void:
	_open("開始新星球")
	if not _info.is_empty():
		var warn := Label.new()
		warn.text = "目前有一份存檔；新星球開始後，下一次自動存檔會把它覆蓋。"
		warn.add_theme_color_override("font_color", Color(1.0, 0.72, 0.38))
		warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_panel_body.add_child(warn)
	var rules := World.load_rules()
	# 星球多了，清單放進可捲動的區域，不會超出畫面。
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = 560
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	_panel_body.add_child(scroll)
	for key in Game.SCENARIO_ORDER:
		var b := Button.new()
		b.text = "%s\n%s" % [rules.scenarios[key].label, SCENARIO_NOTES[key]]
		if rules.scenarios[key].has("threat"):
			b.text += "\n⚠ " + rules.scenarios[key].threat.note
		b.custom_minimum_size.y = 90 if rules.scenarios[key].has("threat") else 70
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(func():
			_close()
			new_game.emit(key))
		list.add_child(b)

func _open_settings() -> void:
	_open("設置")
	_toggle_row("背景音樂", "music")
	var vol := HBoxContainer.new()
	var vl := Label.new()
	vl.text = "音量"
	vl.size_flags_horizontal = SIZE_EXPAND_FILL
	vol.add_child(vl)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = settings.get("volume", 0.8)
	slider.custom_minimum_size = Vector2(240, 24)
	slider.size_flags_vertical = SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(v): _put("volume", v))
	vol.add_child(slider)
	_panel_body.add_child(vol)
	_toggle_row("全螢幕", "fullscreen")
	_toggle_row("星空中的流星", "meteors")
	_panel_body.add_child(HSeparator.new())
	var save_row := HBoxContainer.new()
	var sl := Label.new()
	sl.text = "存檔：" + ("無" if _info.is_empty() else ("舊版規則 %s" % _info.legacy if _info.has("legacy") else "%s　%s" % [_info.scenario, Texts.date(_info.tick)]))
	sl.size_flags_horizontal = SIZE_EXPAND_FILL
	save_row.add_child(sl)
	var del := Button.new()
	del.text = "刪除存檔"
	del.disabled = _info.is_empty()
	del.pressed.connect(func(): _confirm.popup_centered())
	save_row.add_child(del)
	_panel_body.add_child(save_row)
	var where := Label.new()
	where.text = "遊戲每 60 秒、回主選單和關閉視窗時自動存檔。"
	where.add_theme_font_size_override("font_size", 12)
	where.add_theme_color_override("font_color", UIStyle.DIM)
	_panel_body.add_child(where)

func _toggle_row(text: String, key: String) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(l)
	var c := CheckButton.new()
	c.button_pressed = settings.get(key, false)
	c.toggled.connect(func(on): _put(key, on))
	row.add_child(c)
	_panel_body.add_child(row)

func _put(key: String, value: Variant) -> void:
	settings[key] = value
	if key == "meteors":
		_bg.meteors = value
	setting_changed.emit(key, value)

func _open_about() -> void:
	_open("關於")
	var text := Label.new()
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_color_override("font_color", Color(UIStyle.TEXT, 0.92))
	text.text = "Planet Genesis　v%s（原型）\n\n你不能挑選要誕生什麼生命，只能改變一顆星球的元素與能量。\n生命會自己出現、分化、競爭與滅絕；你看著牠們演化，也看著牠們被撞擊或氣候淘汰。\n\n・生命化學與物種都是遊戲內的虛構規則，不是真實科學。\n・畫面、生物與音樂全部由程式即時產生，沒有外部素材。\n・以 Godot 4.8 製作（MIT 授權）。\n・目前只在 Windows 電腦上測試；手機版尚未匯出與測試。" % ProjectSettings.get_setting("application/config/version", "0")
	_panel_body.add_child(text)
	var brand := Label.new()
	brand.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brand.add_theme_color_override("font_color", Color(UIStyle.DIM, 0.95))
	brand.text = "Ascentek.info　Curiosity & Discovery.\n源於好奇，樂於探索。\n本作是 Ascentek.info 的獨立遊戲開發與創意實驗作品，透過實際開發、分享與玩家回饋，探索更多可能。"
	_panel_body.add_child(brand)
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 10)
	for pair in [["Ascentek.info", "https://ascentek.info"]]:
		var b := Button.new()
		b.text = pair[0] + " ↗"
		b.focus_mode = Control.FOCUS_NONE
		var url: String = pair[1]
		b.pressed.connect(func(): OS.shell_open(url))
		links.add_child(b)
	_panel_body.add_child(links)
