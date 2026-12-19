class_name BirthPanel
extends HBoxContainer
## 星球主畫面下方的圖鑑卡：左邊外觀，右邊敘述，◀ ▶ 依誕生順序翻閱。
## 只放還活著的物種；滅絕的到演化樹看。只讀世界狀態。

signal picked(species_id: int)
signal born(species_id: int)

const INTERVAL := 5.0    # 自動輪播秒數

var living: Array = []   # 現存物種編號，依誕生順序
var index := -1
var _species: Array = []
var _rules: Dictionary = {}
var _state: Dictionary = {}
var _timer := 0.0
var _newest_shown := 0      # 看過的最大物種編號
var _view := CreatureView.new()
var _empty := Control.new()     # 還沒有生命時，左邊放一個空的培養皿
var _title := Label.new()
var _latin := Label.new()
var _text := Label.new()
var _state_line := Label.new()  # 「現況」一行，現存綠／滅絕紅
var _page := Label.new()
var _auto := CheckButton.new()
var _prev := Button.new()
var _next := Button.new()

func _init() -> void:
	custom_minimum_size.y = 230
	add_theme_constant_override("separation", 12)
	_button(_prev, "◀", func(): browse(-1))
	_view.custom_minimum_size = Vector2(220, 220)
	_view.clicked.connect(func():
		if index >= 0:
			picked.emit(living[index]))
	add_child(_view)
	_empty.custom_minimum_size = Vector2(220, 220)
	_empty.draw.connect(_draw_empty)
	add_child(_empty)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	var head := HBoxContainer.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.clip_text = true
	head.add_child(_title)
	_page.modulate = Color(1, 1, 1, 0.55)
	head.add_child(_page)
	_auto.text = "自動輪播"
	_auto.button_pressed = true
	_auto.toggled.connect(func(_on): _timer = 0.0)
	head.add_child(_auto)
	right.add_child(head)
	_latin.modulate = Color(0.65, 0.85, 0.95)
	right.add_child(_latin)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = SIZE_EXPAND_FILL
	_text.clip_text = true
	right.add_child(_text)
	right.add_child(_state_line)
	add_child(right)
	_button(_next, "▶", func(): browse(1))
	clear()

func _button(b: Button, text: String, action: Callable) -> void:
	b.text = text
	b.custom_minimum_size = Vector2(44, 44)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	b.pressed.connect(action)
	add_child(b)

## 讀檔後：已經存在的物種不再當成新誕生。
func mark_seen(id: int) -> void:
	_newest_shown = maxi(_newest_shown, id)

func clear() -> void:
	living.clear()
	_species = []
	_state = {}
	_newest_shown = 0
	_timer = 0.0
	_show_empty()

func sync(state: Dictionary, rules: Dictionary) -> void:
	_state = state
	_rules = rules
	_species = state.species
	var current: int = living[index] if index >= 0 else -1
	living = []
	for s in _species:
		if s.status == "alive":
			living.append(s.id)
	if living.is_empty():
		_show_empty()
	elif current < 0:
		show_index(living.size() - 1)
	elif living.has(current):
		index = living.find(current)
		_labels()
	else:       # 正在看的物種滅絕了：換成牠之後最早誕生的現存物種
		var later := living.filter(func(id): return id > current)
		show_index(0 if later.is_empty() else living.find(later[0]))

## 手動翻頁；到頭尾會繞回去。
func browse(step: int) -> void:
	if living.is_empty():
		return
	show_index(posmod(index + step, living.size()))

## 輪播：有沒看過的新生命就跳過去，否則換下一種。
func advance_page() -> void:
	if not living.is_empty() and living.back() > _newest_shown:
		show_index(living.size() - 1)
	else:
		browse(1)

func show_index(i: int) -> void:
	index = clampi(i, 0, living.size() - 1)
	_timer = 0.0
	var s: Dictionary = _species[living[index] - 1]
	_view.visible = true
	_empty.visible = false
	_view.show_scale = true
	_view.set_creature(s.genome, 0)
	_view.modulate.a = 1.0
	if is_inside_tree():
		_view.modulate.a = 0.0
		create_tween().tween_property(_view, "modulate:a", 1.0, 0.7)
	if s.id > _newest_shown:       # 只有第一次看到的新生命才在星球上閃光
		_newest_shown = s.id
		born.emit(s.id)
	_labels()

func _show_empty() -> void:
	index = -1
	_view.visible = false
	_empty.visible = true
	_labels()

func _labels() -> void:
	_prev.disabled = living.size() < 2
	_next.disabled = living.size() < 2
	if index < 0:
		var wiped := not _species.is_empty()
		_title.text = "生命已全部滅絕" if wiped else "尚無生命"
		_latin.text = ""
		_page.text = ""
		_state_line.text = ""
		_text.text = "" if _state.is_empty() else Texts.awaiting(_state, _rules)
		if wiped:
			_text.text = "曾經出現過 %d 種，系譜保留在「演化樹・圖鑑」。\n" % _species.size() + _text.text
		return
	var s: Dictionary = _species[living[index] - 1]
	var parent: Dictionary = {} if s.parent_id < 0 else _species[s.parent_id - 1]
	_title.text = Texts.species(s)
	_latin.text = Texts.names.latin(s.id)
	_page.text = "現存 %d / %d　" % [index + 1, living.size()]
	var lines := Texts.describe(s, parent).split("\n")
	_state_line.text = lines[lines.size() - 1]
	_state_line.add_theme_color_override("font_color", Texts.status_color(s))
	lines.remove_at(lines.size() - 1)
	_text.text = "\n".join(lines)

func _draw_empty() -> void:
	var c := _empty.size * 0.5
	var r := minf(c.x, c.y) * 0.72
	_empty.draw_rect(Rect2(Vector2.ZERO, _empty.size), CreatureView.BG[0])
	for i in 48:
		if i % 2 == 0:
			_empty.draw_arc(c, r, TAU * i / 48.0, TAU * (i + 1) / 48.0, 4, Color(0.5, 0.75, 0.85, 0.45), 2.0, true)
	for i in 14:        # 漂浮的微粒
		var at := c + Vector2.from_angle(i * 2.399) * r * 0.8 * sqrt((i + 0.5) / 14.0)
		_empty.draw_circle(at, 1.5 + i % 3, Color(0.6, 0.85, 0.9, 0.25))

func _process(delta: float) -> void:
	if _auto.button_pressed and living.size() > 1 and is_visible_in_tree():
		_timer += delta
		if _timer >= INTERVAL:
			advance_page()
