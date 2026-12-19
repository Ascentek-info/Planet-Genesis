class_name App
extends Control
## 遊戲外殼：主選單 ⇄ 遊戲，淡入淡出，設定與存檔的出入口。
## 一個音樂節點在兩邊共用，切換畫面不斷音。

var settings: Dictionary
var _music := Music.new()
var _title: TitleScreen
var _game: Control
var _fade := ColorRect.new()
var _busy := false
var show_splash := true            # 開場品牌畫面；測試時關掉
var _skip_save := false          # 選了「退出（不存檔）」後，關閉視窗時也不存

func _ready() -> void:
	settings = Settings.load_all()
	theme = UIStyle.theme()
	add_child(_music)
	_apply_settings()
	_fade.color = UIStyle.BG
	_fade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_fade.mouse_filter = MOUSE_FILTER_IGNORE
	_fade.z_index = 100
	add_child(_fade)
	_show_title()
	_fade_to(0.0, 0.7)
	if show_splash and DisplayServer.get_name() != "headless":
		add_child(Splash.new())

func _apply_settings() -> void:
	_music.set_volume(settings.volume)
	_music.set_enabled(settings.music)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)

func _on_setting(key: String, value: Variant) -> void:
	settings[key] = value
	Settings.save_all(settings)
	_apply_settings()
	if _game != null and key == "meteors":
		_game._planet.meteors = value

func _show_title() -> void:
	_title = TitleScreen.new()
	_title.settings = settings
	add_child(_title)
	move_child(_title, 1)
	var info := SaveStore.info()
	_title.set_continue(info)
	var save := SaveStore.read()
	if save.is_empty():
		_title.set_backdrop(7, {"temperature": 0.52, "water": 0.7, "oxidation": 0.4}, 0.5)
	else:
		var st: Dictionary = save.world.state
		var photo := 0.0
		for s in st.species:
			if s.status == "alive" and s.genome.metabolism_type == "photo":
				photo += s.population
		_title.set_backdrop(int(st.seed), st.environment, clampf(photo / 24000.0, 0.0, 1.0))
	_title.continue_game.connect(func(): _enter(func(g): return g.load_save(SaveStore.read())))
	_title.new_game.connect(func(scenario): _enter(func(g): g.new_planet(scenario, randi() % 100000); return true))
	_title.setting_changed.connect(_on_setting)
	_title.delete_save.connect(func():
		SaveStore.remove()
		_title.set_continue({}))
	_title.quit_game.connect(func(): get_tree().quit())

## 淡出 → 建立遊戲並套用 setup → 淡入。setup 回傳 false 代表讀檔失敗，留在主選單。
func _enter(setup: Callable) -> void:
	if _busy:
		return
	_busy = true
	await _fade_to(1.0, 0.4)
	var game := Game.new()
	game.autostart = false
	game.autosave_enabled = true
	game.music_ext = _music
	game.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(game)
	game._planet.meteors = settings.meteors
	if not setup.call(game):
		game.queue_free()
		await _fade_to(0.0, 0.4)
		_busy = false
		return
	game.menu_requested.connect(_leave_game)
	game.quit_requested.connect(func(save_first: bool):
		if save_first:
			game.save()
		else:
			_skip_save = true
		get_tree().quit())
	game.music_toggled.connect(func(on): _on_setting("music", on))
	_game = game
	_title.queue_free()
	_title = null
	await _fade_to(0.0, 0.5)
	_busy = false

func _leave_game() -> void:
	if _busy or _game == null:
		return
	_busy = true
	_game.save()
	await _fade_to(1.0, 0.4)
	_game.queue_free()
	_game = null
	_show_title()
	await _fade_to(0.0, 0.5)
	_busy = false

func _fade_to(alpha: float, seconds: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, seconds)
	await tw.finished

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _game != null and not _skip_save:
		_game.save()
