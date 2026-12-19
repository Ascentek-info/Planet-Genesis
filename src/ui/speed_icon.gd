class_name SpeedIcon
extends Control
## 速度按鈕的小圖示：一顆繞著軌道跑的行星，拖出的尾巴越長代表越快。
## 暫停是兩條豎線。被選中的那一檔，行星會真的以對應的快慢繞圈。

var level := 0          # 0 暫停，1～4 越來越快
var active := false:
	set(v):
		active = v
		queue_redraw()
var _phase := 0.0

const TRAIL := [0.0, 0.5, 1.0, 1.7, 2.6]      # 尾巴弧度
const SPIN := [0.0, 0.5, 1.2, 2.6, 5.0]        # 選中時每秒轉幾弧度（只是裝飾）

func _init(lv: int) -> void:
	level = lv
	custom_minimum_size = Vector2(26, 26)
	mouse_filter = MOUSE_FILTER_IGNORE
	size_flags_vertical = SIZE_SHRINK_CENTER

func _process(delta: float) -> void:
	if active and level > 0:
		_phase = fposmod(_phase + SPIN[level] * delta, TAU)
		queue_redraw()

func _draw() -> void:
	var col := UIStyle.ACCENT if active else UIStyle.DIM
	var c := size * 0.5
	if level == 0:
		for x in [-3.5, 3.5]:
			draw_rect(Rect2(c + Vector2(x - 1.5, -6), Vector2(3, 12)), col, true)
		return
	var r := 9.0
	draw_arc(c, r, 0, TAU, 32, Color(col, 0.28), 1.0, true)         # 軌道
	var a := _phase - PI * 0.5                                       # 行星的位置
	var trail: float = TRAIL[level]
	var n := 14
	for i in n:                                                       # 尾巴：由亮到淡
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		draw_arc(c, r, a - trail * t1, a - trail * t0, 4, Color(col, 0.9 * (1.0 - t0)), 2.0, true)
	draw_circle(c + Vector2(cos(a), sin(a)) * r, 2.6, col)
	draw_circle(c, 1.8, Color(col, 0.55))                            # 中心的恆星
