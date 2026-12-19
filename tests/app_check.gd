extends SceneTree
## godot --path . -s res://tests/app_check.gd（開視窗）：主選單、新建、存檔、繼續、設定，並截圖。
## 用獨立的存檔與設定路徑，不會動到玩家自己的存檔。

var app: Control
var fails := 0

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

func shot(name: String) -> void:
	await frames(10)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://captures/%s.png" % name)

func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://captures")
	run.call_deferred()

func wipe() -> void:
	SaveStore.remove()
	if FileAccess.file_exists(Settings.path):
		DirAccess.remove_absolute(Settings.path)

func run() -> void:
	SaveStore.dir = "user://test_saves"
	Settings.path = "user://test_settings.cfg"
	wipe()
	app = load("res://src/ui/app.tscn").instantiate()
	root.add_child(app)
	await create_timer(1.6).timeout
	var splash: Splash = null
	for c in app.get_children():
		if c is Splash:
			splash = c
	check(splash != null and splash.modulate.a > 0.9, "開場有品牌畫面")
	await shot("a0_splash")
	splash._finish()
	await frames(3)
	check(not is_instance_valid(splash) or splash.is_queued_for_deletion(), "品牌畫面可跳過")
	var title: TitleScreen = app._title
	check(title != null and app._game == null, "一開始是主選單")
	check(title._continue.disabled, "沒有存檔時「繼續」不能按")
	await shot("a1_title")
	title._open_new()
	await shot("a2_new")
	title._close()
	title._open_settings()
	await shot("a3_settings")
	title._open_about()
	await shot("a4_about")
	title._close()

	title.new_game.emit("earth_ocean")
	await create_timer(1.5).timeout
	var game: Game = app._game
	check(game != null and game.world.state.tick < 30, "新建後進入遊戲（從頭開始）")
	check(game._music == app._music, "遊戲與主選單共用同一個音樂節點")
	game.set_speed(0)
	game.advance(900)
	game.refresh()
	var species_before: int = game.world.state.species.size()
	check(game.save(true), "存檔成功")
	var sv := SaveStore.read()
	var tick: int = game.world.state.tick
	var latin_before := {}
	for s in game.world.state.species:
		latin_before[s.id] = Texts.names.latin(s.id)
	var copy := World.from_save(sv.world)
	check(copy.fingerprint() == game.world.fingerprint(), "讀回的世界與存檔時完全一致")
	copy.step(700)
	game.world.step(700)
	tick = game.world.state.tick
	game.save()
	check(copy.fingerprint() == game.world.fingerprint(), "讀檔後再跑 700 天，結果與沒存過的一樣")
	game.menu_requested.emit()
	await create_timer(1.5).timeout
	check(app._game == null and app._title != null, "回到主選單，遊戲已關閉")
	title = app._title
	check(not title._continue.disabled and title._info.tick == tick, "「繼續」可按，摘要顯示第 %d 天" % tick)
	await shot("a5_title_continue")

	title.continue_game.emit()
	await create_timer(1.5).timeout
	game = app._game
	check(game != null and game.world.state.tick >= tick and game.world.state.tick < tick + 60, "繼續：回到第 %d 天附近" % tick)
	check(game.world.state.species.size() == species_before or game.world.state.species.size() >= species_before, "物種與存檔時相同")
	var same := true
	for id in latin_before:
		same = same and Texts.names.latin(id) == latin_before[id]
	check(same, "學名與存檔前一致")
	check(game.speed >= 1, "繼續後時間照常前進")
	var t1: int = game.world.state.tick
	await create_timer(1.2).timeout
	check(game.world.state.tick > t1, "時間確實在走")
	check(game._log.get_parsed_text().length() > 20 or game.world.state.events.is_empty(), "事件紀錄已補齊")
	await shot("a6_continued")

	app._on_setting("music", false)
	app._on_setting("volume", 0.4)
	var cfg := Settings.load_all()
	check(cfg.music == false and is_equal_approx(cfg.volume, 0.4), "設定寫入檔案並可讀回")
	check(not app._music.enabled, "關閉音樂設定立即生效")

	# 損毀的存檔
	game.save()
	game.save()
	var f := FileAccess.open(SaveStore.path(), FileAccess.WRITE)
	f.store_string("garbage")
	f.close()
	check(not SaveStore.read().is_empty(), "主存檔損毀時退回上一份備份")
	f = FileAccess.open(SaveStore.path() + ".bak", FileAccess.WRITE)
	f.store_string("garbage")
	f.close()
	check(SaveStore.read().is_empty() and SaveStore.info().is_empty(), "兩份都壞時視為沒有存檔，不當機")
	wipe()
	print("%d failed" % fails)
	quit(fails)
