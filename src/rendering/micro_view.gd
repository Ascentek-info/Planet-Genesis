class_name MicroView
extends Control
## 顯微視野：把整個族群畫成一片游動的小個體。只讀模擬資料，不回寫、不影響模擬。
## 每個點代表一批個體（點數有上限），異營者會追逐並吞噬自營者，族群增減時會分裂或消失。
## 動作只是視覺表現（用一般亂數，不進入模擬的 seed），個體數量與比例才對應模擬資料。

signal species_clicked(id: int)

const MAX_AGENTS := 220
const SIGHT := 150.0

var selected := -1
## 個體的放大倍率（高解析度錄影或大螢幕用）；以及是否在左下角顯示統計文字。
var px_scale := 1.0
var show_stats := true
var _agents: Array[Dictionary] = []
var _info: Dictionary = {}      # 物種 id → 外觀與目標數量
var _per_dot := 1.0
var _eaten_total := 0
var _divided_total := 0
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _specks: PackedVector3Array = PackedVector3Array()
var _hunter_pos := PackedVector2Array()
var _font: Font = UIStyle.mono()

func _init() -> void:
	clip_contents = true
	_rng.randomize()
	for i in 46:
		_specks.append(Vector3(_rng.randf(), _rng.randf(), _rng.randf_range(0.4, 1.6)))

## 依目前世界更新各物種的目標點數。alive 是現存物種的 Array（Dictionary）。
func sync(alive: Array) -> void:
	var total := 0.0
	for s in alive:
		total += s.population
	_info.clear()
	if alive.is_empty() or total <= 0.0:
		_per_dot = 1.0
		for a in _agents:
			if a.dying < 0.0:
				a.dying = 0.0
				a.fade = true
		return
	var budget := float(MAX_AGENTS)
	var want := {}
	var used := 0
	for s in alive:
		var n := maxi(2, roundi(s.population / total * budget))
		want[s.id] = n
		used += n
	var squeeze := minf(1.0, budget / float(maxi(used, 1)))
	for s in alive:
		var g: Dictionary = s.genome
		var style := "none"
		if g.appendage_count > 0:
			style = "flagella" if (g.segment_count == 1 and Genome.family(g) == "long" and g.appendage_count <= 6) else "cilia"
		_info[s.id] = {
			"hue": g.hue, "hetero": g.metabolism_type == "hetero", "style": style, "shell": g.shell,
			"r": lerpf(5.0, 11.0, g.body_size) * px_scale, "elong": g.elongation, "segs": mini(g.segment_count, 3),
			"want": maxi(2, int(want[s.id] * squeeze)),
		}
		var bc := Color.from_hsv(g.hue, 0.62 if g.metabolism_type == "hetero" else 0.5, 0.82 if g.metabolism_type == "hetero" else 0.95)
		_info[s.id]["body"] = Color(bc, 0.82)
		_info[s.id]["edge"] = Color(bc.lightened(0.45), 0.95)
		_info[s.id]["nuc"] = Color(bc.darkened(0.45), 0.7)
	_per_dot = total / float(maxi(1, _live_target()))
	_reconcile()

func _live_target() -> int:
	var n := 0
	for id in _info:
		n += _info[id].want
	return n

func _reconcile() -> void:
	var counts := {}
	for a in _agents:
		if a.dying < 0.0:
			counts[a.sp] = counts.get(a.sp, 0) + 1
	# 已經不存在的物種：全部淡出
	for a in _agents:
		if a.dying < 0.0 and not _info.has(a.sp):
			a.dying = 0.0
			a.fade = true
	for id in _info:
		var have: int = counts.get(id, 0)
		var want: int = _info[id].want
		if have < want:
			for i in mini(want - have, 40):
				_spawn(id)
		elif have > want:
			var drop := have - want
			for a in _agents:
				if drop <= 0:
					break
				if a.sp == id and a.dying < 0.0 and _rng.randf() < 0.5:
					a.dying = 0.0
					a.fade = true
					drop -= 1

