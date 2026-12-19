class_name CreatureView
extends Control
## 顯示一隻生物。animate=false 時只畫一次（樣本牆烘焙用）。

signal clicked

const SHADER := preload("res://src/rendering/creature.gdshader")
const BG := [Color(0.028, 0.050, 0.063), Color(0.937, 0.902, 0.816)]

var genome: Dictionary
var mode := 0
var animate := true
var fixed_time := -1.0
## 共用取景範圍：同一畫面裡的生物用同一比例，體型差異才看得出來。
var frame_extent := 0.0
## 在畫面左下角畫比例尺（以虛擬尺度換算成微米）。
var show_scale := false
var _pheno: Dictionary
var _hair := Node2D.new()
var _body := ColorRect.new()
var _scale := Control.new()
var _mat := ShaderMaterial.new()
var _t := 0.0
var _zoom := 1.0

func _init() -> void:
	clip_contents = true
	_mat.shader = SHADER
	_body.material = _mat
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hair.draw.connect(_draw_hair)
	add_child(_hair)
	add_child(_body)
	_scale.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scale.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scale.draw.connect(_draw_scale)
	add_child(_scale)
	resized.connect(_layout)

func set_creature(g: Dictionary, view_mode := 0) -> void:
	genome = g
	mode = view_mode
	_pheno = Phenotype.build(g)
	var silicon: bool = g.chemistry_type == "silicon_speculative"
	_mat.set_shader_parameter("tint", Color.from_hsv(g.hue, 0.45 if silicon else 0.62, 0.85))
	_mat.set_shader_parameter("seg_count", g.segment_count)
	_mat.set_shader_parameter("seed", float(posmod(hash(g.lineage_seed), 997)) * 0.1)
	_mat.set_shader_parameter("transparency", g.transparency)
	_mat.set_shader_parameter("lum", g.luminescence)
	_mat.set_shader_parameter("shell", g.shell)
	_mat.set_shader_parameter("silicon", silicon)
	_mat.set_shader_parameter("symmetry", g.symmetry)
	_mat.set_shader_parameter("mode", mode)
	_layout()

func _layout() -> void:
	_body.size = size
	queue_redraw()
	if _pheno.is_empty():
		return
	var pan := Vector2.ZERO
	if frame_extent > 0.0:
		# 同畫面比較：共用比例，生物放在中心。
		_zoom = minf(1.6, minf(size.x, size.y) * 0.47 / maxf(_pheno.extent, frame_extent))
	else:
		# 單獨顯示：依實際範圍（含附肢）置中並縮放到放得下，尾巴不會被切掉。
		var box: Rect2 = _pheno.bounds
		_zoom = minf(1.6, minf(size.x * 0.9 / maxf(box.size.x, 1.0), size.y * 0.9 / maxf(box.size.y, 1.0)))
		pan = box.get_center()
	_hair.position = size * 0.5 - pan * _zoom
	_hair.scale = Vector2(_zoom, _zoom)
	_mat.set_shader_parameter("view_rect", size)
	_mat.set_shader_parameter("zoom", _zoom)
	_mat.set_shader_parameter("pan", pan)
	_scale.queue_redraw()
	_update()

func _process(delta: float) -> void:
	if animate and fixed_time < 0.0 and is_visible_in_tree():
		_t += delta
		_update()

func _update() -> void:
	if _pheno.is_empty():
		return
	var t := fixed_time if fixed_time >= 0.0 else _t
	var segs := PackedVector4Array()
	var n: int = _pheno.segments.size()
	for i in Phenotype.MAX_SEG:
		if i < n:
			var s: Vector4 = _pheno.segments[i]
			var o := Phenotype.segment_offset(i, n, t)
			segs.append(Vector4(s.x + o.x, s.y + o.y, s.z, s.w))
		else:
			segs.append(Vector4(0, 0, 1, 1))
	var orgs := PackedVector4Array()
	for i in Phenotype.MAX_ORG:
		var v: Vector4 = _pheno.organelles[i]
		var si: int = _pheno.organelle_segment[i]
		var c := Vector2(segs[si].x, segs[si].y) + Vector2(v.x, v.y) + Vector2(sin(t * 0.7 + i * 2.0), cos(t * 0.9 + i)) * 2.0
		orgs.append(Vector4(c.x, c.y, v.z, v.w))
	_mat.set_shader_parameter("seg", segs)
	_mat.set_shader_parameter("org", orgs)
	_mat.set_shader_parameter("time_s", t)
	_hair.queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BG[mode])

func _draw_scale() -> void:
	if not show_scale or _pheno.is_empty():
		return
	var px_per_um := _zoom / Phenotype.UM_PER_UNIT
	var um := 1.0
	for v in [1.0, 2.0, 5.0, 10.0, 20.0, 50.0]:
		if v * px_per_um <= size.x * 0.32:
			um = v
	var len := um * px_per_um
	var ink := Color(0.19, 0.14, 0.11, 0.8) if mode == 1 else Color(0.80, 0.88, 0.95, 0.7)
	var a := Vector2(12, size.y - 14)
	_scale.draw_line(a, a + Vector2(len, 0), ink, 1.5, true)
	_scale.draw_line(a + Vector2(0, -3), a + Vector2(0, 3), ink, 1.5, true)
	_scale.draw_line(a + Vector2(len, -3), a + Vector2(len, 3), ink, 1.5, true)
	var font := ThemeDB.fallback_font
	_scale.draw_string(font, a + Vector2(0, -7), "%d μm" % roundi(um), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink)

func _draw_hair() -> void:
	if _pheno.is_empty():
		return
	var tint := Color.from_hsv(genome.hue, 0.5, 0.92)
	var thick: float = 2.4 if _pheno.style == "legs" else 1.3
	for line in Phenotype.appendages(_pheno, fixed_time if fixed_time >= 0.0 else _t):
		if mode == 0:
			_hair.draw_polyline(line, Color(tint, 0.10 + 0.14 * genome.luminescence), thick * 4.0, true)
			_hair.draw_polyline(line, Color(tint, 0.62), thick, true)
		else:
			_hair.draw_polyline(line, Color(0.19, 0.14, 0.11, 0.85), thick * 0.8, true)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit()
