class_name EvolutionEngine
extends RefCounted
## 適應度、族群、起源、突變、滅絕。只讀寫 World 的資料。

static func _bell(x: float, width: float) -> float:
	var v := x / maxf(width, 0.001)
	return exp(-v * v)

## 各環境因子 0–1；相乘即適應度。最低者用來解釋事件原因。
static func factors(g: Dictionary, env: Dictionary, rules: Dictionary) -> Dictionary:
	var c: Dictionary = rules.costs
	var m: Dictionary = rules.metabolisms.get(g.metabolism_type, {})
	var rad: float = env.radiation * ((1.0 - c.shell_radiation_block) if g.shell else 1.0)
	rad *= 1.0 - m.get("radiation_block", 0.0)
	var temp_key := "too_hot" if env.temperature > g.thermal_optimum else "too_cold"
	return {
		temp_key: _bell(env.temperature - g.thermal_optimum, g.thermal_tolerance * m.get("thermal_widen", 1.0)),
		"oxidation": _bell(maxf(0.0, env.oxidation - g.oxidation_tolerance), c.oxidation_width),
		"radiation": _bell(maxf(0.0, rad - c.radiation_limit), c.radiation_width),
		"dry": clampf(solvent_for(g, env, rules) / 0.5, 0, 1),
	}

## 這個物種的溶劑目前有多少（含效率折扣）。
static func solvent_for(g: Dictionary, env: Dictionary, rules: Dictionary) -> float:
	var sv: Dictionary = rules.solvents[g.solvent]
	return env[sv.env] * sv.efficiency

static func fitness(g: Dictionary, env: Dictionary, rules: Dictionary) -> float:
	var f := 1.0
	for v in factors(g, env, rules).values():
		f *= v
	return f

static func worst_factor(g: Dictionary, env: Dictionary, rules: Dictionary) -> String:
	var all := factors(g, env, rules)
	var best := ""
	var low := 2.0
	for k in all:
		if all[k] < low:
			low = all[k]
			best = k
	return best if low < 0.7 else "outcompeted"

## 每個代謝類型一個資源池，同池物種共用容量。
static func capacities(world: Dictionary, rules: Dictionary) -> Dictionary:
	var env: Dictionary = world.environment
	var base: Dictionary = world.base
	var k: float = rules.population.capacity * env.solvent * env.resource
	var autotrophs := 0.0
	for s in world.species:
		if s.status == "alive" and not rules.metabolisms[s.genome.metabolism_type].get("heterotroph", false):
			autotrophs += s.population
	var out := {}
	for key in rules.metabolisms:
		out[key] = autotrophs * rules.population.hetero_share if rules.metabolisms[key].get("heterotroph", false) \
			else k * Metabolism.potency(key, base, rules)
	return out

