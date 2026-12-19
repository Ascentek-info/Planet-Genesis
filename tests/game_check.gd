extends SceneTree
## godot -s res://tests/game_check.gd（開視窗）：用介面方法走完 P2 驗收流程並截圖。

var game: Control
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

func shot(name: String, tab: int) -> void:
	game._tabs.current_tab = tab
	game.refresh()
	await frames(20)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://captures/%s.png" % name)

func count(type: String) -> int:
	return game.world.state.events.filter(func(e): return e.type == type).size()

func fps() -> float:
	var t := Time.get_ticks_usec()
	await frames(180)
	return (Time.get_ticks_usec() - t) / 1000.0 / 180.0

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://captures")
	run.call_deferred()

func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game = load("res://prototypes/planet/main.tscn").instantiate()
	root.add_child(game)
	await frames(10)
	game.new_planet("frozen", 3)
	game.set_speed(0)
	game.advance(800)
	check(game.world.state.species.is_empty(), "冰封星球無生命")
	game.refresh()
	check("生命起源需要" in game._births._text.text and "連續維持" in game._births._text.text, "無生命時列出起源條件")
	await shot("g1_frozen", 0)
	var t0: float = game.world.state.environment.temperature
	for i in 4:
		game.intervene("starlight", 0.1)
	game.advance(1500)
	check(game.world.state.environment.temperature > t0 + 0.2, "增加能量後溫度上升")
	check(count("origin") >= 1, "生命形成")
	game.advance(3000)
	check(count("speciation") >= 1, "至少一次分化")
	await shot("g2_alive", 0)
	var latin := {}
	for s in game.world.state.species:
		latin[Texts.names.latin(s.id)] = true
	check(latin.size() == game.world.state.species.size(), "每一種都有不重複的學名 %d" % latin.size())
	var numbered: int = game.world.state.species.filter(func(x): return Texts.names.latin(x.id)[-1].is_valid_int()).size()
	print("     需要編型號的有 %d / %d" % [numbered, latin.size()])
	var again := Taxonomy.new()
	again.update(game.world.state.species)
	check(range(1, latin.size() + 1).all(func(i): return again.latin(i) == Texts.names.latin(i)), "分批命名與一次命名結果相同")
	for i in range(1, 9):
		print("     %s　%s" % [Texts.names.chinese(i), Texts.names.latin(i)])
	var births: BirthPanel = game._births
	check(births.living.size() == game.world.alive().size(), "輪播只放現存物種 %d" % births.living.size())
	births.show_index(0)
	check(births._view.visible and "滅絕" not in births._title.text and "現況　現存" in births._state_line.text, "顯示的是活著的物種")
	births.browse(1)
	check(births.index == 1 and "演化" in births._text.text, "下一頁寫明由誰分化")
	await shot("g8_lineage", 0)
	births.browse(-2)
	check(births.index == births.living.size() - 1, "往前翻到底會繞回最後一頁")
	births.show_index(0)
	await create_timer(5.4).timeout
	check(births.index == 1, "5 秒自動換下一種")
	births._auto.button_pressed = false
	await create_timer(5.4).timeout
	check(births.index == 1, "關掉自動輪播就停住")
	births._auto.button_pressed = true
	await shot("g3_observe", 1)
	await shot("g4_tree", 2)
	for i in 6:
		game.intervene("starlight", 0.1)
	game.advance(2000)
	check(count("extinction") >= 1 and game.world.alive().is_empty(), "加熱過頭造成滅絕")
	await shot("g5_scorched", 0)
	check(game._births.living.is_empty() and "全部滅絕" in game._births._title.text, "全滅後輪播清空並指向演化樹")
	await shot("g6_tree_extinct", 2)
	var texts: Array = Array(game._log.get_parsed_text().split("\n", false)).filter(func(line): return not line.begins_with("（已排定"))
	check(texts.size() == game.world.state.events.size(), "事件紀錄與模擬事件一一對應 %d" % texts.size())
	game.new_planet("earth_ocean", 1)
	await frames(2)
	# 速度檔位：暫停／慢 1／正常 5／快 30／極快 200 天每秒
	check(Game.SPEEDS == [0, 1, 5, 30, 200] and Game.SPEED_NAMES.size() == 5, "五檔速度")
	check(game.speed == Game.DEFAULT_SPEED and Game.SPEEDS[game.speed] == 5, "新星球預設「正常」（5 天／秒）")
	game.set_speed(1)
	var saved: Dictionary = game.to_save()
	game.set_speed(4)
	check(game.load_save(saved) and game.speed == 1, "存檔記得「慢」")
	var old: Dictionary = game.to_save()
	old.erase("speed_rate")
	old.speed = 2  # 舊版四檔的「快」＝30 天／秒
	check(game.load_save(old) and Game.SPEEDS[game.speed] == 30, "舊存檔的速度依天數換算")
	check(Game.SCENARIO_ORDER[0] == "random" and Game.SCENARIO_ORDER.size() == World.load_rules().scenarios.size(), "選單順序：隨機第一、涵蓋所有星球")
	var quits: Array = []
	game.quit_requested.connect(func(s): quits.append(s))
	game.quit_requested.emit(true)
	check(quits == [true], "退出訊號")
	game.ambient_window = false
	game.set_ambient(true)
	await frames(3)
	check(game.ambient and not game._hide_in_ambient[0].visible and not game._tabs.tabs_visible and game._planet.visible, "觀賞模式：只留星球")
	check(game._planet.size.x > 1300 and game._planet.size.y > 780, "觀賞模式：星球撐滿視窗（%s）" % game._planet.size)
	await shot("g9_ambient", 0)
	game.set_ambient(false)
	await frames(3)
	check(not game.ambient and game._hide_in_ambient[0].visible and game._tabs.tabs_visible, "離開觀賞模式後介面回來")

	var start: int = game.world.state.tick
	game.set_speed(4)
	await create_timer(6.0).timeout
	check(game.world.state.tick > start + 600, "不干預也會推進（%d 天）" % game.world.state.tick)
	await shot("g7_running", 0)
	game.set_speed(0)
	for pair in [[91, "g9_summer"], [274, "g10_winter"]]:
		game.advance(365 - game.world.state.tick % 365 + pair[0])
		await shot(pair[1], 0)
	check("寒季" in game._season.text, "主畫面顯示寒季")
	var spots: Array = []
	var centers: Array = []
	for day in [1, 91, 182, 274]:
		game.advance(365 - game.world.state.tick % 365 + day)
		await shot("g12_orbit_%d" % day, 0)
		spots.append(game._planet.material.get_shader_parameter("star_pos"))
		centers.append(game._planet.body_center())
	check(spots[0].distance_to(spots[2]) > 1.5 and spots[1].distance_to(spots[3]) > 1.5, "恆星沿軌道繞行（星球固定在中央）")
	game.set_speed(4)
	var a0: float = game._view_angle
	var u0 := Time.get_ticks_msec()
	await create_timer(2.0).timeout
	var turned: float = fposmod(game._view_angle - a0, TAU)
	check(turned <= TAU / 45.0 * (Time.get_ticks_msec() - u0) / 1000.0 * 1.1 and turned > 0.1, "極快時鏡頭仍緩慢公轉（%.2f 弧度）" % turned)
	check("歲月流轉" in game._season.text, "快轉時季節標籤改為歲月流轉")
	game.set_speed(0)
	game._planet.shoot_meteor()
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://captures/g13_meteor.png")
	var view: PlanetView = game._planet
	# 著色器壞掉時會畫成全白；左上角應該是深色太空。
	await RenderingServer.frame_post_draw
	var corner := root.get_texture().get_image().get_pixelv(Vector2i(view.global_position + Vector2(4, view.size.y - 4)))
	check(corner.get_luminance() < 0.5, "星球畫面有正常繪製（角落亮度 %.2f）" % corner.get_luminance())
	var inside := centers.all(func(p): return Rect2(Vector2.ZERO, view.size).has_point(p))
	check(inside, "鏡頭跟著走，星球一直在畫面裡")
	view.zoom_by(0.01)          # 先歸位，避免跑測試時滑鼠滾輪干擾
	await create_timer(1.0).timeout
	var wide: float = view.body_radius()
	view.zoom_by(3.0)
	await create_timer(1.0).timeout
	await shot("g11_zoomed", 0)
	check(view.body_radius() > wide * 1.8 and view.body_center().distance_to(view.size * 0.5) < 2.0, "拉近後鎖定星球")
	view.zoom_by(0.1)
	await create_timer(1.0).timeout
	var before: int = game.world.alive().size()
	game.world.strike(true)
	game.refresh()
	await create_timer(1.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://captures/g14_impact.png")
	check(game._banner.visible and "巨大隕石撞擊" in game._banner.text and game.world.alive().size() < before, "撞擊有提示且造成滅絕")
	var kept: World = game.world
	game.ask_new_planet("frozen")
	await frames(2)
	check(game._confirm.visible and game.world == kept, "開新星球要先確認，未確認不重置")
	game._confirm.hide()
	game.new_planet("random", 4)
	check(game.world.state.scenario == "random", "可開隨機星球")
	await shot("g15_random", 0)
	# 顯微視野：族群畫成游動的個體，異營者吞噬自營者
	game.new_planet("earth_ocean", 1)
	game.world.step(6000)
	game._tabs.current_tab = 1
	game.refresh()
	game._set_micro(true)
	await frames(900)
	var alive_n: int = game.world.alive().size()
	var species_seen := {}
	for ag in game._micro._agents:
		species_seen[ag.sp] = true
	check(game._micro.visible and not game._creature.visible, "顯微視野可切換")
	check(game._micro._agents.size() > 50, "顯微視野有許多個體（%d 個，%d 種）" % [game._micro._agents.size(), species_seen.size()])
	check(species_seen.size() >= mini(alive_n, 5), "每個現存物種都有出現（現存 %d 種）" % alive_n)
	check(game._micro._eaten_total > 0, "看得到吞噬（%d 次）、分裂 %d 次" % [game._micro._eaten_total, game._micro._divided_total])
	await shot("g16_micro", 1)
	print("micro view ms/frame %.2f" % await fps())
	game._set_micro(false)
	print("planet tab ms/frame %.2f" % await fps())
	game._tabs.current_tab = 1
	print("observe tab ms/frame %.2f" % await fps())
	print("mem peak MB %.0f, video MB %.0f" % [Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	print("%d failed" % fails)
	quit(1 if fails else 0)
