class_name Genome
extends RefCounted
## 純資料：不依賴任何節點、UI 或渲染。所有範圍來自 data/rules。

const RULES_PATH := "res://data/rules/genome_v1.json"
static var _rules: Dictionary = {}

static func rules() -> Dictionary:
	if _rules.is_empty():
		_rules = JSON.parse_string(FileAccess.get_file_as_string(RULES_PATH))
	return _rules

static func genes() -> Array:
	return rules()["genes"]

static func create(lineage_seed: int, overrides := {}) -> Dictionary:
	var g := {"lineage_seed": lineage_seed}
	for spec in genes():
		g[spec.key] = overrides.get(spec.key, spec.default)
	return validate(g)

static func validate(source: Dictionary) -> Dictionary:
	var g := {"lineage_seed": int(source.get("lineage_seed", 0))}
	for spec in genes():
		var v: Variant = source.get(spec.key, spec.default)
		match spec.type:
			"float":
				var f := float(v)
				if is_nan(f) or is_inf(f):
					f = float(spec.default)
				g[spec.key] = fposmod(f, 1.0) if spec.get("wrap", false) else clampf(f, spec.min, spec.max)
			"int":
				g[spec.key] = clampi(int(v), int(spec.min), int(spec.max))
			"bool":
				g[spec.key] = bool(v)
			"enum":
				g[spec.key] = v if v in spec.values else spec.default
	return g

static func random(seed_value: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	var family := r.randi_range(0, 2)  # 球形、長形、分節，平均抽樣
	var o := {
		"chemistry_type": "silicon_speculative" if r.randf() < 0.12 else "carbon",
		"body_size": r.randf(), "symmetry": [0, 0, 2, 3, 4, 5, 6][r.randi_range(0, 6)],
		"shell": r.randf() < 0.25, "transparency": r.randf_range(0.0, 0.8),
		"luminescence": r.randf(), "hue": r.randf(),
		"metabolism_type": ["chemo", "photo", "methano", "thermo", "radio", "litho", "hetero"][r.randi_range(0, 6)],
		"thermal_optimum": r.randf(), "thermal_tolerance": r.randf_range(0.05, 0.5),
		"oxidation_tolerance": r.randf(), "reproduction_rate": r.randf_range(0.05, 0.8),
		"dormancy": r.randf() * 0.6, "symbiosis": r.randf() * 0.6,
	}
	match family:
		0:
			o.merge({"elongation": r.randf_range(1.0, 1.2), "segment_count": 1, "appendage_count": r.randi_range(0, 40)})
		1:
			o.merge({"elongation": r.randf_range(1.6, 2.6), "segment_count": 1, "appendage_count": r.randi_range(1, 4)})
		2:
			o.merge({"elongation": r.randf_range(1.0, 1.5), "segment_count": r.randi_range(3, 8), "appendage_count": r.randi_range(0, 8)})
	return create(seed_value, o)

static func family(g: Dictionary) -> String:
	if g.segment_count >= 2:
		return "segmented"
	return "long" if g.elongation >= 1.4 else "sphere"

## 回傳新的子代；親代不會被修改。改 2～4 個可突變基因，至少一個看得出來。
static func mutate(parent: Dictionary, mutation_seed: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([mutation_seed, JSON.stringify(parent)])
	var child := parent.duplicate()
	var visual := genes().filter(func(s): return s.mutable and s.visual)
	var all := genes().filter(func(s): return s.mutable)
	var picks := [visual[r.randi_range(0, visual.size() - 1)]]
	var total := r.randi_range(2, 4)
	while picks.size() < total:
		var s: Dictionary = all[r.randi_range(0, all.size() - 1)]
		if not s in picks:
			picks.append(s)
	for spec in picks:
		var k: String = spec.key
		var dir := 1.0 if r.randf() < 0.5 else -1.0
		match spec.type:
			"bool":
				child[k] = not child[k]
			"int", "float":
				var amount: float = spec.step * (r.randf_range(0.6, 1.4) if spec.type == "float" else 1.0)
				if not spec.get("wrap", false) and (child[k] + dir * amount > spec.max or child[k] + dir * amount < spec.min):
					dir = -dir
				child[k] = child[k] + (dir * amount if spec.type == "float" else int(dir * amount))
	return validate(child)

static func differences(a: Dictionary, b: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for spec in genes():
		var k: String = spec.key
		if a[k] != b[k]:
			var fmt := func(v): return "%.2f" % v if v is float else str(v)
			out.append("%s %s → %s" % [spec.label, fmt.call(a[k]), fmt.call(b[k])])
	return out

static func to_json(g: Dictionary) -> String:
	return JSON.stringify({"schema_version": 1, "rules_version": rules().rules_version, "genome": g}, "  ")

static func from_json(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	var data: Variant = json.data
	if not data is Dictionary or data.get("schema_version") != 1.0 or not data.get("genome") is Dictionary:
		return {}
	return validate(data.genome)

## 音型：節數決定音數、體型決定音區、lineage_seed 決定走向，親子因此相似。
static func motif(g: Dictionary) -> PackedInt32Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(g.lineage_seed)
	var n: int = clampi(g.segment_count if g.segment_count > 1 else 4, 3, 8)
	var v: int = 11 - int(round(g.body_size * 6.0))
	var out := PackedInt32Array()
	for i in n:
		v += r.randi_range(-2, 2)
		out.append(v)
	return out