func _spawn(id: int) -> void:
	var parent := {}
	for a in _agents:
		if a.sp == id and a.dying < 0.0 and _rng.randf() < 0.12:
			parent = a
			break
	var pos := Vector2(_rng.randf() * size.x, _rng.randf() * size.y)
	var born := 0.0
	if not parent.is_empty():
		pos = parent.p + Vector2.from_angle(_rng.randf() * TAU) * (_info[id].r * 1.3)
		parent.glow = 0.6
		_divided_total += 1
		born = 0.0
	_agents.append({"sp": id, "p": pos, "v": Vector2.from_angle(_rng.randf() * TAU) * 10.0, "ph": _rng.randf() * TAU,
		"dying": -1.0, "fade": false, "glow": 0.0, "born": born, "tgt": null, "look": _rng.randf() * 0.5, "fl": _rng.randf() * 0.25, "flee": Vector2.ZERO, "eatpos": Vector2.ZERO})

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	var preys: Array[Dictionary] = []
	_hunter_pos.clear()
	for a in _agents:
		if a.dying < 0.0 and _info.has(a.sp):
			if _info[a.sp].hetero:
				_hunter_pos.append(a.p)
			else:
				preys.append(a)
	for a in _agents:
		_step(a, delta, preys)
	_agents = _agents.filter(func(a): return a.dying < 1.0)
	queue_redraw()

func _step(a: Dictionary, delta: float, preys: Array[Dictionary]) -> void:
	a.born = minf(1.0, a.born + delta * 1.4)
	a.glow = maxf(0.0, a.glow - delta * 0.8)
	if a.dying >= 0.0:
		a.dying += delta * (1.4 if a.fade else 2.0)
		if not a.fade and a.tgt != null:
			a.p = a.p.lerp(a.eatpos, minf(1.0, delta * 8.0))
		return
	var inf: Dictionary = _info.get(a.sp, {})
	if inf.is_empty():
		return
	var speed := 11.0 * px_scale
	if inf.style == "flagella":
		speed = 36.0 * px_scale
	elif inf.style == "cilia":
		speed = 22.0 * px_scale
	var dir: Vector2 = a.v.normalized() if a.v.length() > 0.1 else Vector2.RIGHT
	var turn := _rng.randf_range(-1.0, 1.0) * delta * 3.0
	dir = dir.rotated(turn)
	if inf.hetero:
		speed = (40.0 if a.glow <= 0.0 else 12.0) * px_scale
		a.look -= delta
		if a.look <= 0.0:
			a.look = 0.45
			a.tgt = null
			var best := SIGHT * SIGHT
			for q in preys:
				if q.dying >= 0.0:
					continue
				var d: float = q.p.distance_squared_to(a.p)
				if d < best:
					best = d
					a.tgt = q
		var tgt = a.tgt
		if tgt != null:
			if tgt.dying >= 0.0:
				a.tgt = null
			else:
				var to: Vector2 = tgt.p - a.p
				dir = dir.lerp(to.normalized(), minf(1.0, delta * 5.0)).normalized()
				if to.length() < inf.r + _info[tgt.sp].r * 0.6 and a.glow <= 0.0:
					tgt.dying = 0.0
					tgt.fade = false
					tgt.tgt = a
					tgt.eatpos = a.p
					a.glow = 1.0
					_eaten_total += 1
	else:
		# 自營者被附近的異營者驚擾：輕微逃離
		a.fl -= delta
		if a.fl <= 0.0:                    # 每 0.25 秒左右才檢查一次附近有沒有捕食者
			a.fl = 0.2 + _rng.randf() * 0.1
			a.flee = Vector2.ZERO
			for hp in _hunter_pos:
				if hp.distance_squared_to(a.p) < 3600.0:
					a.flee = (a.p - hp).normalized()
					break
		if a.flee != Vector2.ZERO:
			dir = dir.lerp(a.flee, minf(1.0, delta * 2.0)).normalized()
			speed *= 1.8
	a.v = dir * speed
	a.p += a.v * delta
	var m := 10.0
	if a.p.x < m or a.p.x > size.x - m:
		a.v.x = -a.v.x
		a.p.x = clampf(a.p.x, m, size.x - m)
	if a.p.y < m or a.p.y > size.y - m:
		a.v.y = -a.v.y
		a.p.y = clampf(a.p.y, m, size.y - m)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.020, 0.040, 0.052))
	# 圓形視野的邊緣暗角，像顯微鏡目鏡
	var c := size * 0.5
	var rad := minf(size.x, size.y) * 0.5
	draw_circle(c, rad * 1.5, Color(0.035, 0.075, 0.09, 0.55))
	draw_circle(c, rad * 1.0, Color(0.045, 0.095, 0.11, 0.45))
	for sp in _specks:
		var p := Vector2(fposmod(sp.x * size.x + sin(_t * 0.15 + sp.y * 6.0) * 12.0, size.x), fposmod(sp.y * size.y + _t * 2.0 * sp.z, size.y))
		draw_circle(p, sp.z, Color(0.6, 0.8, 0.85, 0.07))
	# 先畫自營者再畫異營者，異營者蓋在上面
	for pass_hetero in [false, true]:
		for a in _agents:
			if not _info.has(a.sp):
				continue
			if _info[a.sp].hetero == pass_hetero:
				_draw_agent(a)
	var font := ThemeDB.fallback_font
	if show_stats:
		draw_rect(Rect2(6, size.y - 48, 190, 42), Color(0.02, 0.04, 0.052, 0.78))
	var col := Color(UIStyle.SOFT, 0.8)
	if show_stats:
		draw_string(_font, Vector2(12, size.y - 30), "每點約 %s 個個體" % _fmt(_per_dot), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)
		draw_string(_font, Vector2(12, size.y - 12), "吞噬 %d　分裂 %d" % [_eaten_total, _divided_total], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UIStyle.DIM, 0.9))
	if _agents.is_empty():
		draw_string(font, Vector2(size.x * 0.5 - 40, size.y * 0.5), "沒有生命", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(UIStyle.DIM, 0.8))

