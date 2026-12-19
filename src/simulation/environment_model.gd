class_name EnvironmentModel
extends RefCounted
## 基礎變數 → 環境目標值；實際值每 tick 平滑逼近。

const KEYS := ["temperature", "water", "oxidation", "resource", "radiation", "ammonia_sea", "methane_sea", "solvent"]

## 公轉季節相位 -1（最遠、最冷）～ 1（最近、最熱）。軌道是虛構的遊戲規則。
static func season(tick: float, rules: Dictionary) -> float:
	return sin(TAU * fposmod(tick, rules.orbit.year_days) / rules.orbit.year_days)

## dust 是撞擊揚塵造成的降溫。
static func target(base: Dictionary, rules: Dictionary, tick := 0, dust := 0.0, flare := 0.0) -> Dictionary:
	var e: Dictionary = rules.environment
	var t := clampf(_linear(e.temperature, base) + rules.orbit.temperature_amplitude * season(tick, rules) - dust, 0, 1)
	var w: Dictionary = e.water
	# 內部熱很高時，冰層底下仍有液態水（冰下海洋）：用較高的「地下溫度」判斷液態。
	# 只會把冷的地表抬到液態水的範圍，不會讓本來就熱的星球更燙。
	var wet_t := maxf(t, minf(t + w.subsurface_gain * maxf(0.0, base.geoheat - w.subsurface_from), w.subsurface_cap))
	var liquid := clampf(inverse_lerp(w.freeze, w.liquid_from, wet_t), 0, 1) * clampf(inverse_lerp(w.boil, w.liquid_to, wet_t), 0, 1)
	var res: Dictionary = e.resource
	var mix := 0.0
	for k in res.weights:
		mix += res.weights[k] * base[k]
	var limit := 1.0
	for k in res.limiting:
		limit = minf(limit, base[k])
	var water := clampf(minf(base.hydrogen, base.oxygen) * w.gain, 0, 1) * liquid
	# 氨與甲烷也可以是液態（很冷的星球）。虛構設定：各有一段液態溫度範圍。
	var lw: Dictionary = e.liquid_windows
	var seas := {}
	for k in ["ammonia", "methane"]:
		var win: Dictionary = lw[k]
		seas[k] = clampf(base[k] * lw.gain, 0, 1) * clampf(inverse_lerp(win.freeze, win.liquid_from, t), 0, 1) * clampf(inverse_lerp(win.boil, win.liquid_to, t), 0, 1)
	var best := water
	for k in rules.solvents:
		var avail: float = water if k == "water" else seas[k]
		best = maxf(best, avail * rules.solvents[k].efficiency)
	return {
		"temperature": t,
		"water": water,
		"ammonia_sea": seas.ammonia, "methane_sea": seas.methane, "solvent": best,
		"oxidation": _linear(e.oxidation, base),
		"resource": clampf(lerpf(mix, limit, res.limiting_share), 0, 1),
		"radiation": clampf(_linear(e.radiation, base) + flare, 0, 1),
	}

static func _linear(spec: Dictionary, base: Dictionary) -> float:
	var v: float = spec.get("offset", 0.0)
	for k in spec:
		if k != "offset":
			v += spec[k] * base[k]
	return clampf(v, 0, 1)

static func approach(env: Dictionary, goal: Dictionary, alpha: float) -> void:
	for k in KEYS:
		env[k] = clampf(env[k] + alpha * (goal[k] - env[k]), 0, 1)
