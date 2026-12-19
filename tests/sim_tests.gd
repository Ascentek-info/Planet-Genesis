extends SceneTree
## godot --headless -s res://tests/sim_tests.gd

var fails := 0
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL: " + what)

func valid(w: World) -> bool:
	var ids := {}
	for s in w.state.species:
		if ids.has(s.id) or not is_finite(s.population) or s.population < 0:
			return false
		# 親代必須先出現（因此系譜不可能有循環）
		if s.parent_id != -1 and not (ids.has(s.parent_id) and s.parent_id < s.id):
			return false
		if Genome.validate(s.genome) != s.genome:
			return false
		ids[s.id] = true
	for v in w.state.environment.values() + w.state.base.values():
		if not (v >= 0.0 and v <= 1.0):
			return false
	return true

func run(seed_value: int, scenario: String, ticks: int) -> World:
	var w := World.new(seed_value, scenario)
	for i in ticks / 500:
		w.step(500)
		check(valid(w), "%s seed %d tick %d 狀態合法" % [scenario, seed_value, w.state.tick])
	return w

func count(w: World, type: String) -> int:
	return w.state.events.filter(func(e): return e.type == type).size()

func _init() -> void:
	var a := run(1, "earth_ocean", 6000)
	var b := run(1, "earth_ocean", 6000)
	check(a.fingerprint() == b.fingerprint(), "同 seed 重播一致")
	check(a.fingerprint() != run(2, "earth_ocean", 6000).fingerprint(), "不同 seed 不同結果")

	var c := World.new(1, "earth_ocean")
	for i in 6000:
		c.step()
	check(c.fingerprint() == a.fingerprint(), "逐格推進與批次推進一致")

	# 同 seed 與同樣的干預序列可重播；干預時機不同結果不同
	var scripted := func(at: int) -> World:
		var w := World.new(5, "earth_ocean")
		w.step(at)
		w.intervene("starlight", 0.25)
		w.step(8000 - at)
		return w
	check(scripted.call(3000).fingerprint() == scripted.call(3000).fingerprint(), "含干預的重播一致")
	check(scripted.call(3000).fingerprint() != scripted.call(3500).fingerprint(), "干預時機影響結果")

	var w := World.new(1, "earth_ocean")
	check(not w.intervene("gravity", 0.1) and not w.intervene("carbon", NAN), "重力不可干預、拒絕 NaN")
	w.intervene("carbon", 5.0)
	var before: float = w.state.environment.temperature
	w.step()
	check(w.state.base.carbon == 1.0, "干預值夾在 0–1")
	check(absf(w.state.environment.temperature - before) < 0.01, "環境不會瞬間跳變")

	for seed_value in [1, 2, 3, 4, 5]:
		var frozen := run(seed_value, "frozen", 8000)
		check(frozen.state.species.is_empty(), "冰封環境不產生生命 seed %d" % seed_value)
		var earth := run(seed_value, "earth_ocean", 8000)
		var hot := run(seed_value, "hot_mineral", 8000)
		check(count(earth, "origin") >= 1 and count(hot, "origin") >= 1, "適宜環境有起源 seed %d" % seed_value)
		check(count(earth, "speciation") >= 1 and count(hot, "speciation") >= 1, "有分化 seed %d" % seed_value)
		var mean := func(x: World) -> float:
			var total := 0.0
			var weight := 0.0
			for s in x.alive():
				total += s.genome.thermal_optimum * s.population
				weight += s.population
			return total / maxf(weight, 1.0)
		check(mean.call(hot) > mean.call(earth) + 0.08, "高溫星球的生命偏好較高溫 seed %d（%.2f vs %.2f）" % [seed_value, mean.call(hot), mean.call(earth)])

	# 公轉季節：一年內溫度起伏、隔年重複；振幅 0 時不起伏
	var swing := func(amplitude: float) -> Array:
		var rules := World.load_rules()
		rules.orbit.temperature_amplitude = amplitude
		rules.scenarios.earth_ocean.erase("threat")   # 恆星增亮會讓溫度逐年漂移，這裡只看季節
		var x := World.new(1, "earth_ocean", rules)
		x.step(730)
		var temps: Array = []
		for i in 730:
			x.step()
			temps.append(x.state.environment.temperature)
		return temps
	var seasonal: Array = swing.call(0.08)
	var flat: Array = swing.call(0.0)
	check(seasonal.max() - seasonal.min() > 0.08, "季節造成溫度起伏 %.3f" % (seasonal.max() - seasonal.min()))
	check(absf(seasonal[0] - seasonal[365]) < 0.001, "隔年同一天溫度相同")
	check(flat.max() - flat.min() < 0.001, "振幅 0 不起伏")

	# 隕石：稀少、可重播；大撞擊造成大量滅絕、降溫並帶來元素
	var impacts := 0
	var majors := 0
	for seed_value in 4:
		var x := World.new(seed_value, "frozen")
		x.step(1000 * 365)
		var hits: Array = x.state.events.filter(func(e): return e.type == "impact")
		impacts += hits.size()
		majors += hits.filter(func(e): return e.reason_codes[0] == "major").size()
		for i in range(1, hits.size()):
			check(hits[i].tick - hits[i - 1].tick >= 50 * 365, "兩次撞擊至少隔 50 年")
	print("4000 年撞擊 %d 次，其中大撞擊 %d" % [impacts, majors])
	check(impacts >= 8 and impacts <= 35, "4000 年撞擊次數合理 %d（大 %d）" % [impacts, majors])
	var hit := World.new(1, "earth_ocean")
	hit.step(8 * 365)
	var living := hit.alive().size()
	var temp: float = hit.state.environment.temperature
	var elements: float = 0.0
	for k in hit.rules.impact.elements:
		elements += hit.state.base[k]
	hit.strike(true)
	check(living > 5 and hit.alive().size() < living * 0.75, "大撞擊造成大滅絕 %d → %d" % [living, hit.alive().size()])
	hit.step(120)
	var calm := World.new(1, "earth_ocean")
	calm.step(hit.state.tick)
	var cold: float = calm.state.environment.temperature - hit.state.environment.temperature
	check(cold > 0.1, "撞擊後比沒撞的同一天冷 %.2f（撞前 %.2f）" % [cold, temp])
	var after: float = 0.0
	for k in hit.rules.impact.elements:
		after += hit.state.base[k]
	check(after > elements, "帶來元素")
	check(valid(hit), "撞擊後狀態合法")

	# 隨機星球：同 seed 相同、不同 seed 不同、數值在範圍內，且多數能長出生命
	check(World.new(9, "random").state.base == World.new(9, "random").state.base, "隨機星球可重現")
	check(World.new(9, "random").state.base != World.new(10, "random").state.base, "不同 seed 不同星球")
	var living_worlds := 0
	for seed_value in 12:
		var x := World.new(seed_value, "random")
		x.step(3000)
		check(valid(x), "隨機星球狀態合法 %d" % seed_value)
		if not x.state.species.is_empty():
			living_worlds += 1
	print("隨機星球 12 顆中有 %d 顆自己長出生命" % living_worlds)
	check(living_worlds >= 4, "隨機星球不會幾乎全是死星")

	# 解凍後出現生命；烤熱後滅絕並保留歷史
	var thaw := World.new(3, "frozen")
	thaw.step(1000)
	thaw.intervene("starlight", 0.4)
	thaw.step(4000)
	check(not thaw.alive().is_empty(), "解凍後產生生命")
	var total_before: int = thaw.state.species.size()
	thaw.intervene("starlight", 1.0)
	thaw.step(3000)
	check(thaw.alive().is_empty(), "極端高溫造成全滅")
	check(thaw.state.species.size() >= total_before and count(thaw, "extinction") == thaw.state.species.size(), "滅絕物種保留在系譜")
	var reasons := {}
	for e in thaw.state.events:
		if e.type == "extinction":
			reasons[e.reason_codes[0]] = true
	check(reasons.has("too_hot") or reasons.has("dry") or reasons.has("radiation"), "滅絕原因可解釋 %s" % str(reasons.keys()))

	# 資源共用：同池總量不超過容量太多
	for s in a.alive():
		var cap: float = EvolutionEngine.capacities(a.state, a.rules)[s.genome.metabolism_type]
		check(s.population <= cap * 1.6 + 1.0, "物種 %d 族群 %.0f 未超過資源池 %.0f" % [s.id, s.population, cap])


	# sim-5：新星球、新代謝、新旋鈕
	check(World.load_rules().rules_version == "sim-9", "規則版本 sim-9")
	var share := func(x: World, key: String) -> float:
		var part := 0.0
		var all := 0.0
		for s in x.alive():
			all += s.population
			if s.genome.metabolism_type == key:
				part += s.population
		return part / maxf(all, 1.0)
	var ice_photo := 0.0
	var earth_photo := 0.0
	var dwarf_radio := 0.0
	var earth_radio := 0.0
	var ice_thermo := 0.0
	var earth_thermo := 0.0
	for seed_value in [1, 2, 3, 4]:
		for sc in ["ice_ocean", "sulfur_cloud", "red_dwarf"]:
			var x := run(seed_value, sc, 8000)
			check(count(x, "origin") >= 1, "新星球有起源 %s seed %d" % [sc, seed_value])
		var ice := run(seed_value, "ice_ocean", 8000)
		var earth2 := run(seed_value, "earth_ocean", 20000)
		var dwarf := run(seed_value, "red_dwarf", 20000)
		check(ice.state.environment.temperature < 0.3 and ice.state.environment.water > 0.5, "冰下海洋：地表冷、地下有水 seed %d" % seed_value)
		ice_photo += share.call(ice, "photo")
		earth_photo += share.call(earth2, "photo")
		ice_thermo += share.call(ice, "thermo")
		earth_thermo += share.call(earth2, "thermo")
		dwarf_radio += share.call(dwarf, "radio")
		earth_radio += share.call(earth2, "radio")
	check(ice_photo < earth_photo * 0.5, "冰下海洋幾乎沒有光合生物（%.2f vs %.2f）" % [ice_photo, earth_photo])
	check(ice_thermo > earth_thermo, "冰下海洋偏地熱生物（%.2f vs %.2f）" % [ice_thermo, earth_thermo])
	check(dwarf_radio > earth_radio, "紅矮星偏嗜輻射生物（%.2f vs %.2f）" % [dwarf_radio, earth_radio])
	var kinds := {}
	for seed_value in [1, 2, 3, 4, 5, 6]:
		for s in run(seed_value, "earth_ocean", 8000).state.species:
			kinds[s.genome.metabolism_type] = true
	check(kinds.size() >= 5, "演化中出現多種代謝 %s" % str(kinds.keys()))
	# 內部熱只在很高時才讓冰層底下有水：一般冰封星球仍不會
	var warm_frozen := World.new(1, "frozen")
	warm_frozen.intervene("geoheat", 0.1)
	warm_frozen.step(3000)
	var vent := World.new(1, "frozen")
	vent.intervene("geoheat", 0.85)
	vent.step(3000)
	check(vent.state.environment.water > 0.5, "內部熱拉高後冰下出現液態水 %.2f" % vent.state.environment.water)
	check(warm_frozen.state.environment.water < vent.state.environment.water - 0.25, "少量內部熱不夠，要很高才有冰下海 %.2f" % warm_frozen.state.environment.water)
	# 舊規則存檔：被辨認為不相容，不會被誤讀
	var old_save := World.new(1, "earth_ocean").to_save()
	old_save.rules.rules_version = "sim-4"
	check(World.valid_save(old_save) and not World.compatible(old_save), "舊規則存檔被標為不相容")


	# sim-6：星球威脅、休眠孢子、捕食、存續計分
	var ice_threat := World.new(2, "ice_ocean")
	ice_threat.step(45 * 365)
	check(ice_threat.state.base.geoheat < 0.55 and ice_threat.state.events.any(func(e): return e.type == "threat" and e.reason_codes[0] == "geoheat_low"), "冰下海洋：內部熱衰退並發出警告")
	var ice_saved := World.new(2, "ice_ocean")
	for y in 70:
		ice_saved.intervene("geoheat", 0.8 - ice_saved.state.base.geoheat if ice_saved.state.base.geoheat < 0.8 else 0.0)
		ice_saved.step(365)
	var ice_lost := run(2, "ice_ocean", 70 * 365)
	check(not ice_saved.alive().is_empty() and ice_lost.alive().is_empty(), "不處理會滅亡、補內部熱可延續（%d vs %d 種）" % [ice_saved.alive().size(), ice_lost.alive().size()])
	var cloud := run(2, "sulfur_cloud", 70 * 365)
	check(cloud.alive().is_empty() and cloud.state.life_ticks > 0, "硫酸雲層：放著不管，雲層過熱而全滅")
	var dwarf_w := World.new(2, "red_dwarf")
	var peak_flare := 0.0
	for i in 40 * 365:
		dwarf_w.step()
		peak_flare = maxf(peak_flare, dwarf_w.state.flare)
	check(dwarf_w.state.events.any(func(e): return e.type == "threat" and e.reason_codes[0] == "flare") and peak_flare >= 0.3, "紅矮星：有耀斑風暴（峰值 %.2f）" % peak_flare)
	check(run(1, "earth_ocean", 3000).state.flare == 0.0, "沒有耀斑的星球不會有耀斑")
	var scored := run(1, "earth_ocean", 4000)
	check(scored.state.life_ticks > 3000 and scored.state.peak_alive >= scored.alive().size() and scored.state.peak_alive > 0, "存續年數與最高物種數 %d 天／%d 種" % [scored.state.life_ticks, scored.state.peak_alive])
	var legacy := World.new(1, "earth_ocean").to_save()
	for k in ["flare", "warned", "life_ticks", "peak_alive"]:
		legacy.state.erase(k)
	var revived := World.from_save(legacy)
	revived.step(5)
	check(revived.state.life_ticks == 0 and revived.state.flare == 0.0, "缺欄位的存檔能補預設值")

	# 休眠孢子：惡劣環境下損失較小、環境好時繁殖稍慢
	var spore := func(d: float) -> float:
		var x := World.new(1, "earth_ocean")
		x.state.environment.temperature = 0.95
		var g := Genome.create(1, {"metabolism_type": "photo", "dormancy": d, "thermal_optimum": 0.4})
		World.add_species(x.state, g, -1, 1000.0)
		x.step(60)
		return x.state.species[0].population
	check(spore.call(1.0) > spore.call(0.0) * 1.3, "休眠孢子讓惡劣環境下的損失變小")
	# 捕食：有異營者時，自營者數量較少
	var grazed := func(with_grazers: bool) -> float:
		var x := World.new(1, "earth_ocean")
		World.add_species(x.state, Genome.create(1, {"metabolism_type": "photo", "thermal_optimum": 0.45}), -1, 1500.0)
		if with_grazers:
			World.add_species(x.state, Genome.create(2, {"metabolism_type": "hetero", "thermal_optimum": 0.45}), -1, 1500.0)
		x.step(120)
		return x.state.species[0].population
	check(grazed.call(true) < grazed.call(false), "有異營者時，自營者被吃掉一部分")


	# sim-7：共生、非水溶劑生命（甲烷湖衛星）
	for seed_value in [1, 2, 3]:
		var moon := run(seed_value, "titan", 6000)
		check(count(moon, "origin") >= 1 and moon.state.environment.water < 0.35, "甲烷湖衛星：水不夠，仍然有生命 seed %d" % seed_value)
		check(moon.state.species.all(func(s): return s.genome.solvent != "water"), "甲烷湖衛星的生命都不用水當溶劑 seed %d" % seed_value)
		check(run(seed_value, "earth_ocean", 3000).state.species.all(func(s): return s.genome.solvent == "water"), "類地海洋的生命用水 seed %d" % seed_value)
	var dry_moon := World.new(1, "titan")
	dry_moon.step(75 * 365)
	check(dry_moon.state.base.methane < 0.35 and dry_moon.state.events.any(func(e): return e.type == "threat" and e.reason_codes[0] == "methane_low"), "甲烷湖衛星：甲烷逐漸耗盡並警告")
	var warm_moon := World.new(1, "titan")
	warm_moon.intervene("starlight", 0.4)
	warm_moon.step(10)
	check(warm_moon.state.environment.ammonia_sea < 0.96, "太熱時氨海會蒸發")
	# 共生：身邊有夥伴時長得比較快，單獨一種時吃虧
	var together := func(sym: float, with_partner: bool) -> float:
		var x := World.new(1, "earth_ocean")
		World.add_species(x.state, Genome.create(1, {"metabolism_type": "photo", "symbiosis": sym, "thermal_optimum": 0.47}), -1, 8000.0)
		if with_partner:
			World.add_species(x.state, Genome.create(2, {"metabolism_type": "chemo", "thermal_optimum": 0.47}), -1, 16000.0)
		x.step(40)
		return x.state.species[0].population
	check(together.call(1.0, true) > together.call(0.0, true), "有夥伴時，共生者長得比較快")
	check(together.call(1.0, false) < together.call(0.0, false), "沒有夥伴時，共生者吃虧")

	# sim-8：物種上限放寬，吞噬成為滅絕原因
	var most := 0
	var eaten_events := 0
	var eaten_ok := true
	for seed_value in [1, 2, 3, 4]:
		var x := World.new(seed_value, "earth_ocean")
		for i in 20:
			x.step(1000)
			most = maxi(most, x.alive().size())
		for e in x.state.events:
			if e.type == "extinction" and e.reason_codes[0] == "eaten":
				eaten_events += 1
				var by = x.state.species[e.related_species_id - 1]
				eaten_ok = eaten_ok and by.genome.metabolism_type in ["hetero"]
	check(most > 20, "同時存活的物種可超過舊上限 20（最多 %d）" % most)
	check(eaten_events > 0, "有物種因被吞噬而滅絕（%d 次）" % eaten_events)
	check(eaten_ok, "吞噬者都是異營物種")

	var t := Time.get_ticks_msec()
	var big := World.new(1, "earth_ocean")
	big.step(10000)
	print("10,000 tick：%d ms，歷史物種 %d，現存 %d" % [Time.get_ticks_msec() - t, big.state.species.size(), big.alive().size()])
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails else 0)
