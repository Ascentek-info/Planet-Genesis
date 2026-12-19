class_name World
extends RefCounted
## 世界狀態（純資料）與固定 tick。不依賴節點、畫面或 FPS。
## tick 內順序：套用干預 → 更新環境 → 族群 → 起源／突變／滅絕 → tick+1。

const RULES_PATH := "res://data/rules/sim_v1.json"

static func load_rules() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(RULES_PATH))

var rules: Dictionary
var state: Dictionary
var _rng := RandomNumberGenerator.new()

func _init(seed_value: int, scenario: String, custom_rules := {}) -> void:
	rules = custom_rules if not custom_rules.is_empty() else load_rules()
	var base := starting_base(rules, scenario, seed_value)
	_rng.seed = seed_value
	state = {
		"rules_version": rules.rules_version, "seed": seed_value, "scenario": scenario, "tick": 0,
		"base": base, "environment": EnvironmentModel.target(base, rules), "stable_ticks": 0,
		"species": [], "events": [], "next_species_id": 1, "pending": [], "history": [], "sequence": 0, "dust": 0.0, "last_impact": -1,
		"flare": 0.0, "warned": {}, "life_ticks": 0, "peak_alive": 0,
	}

## 固定情境直接抄；有 base_range 的情境依 seed 抽一組（用獨立亂數，不動演化的亂數序列）。
static func starting_base(rules: Dictionary, scenario: String, seed_value: int) -> Dictionary:
	var spec: Dictionary = rules.scenarios[scenario]
	if spec.has("base"):
		return spec.base.duplicate()
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, scenario])
	var out := {}
	for key in rules.base_variables:
		out[key] = snappedf(r.randf_range(spec.base_range[key][0], spec.base_range[key][1]), 0.01)
	return out

## 存檔：狀態、當時的規則與亂數狀態。讀回去後繼續跑，結果和沒存過一模一樣。
func to_save() -> Dictionary:
	return {"rules": rules, "state": state, "rng_seed": _rng.seed, "rng_state": _rng.state}

static func valid_save(d: Variant) -> bool:
	if not d is Dictionary:
		return false
	for k in ["rules", "state", "rng_seed", "rng_state"]:
		if not d.has(k):
			return false
	if not d.state is Dictionary or not d.rules is Dictionary:
		return false
	for k in ["seed", "scenario", "tick", "base", "environment", "species", "events", "pending", "history", "next_species_id", "dust"]:
		if not d.state.has(k):
			return false
	return d.rules.has("scenarios") and d.rules.scenarios.has(d.state.scenario)

## 存檔用的規則版本和目前不同（例如 sim-4）。檔案保留，但不能接著玩。
static func compatible(d: Dictionary) -> bool:
	return d.rules.get("rules_version", "") == load_rules().rules_version

static func from_save(d: Dictionary) -> World:
	var w := World.new(int(d.state.seed), d.state.scenario, d.rules)
	w.state = d.state
	w.state.merge({"flare": 0.0, "warned": {}, "life_ticks": 0, "peak_alive": 0}, false)
	w._rng.seed = d.rng_seed
	w._rng.state = d.rng_state
	return w

## 玩家干預：下一個 tick 開始時生效。回傳是否接受。
func intervene(key: String, delta: float) -> bool:
	if not key in state.base or not is_finite(delta):
		return false
	state.sequence += 1
	state.pending.append({"tick": state.tick, "sequence": state.sequence, "key": key, "delta": delta})
	return true

func step(ticks := 1) -> void:
	for i in ticks:
		for p in state.pending:
			state.base[p.key] = clampf(state.base[p.key] + p.delta, 0.0, 1.0)
			state.history.append(p)
			log_event(state, "intervention", -1, -1, [p.key, "up" if p.delta > 0 else "down"])
		state.pending.clear()
		state.dust *= rules.impact.dust_decay
		Threats.apply(state, rules, _rng)
		Impact.roll(state, rules, _rng)
		EnvironmentModel.approach(state.environment, EnvironmentModel.target(state.base, rules, state.tick, state.dust, state.flare), rules.environment.alpha)
		EvolutionEngine.update_populations(state, rules)
		EvolutionEngine.origin(state, rules, _rng)
		EvolutionEngine.speciate(state, rules, _rng)
		EvolutionEngine.extinctions(state, rules)
		var living := 0
		for s in state.species:
			if s.status == "alive":
				living += 1
		if living > 0:
			state.life_ticks += 1
		state.peak_alive = maxi(state.peak_alive, living)
		state.tick += 1

## 立刻撞一顆（測試用）。
func strike(major: bool) -> void:
	Impact.strike(state, rules, _rng, major)

func alive() -> Array:
	return state.species.filter(func(s): return s.status == "alive")

func fingerprint() -> String:
	return (var_to_str(state) + str(_rng.state)).sha256_text()

static func add_species(world: Dictionary, genome: Dictionary, parent_id: int, population: float) -> Dictionary:
	var s := {"id": world.next_species_id, "parent_id": parent_id, "genome": genome, "population": float(population),
		"peak": float(population), "origin_tick": world.tick, "extinction_tick": -1, "status": "alive", "low_ticks": 0}
	world.next_species_id += 1
	world.species.append(s)
	return s

static func log_event(world: Dictionary, type: String, species_id: int, related: int, reasons: Array) -> void:
	world.events.append({"id": world.events.size() + 1, "tick": world.tick, "type": type,
		"species_id": species_id, "related_species_id": related, "reason_codes": reasons})
