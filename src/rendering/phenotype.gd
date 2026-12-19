class_name Phenotype
extends RefCounted
## genome → 可重現的外觀資料（只讀基因，不回寫）。單位為虛擬像素，原點在身體中心。

const MAX_SEG := 8
const MAX_ORG := 12
## 虛擬像素換算成微米。尺度是遊戲設定（數十微米，像原生生物的大小），不是真實測量。
const UM_PER_UNIT := 0.08

static func build(g: Dictionary) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(g.lineage_seed)
	var radius: float = lerpf(34.0, 88.0, g.body_size)
	var n: int = g.segment_count
	var segs: Array[Vector4] = []
	if n == 1:
		segs.append(Vector4(0, 0, radius * g.elongation, radius * (1.0 - (g.elongation - 1.0) * 0.16)))
	else:
		var base := radius * 0.62
		var step: float = base * lerpf(1.15, 1.6, (g.elongation - 1.0) / 1.6)
		for i in n:
			var s := 1.0 - absf(i - (n - 1) * 0.4) / n * 0.55
			segs.append(Vector4(-(n - 1) * step * 0.5 + i * step, 0, base * s * lerpf(1.0, 1.3, (g.elongation - 1.0) / 1.6), base * s))
	var orgs: Array[Vector4] = []
	var org_seg := PackedInt32Array()
	for i in MAX_ORG:
		var si := i % n
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * 0.62
		var size := r.randf_range(0.09, 0.2)
		if i == 0:
			size = 0.34
			d *= 0.4
		var s := segs[si]
		orgs.append(Vector4(cos(a) * s.z * d, sin(a) * s.w * d, s.w * size, r.randf()))
		org_seg.append(si)
	var extent := 0.0
	for s in segs:
		extent = maxf(extent, absf(s.x) + s.z)
		extent = maxf(extent, s.w)
	var count: int = g.appendage_count
	var style := "none"
	if count > 0:
		if n > 1:
			style = "legs"
		elif family_is_long(g) and count <= 6:
			style = "flagella"
		else:
			style = "cilia"
	var reach := {"none": 8.0, "cilia": 30.0, "legs": 50.0, "flagella": 135.0}[style] as float
	var p := {"segments": segs, "organelles": orgs, "organelle_segment": org_seg, "style": style,
		"count": count, "extent": extent + reach, "body_extent": extent}
	# 實際佔用的範圍（身體加所有附肢，取多個動畫時間點）；鞭毛只長在一側，身體不一定在中心。
	var box := Rect2(Vector2.ZERO, Vector2.ZERO)
	var first := true
	for s in segs:
		var body := Rect2(s.x - s.z, -s.w, s.z * 2.0, s.w * 2.0)
		box = body if first else box.merge(body)
		first = false
	p["size_um"] = box.size * UM_PER_UNIT   # 身體的長 × 寬（不含鞭毛、纖毛）
	for k in 8:
		for line in appendages(p, k * 0.2):
			for pt in line:
				box = box.expand(pt)
	p["bounds"] = box.grow(10.0)   # 動畫採樣之間的餘裕
	p["extent"] = maxf(p.extent, maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.y), absf(box.end.y))))
	return p

## 顯示用的尺寸文字，例如「長 18 × 寬 11 μm」。
static func size_text(g: Dictionary) -> String:
	var v: Vector2 = build(g).size_um
	var fmt := func(x: float) -> String: return ("%d" % roundi(x)) if x >= 10.0 else ("%.1f" % x)
	return "長 %s × 寬 %s μm" % [fmt.call(v.x), fmt.call(v.y)]

static func family_is_long(g: Dictionary) -> bool:
	return Genome.family(g) == "long"

static func segment_offset(i: int, n: int, t: float) -> Vector2:
	return Vector2(0, sin(i * 0.9 + t * 1.6) * 9.0) if n > 1 else Vector2.ZERO

## 附肢折線（含動畫）。
static func appendages(p: Dictionary, t: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var segs: Array[Vector4] = p.segments
	var count: int = p.count
	match p.style:
		"cilia":
			var s := segs[0]
			var total := count * 3
			for i in total:
				var a := TAU * i / total
				var bend := sin(t * 5.0 - i * 0.55) * 0.09
				var base := Vector2(cos(a) * s.z, sin(a) * s.w)
				var nrm := Vector2(cos(a) / s.z, sin(a) / s.w).normalized()
				var length := 17.0 + 9.0 * absf(sin(i * 12.9898))
				out.append(PackedVector2Array([base - nrm * 2.0, base + nrm.rotated(bend) * length * 0.55, base + nrm.rotated(bend * 3.0) * length]))
		"legs":
			for i in segs.size():
				if i >= count:
					break
				var s := segs[i]
				var c := Vector2(s.x, 0) + segment_offset(i, segs.size(), t)
				for side in [1.0, -1.0]:
					var sw := sin(t * 3.0 + i * 1.1) * 8.0
					out.append(PackedVector2Array([c + Vector2(0, side * s.w * 0.85),
						c + Vector2(-7 + sw * 0.5, side * (s.w + 20.0)), c + Vector2(-21 + sw, side * (s.w + 36.0))]))
		"flagella":
			var s := segs[0]
			for f in count:
				var side := 0.0 if count == 1 else lerpf(-1.0, 1.0, float(f) / (count - 1))
				var pts := PackedVector2Array()
				for k in 25:
					var u := k / 24.0
					pts.append(Vector2(-s.z * 0.93 - u * 120.0, side * (12.0 + u * 30.0) + sin(u * 10.0 - t * 7.0 + f * 2.0) * 14.0 * u))
				out.append(pts)
	return out
