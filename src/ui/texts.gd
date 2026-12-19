class_name Texts
extends RefCounted

const REASONS := {"too_hot": "太熱", "too_cold": "太冷", "oxidation": "氧化過強", "radiation": "輻射", "dry": "缺水", "starved": "資源耗盡", "outcompeted": "競爭失利", "eaten": "被吞噬", "impact": "隕石撞擊"}
const THREATS := {"flare": "耀斑風暴，輻射驟升", "geoheat_low": "內部熱正在衰退，冰下的海可能結凍", "star_bright": "恆星增亮，星球正在變熱"}
const META := {"chemo": "化能", "photo": "光合", "methano": "甲烷", "thermo": "熱泉", "radio": "嗜輻射", "litho": "食岩", "hetero": "異營"}
const SHAPE := {"sphere": "球形", "long": "長形", "segmented": "分節"}
const VARS := {"carbon": "碳", "silicon": "矽", "hydrogen": "氫", "oxygen": "氧", "nitrogen": "氮", "sulfur": "硫", "phosphorus": "磷", "iron": "鐵", "methane": "甲烷", "ammonia": "氨", "starlight": "恆星光照", "geoheat": "內部熱", "radiation_flux": "輻射"}
const ENV := {"temperature": "溫度", "solvent": "液態溶劑", "oxidation": "氧化程度", "resource": "養分可用性", "radiation": "輻射"}

## 目前這顆星球的命名表；開新星球時要換一份。
static var names := Taxonomy.new()

static func species(s: Dictionary) -> String:
	return names.chinese(s.id)

static func date(tick: int) -> String:
	return "第 %d 年 %d 天" % [tick / 365 + 1, tick % 365 + 1]

