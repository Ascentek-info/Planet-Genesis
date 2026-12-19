class_name Taxonomy
extends RefCounted
## 仿二名法的命名：屬名＝代謝＋體態，種小名＝最顯著的特徵。虛構名稱，只用於顯示。
## 名稱只看自己、親代和更早出現的物種，所以一旦取好就不會變。

const META := {"chemo": ["化能", "Chemo"], "photo": ["光合", "Photo"], "methano": ["甲烷", "Methano"], "thermo": ["熱泉", "Thermo"],
	"radio": ["嗜輻", "Radio"], "litho": ["食岩", "Litho"], "hetero": ["異營", "Hetero"]}
# 一律用陰性名詞，種小名的字尾才一致。
const BODY := {"sphere": ["球胞", "sphaera"], "long": ["桿胞", "rhabdis"], "segmented": ["節蟲", "meris"]}
const EPITHET := {
	"primigenia": "原初", "thermophila": "嗜熱", "cryophila": "嗜冷", "loricata": "披甲", "lucens": "發光",
	"hyalina": "透明", "ciliata": "多纖毛", "flagellata": "鞭毛", "gigantea": "巨型", "nana": "微型",
	"aerotolerans": "耐氧", "anaerobia": "厭氧", "fecunda": "速生", "eurytherma": "廣溫", "radiata": "輻射對稱",
	"vulgaris": "常型", "sporulata": "孢子型", "symbiotica": "共生型", "ammoniaca": "氨海", "methanica": "甲烷湖",
	"glabra": "光滑", "mesophila": "嗜溫", "elongata": "修長", "multiplex": "多節", "magna": "大型", "parva": "小型",
	"rosea": "玫紅", "rubra": "赤", "aurantia": "橙", "flava": "黃", "viridis": "綠", "caerulea": "藍", "violacea": "紫",
}

var _names := {}      # id → [中文, 學名]
var _used := {}       # 學名 → 已用次數

## 依特徵列出適用的種小名，順序即優先序。
static func traits(g: Dictionary) -> Array:
	var out: Array = []
	for pair in [
			["ammoniaca", g.solvent == "ammonia"], ["methanica", g.solvent == "methane"],
			["symbiotica", g.symbiosis > 0.6], ["thermophila", g.thermal_optimum > 0.62], ["cryophila", g.thermal_optimum < 0.35],
			["loricata", g.shell], ["lucens", g.luminescence > 0.6], ["hyalina", g.transparency > 0.55],
			["ciliata", g.appendage_count > 12], ["flagellata", g.appendage_count >= 1 and g.appendage_count <= 4],
			["gigantea", g.body_size > 0.65], ["nana", g.body_size < 0.22],
			["aerotolerans", g.oxidation_tolerance > 0.7], ["anaerobia", g.oxidation_tolerance < 0.25],
			["fecunda", g.reproduction_rate > 0.6], ["eurytherma", g.thermal_tolerance > 0.35],
			["radiata", g.symmetry >= 3], ["sporulata", g.dormancy > 0.6],
			# 較細的特徵排後面，只在前面的名稱用完時派上場。
			["glabra", g.appendage_count == 0], ["multiplex", g.segment_count >= 4], ["elongata", g.elongation >= 1.8],
			["magna", g.body_size > 0.45 and g.body_size <= 0.65], ["parva", g.body_size >= 0.22 and g.body_size <= 0.45],
			["mesophila", g.thermal_optimum >= 0.35 and g.thermal_optimum <= 0.62],
			[_colour(g.hue), true]]:
		if pair[1]:
			out.append(pair[0])
	return out

static func _colour(hue: float) -> String:
	for pair in [[0.04, "rubra"], [0.11, "aurantia"], [0.19, "flava"], [0.45, "viridis"], [0.70, "caerulea"], [0.82, "violacea"], [0.95, "rosea"]]:
		if hue < pair[0]:
			return pair[1]
	return "rubra"

func update(species: Array) -> void:
	for i in range(_names.size(), species.size()):
		var s: Dictionary = species[i]
		var g: Dictionary = s.genome
		var genus: String = META[g.metabolism_type][1] + BODY[Genome.family(g)][1]
		var candidates := traits(g)
		if s.parent_id < 0:
			candidates.push_front("primigenia")
		else:
			# 親代沒有的新特徵排前面，名稱才說得出「哪裡不一樣」。
			var old := traits(species[s.parent_id - 1].genome)
			candidates = candidates.filter(func(t): return not t in old) + candidates.filter(func(t): return t in old)
		# 先試單一特徵（二名），撞名再用兩個特徵（仿三名法的亞種），最後才編型號。
		var options: Array = []
		for t in candidates:
			options.append([t])
		for x in candidates.size():
			for y in range(x + 1, candidates.size()):
				options.append([candidates[x], candidates[y]])
		options.append(["vulgaris"])
		var chosen: Array = options[0]
		for o in options:
			if not _used.has(genus + " " + " ".join(PackedStringArray(o))):
				chosen = o
				break
		var latin := genus + " " + " ".join(PackedStringArray(chosen))
		var cn := ""
		for t in chosen:
			cn = EPITHET[t] + cn
		var n: int = _used.get(latin, 0) + 1
		_used[latin] = n
		_names[s.id] = [cn + META[g.metabolism_type][0] + BODY[Genome.family(g)][0] + ("" if n == 1 else " %d型" % n),
			latin + ("" if n == 1 else " %d" % n)]

func chinese(id: int) -> String:
	return _names[id][0]

func latin(id: int) -> String:
	return _names[id][1]
