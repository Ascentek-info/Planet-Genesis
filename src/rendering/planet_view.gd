class_name PlanetView
extends ColorRect
## 主畫面：星球固定在中央，恆星沿大橢圓軌道繞過去。滾輪拉近拉遠。純畫面。

# 固定視角：星球鎖在畫面中央自轉，恆星繞著它在一個很大的橢圓上走。
# 鏡頭略高於軌道面往下看：恆星在遠側時出現在畫面上方（星球背後），
# 走到近側時會從畫面下緣離開，之後再從側邊回來；看不到恆星的那段，星球是背光的。
const R := 1.3              # 軌道半徑（軌道面上的單位）
const E := 0.3              # 恆星偏離軌道中心，離得近的那段就是暖季
const CAM_TILT := 0.75      # 鏡頭高出軌道面的仰角（弧度）
const SCALE := 1.55         # 軌道面單位 → 畫面單位（畫面高 = 2.5）
const PERSP := 0.35         # 近大遠小
const BODY := 0.66          # 星球半徑（畫面高 = 2.5）；0.6 放大 10%
const STAR := 0.17
const MAX_ZOOM := 2.2

var zoom := 1.0
var _zoom_to := 1.0
var angle := 0.0
var _mat := ShaderMaterial.new()
var _spin := 0.0
var _center := Vector2.ZERO
var _light := Vector3(-0.6, 0.4, 0.5)
var _radius := 1.0
var _meteor_wait := 2.0
var _meteor_t := -1.0
var _days := 0.0
var _impact_t := -1.0
var _dust := 0.0
var _star_w := Vector2.ZERO
var meteors := true            # 設定裡可關閉

func _init() -> void:
	_mat.shader = preload("res://src/rendering/planet.gdshader")
	material = _mat
	resized.connect(_place)

## 同 seed 得到同一顆星球。
func set_seed(seed_value: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, "planet"])
	var base := PackedByteArray()
	base.resize(65536)
	for i in 65536:
		base[i] = r.randi() % 256
	var rg := PackedByteArray()
	rg.resize(131072)
	for y in 256:
		for x in 256:
			var i := y * 256 + x
			rg[i * 2] = base[i]
			rg[i * 2 + 1] = base[((y + 17) & 255) * 256 + ((x + 37) & 255)]    # 下一層的值，3D 雜訊才連續
	_mat.set_shader_parameter("noise_tex", ImageTexture.create_from_image(Image.create_from_data(256, 256, false, Image.FORMAT_RG8, rg)))
	_mat.set_shader_parameter("offset", Vector3(r.randf(), r.randf(), r.randf()) * 9.0)

func show_world(env: Dictionary, life: float, dust := 0.0) -> void:
	_mat.set_shader_parameter("air_dust", dust)
	for k in ["temperature", "water", "oxidation"]:
		_mat.set_shader_parameter(k, env[k])
	_mat.set_shader_parameter("life", life)

## angle 是公轉角；sin(angle)=1 時最靠近恆星（暖季）。
func set_orbit(a: float, days := 0.0) -> void:
	angle = a
	_days = days
	_place()

func zoom_by(factor: float) -> void:
	_zoom_to = clampf(_zoom_to * factor, 1.0, MAX_ZOOM)

## 星球在本控制項裡的像素中心與半徑。
func body_center() -> Vector2:
	return size * 0.5 + Vector2(_center.x, -_center.y) * size.y / 2.5

func body_radius() -> float:
	return _radius * size.y / 2.5

## 軌道面上相對於星球的位置（x 向右、y 向鏡頭）→ 畫面位置（x、y 向上）與近大遠小倍率 z。
func _proj(rel: Vector2) -> Vector3:
	var k := 1.0 / (1.0 - PERSP * clampf(rel.y / R, -3.0, 1.5))
	return Vector3(rel.x * SCALE * k, -rel.y * sin(CAM_TILT) * SCALE * k, k)

