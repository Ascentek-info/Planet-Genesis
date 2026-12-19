extends SceneTree
## godot --headless -s res://tests/run_tests.gd

var fails := 0
var checks := 0

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		printerr("FAIL: " + what)

func _init() -> void:
	var fixture := Genome.create(11, {"segment_count": 5, "appendage_count": 5})
	check(Genome.random(123) == Genome.random(123), "同 seed 隨機基因一致")
	check(Genome.random(123) != Genome.random(124), "不同 seed 不同")
	check(var_to_str(Phenotype.build(fixture)) == var_to_str(Phenotype.build(fixture.duplicate())), "同基因同外觀資料")
	check(var_to_str(Phenotype.appendages(Phenotype.build(fixture), 2.0)) == var_to_str(Phenotype.appendages(Phenotype.build(fixture), 2.0)), "附肢動畫可重現")
	var before := fixture.duplicate()
	check(Genome.mutate(fixture, 5) == Genome.mutate(fixture, 5), "同突變 seed 一致")
	check(fixture == before, "突變不改親代")

	var bad := Genome.validate({"body_size": 9.0, "segment_count": -3, "hue": 1.25, "elongation": NAN, "chemistry_type": "x"})
	check(bad.body_size == 1.0 and bad.segment_count == 1 and is_equal_approx(bad.hue, 0.25), "上下界與色相循環")
	check(bad.elongation == 1.0 and bad.chemistry_type == "carbon", "NaN 與未知枚舉回到預設")

	var families := {}
	var g := fixture
	var no_change := 0
	for i in 2000:
		var child := Genome.mutate(g, i)
		if Genome.validate(child) != child:
			check(false, "突變後代合法 #%d" % i)
		if child.chemistry_type != g.chemistry_type or child.lineage_seed != g.lineage_seed:
			check(false, "化學類型與血統不突變 #%d" % i)
		var visible := false
		for spec in Genome.genes():
			if spec.visual and child[spec.key] != g[spec.key]:
				visible = true
		no_change += 0 if visible else 1
		families[Genome.family(child)] = true
		g = child
	check(no_change == 0, "每次突變至少一個外觀基因改變（未改變 %d 次）" % no_change)
	check(families.size() == 3, "連續突變可到達三種輪廓家族")

	var sample := {"sphere": 0, "long": 0, "segmented": 0}
	var t := Time.get_ticks_usec()
	for i in 1000:
		var s := Genome.random(i)
		var p := Phenotype.build(s)
		sample[Genome.family(s)] += 1
		Phenotype.appendages(p, 0.0)
		if not (p.extent > 0.0 and is_finite(p.extent) and p.segments.size() == s.segment_count):
			check(false, "樣本 %d 外觀資料異常" % i)
	# 取景範圍要包住身體與所有附肢（任意時間點），尾巴才不會被切掉
	var outside := 0
	for i in 1000:
		var pp := Phenotype.build(Genome.random(i))
		var box: Rect2 = pp.bounds.grow(6.0)
		for k in 5:
			for line in Phenotype.appendages(pp, 0.13 + k * 1.37):
				for pt in line:
					if not box.has_point(pt):
						outside += 1
	var small := 1e9
	var big := 0.0
	for i in 1000:
		var um: Vector2 = Phenotype.build(Genome.random(i)).size_um
		small = minf(small, minf(um.x, um.y))
		big = maxf(big, maxf(um.x, um.y))
	check(small >= 2.0 and big <= 80.0, "尺寸落在 2–80 μm（%.1f–%.1f）" % [small, big])
	check(outside == 0, "附肢都在取景範圍內（超出 %d 點）" % outside)
	var each_ms := (Time.get_ticks_usec() - t) / 1000.0 / 1000.0
	check(sample.values().min() > 200, "三家族分布 %s" % str(sample))
	check(Genome.from_json(Genome.to_json(fixture)) == fixture, "匯出匯入 round-trip")
	check(Genome.from_json("{}").is_empty() and Genome.from_json("壞掉").is_empty(), "壞檔回傳空值")
	check(Genome.motif(fixture) == Genome.motif(fixture) and Genome.motif(fixture).size() == 5, "音型可重現且依節數")
	print("families(1000)=%s  CPU 生成 %.3f ms/隻" % [str(sample), each_ms])
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails else 0)
