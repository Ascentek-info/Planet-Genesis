class_name Metabolism
extends RefCounted
## 代謝類型的資料表（data/rules/sim_v1.json 的 metabolisms）。每種自營代謝有一個資源池，
## 池子大小由星球的基礎變數決定；異營者吃自營者。全部是遊戲設定，不代表真實生物學。

static var _info: Dictionary = {}

static func table() -> Dictionary:
	if _info.is_empty():
		_info = World.load_rules().metabolisms
	return _info

static func keys() -> Array:
	return table().keys()

static func label(k: String) -> String:
	return table().get(k, {}).get("label", k)

static func latin(k: String) -> String:
	return table().get(k, {}).get("latin", k)

static func desc(k: String) -> String:
	return table().get(k, {}).get("desc", "")

static func color(k: String) -> Color:
	var c: Array = table().get(k, {}).get("color", [1, 1, 1])
	return Color(c[0], c[1], c[2])

## 0–1：這顆星球能餵飽多少這種自營生物。異營者回傳 0（看自營者數量）。
static func potency(k: String, base: Dictionary, rules: Dictionary) -> float:
	var m: Dictionary = rules.metabolisms.get(k, {})
	var v := 0.0
	for key in m.get("weights", {}):
		v += m.weights[key] * base.get(key, 0.0)
	return clampf(v, 0.0, 1.0)

static func autotrophs(rules: Dictionary) -> Array:
	return rules.metabolisms.keys().filter(func(k): return not rules.metabolisms[k].get("heterotroph", false))