## 親代到子代看得懂的變化（最多 4 項）。
static func changes(a: Dictionary, b: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if a.metabolism_type != b.metabolism_type:
		out.append("代謝：%s → %s" % [META[a.metabolism_type], META[b.metabolism_type]])
	if Genome.family(a) != Genome.family(b):
		out.append("體態：%s → %s" % [SHAPE[Genome.family(a)], SHAPE[Genome.family(b)]])
	if a.shell != b.shell:
		out.append("長出外殼" if b.shell else "外殼消失")
	for pair in [["segment_count", "節數"], ["appendage_count", "附肢"]]:
		if a[pair[0]] != b[pair[0]]:
			out.append("%s：%d → %d" % [pair[1], a[pair[0]], b[pair[0]]])
	for spec in [["body_size", "體型變大", "體型變小"], ["elongation", "身體拉長", "身體變短"],
			["luminescence", "發光增強", "發光減弱"], ["transparency", "變得更透明", "變得更不透明"],
			["thermal_optimum", "更耐高溫", "更適應低溫"], ["oxidation_tolerance", "更耐氧化", "氧化耐受下降"]]:
		if absf(b[spec[0]] - a[spec[0]]) > 0.001:
			out.append(spec[1] if b[spec[0]] > a[spec[0]] else spec[2])
	if a.symmetry != b.symmetry:
		out.append("對稱方式改變")
	var hue_shift := absf(a.hue - b.hue)
	if minf(hue_shift, 1.0 - hue_shift) > 0.02:
		out.append("顏色改變")
	return out.slice(0, 4)

## 圖鑑敘述：形態、生理、演化、現況。用語是遊戲設定，不是真實分類。
static func describe(s: Dictionary, parent: Dictionary) -> String:
	var g: Dictionary = s.genome
	var size := "微型" if g.body_size < 0.22 else "小型" if g.body_size <= 0.45 else "中型" if g.body_size <= 0.65 else "大型"
	var body := "球狀單胞體"
	match Genome.family(g):
		"long":
			body = "桿狀單胞體"
		"segmented":
			body = "%d 節體" % g.segment_count
	var limbs := "無附肢"
	if g.appendage_count > 12:
		limbs = "遍生纖毛（%d）" % g.appendage_count
	elif g.appendage_count > 0:
		limbs = "具鞭毛或附肢 %d 條" % g.appendage_count
	var extras := PackedStringArray([limbs])
	extras.append("具保護性外殼" if g.shell else "裸露細胞膜")
	if g.transparency > 0.55:
		extras.append("體壁半透明")
	if g.luminescence > 0.6:
		extras.append("能生物發光")
	if g.dormancy > 0.5:
		extras.append("能形成休眠孢子")
	if g.symbiosis > 0.5:
		extras.append("與其他生物共生")
	if g.solvent != "water":
		extras.append("以%s為溶劑（虛構）" % {"ammonia": "液態氨", "methane": "液態甲烷"}[g.solvent])
	var energy: String = Metabolism.desc(g.metabolism_type)
	var dims := Phenotype.size_text(g)
	var out := "形態　%s%s，%s。\n" % [size, body, "、".join(extras)]
	out += "尺寸　%s（不含附肢）。\n" % dims
	out += "營養　%s。\n" % energy
	out += "生態　最適溫度 %.2f（耐受 ±%.2f），氧化耐受 %.2f。\n" % [g.thermal_optimum, g.thermal_tolerance, g.oxidation_tolerance]
	if parent.is_empty():
		out += "起源　%s，自無生命的環境中出現。\n" % date(s.origin_tick)
	else:
		var diff := changes(parent.genome, g)
		out += "演化　%s 由「%s」分化%s。\n" % [date(s.origin_tick), species(parent), "" if diff.is_empty() else "：" + "、".join(diff)]
	if s.status == "alive":
		out += "現況　現存，族群 %.0f（最高 %.0f）。" % [s.population, s.peak]
	else:
		out += "現況　%s滅絕，最高族群 %.0f。" % [date(s.extinction_tick), s.peak]
	return out

## 「現況」那一行（describe 的最後一行）用的顏色：現存綠、滅絕紅。
static func status_color(s: Dictionary) -> Color:
	return Color(0.55, 0.92, 0.50) if s.status == "alive" else Color(1.0, 0.45, 0.42)

## 還沒有生命時：起源條件目前達成了沒。
static func awaiting(state: Dictionary, rules: Dictionary) -> String:
	var o: Dictionary = rules.origin
	var env: Dictionary = state.environment
	var mark := func(ok: bool) -> String: return "✔" if ok else "✘"
	var out := "原始星球正在醞釀。生命起源需要：\n"
	out += "%s 液態溶劑（水、氨或甲烷）%.2f（至少 %.2f）\n" % [mark.call(env.solvent >= o.min_water), env.solvent, o.min_water]
	out += "%s 養分 %.2f（至少 %.2f）\n" % [mark.call(env.resource >= o.min_resource), env.resource, o.min_resource]
	out += "%s 溫度 %.2f（%.2f～%.2f）\n" % [mark.call(env.temperature >= o.min_temperature and env.temperature <= o.max_temperature), env.temperature, o.min_temperature, o.max_temperature]
	out += "%s 輻射 %.2f（至多 %.2f）\n" % [mark.call(env.radiation <= o.max_radiation), env.radiation, o.max_radiation]
	out += "條件連續維持 %d / %d 天後，才有機會出現生命。" % [mini(state.stable_ticks, o.stable_ticks), o.stable_ticks]
	return out

static func event(e: Dictionary) -> String:
	var codes: Array = e.reason_codes
	match e.type:
		"origin":
			return "%s　生命起源：%s" % [date(e.tick), names.chinese(e.species_id)]
		"speciation":
			return "%s　%s 分化出 %s" % [date(e.tick), names.chinese(e.related_species_id), names.chinese(e.species_id)]
		"impact":
			return "%s　%s：帶來%s" % [date(e.tick), "巨大隕石撞擊" if codes[0] == "major" else "隕石撞擊", VARS[codes[1]]]
		"extinction":
			if codes[0] == "eaten" and e.related_species_id > 0:
				return "%s　%s滅絕：被 %s 吞噬" % [date(e.tick), names.chinese(e.species_id), names.chinese(e.related_species_id)]
			return "%s　%s滅絕：%s" % [date(e.tick), names.chinese(e.species_id), REASONS[codes[0]]]
		"threat":
			return "%s　警告：%s" % [date(e.tick), THREATS[codes[0]]]
	return "%s　干預：%s%s" % [date(e.tick), VARS[codes[0]], "增加" if codes[1] == "up" else "減少"]