func _fmt(v: float) -> String:
	if v >= 10000.0:
		return "%.1f 萬" % (v / 10000.0)
	return "%d" % roundi(v)

func _draw_agent(a: Dictionary) -> void:
	var inf: Dictionary = _info[a.sp]
	var k: float = a.born
	var alpha := 1.0
	if a.dying >= 0.0:
		k *= 1.0 - a.dying
		alpha = 1.0 - a.dying
	if k <= 0.02:
		return
	var heading: float = a.v.angle() if a.v.length() > 0.1 else 0.0
	var r: float = inf.r * (0.55 + 0.45 * k) * (1.0 + 0.25 * a.glow)
	var body: Color = inf.body
	var edge: Color = inf.edge
	var nuc: Color = inf.nuc
	if alpha < 1.0:
		body.a *= alpha
		edge.a *= alpha
		nuc.a *= alpha
	if a.sp == selected:
		draw_arc(a.p, r * 1.9, 0.0, TAU, 20, Color(UIStyle.SOFT, 0.55 * alpha), 1.0, false)
	draw_set_transform(a.p, heading, Vector2.ONE)
	# 鞭毛、纖毛（畫在身後）
	if inf.style == "flagella" and a.dying < 0.0:
		var pts := PackedVector2Array()
		for i in 9:
			var u := i / 8.0
			pts.append(Vector2(-r * inf.elong - u * r * 3.2, sin(u * 9.0 - _t * 9.0 + a.ph) * r * 0.5 * u))
		draw_polyline(pts, Color(edge, 0.6), 1.0, false)
	elif inf.style == "cilia" and a.dying < 0.0:
		for i in 6:
			var ang := TAU * i / 6.0
			var w := sin(_t * 8.0 + i + a.ph) * 0.25
			var p0 := Vector2(cos(ang) * r * inf.elong, sin(ang) * r)
			draw_line(p0, p0 + Vector2(cos(ang + w), sin(ang + w)) * r * 0.55, Color(edge, 0.5), 1.0, false)
	var step := r * 0.9
	for i in inf.segs:
		var off: float = (i - (inf.segs - 1) * 0.5) * step * 1.1
		draw_set_transform(a.p + Vector2.from_angle(heading) * off, heading, Vector2(inf.elong * 0.9 if inf.segs == 1 else 1.0, 1.0))
		draw_circle(Vector2.ZERO, r * (1.0 if inf.segs == 1 else 0.8), body)
		draw_arc(Vector2.ZERO, r * (1.0 if inf.segs == 1 else 0.8), 0.0, TAU, 12, edge, 2.0 if inf.shell else 1.0, false)
	draw_set_transform(a.p, heading, Vector2.ONE)
	draw_circle(Vector2(r * 0.15, 0), r * 0.32, nuc)     # 細胞核
	if inf.hetero:
		draw_circle(Vector2(r * 0.85, 0), r * 0.28, Color(0.02, 0.04, 0.05, 0.8 * alpha))       # 口
	if a.glow > 0.0:
		draw_circle(Vector2.ZERO, r * 1.6, Color(1.0, 0.85, 0.5, 0.18 * a.glow))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var best := 22.0
		var hit := -1
		for a in _agents:
			var d: float = a.p.distance_to(event.position)
			if d < best:
				best = d
				hit = a.sp
		if hit > 0:
			species_clicked.emit(hit)
