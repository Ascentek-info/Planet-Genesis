extends SceneTree
## godot --headless -s res://tests/music_check.gd：三個樂章都能渲染，且依序無縫輪轉。

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var m := Music.new()
	root.add_child(m)
	var t0 := Time.get_ticks_msec()
	while m._pads.size() < Music.MOVES.size() and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	check(m._pads.size() == 3, "三個樂章都渲染完成（%d 毫秒）" % (Time.get_ticks_msec() - t0))
	var ok := true
	for set in m._pads:
		ok = ok and set.size() == 4 and set.all(func(p): return p is AudioStreamWAV and p.data.size() > 0)
	check(ok, "每個樂章 4 個和弦的音訊都有資料")
	var seq: Array = []
	for bar in 72:
		seq.append(m._move_for(bar))
	var firsts := [seq[0], seq[12], seq[24], seq[36]]
	check(firsts == [0, 1, 2, 0], "樂章依 A→B→C→A 輪轉 %s" % str(firsts))
	var mixed := 0
	for bar in 72:
		var home: int = (bar / Music.MOVE_BARS) % 3
		if seq[bar] != home:
			mixed += 1
			check(bar % Music.MOVE_BARS >= Music.MOVE_BARS - Music.BLEND_BARS, "只在樂章尾段混入下一個（第 %d 小節）" % bar)
	check(mixed > 0 and mixed < 72 * Music.BLEND_BARS / Music.MOVE_BARS, "過渡有混合但不是整段跳換（混入 %d 小節）" % mixed)
	print("%d failed" % fails)
	quit(fails)
