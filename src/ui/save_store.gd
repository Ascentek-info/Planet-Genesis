class_name SaveStore
extends RefCounted
## 單一存檔槽。二進位、不允許物件（讀到被竄改的檔案也不會執行任何東西）；
## 先寫暫存檔再換名，並保留上一份 .bak，寫到一半斷電也不會毀掉存檔。

const MAGIC := "PGSAVE"
const VERSION := 1
static var dir := "user://saves"

static func path() -> String:
	return dir + "/slot1.save"

static func exists() -> bool:
	return FileAccess.file_exists(path()) or FileAccess.file_exists(path() + ".bak")

static func write(payload: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	var tmp := path() + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_pascal_string(MAGIC)
	f.store_32(VERSION)
	f.store_var(payload, false)
	var ok := f.get_error() == OK
	f.close()
	if not ok:
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(path()):
		DirAccess.remove_absolute(path() + ".bak")
		DirAccess.rename_absolute(path(), path() + ".bak")
	return DirAccess.rename_absolute(tmp, path()) == OK

## 讀不到或損毀時回傳空字典（主檔壞了會改試 .bak）。
static func read() -> Dictionary:
	for p in [path(), path() + ".bak"]:
		var d := _read_file(p)
		if not d.is_empty():
			return d
	return {}

static func _read_file(p: String, need_compatible := true) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null or f.get_length() < 12:
		return {}
	if f.get_pascal_string() != MAGIC or f.get_32() > VERSION:
		return {}
	var d: Variant = f.get_var(false)
	if not d is Dictionary or not d.has("world") or not World.valid_save(d.world):
		return {}
	if need_compatible and not World.compatible(d.world):
		return {}
	return d

## 有存檔，但規則版本太舊、無法接著玩。回傳該存檔的規則版本，否則空字串。
static func legacy_version() -> String:
	for p in [path(), path() + ".bak"]:
		var d := _read_file(p, false)
		if not d.is_empty() and not World.compatible(d.world):
			return str(d.world.rules.get("rules_version", "?"))
	return ""

## 主選單「繼續」卡片用的摘要。
static func info() -> Dictionary:
	var d := read()
	if d.is_empty():
		var old := legacy_version()
		return {"legacy": old} if old != "" else {}
	var st: Dictionary = d.world.state
	var alive := 0
	for s in st.species:
		if s.status == "alive":
			alive += 1
	return {"tick": st.tick, "alive": alive, "total": st.species.size(), "saved_at": d.get("saved_at", 0),
		"scenario": d.world.rules.scenarios[st.scenario].label if d.world.rules.scenarios.has(st.scenario) else "", "seed": st.seed}

static func remove() -> void:
	for p in [path(), path() + ".bak", path() + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
