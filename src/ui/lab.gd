extends Control
## P0 生命實驗台：改基因、看親代與突變子代、樣本牆、匯出。

const WALL_CELL := Vector2i(200, 180)

var parent_g: Dictionary
var child_g: Dictionary
var mode := 0
var mutation_no := 0
var gen_ms := 0.0
var _controls := {}
var _syncing := false
var _parent_view := CreatureView.new()
var _child_view := CreatureView.new()
var _music := Music.new()
var _tabs := TabContainer.new()
var _grid := HFlowContainer.new()
var _seed := SpinBox.new()
var _diff := Label.new()
var _titles: Array[Label] = []
var _status := Label.new()
var _count := SpinBox.new()
var _baking := false
var _stat_t := 0.0

func _ready() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft JhengHei", "PingFang TC", "Noto Sans CJK TC", "sans-serif"])
	theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 14
	add_child(_music)
	var bg := ColorRect.new()
	bg.color = Color(0.063, 0.071, 0.086)
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)
	var root := HBoxContainer.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	root.add_child(_build_panel())
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	root.add_child(right)
	right.add_child(_build_toolbar())
	_tabs.size_flags_vertical = SIZE_EXPAND_FILL
	_tabs.add_child(_build_bench())
	_tabs.add_child(_build_wall())
	right.add_child(_tabs)
	right.add_child(_status)
	parent_g = Genome.random(2)
	load_parent(Genome.create(11, {"appendage_count": 26, "body_size": 0.7, "shell": true}))

func _button(text: String, action: Callable, parent: Node) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(44, 44)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _build_toolbar() -> Control:
	var bar := HFlowContainer.new()
	_button("突變", mutate, bar)
	_button("子代接手當親代", func(): load_parent(child_g), bar)
	_button("隨機生命", func(): load_parent(Genome.random(randi() % 100000)), bar)
	_button("重設", func(): load_parent(Genome.create(int(_seed.value))), bar)
	_button("匯出參數", export_parent, bar)
	var codex := _button("圖鑑畫法", func(): pass, bar)
	codex.toggle_mode = true
	codex.toggled.connect(func(on): set_mode(1 if on else 0))
	var sound := _button("音樂", func(): pass, bar)
	sound.toggle_mode = true
	sound.toggled.connect(func(on): _music.set_enabled(on))
	_music.ready.connect(func(): _music.set_enabled(false))
	_music.set_enabled.call_deferred(false)
	return bar

func _build_panel() -> Control:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.x = 330
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(box)
	_header(box, "親代基因")
	_seed.max_value = 999999
	_seed.value_changed.connect(func(v): _edit("lineage_seed", int(v)))
	_row(box, "seed（血統）", _seed)
	for spec in Genome.genes():
		if spec.visual:
			_gene_row(box, spec)
	_header(box, "不影響外觀（只在演化模擬中作用）")
	for spec in Genome.genes():
		if not spec.visual:
			_gene_row(box, spec)
	return scroll

func _header(box: Node, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", Color(0.55, 0.8, 0.8))
	box.add_child(l)

func _row(box: Node, text: String, c: Control) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 100
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	c.custom_minimum_size.y = 30
	row.add_child(l)
	row.add_child(c)
	box.add_child(row)

func _gene_row(box: Node, spec: Dictionary) -> void:
	var c: Control
	match spec.type:
		"enum":
			var o := OptionButton.new()
			for v in spec.values:
				o.add_item({"carbon": "碳基", "silicon_speculative": "矽基（虛構）", }.get(v, Metabolism.label(v) if v in Metabolism.keys() else v))
			o.item_selected.connect(func(i): _edit(spec.key, spec.values[i]))
			c = o
		"bool":
			var b := CheckBox.new()
			b.toggled.connect(func(on): _edit(spec.key, on))
			c = b
		_:
			var s := HSlider.new()
			s.min_value = spec.min
			s.max_value = spec.max
			s.step = 1.0 if spec.type == "int" else 0.01
			s.value_changed.connect(func(v): _edit(spec.key, v))
			c = s
	_controls[spec.key] = c
	_row(box, spec.label, c)

func _view_column(view: CreatureView, parent: Node, click: Callable) -> void:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titles.append(title)
	view.size_flags_vertical = SIZE_EXPAND_FILL
	view.clicked.connect(click)
	col.add_child(title)
	col.add_child(view)
	parent.add_child(col)

func _build_bench() -> Control:
	var v := VBoxContainer.new()
	v.name = "實驗台"
	var h := HBoxContainer.new()
	h.size_flags_vertical = SIZE_EXPAND_FILL
	_view_column(_parent_view, h, func(): _music.play_motif(Genome.motif(parent_g)))
	_view_column(_child_view, h, func(): _music.play_motif(Genome.motif(child_g)))
	v.add_child(h)
	_diff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_diff)
	return v

