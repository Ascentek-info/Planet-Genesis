class_name Settings
extends RefCounted
## 玩家設定：user://settings.cfg。與模擬無關。

const DEFAULTS := {"music": true, "volume": 0.8, "fullscreen": false, "meteors": true}
static var path := "user://settings.cfg"

static func load_all() -> Dictionary:
	var out := DEFAULTS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		for k in DEFAULTS:
			var v: Variant = cfg.get_value("game", k, DEFAULTS[k])
			if typeof(v) == typeof(DEFAULTS[k]):
				out[k] = v
	out.volume = clampf(out.volume, 0.0, 1.0)
	return out

static func save_all(values: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for k in DEFAULTS:
		cfg.set_value("game", k, values.get(k, DEFAULTS[k]))
	cfg.save(path)
