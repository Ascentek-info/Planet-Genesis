extends SceneTree
## godot --headless -s res://tools/sim_report.gd [-- seed years]  → docs/P1_REPORT.md

const REASONS := {"too_hot": "太熱", "too_cold": "太冷", "oxidation": "氧化過強", "radiation": "輻射", "dry": "缺水", "starved": "資源耗盡", "outcompeted": "競爭失利", "impact": "隕石撞擊", "major": "大", "minor": "小"}
const META := {"chemo": "化能", "photo": "光能", "hetero": "異營"}
var out := PackedStringArray()

func line(s := "") -> void:
	out.append(s)

func table(w: World, label: String) -> void:
	var meta := {}
	for k in Metabolism.keys():
		meta[k] = 0
	var total := 0.0
	var warm := 0.0
	for s in w.alive():
		warm += s.genome.thermal_optimum * s.population
		meta[s.genome.metabolism_type] += 1
		total += s.population
	var spec: Array = w.state.events.filter(func(e): return e.type == "speciation")
	var dead: Array = w.state.events.filter(func(e): return e.type == "extinction")
	var why := {}
	for e in dead:
		var name: String = REASONS[e.reason_codes[0]]
		why[name] = why.get(name, 0) + 1
	var env: Dictionary = w.state.environment
	var shapes := {"sphere": 0, "long": 0, "segmented": 0}
	for s in w.alive():
		shapes[Genome.family(s.genome)] += 1
	line("| %s | %d | %.2f / %.2f / %.2f | %d（%s） | %d/%d/%d | %.0f | %s | %d | %s |" % [label, w.state.tick / 365,
		env.temperature, env.water, env.radiation, w.alive().size(), "　".join(meta.keys().filter(func(k): return meta[k] > 0).map(func(k): return "%s%d" % [Metabolism.label(k), meta[k]])),
		shapes.sphere, shapes.long, shapes.segmented, total, "%.2f" % (warm / total) if total > 0 else "—", spec.size(), str(why) if not why.is_empty() else "無"])

func header() -> void:
	line("| 情境 | 年 | 溫度/水/輻射 | 現存物種 | 球/長/節 | 總族群 | 偏好溫度 | 分化 | 滅絕原因 |")
	line("|---|---|---|---|---|---|---|---|---|")

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var seed_value := int(args[0]) if args.size() > 0 else 1
	var years := int(args[1]) if args.size() > 1 else 40
	line("# P1 模擬報告（seed %d，1 tick = 1 天）" % seed_value)
	line("由 `tools/sim_report.gd` 產生。數值是遊戲參數，不代表真實科學。")
	line()
	line("## 三種初始情境，不干預")
	header()
	for scenario in ["earth_ocean", "hot_mineral", "frozen"]:
		var w := World.new(seed_value, scenario)
		var done := 0
		for y in [3, 10, years]:
			w.step(y * 365 - done)
			done = y * 365
			table(w, w.rules.scenarios[scenario].label)
	line()
	line("## 干預：冰封星球 → 第 2 年加熱 → 第 20 年極端加熱 → 第 30 年降溫")
	header()
	var w := World.new(seed_value, "frozen")
	w.step(2 * 365)
	table(w, "冰封")
	w.intervene("starlight", 0.4)
	w.step(18 * 365)
	table(w, "加熱後")
	w.intervene("starlight", 0.5)
	w.step(10 * 365)
	table(w, "極端加熱後")
	w.intervene("starlight", -0.5)
	w.step(20 * 365)
	table(w, "降溫後")
	line()
	line("### 事件節錄（前 14 筆）")
	for e in w.state.events.slice(0, 14):
		var kind: String = {"origin": "生命起源", "speciation": "分化", "extinction": "滅絕", "intervention": "干預", "impact": "隕石撞擊"}[e.type]
		var who := "" if e.species_id < 0 else " #%d" % e.species_id
		var from := "" if e.related_species_id < 0 else "（親代 #%d）" % e.related_species_id
		var codes: Array = e.reason_codes.map(func(c): return REASONS.get(c, META.get(c, c)))
		line("- 第 %d 天　%s%s%s　%s" % [e.tick, kind, who, from, " ".join(PackedStringArray(codes))])
	var f := FileAccess.open("res://docs/P1_REPORT.md", FileAccess.WRITE)
	f.store_string("\n".join(out) + "\n")
	f.close()
	print("\n".join(out))
	quit()
