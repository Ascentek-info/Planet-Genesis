extends SceneTree
## 推廣影片錄製腳本（30 秒、30 fps、1920×1080）。風格：安靜、留白、緩慢，字很少。
## 用法（需要臨時的 override.cfg 把視窗設成 1920×1080，錄完刪掉）：
##   printf '[display]\n\nwindow/size/viewport_width=1920\nwindow/size/viewport_height=1080\n' > override.cfg
##   godot --path . --write-movie captures/promo_raw.avi --fixed-fps 30 --script tools/promo_capture.gd
## 腳本只呼叫遊戲既有的方法（觀賞模式、調條件、撞擊），不改模擬規則。畫面是真的遊戲畫面。
## Godot 的錄影不含遊戲內音樂（實測為靜音），音樂另外配（見 docs/DEVELOPMENT_LOG.md）。

const FPS := 30
const TOTAL := 30 * FPS

var game: Control
var layer := CanvasLayer.new()
var caption := Label.new()
var fade := ColorRect.new()
var end_card := Control.new()
var micro := MicroView.new()
var frame := 0
var shown := {}
var zoom_hold := 1.0

func _init() -> void:
	run.call_deferred()

func _label(size: int, color: Color, spacing := 0) -> Label:
	var l := Label.new()
	l.theme = UIStyle.theme()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if spacing > 0:
		var fv := FontVariation.new()
		fv.base_font = UIStyle.theme().default_font
		fv.spacing_glyph = spacing
		l.add_theme_font_override("font", fv)
	return l

func run() -> void:
	game = load("res://prototypes/planet/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.new_planet("earth_ocean", 1)
	game.set_speed(1)
	game.set_ambient(true)                       # 只留星球
	game._amb_button.visible = false
	game._toast.visible = false
	game._season.visible = false
	for b in game._planet.find_children("*", "Button", true, false):   # 縮放按鈕
		b.visible = false
	micro.px_scale = 1.7
	micro.show_stats = false
	layer.layer = 100
	root.add_child(layer)
	micro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	micro.modulate.a = 0.0
	micro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(micro)
	# 字幕：只有一行小字，沒有底板，字距拉開
	caption = _label(30, Color(0.90, 0.94, 1.0), 9)
	caption.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	caption.add_theme_constant_override("shadow_offset_y", 2)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -150
	caption.offset_bottom = -90
	caption.modulate.a = 0.0
	layer.add_child(caption)
	# 片尾
	end_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_card.modulate.a = 0.0
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end_card.add_child(bg)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 22)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var wide := FontVariation.new()
	wide.base_font = UIStyle.theme().default_font
	wide.spacing_glyph = 12
	var logo := LogoMark.new(92, true, wide)
	logo.custom_minimum_size.x = 480.0          # 標誌文字靠左畫，寬度縮到剛好才會置中
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(logo)
	var sub := _label(32, Color(0.78, 0.86, 0.95), 16)
	sub.text = "行星創世紀"
	col.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size.y = 34
	col.add_child(gap)
	var brand := _label(20, Color(0.55, 0.65, 0.76), 3)
	brand.text = "Ascentek.info　·　Curiosity & Discovery."
	col.add_child(brand)
	var note := _label(16, Color(0.42, 0.52, 0.63), 3)
	note.text = "PC 原型・開發中"
	col.add_child(note)
	end_card.add_child(col)
	layer.add_child(end_card)
	fade.color = Color.BLACK
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(fade)

func _process(_delta: float) -> bool:
	if game == null or fade.get_parent() == null:
		return false
	var t := frame / float(FPS)
	var extra := 0        # 額外快轉：每幀多推進幾天，讓 30 秒內走過十幾年
	var view: PlanetView = game._planet
	if t < 6.5:
		_caption("一顆安靜的星球", t, 1.6, 5.8)
		if t > 1.0 and zoom_hold < 1.5:        # 緩慢推近
			zoom_hold *= 1.0 + 0.0042
			view.zoom_by(1.0042)
	elif t < 13.0:
		game.set_speed(4)
		extra = 5
		_caption("你只輕輕撥動條件　生命自己找到方向", t, 7.2, 12.4)
		_once("a", t, 8.2, func(): game.intervene("starlight", 0.03))
		_once("b", t, 10.0, func(): game.intervene("oxygen", 0.04))
		if t > 9.0 and zoom_hold > 1.0:        # 慢慢退回
			zoom_hold /= 1.0 + 0.0042
			view.zoom_by(1.0 / 1.0042)
	elif t < 21.5:
		game.set_speed(3)
		extra = 6
		if t > 13.0 and frame % 8 == 0:
			micro.sync(game.world.alive())
		micro.modulate.a = smoothstep(13.0, 14.5, t) * (1.0 - smoothstep(20.6, 21.5, t))
		_caption("有的悄悄分裂　有的被吞進另一個世界", t, 14.6, 20.4)
	elif t < 26.5:
		game.set_speed(3)
		extra = 5
		micro.modulate.a = 0.0
		_caption("一次撞擊之後　一切重新來過", t, 22.3, 26.0)
		_once("strike", t, 22.0, func():
			game.world.strike(true)
			game.refresh())
	else:
		game.set_speed(2)
		_caption("", t, 0.0, 0.0)
		end_card.modulate.a = smoothstep(26.5, 28.0, t)
	if extra > 0:
		game.advance(extra)
	# 開頭淡入、結尾淡出
	fade.color.a = (1.0 - smoothstep(0.0, 1.2, t)) if t < 1.5 else 0.0
	if t > 29.2:
		fade.color.a = smoothstep(29.2, 30.0, t)
	frame += 1
	if frame >= TOTAL:
		print("done: ", game.world.alive().size(), " alive, ", game.world.state.species.size(), " total species, year ", game.world.state.tick / 365)
		quit()
	return false

func _once(key: String, t: float, at: float, action: Callable) -> void:
	if t >= at and not shown.has(key):
		shown[key] = true
		action.call()

func _caption(text: String, t: float, start: float, end: float) -> void:
	caption.text = text
	var a := 0.0
	if text != "":
		a = smoothstep(start, start + 0.9, t) * (1.0 - smoothstep(end - 0.9, end, t))
	caption.modulate.a = a * 0.92
