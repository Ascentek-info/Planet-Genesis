extends SceneTree
## godot -s res://tests/visual_check.gd   （需開視窗）截圖、批量烘焙、像素重現、效能量測。

var lab: Control

func frames(n: int) -> void:
	for i in n:
		await process_frame

func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://captures/%s.png" % name)

func render_once(g: Dictionary) -> PackedByteArray:
	var vp := SubViewport.new()
	vp.size = Vector2i(320, 320)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(vp)
	var v := CreatureView.new()
	v.animate = false
	v.fixed_time = 1.3
	v.size = Vector2(320, 320)
	vp.add_child(v)
	v.set_creature(g)
	await process_frame
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var data := vp.get_texture().get_image().get_data()
	vp.queue_free()
	return data

func fps(seconds: float) -> Dictionary:
	var times: Array[float] = []
	var last := Time.get_ticks_usec()
	var end := last + int(seconds * 1e6)
	while last < end:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	var total := 0.0
	for t in times:
		total += t
	return {"avg_ms": snappedf(total / times.size(), 0.01), "p99_ms": snappedf(times[int(times.size() * 0.99)], 0.01)}

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://captures")
	run.call_deferred()

func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	lab = load("res://prototypes/life_generator/main.tscn").instantiate()
	root.add_child(lab)
	await frames(90)
	var report := {"gpu": RenderingServer.get_video_adapter_name(), "window": str(DisplayServer.window_get_size())}
	await shot("1_bench_ciliate")
	report["bench_fps"] = await fps(3.0)
	lab.load_parent(Genome.create(37, {"segment_count": 5, "appendage_count": 5, "body_size": 0.4, "hue": 0.9, "elongation": 1.2}))
	await frames(10)
	await shot("2_bench_segmented")
	lab.load_parent(Genome.create(23, {"elongation": 2.1, "appendage_count": 2, "hue": 0.12, "body_size": 0.45}))
	await frames(10)
	await shot("3_bench_long")
	lab.set_mode(1)
	await frames(10)
	await shot("4_codex")
	lab.set_mode(0)

	var g := Genome.random(99)
	var a := await render_once(g)
	var b := await render_once(g)
	report["pixel_identical"] = a == b
	report["pixel_differs_for_other_genome"] = a != await render_once(Genome.random(100))

	lab._tabs.current_tab = 1
	await frames(3)
	report["wall_100"] = await lab.build_wall(100, 5000)
	await frames(30)
	await shot("5_wall_random")
	report["wall_fps"] = await fps(3.0)
	report["mem_static_mb"] = snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1)
	report["mem_static_peak_mb"] = snappedf(Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0, 0.1)
	report["mem_video_mb"] = snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1)
	lab.load_parent(Genome.create(37, {"segment_count": 5, "appendage_count": 5, "body_size": 0.4, "hue": 0.9, "elongation": 1.2}))
	await lab.build_wall(60, -1)
	await frames(10)
	await shot("6_wall_mutants")

	var path: String = lab.export_parent()
	report["export_ok"] = path != "" and Genome.from_json(FileAccess.get_file_as_string(path)) == lab.parent_g
	DirAccess.remove_absolute(path)
	lab._music.set_enabled(true)
	var t := Time.get_ticks_msec()
	while lab._music._pads.is_empty() and Time.get_ticks_msec() - t < 20000:
		await process_frame
	lab._music.play_motif(Genome.motif(lab.parent_g))
	await create_timer(2.0).timeout
	var bus := AudioServer.get_bus_index("Genesis")
	report["music_pads"] = lab._music._pads.size()
	report["music_peak_db"] = snappedf(AudioServer.get_bus_peak_volume_left_db(bus, 0), 0.1)
	print("REPORT ", JSON.stringify(report))
	quit()