## 用同一份快照算出所有物種的下一步族群，順序不影響結果。
static func update_populations(world: Dictionary, rules: Dictionary) -> void:
	var p: Dictionary = rules.population
	var c: Dictionary = rules.costs
	var e: Dictionary = rules.ecology
	var cap := capacities(world, rules)
	var prey := 0.0       # 自營者總量
	var grazers := 0.0    # 異營者總量
	var totals := {}
	for key in rules.metabolisms:
		totals[key] = 0.0
	for s in world.species:
		if s.status == "alive":
			totals[s.genome.metabolism_type] += s.population
			if rules.metabolisms[s.genome.metabolism_type].get("heterotroph", false):
				grazers += s.population
			else:
				prey += s.population
	var graze_rate: float = e.grazing * grazers / (prey + 1.0)    # 異營者越多，自營者被吃得越兇
	var community := prey + grazers
	for s in world.species:
		if s.status != "alive":
			continue
		var g: Dictionary = s.genome
		var pool: String = g.metabolism_type
		var f := fitness(g, world.environment, rules)
		var r: float = (p.birth_base + p.birth_scale * g.reproduction_rate) * (1.0 - c.size_birth * g.body_size)
		r *= 1.0 - c.elongation_birth * (g.elongation - 1.0)
		r *= 1.0 - c.segment_birth * (g.segment_count - 1)
		if g.shell:
			r *= c.shell_birth
		r *= 1.0 - e.dormancy_birth_cost * g.dormancy             # 休眠要付出繁殖的代價
		# 共生：身邊有「別種代謝」的夥伴時繁殖變快，夥伴不在了就吃虧。
		var partners := clampf((community - totals[pool]) / e.symbiosis_scale, 0.0, 1.0)
		r *= 1.0 + e.symbiosis_boost * g.symbiosis * partners
		var compete: float = 1.0 + c.size_compete * g.body_size + (c.appendage_compete if g.appendage_count > 0 else 0.0) \
			+ c.elongation_compete * (g.elongation - 1.0) + c.segment_compete * (g.segment_count - 1)
		var load: float = s.population + p.cross_competition * (totals[pool] - s.population)
		var crowd: float = load / maxf(cap[pool] * compete, 1.0)
		var births: float = s.population * r * f
		var eaten := 0.0
		if not rules.metabolisms[pool].get("heterotroph", false):
			eaten = graze_rate * (1.0 - e.shell_guard * (1.0 if g.shell else 0.0))
		var deaths: float = s.population * (r * crowd + p.death
			+ p.stress * (1.0 - f) * (1.0 - f) * (1.0 - e.dormancy_shield * g.dormancy)   # 休眠讓惡劣環境的傷害變小
			+ c.appendage_death * g.appendage_count / 40.0 + eaten
			+ e.symbiosis_need * g.symbiosis * (1.0 - partners))
		s.population = clampf(s.population + births - deaths, 0.0, p.max)
		s.peak = maxf(s.peak, s.population)

static func origin(world: Dictionary, rules: Dictionary, rng: RandomNumberGenerator) -> void:
	var o: Dictionary = rules.origin
	var env: Dictionary = world.environment
	var suitable: bool = env.solvent >= o.min_water and env.resource >= o.min_resource \
		and env.temperature >= o.min_temperature and env.temperature <= o.max_temperature and env.radiation <= o.max_radiation
	world.stable_ticks = world.stable_ticks + 1 if suitable else 0
	if world.species.any(func(s): return s.status == "alive"):
		return
	if world.stable_ticks < o.stable_ticks or rng.randf() >= o.chance:
		return
	var base: Dictionary = world.base
	# 第一個生命的能量來源：依各資源池的大小抽籤（只用一次亂數）。
	var pools := {}
	var total := 0.0
	for key in Metabolism.autotrophs(rules):
		pools[key] = Metabolism.potency(key, base, rules)
		total += pools[key]
	var pick := rng.randf() * total
	var first := "photo"
	for key in pools:
		first = key
		pick -= pools[key]
		if pick < 0.0:
			break
	var first_solvent := "water"      # 起源於當下最充足的液態溶劑
	var best_avail := -1.0
	for sk in rules.solvents:
		var av: float = env[rules.solvents[sk].env] * rules.solvents[sk].efficiency
		if av > best_avail + 0.0001:
			best_avail = av
			first_solvent = sk
	var g := Genome.create(rng.randi() % 1000000, {
		"solvent": first_solvent,
		"metabolism_type": first,
		"body_size": rng.randf_range(0.1, 0.35), "appendage_count": 0, "luminescence": 0.15,
		"elongation": rng.randf_range(1.0, 1.5), "hue": rng.randf(), "reproduction_rate": rng.randf_range(0.3, 0.5),
		"thermal_optimum": env.temperature + rng.randf_range(-0.06, 0.06), "thermal_tolerance": 0.2,
		"oxidation_tolerance": env.oxidation + 0.1,
	})
	var s := World.add_species(world, g, -1, o.population)
	World.log_event(world, "origin", s.id, -1, [g.metabolism_type])

static func env_avail(solvent: String, env: Dictionary, rules: Dictionary) -> float:
	return env[rules.solvents[solvent].env] * rules.solvents[solvent].efficiency

static func distance(a: Dictionary, b: Dictionary) -> float:
	var d := 0.0
	for spec in Genome.genes():
		var k: String = spec.key
		if a[k] == b[k]:
			continue
		match spec.type:
			"float", "int":
				var diff: float = absf(a[k] - b[k])
				if spec.get("wrap", false):
					diff = minf(diff, 1.0 - diff)
				d += diff / spec.step
			_:
				d += 2.0
	return d