func _build_wall() -> Control:
	var v := VBoxContainer.new()
	v.name = "樣本牆"
	var bar := HBoxContainer.new()
	_count.min_value = 30
	_count.max_value = 100
	_count.value = 60
	bar.add_child(_count)
	_button("產生隨機樣本", func(): build_wall(int(_count.value), randi() % 100000), bar)
	_button("親代的突變樣本", func(): build_wall(int(_count.value), -1), bar)
	v.add_child(bar)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_grid)
	v.add_child(scroll)
	return v

func _edit(key: String, value: Variant) -> void:
	if _syncing:
		return
	var g := parent_g.duplicate()
	g[key] = value
	parent_g = Genome.validate(g)
	mutation_no = 0
	mutate()

func load_parent(g: Dictionary) -> void:
	parent_g = Genome.validate(g)
	mutation_no = 0
	_syncing = true
	_seed.value = parent_g.lineage_seed
	for spec in Genome.genes():
		var c: Control = _controls[spec.key]
		var v: Variant = parent_g[spec.key]
		match spec.type:
			"enum": (c as OptionButton).selected = spec.values.find(v)
			"bool": (c as CheckBox).button_pressed = v
			_: (c as HSlider).value = v
	_syncing = false
	mutate()

func mutate() -> void:
	mutation_no += 1
	child_g = Genome.mutate(parent_g, mutation_no)
	var t := Time.get_ticks_usec()
	_show_pair()
	gen_ms = (Time.get_ticks_usec() - t) / 1000.0
	var names := {"sphere": "球形", "long": "長形", "segmented": "分節"}
	_titles[0].text = "親代・%s" % names[Genome.family(parent_g)]
	_titles[1].text = "突變子代 #%d・%s" % [mutation_no, names[Genome.family(child_g)]]
	_diff.text = "基因變化：" + "、".join(Genome.differences(parent_g, child_g))

func _show_pair() -> void:
	var shared := maxf(Phenotype.build(parent_g).extent, Phenotype.build(child_g).extent)
	_parent_view.frame_extent = shared
	_child_view.frame_extent = shared
	_parent_view.set_creature(parent_g, mode)
	_child_view.set_creature(child_g, mode)

func set_mode(m: int) -> void:
	mode = m
	_show_pair()

func export_parent() -> String:
	DirAccess.make_dir_recursive_absolute("user://exports")
	var path := "user://exports/genome_%d_%d.json" % [parent_g.lineage_seed, int(Time.get_unix_time_from_system())]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_status.text = "匯出失敗：%s" % error_string(FileAccess.get_open_error())
		return ""
	f.store_string(Genome.to_json(parent_g))
	DisplayServer.clipboard_set(Genome.to_json(parent_g))
	_diff.text = "已匯出並複製到剪貼簿：" + ProjectSettings.globalize_path(path)
	return path

## 樣本逐一畫到離屏 SubViewport 再轉成貼圖（手機策略：不讓每隻每幀跑 Shader）。
func build_wall(count: int, base_seed: int) -> Dictionary:
	if _baking:
		return {}
	_baking = true
	for c in _grid.get_children():
		c.queue_free()
	var start := Time.get_ticks_msec()
	var vp := SubViewport.new()
	vp.size = WALL_CELL
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var view := CreatureView.new()
	view.animate = false
	view.fixed_time = 1.3
	view.frame_extent = 190.0
	view.size = WALL_CELL
	vp.add_child(view)
	var families := {"sphere": 0, "long": 0, "segmented": 0}
	for i in count:
		var g: Dictionary = Genome.mutate(parent_g, i + 1) if base_seed < 0 else Genome.random(base_seed + i)
		families[Genome.family(g)] += 1
		view.set_creature(g, mode)
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var tex := TextureButton.new()
		tex.texture_normal = ImageTexture.create_from_image(vp.get_texture().get_image())
		tex.tooltip_text = "seed %d" % g.lineage_seed
		tex.pressed.connect(func():
			_music.play_motif(Genome.motif(g))
			load_parent(g)
			_tabs.current_tab = 0)
		_grid.add_child(tex)
	vp.queue_free()
	_baking = false
	var ms := Time.get_ticks_msec() - start
	_diff.text = ""
	return {"count": count, "ms": ms, "families": families}

func _process(delta: float) -> void:
	_stat_t += delta
	if _stat_t >= 0.5:
		_stat_t = 0.0
		_status.text = "FPS %d｜記憶體 %.0f MB｜顯示記憶體 %.0f MB｜親子生成 %.2f ms" % [Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, gen_ms]
