class_name Threats
extends RefCounted
## 每顆星球自己的長期威脅（資料在 sim_v1.json 的 scenarios.*.threat）：
## 緩慢的漂移（內部熱衰退、恆星增亮）與隨機的耀斑風暴。玩家要用旋鈕去對抗。虛構的遊戲規則。

static func spec(world: Dictionary, rules: Dictionary) -> Dictionary:
	return rules.scenarios[world.scenario].get("threat", {})

static func apply(world: Dictionary, rules: Dictionary, rng: RandomNumberGenerator) -> void:
	var t := spec(world, rules)
	if t.is_empty():
		world.flare = 0.0
		return
	for d in t.get("drifts", []):
		world.base[d.key] = clampf(world.base[d.key] + d.per_day, 0.0, 1.0)
		if d.has("warn"):
			_warn(world, d.warn, world.base[d.key])
	var f: Dictionary = t.get("flares", {})
	if f.is_empty():
		world.flare = 0.0
		return
	world.flare *= f.decay
	if world.tick >= f.grace_years * rules.orbit.year_days and rng.randf() < 1.0 / (f.mean_years * rules.orbit.year_days):
		world.flare = minf(0.6, world.flare + f.strength)
		World.log_event(world, "threat", -1, -1, ["flare"])

## 越過警戒線時記一次；回到安全範圍（留一點餘裕）才重新武裝。
static func _warn(world: Dictionary, w: Dictionary, v: float) -> void:
	var code: String = w.code
	var hit: bool = v < w.below if w.has("below") else v > w.above
	var clear: bool = v > w.below + 0.05 if w.has("below") else v < w.above - 0.05
	if hit and not world.warned.get(code, false):
		world.warned[code] = true
		World.log_event(world, "threat", -1, -1, [code])
	elif clear:
		world.warned[code] = false
