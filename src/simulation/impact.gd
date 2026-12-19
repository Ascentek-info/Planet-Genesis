class_name Impact
extends RefCounted
## 隕石撞擊：稀少事件。揚塵降溫、殺傷族群、帶來一種元素。虛構的遊戲規則。

static func roll(world: Dictionary, rules: Dictionary, rng: RandomNumberGenerator) -> void:
	var c: Dictionary = rules.impact
	var year: int = rules.orbit.year_days
	if world.tick < c.grace_years * year:
		return
	if world.last_impact >= 0 and world.tick - world.last_impact < c.cooldown_years * year:
		return
	# 冷卻期另外算，平均間隔才會是 mean_years。
	if rng.randf() < 1.0 / ((c.mean_years - c.cooldown_years) * year):
		strike(world, rules, rng, rng.randf() < c.major_share)

static func strike(world: Dictionary, rules: Dictionary, rng: RandomNumberGenerator, major: bool) -> void:
	var c: Dictionary = rules.impact
	var size := "major" if major else "minor"
	var p: Dictionary = c[size]
	var element: String = c.elements[rng.randi_range(0, c.elements.size() - 1)]
	world.last_impact = world.tick
	world.dust = minf(0.4, world.dust + p.dust)
	world.base[element] = clampf(world.base[element] + p.element, 0.0, 1.0)
	World.log_event(world, "impact", -1, -1, [size, element])
	for s in world.species:
		if s.status != "alive":
			continue
		var wipe: float = p.get("shell_wipe", p.wipe) if s.genome.shell else p.wipe
		wipe *= 1.0 - rules.ecology.impact_dormancy_shield * s.genome.dormancy   # 休眠孢子較能撐過撞擊
		if rng.randf() < wipe:
			s.status = "extinct"
			s.population = 0.0
			s.extinction_tick = world.tick
			World.log_event(world, "extinction", s.id, -1, ["impact"])
		else:
			s.population *= 1.0 - p.loss * rng.randf_range(0.6, 1.2)