func _place() -> void:
	var planet_w := Vector2(sin(angle), -cos(angle)) * R       # 星球在軌道面上的位置（y 朝向鏡頭）
	_star_w = Vector2(E, 0.0)
	var rel := _star_w - planet_w                              # 恆星相對星球
	var pr := _proj(rel)
	_center = Vector2.ZERO
	_radius = BODY * zoom
	# 光從恆星來（三維方向），恆星在遠側時只剩上緣一彎亮面。
	var light := Vector3(rel.x, -rel.y * sin(CAM_TILT), rel.y * cos(CAM_TILT)).normalized()
	_mat.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	_mat.set_shader_parameter("camera", Vector2(planet_w.x, -planet_w.y * 0.7))
	_mat.set_shader_parameter("center", _center)
	_mat.set_shader_parameter("radius", _radius)
	_mat.set_shader_parameter("light", light)
	_light = light
	_mat.set_shader_parameter("star_pos", Vector2(pr.x, pr.y) * zoom)
	_mat.set_shader_parameter("star_radius", STAR * pr.z * zoom)
	_mat.set_shader_parameter("star_front", 1.0 if rel.y > 0.0 else 0.0)
	_mat.set_shader_parameter("others", _others(planet_w))

## 遠方行星各走各的軌道，越外圈越慢；時間跟著遊戲走。純背景，不影響模擬。
func _others(planet_w: Vector2) -> PackedVector4Array:
	var out := PackedVector4Array()
	# [軌道倍率, 一圈天數, 起始角, 半徑, 色相]
	for p in [[0.52, 150.0, 2.0, 0.045, 0.08], [1.45, 900.0, 4.2, 0.048, 0.12], [1.9, 1900.0, 0.9, 0.06, 0.6]]:
		var a: float = p[2] + TAU * _days / p[1]
		var rel: Vector2 = _star_w + Vector2(sin(a), cos(a)) * R * float(p[0]) - planet_w
		var pr := _proj(rel)
		out.append(Vector4(pr.x * zoom, pr.y * zoom, p[3] * pr.z * zoom, p[4]))
	return out

## 隕石撞擊：從右上方燒進大氣、撞在朝向鏡頭的半球上。位置只影響畫面。
func start_impact(major: bool) -> void:
	# 撞在受光的半球上（看得清楚）；星球在恆星正前方時任意方向
	var toward := Vector2(_light.x, _light.y)
	var base := toward.angle() if toward.length() > 0.2 else randf() * TAU
	var at := Vector2.from_angle(base + randf_range(-0.7, 0.7)) * randf_range(0.28, 0.6)    # 星球半徑為單位，y 向上
	var n := Vector3(at.x, at.y, sqrt(1.0 - at.length_squared()))
	var a := _spin * 0.035
	var q := Vector3(cos(a) * n.x - sin(a) * n.z, n.y, sin(a) * n.x + cos(a) * n.z)    # 與著色器的 turn() 相同
	_mat.set_shader_parameter("impact_q", q)
	_mat.set_shader_parameter("impact_dir", Vector2.from_angle(randf_range(0.7, 1.25)))
	_mat.set_shader_parameter("impact", Vector4(at.x, at.y, 0.0, 1.0 if major else 0.55))
	_impact_t = 0.0

func stop_impact() -> void:
	_impact_t = -1.0
	_mat.set_shader_parameter("impact", Vector4(0, 0, -1.0, 0))

## 流星：隨機出現，每次方向與位置不同。
func shoot_meteor() -> void:
	var aspect := size.x / maxf(size.y, 1.0)
	var from := Vector2(randf_range(-0.9, 1.1) * aspect, randf_range(0.5, 1.25))
	var way := Vector2.from_angle(randf_range(-2.8, -2.2) if randf() < 0.5 else randf_range(-0.95, -0.35)) * randf_range(0.7, 1.1)
	_mat.set_shader_parameter("meteor", Vector4(from.x, from.y, way.x, way.y))
	_meteor_t = 0.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(1.15)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 / 1.15)

func _process(delta: float) -> void:
	_spin += delta
	if _impact_t >= 0.0:
		_impact_t += delta
		var p: Vector4 = _mat.get_shader_parameter("impact")
		_mat.set_shader_parameter("impact", Vector4(p.x, p.y, _impact_t if _impact_t < 90.0 else -1.0, p.w))
		if _impact_t >= 90.0:
			_impact_t = -1.0
	if not is_equal_approx(zoom, _zoom_to):
		zoom = lerpf(zoom, _zoom_to, minf(1.0, delta * 8.0))
		_place()
	_mat.set_shader_parameter("spin", _spin)
	_meteor_wait -= delta
	if meteors and _meteor_t < 0.0 and _meteor_wait <= 0.0:
		shoot_meteor()
		_meteor_wait = randf_range(14.0, 40.0)
	if _meteor_t >= 0.0:
		_meteor_t += delta / 3.2
		if _meteor_t > 1.0:
			_meteor_t = -1.0
		_mat.set_shader_parameter("meteor_t", _meteor_t)