static func speciate(world: Dictionary, rules: Dictionary, rng: RandomNumberGenerator) -> void:
	var m: Dictionary = rules.mutation
	var alive: Array = world.species.filter(func(s): return s.status == "alive")
	var count := alive.size()
	for parent in alive:
		if parent.population < m.min_population:
			continue
		if rng.randf() >= m.chance * (1.0 + m.radiation_boost * world.environment.radiation):
			continue
		if count >= m.max_active:
			return
		var child := Genome.mutate(parent.genome, rng.randi())
		if rng.randf() < m.metabolism_shift:
			# 只會轉向這顆星球上吃得飽的能量來源，或轉成異營。
			var others: Array = rules.metabolisms.keys().filter(func(v):
				return v != child.metabolism_type and (rules.metabolisms[v].get("heterotroph", false)
					or Metabolism.potency(v, world.base, rules) >= rules.min_pool_for_shift))
			if not others.is_empty():
				# 吃得越飽的能量來源越容易被轉向（異營固定給一份中等權重）。
				var weights: Array = others.map(func(v): return 0.5 if rules.metabolisms[v].get("heterotroph", false) \
					else Metabolism.potency(v, world.base, rules))
				var total := 0.0
				for w in weights:
					total += w
				var pick := rng.randf() * total
				var chosen: String = others[0]
				for i in others.size():
					chosen = others[i]
					pick -= weights[i]
					if pick < 0.0:
						break
				child.metabolism_type = chosen
		if rng.randf() < m.solvent_shift:
			# 罕見：改用另一種溶劑，但只會轉向這顆星球上真的有的。
			var liquids: Array = rules.solvents.keys().filter(func(v): return v != child.solvent \
				and env_avail(v, world.environment, rules) >= 0.35)
			if not liquids.is_empty():
				child.solvent = liquids[rng.randi_range(0, liquids.size() - 1)]
		if distance(parent.genome, child) < m.min_distance or fitness(child, world.environment, rules) < m.min_fitness:
			continue
		var founders := minf(m.founders, parent.population * 0.3)
		parent.population -= founders
		var s := World.add_species(world, child, parent.id, founders)
		World.log_event(world, "speciation", s.id, parent.id,
			[child.metabolism_type] if child.metabolism_type != parent.genome.metabolism_type else [])
		count += 1

## 目前的啃食壓力，以及族群最大的異營者（被吃掉的物種會記成「被它吞噬」）。
static func graze_info(world: Dictionary, rules: Dictionary) -> Dictionary:
	var prey := 0.0
	var grazers := 0.0
	var top := -1
	var top_pop := 0.0
	for s in world.species:
		if s.status != "alive":
			continue
		if rules.metabolisms[s.genome.metabolism_type].get("heterotroph", false):
			grazers += s.population
			if s.population > top_pop:
				top_pop = s.population
				top = s.id
		else:
			prey += s.population
	return {"rate": rules.ecology.grazing * grazers / (prey + 1.0), "top": top}

static func extinctions(world: Dictionary, rules: Dictionary) -> void:
	for s in world.species:
		if s.status != "alive":
			continue
		s.low_ticks = s.low_ticks + 1 if s.population < rules.extinction.threshold else 0
		if s.low_ticks >= rules.extinction.ticks:
			var reason := worst_factor(s.genome, world.environment, rules)
			var eaten_by := -1
			if reason == "outcompeted" and not rules.metabolisms[s.genome.metabolism_type].get("heterotroph", false):
				var gi := graze_info(world, rules)
				var guard: float = 1.0 - rules.ecology.shell_guard * (1.0 if s.genome.shell else 0.0)
				if gi.top > 0 and gi.rate * guard > rules.population.death * 1.5:
					reason = "eaten"            # 啃食是主要的死因：被異營者吞噬
					eaten_by = gi.top
			if reason == "outcompeted" and capacities(world, rules)[s.genome.metabolism_type] < 50.0:
				reason = "starved"
			s.status = "extinct"
			s.population = 0.0
			s.extinction_tick = world.tick
			World.log_event(world, "extinction", s.id, eaten_by, [reason])
