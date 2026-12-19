shader_type canvas_item;
// 寫實星球（移植自 style_study/real2），由環境值驅動。只讀資料，不影響模擬。
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec3 offset = vec3(0.0);
uniform float temperature = 0.5;
uniform float water = 0.8;
uniform float oxidation = 0.4;
uniform float life = 0.0;      // 光能生命覆蓋
uniform float spin = 0.0;
uniform float aspect = 1.0;
uniform vec3 light = vec3(-0.65, 0.5, 0.55);   // 恆星方向，隨公轉移動
uniform vec2 center = vec2(0.0);    // 星球在畫面上的位置與大小
uniform float radius = 1.0;
uniform vec2 star_pos = vec2(0.0);
uniform float star_radius = 0.17;
uniform vec2 camera = vec2(0.0);     // 鏡頭位置，讓背景星空有視差
uniform vec4 impact = vec4(0.0, 0.0, -1.0, 0.0);   // 撞擊點（星球半徑為單位）、經過秒數（負 = 沒有）、強度
uniform vec2 impact_dir = vec2(0.5, 0.85);          // 隕石從哪個方向來（畫面）
uniform vec3 impact_q = vec3(0.0, 0.0, 1.0);        // 撞擊點（跟著地表轉的座標）
uniform float air_dust = 0.0;                         // 大氣塵埃
const float T_IN = 0.9;                             // 隕石進場到著地的秒數
uniform float star_front = 0.0;     // 星球繞到恆星後方時，恆星畫在前面

float noise(vec3 x){ vec3 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	vec2 rg = textureLod(noise_tex, (i.xy + vec2(37.0,17.0)*i.z + f.xy + 0.5)/256.0, 0.0).rg;
	return mix(rg.x, rg.y, f.z); }
float fbm(vec3 p){ float a = 0.5, s = 0.0; for (int i = 0; i < 5; i++){ s += a*noise(p); p = p*2.03 + 7.1; a *= 0.5; } return s; }
float fbm8(vec3 p){ float a = 0.5, s = 0.0; for (int i = 0; i < 7; i++){ s += a*noise(p); p = p.yzx*2.07 + 3.7; a *= 0.52; } return s; }
float ridge(vec3 p){ float a = 0.5, s = 0.0; for (int i = 0; i < 5; i++){ float v = 1.0 - abs(noise(p)*2.0 - 1.0); s += a*v*v; p = p.yzx*2.11 + 5.3; a *= 0.5; } return s; }
vec3 turn(vec3 v, float a){ return vec3(cos(a)*v.x - sin(a)*v.z, v.y, sin(a)*v.x + cos(a)*v.z); }
float terrain(vec3 q){ q += offset; vec3 w = vec3(fbm(q*3.0), fbm(q*3.0+11.0), fbm(q*3.0+23.0)); float c = fbm8(q*2.1 + (w-0.5)*1.7);
	return c + smoothstep(0.52, 0.68, c)*(ridge(q*7.0+w) - 0.45)*0.22; }
float clouds(vec3 q){
	float warmth = smoothstep(0.18, 0.55, temperature);    // 冷空氣含水少，雲薄、氣旋弱
	for (int i = 0; i < 4; i++){ float fi = float(i);
		vec3 c = normalize(vec3(sin(fi*2.4+0.6+offset.x), sin(fi*1.7+2.0)*0.7, cos(fi*2.4+0.6+offset.x)));
		float k = smoothstep(0.6, 0.0, length(q-c)), a = k*k*mix(1.0, 2.0, warmth)*(c.y > 0.0 ? 1.0 : -1.0), s = sin(a), co = cos(a);
		q = q*co + cross(c,q)*s + c*dot(c,q)*(1.0-co); }
	q += offset;
	vec3 w = vec3(fbm(q*4.0), fbm(q*4.0+9.0), fbm(q*4.0+19.0)) - 0.5;
	float band = fbm8(q*vec3(2.6,4.6,2.6) + w*2.6);
	float cover = mix(0.2, -0.04, clamp(water, 0.0, 1.0));
	return smoothstep(0.49+cover, 0.74+cover, band) * (0.45 + 0.75*fbm(q*17.0 + w*4.0)) * mix(0.4, 1.0, warmth);
}

uniform vec4 others[3];              // 遠方行星：x, y, 半徑, 色相（半徑 0 = 不畫）
uniform vec4 meteor = vec4(0.0);    // 起點 xy、方向與長度 zw
uniform float meteor_t = -1.0;      // 0..1；負值 = 沒有流星

float hash(vec2 v){ return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.5453); }
// 星空：星點可落在格內任何位置（查鄰近 4 格），才看不出排列；柔邊光點，移動時不閃跳。
vec3 starfield(vec2 px, float cell, float amount, float size_px){
	vec2 base = floor(px / cell - 0.5);
	vec3 sum = vec3(0.0);
	for (int j = 0; j < 2; j++) for (int i = 0; i < 2; i++){
		vec2 id = base + vec2(float(i), float(j));
		if (hash(id) > amount) continue;
		vec2 at = (id + vec2(hash(id + 3.1), hash(id + 7.7))) * cell;
		float k = hash(id + 13.0);
		float w = size_px*(0.55 + 0.7*k*k);
		vec2 d = px - at;
		float twinkle = 0.93 + 0.07*sin(TIME*(0.25 + k*0.4) + k*40.0);
		vec3 tint = mix(vec3(1.0,0.86,0.72), vec3(0.76,0.86,1.0), hash(id + 21.0));
		sum += tint * exp(-dot(d, d)/(w*w)) * (0.12 + 1.2*k*k*k*k) * twinkle;
	}
	return sum;
}

// 大面積星雲放大後，貼圖雜訊會出現階梯，改用直接計算的平滑雜訊。
float smooth_noise(vec2 v){
	vec2 i = floor(v), f = fract(v);
	f = f*f*f*(f*(f*6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}
float cloud(vec2 v, float seed){
	float a = 0.5, sum = 0.0;
	v += seed*7.3;
	for (int i = 0; i < 6; i++){
		sum += a*smooth_noise(v);
		v = mat2(vec2(1.62, 1.18), vec2(-1.18, 1.62))*v + 3.7;    // 每層旋轉，看不出格子
		a *= 0.5;
	}
	return sum;
}

// 深空背景。每層跟著鏡頭移動的幅度不同，才有遠近與移動感；星雲隨星球 seed 而不同。
vec3 deep_space(vec2 screen, vec2 frag){
	vec2 cam_px = camera*vec2(1.0, -1.0);
	vec3 col = vec3(0.006, 0.008, 0.017);
	vec2 w = screen + camera*0.07;
	// 兩個方向各自扭曲，避免出現整齊重複的紋路；大尺度遮罩讓多數天空保持漆黑。
	vec2 warp = vec2(cloud(w*0.9, offset.x), cloud(w*0.9 + 5.2, offset.y)) - 0.5;
	float n1 = warp.x + 0.5;
	float a = cloud(w*0.85 + warp*1.6, offset.y + 3.0);
	float b = cloud(w*0.7 - warp*1.3 + 8.0, offset.z + 9.0);
	float region = smoothstep(0.36, 0.66, cloud(w*0.45 + 2.0, offset.z));
	float soft = 0.7 + 0.6*cloud(w*3.0 + warp*2.0, 2.0);
	col += vec3(0.074, 0.026, 0.078) * smoothstep(0.30, 1.0, a) * region * soft;
	col += vec3(0.012, 0.047, 0.074) * smoothstep(0.32, 0.98, b) * (1.0 - region*0.6) * soft;
	col += vec3(0.05, 0.032, 0.018) * smoothstep(0.55, 0.90, a) * smoothstep(0.50, 0.85, b);
	// 銀河帶：密集的遠星加上暗塵帶
	float across = w.y - w.x*0.42 - 0.45 + (n1 - 0.5)*0.5;
	float lane = exp(-across*across*5.0);
	float dust = smoothstep(0.42, 0.68, cloud(w*vec2(2.4, 5.0) + n1, 5.0));
	col += vec3(0.085, 0.08, 0.105) * lane * (0.35 + cloud(w*9.0, 7.0)) * (1.0 - dust*0.85);
	float grain = smooth_noise((frag + cam_px*9.0)*0.45) * smooth_noise((frag + cam_px*9.0)*0.13 + 17.0);
	col += vec3(0.07, 0.072, 0.09) * lane * grain*grain * (1.0 - dust*0.8);
	// 遠、中、近三層
	col += starfield(frag + cam_px*12.0, 19.0, 0.22 + lane*0.3, 0.8) * 0.5 * (1.0 - dust*lane*0.6);
	col += starfield(frag + cam_px*30.0 + 500.0, 61.0, 0.26, 1.2) * 0.9;
	col += starfield(frag + cam_px*60.0 + 900.0, 190.0, 0.28, 2.0) * 1.1;
	return col;
}

// 帶環行星：傾斜的環面，有分層與縫隙，和本體互相投影。
const vec3 RING_N = vec3(-0.115, 0.946, 0.303);    // 環面法線
float ring_density(float rr){
	float body = smoothstep(1.3, 1.55, rr) * (1.0 - smoothstep(1.85, 2.1, rr));
	float gap = 1.0 - 0.85*smoothstep(0.07, 0.02, abs(rr - 1.75));
	float fine = 0.45 + 0.4*smooth_noise(vec2(rr*11.0, 3.0)) + 0.35*smooth_noise(vec2(rr*31.0, 9.0));
	return clamp(body*gap*fine * (rr < 1.55 ? 0.55 : 1.0), 0.0, 1.0);
}
vec3 ringed(vec3 col, vec2 u, vec3 s, float px){
	float d = length(u);
	float z = -(u.x*RING_N.x + u.y*RING_N.y) / RING_N.z;    // 環面在此像素的深度
	vec3 at = vec3(u, z);
	float dens = ring_density(length(at));
	float b = dot(at, s);
	float shade = b < 0.0 ? smoothstep(-0.12, 0.12, b*b - dot(at, at) + 1.0) : 0.0;
	vec3 ring = mix(vec3(0.36,0.29,0.21), vec3(0.55,0.49,0.40), smooth_noise(vec2(length(at)*7.0, 1.0))) * (0.55*(1.0 - shade*0.9));
	float behind = d < 1.0 && z < sqrt(1.0 - d*d) ? 1.0 : 0.0;
	if (d < 1.0 + px){
		vec3 n = vec3(u, sqrt(max(1.0 - d*d, 0.0)));
		float lat = dot(n, RING_N);
		float band = smooth_noise(vec2(lat*6.0, 4.0))*0.7 + smooth_noise(vec2(lat*17.0, 8.0))*0.3;
		vec3 surf = mix(vec3(0.46,0.34,0.22), vec3(0.74,0.65,0.48), band);
		float t = -dot(n, RING_N) / dot(s, RING_N);
		float cast_shadow = t > 0.0 ? ring_density(length(n + s*t)) : 0.0;
		float lit = smoothstep(-0.12, 0.9, dot(n, s)) * (1.0 - cast_shadow*0.6);
		surf *= (0.025 + 0.62*lit) * (0.55 + 0.45*n.z);
		col = mix(col, surf, smoothstep(1.0 + px, 1.0 - px, d));
	}
	return mix(col, ring, dens * 0.45 * (1.0 - behind));
}

// 撞擊：大氣中燃燒的火流星 → 著地閃光 → 噴出的煙塵雲與火星。回傳加亮的光，smoke 是會遮暗的煙。
vec3 impact_overlay(vec2 screen, out vec4 smoke){
	smoke = vec4(0.0);
	vec3 add = vec3(0.0);
	float t = impact.z;
	if (t < 0.0) return add;
	float pw = impact.w;
	vec2 hit = center + impact.xy*radius;
	if (t < T_IN){
		float k = t / T_IN;
		vec2 dir = normalize(impact_dir);
		vec2 head = hit + dir * 2.6 * (1.0 - pow(k, 1.4));
		vec2 p = screen - head;
		float s = dot(p, dir);
		float d = length(p - dir*s);
		float trail = step(0.0, s) * exp(-s*2.4) * (1.0 - smoothstep(0.0, 1.6, s));
		float w = 0.0035 + s*0.016;
		float turb = 0.65 + 0.7*smooth_noise(vec2(s*18.0 - TIME*30.0, d*70.0));
		float atm = mix(0.3, 1.0, smoothstep(1.5, 1.05, length(head - center)/radius));    // 進入大氣才燒起來
		vec3 hot = mix(vec3(1.0,0.96,0.88), vec3(1.0,0.42,0.1), clamp(s*2.5, 0.0, 1.0));
		add += hot * trail * exp(-d*d/(w*w)) * turb * atm * 2.2;
		add += vec3(1.0,0.5,0.2) * exp(-d*d/(w*w*14.0)) * trail * 0.28 * atm;
		add += vec3(1.0,0.92,0.78) * exp(-length(p)*42.0) * atm * 1.6;
		return add;
	}
	float ti = t - T_IN;
	vec2 away = normalize(impact.xy + 1e-4);
	float dist = length(screen - hit);
	float bloom = radius*(0.07 + 0.16*pw*sqrt(ti + 0.05));
	add += vec3(1.0,0.78,0.5) * exp(-dist/bloom) * exp(-ti*1.7) * pw * 2.2;
	add += vec3(1.0,0.97,0.9) * exp(-dist/(bloom*0.22)) * exp(-ti*4.5) * pw * 3.0;
	// 煙塵雲：從撞擊點往外升起、擴散，底部先是熾熱橘紅，之後變成暗褐色
	float rise = radius*(0.04 + 0.38*pw*(1.0 - exp(-ti*0.45)));
	vec2 pc = hit + away*rise;
	float R = radius*(0.07 + 0.3*pw*sqrt(ti + 0.1));
	vec2 u = (screen - pc)/R;
	float nz = smooth_noise(u*2.2 + vec2(ti*0.25, 3.0))*0.6 + smooth_noise(u*5.3 - ti*0.2)*0.4;
	float shape = smoothstep(1.0, 0.22, length(u)*(0.7 + 0.6*nz));
	add += vec3(1.0,0.45,0.14) * shape * exp(-ti*0.5) * (0.35 + nz) * 2.4;
	smoke.a = shape * 0.9 * smoothstep(0.0, 0.6, ti) * (1.0 - smoothstep(9.0, 24.0, ti));
	smoke.rgb = mix(vec3(0.07,0.05,0.04), vec3(0.42,0.17,0.06), exp(-ti*0.5)*nz);
	// 火星：拋出去的碎片，受星球重力往回掉
	vec2 grav = normalize(center - hit);
	for (int i = 0; i < 18; i++){
		float fi = float(i);
		vec2 v = normalize(vec2(cos(hash(vec2(fi, 1.0))*6.2832), sin(hash(vec2(fi, 1.0))*6.2832))*0.8 + away*1.3);
		vec2 pos = hit + (v*(0.3 + 0.9*hash(vec2(fi, 2.0)))*ti + grav*0.32*ti*ti)*radius*0.9;
		vec2 dd = screen - pos;
		add += vec3(1.0,0.62,0.28) * exp(-dot(dd, dd)/0.00014) * exp(-ti*1.1) * pw * 1.8;
	}
	return add;
}

// 恆星：邊緣變暗與變紅的球面、米粒組織、黑子、色球邊緣與日珥，外面是帶輻射狀細絲的日冕。
vec3 sun(vec2 screen){
	vec2 v = screen - star_pos;
	float d = length(v) / star_radius;
	vec2 dir = v / max(length(v), 1e-4);
	float ang = atan(dir.y, dir.x);
	vec3 c = vec3(0.0);
	if (d < 1.02){
		float mu = sqrt(max(1.0 - d*d, 0.0));
		vec3 sp = vec3(v / star_radius, mu);
		float rot = TIME * 0.012;
		sp.x += rot;                                              // 緩慢自轉
		float g1 = noise(vec3(sp.xy*13.0, mu*13.0 + TIME*0.05));
		float g2 = noise(vec3(sp.xy*31.0 + 5.0, mu*31.0 + TIME*0.11));
		float gran = 0.86 + 0.34*(g1*0.55 + g2*0.45 - 0.5)*2.0;   // 米粒：亮格與暗縫
		float sn = noise(vec3(sp.xy*4.0 + 3.0, mu*4.0));
		float fade_mu = smoothstep(0.12, 0.5, mu);
		float pen = smoothstep(0.74, 0.92, sn) * fade_mu;      // 半影：較寬、中度變暗
		float umb = smoothstep(0.82, 0.99, sn) * fade_mu;      // 本影：中心很暗
		float limb = 1.0 - 0.62*(1.0 - mu);                       // 邊緣變暗
		vec3 hue = mix(vec3(1.0, 0.42, 0.1), vec3(1.0, 0.8, 0.46), pow(mu, 0.5));   // 邊緣偏紅橙、中央偏白黃
		c = hue * 2.1 * limb * gran * (1.0 - 0.38*pen - 0.5*umb);
		c *= smoothstep(1.02, 0.985, d);
		c += vec3(1.0, 0.3, 0.1) * exp(-abs(d - 1.0)*22.0) * 0.05 * step(0.9, d);   // 色球：邊緣一圈細紅
	}
	float out_d = max(d - 1.0, 0.0);
	float streak = noise(vec3(ang*3.0, 1.7, TIME*0.03))*0.6 + noise(vec3(ang*9.0, 4.1, TIME*0.05))*0.4;   // 日冕輻射狀細絲
	float glow = 0.2*exp(-out_d*(3.6 - streak*2.0)) + 0.16*exp(-out_d*1.2)*(0.6 + streak*0.8) + 0.06*exp(-out_d*0.3);
	c += mix(vec3(1.0, 0.62, 0.3), vec3(0.85, 0.85, 1.0), clamp(out_d*0.35, 0.0, 1.0)) * glow * smoothstep(0.88, 1.06, d);
	// 日珥：貼著邊緣噴出的紅色弧
	float prom = smoothstep(0.55, 0.85, noise(vec3(ang*3.0, 9.0, TIME*0.04)));
	c += vec3(1.0, 0.22, 0.08) * prom * exp(-out_d*4.5) * 0.16 * smoothstep(0.95, 1.08, d);
	// 很淡的鏡頭鬼影
	for (int i = 0; i < 3; i++){
		float k = float(i);
		float r = length(screen - star_pos*(-0.45 - k*0.38)) / (star_radius*(0.45 + k*0.5));
		c += vec3(0.25 + k*0.08, 0.3, 0.45 - k*0.08) * 0.014 * smoothstep(1.0, 0.8, r);
	}
	return c;
}

void fragment(){
	vec2 screen = (UV - 0.5) * vec2(aspect, -1.0) * 2.5;
	vec2 p = (screen - center) / radius;
	vec3 L = normalize(light);
	float r = length(p);
	float side = dot(normalize(vec3(p, 0.0) + 1e-5), L);
	vec3 sky = mix(vec3(0.55, 0.35, 0.2), vec3(0.2, 0.48, 1.0), clamp(oxidation*2.0, 0.0, 1.0));
	vec3 col = deep_space(screen, FRAGCOORD.xy);
	vec3 star_light = sun(screen);
	col += star_light * (1.0 - star_front);
	col += sky*(exp(-max(r-1.0, 0.0)*34.0) + 0.2*exp(-max(r-1.0, 0.0)*9.0)) * step(1.0, r) * (0.08 + 0.92*smoothstep(-0.35, 0.7, side));
	for (int i = 0; i < 3; i++){
		vec4 o = others[i];
		if (o.z <= 0.0) continue;
		vec2 u = (screen - o.xy) / o.z;
		float d = length(u);
		vec3 hue = i == 0 ? vec3(0.62,0.34,0.2) : vec3(0.3,0.52,0.72);
		vec2 to_star = normalize(star_pos - o.xy + 1e-4);
		if (i == 1){
			vec3 far = ringed(col, u, normalize(vec3(to_star, 0.45)), 2.5/(o.z*float(textureSize(noise_tex, 0).x)*2.0));
			col = mix(col, far, 0.7);    // 遠景：融進深空
			continue;
		}
		if (d < 1.0){
			vec3 n = vec3(u, sqrt(1.0 - d*d));
			float lit = max(dot(n, normalize(vec3(to_star, 0.35))), 0.0);
			float band = 0.82 + 0.18*sin(u.y*11.0 + noise(vec3(u*3.0, o.w*9.0))*3.0);
			col = mix(col, hue*band*(0.03 + 0.8*lit), smoothstep(1.0, 0.86, d));
		}
	}
	if (meteor_t >= 0.0){
		vec2 head = meteor.xy + meteor.zw*meteor_t;
		vec2 dir = normalize(meteor.zw);
		float back = clamp(dot(head - screen, dir), 0.0, 0.4);
		float d = length(screen - (head - dir*back));
		float fade = smoothstep(0.0, 0.3, meteor_t) * smoothstep(1.0, 0.45, meteor_t);
		float tail = 1.0 - back/0.4;
		col += vec3(0.75,0.85,1.0) * exp(-d*d/0.000018) * tail*tail * fade * 0.6;
		col += vec3(0.6,0.75,1.0) * exp(-length(screen - head)*110.0) * fade * 0.5;
	}
	if (r <= 1.004){
		vec3 n = vec3(p, sqrt(max(1.0-r*r, 0.0)));
		vec3 q = turn(n, spin*0.035);
		float h = terrain(q);
		float sl = mix(0.34, 0.545, clamp(water*1.15, 0.0, 1.0));
		float land = smoothstep(sl-0.002, sl+0.003, h), e = 0.0035;
		vec3 tx = normalize(cross(vec3(0,1,0), n) + 1e-4), ty = cross(n, tx);
		vec3 nb = normalize(n - (tx*(terrain(turn(n+tx*e, spin*0.035))-h) + ty*(terrain(turn(n+ty*e, spin*0.035))-h)) / e * 0.2 * land);
		float alt = clamp((h - sl)*4.5, 0.0, 1.0), lat = abs(q.y);
		float wet = fbm((q+offset)*3.6 + 3.0);
		float arid = smoothstep(0.42, 0.58, wet + (temperature - 0.5)*0.7 + (0.6 - water)*0.3);
		vec3 rock = mix(vec3(0.2,0.16,0.13), vec3(0.34,0.2,0.12), clamp(oxidation*1.6, 0.0, 1.0));
		vec3 ground = mix(rock, vec3(0.5,0.37,0.2), arid*0.7);
		// 只有光能生命會讓陸地與淺海變綠
		float green = clamp(life*1.4, 0.0, 1.0) * smoothstep(0.62, 0.3, arid*0.7 + alt*0.5 + (noise(q*18.0)-0.5)*0.4);
		ground = mix(ground, mix(vec3(0.025,0.095,0.025), vec3(0.11,0.19,0.05), noise(q*24.0)), green);
		ground = mix(ground, vec3(0.19,0.145,0.11), smoothstep(0.3,0.7,alt));
		ground *= 0.65 + 0.7*fbm(q*46.0);
		float shelf = smoothstep(sl-0.045, sl, h);
		vec3 sea = mix(vec3(0.003,0.018,0.062), vec3(0.008,0.052,0.12), smoothstep(sl-0.16, sl, h));
		sea = mix(sea, mix(vec3(0.025,0.21,0.24), vec3(0.03,0.24,0.1), clamp(life, 0.0, 1.0)), shelf*shelf);
		vec3 base = mix(sea, ground, land);
		// 冰與熔岩
		// 冰：外圍是碎浮冰，往高緯併成整片；冰海偏藍、有裂隙與吹雪，陸地積雪但保留山勢。
		float ice_edge = mix(-0.55, 1.2, clamp((temperature - 0.17)/0.45, 0.0, 1.0));
		float reach = lat + (fbm8(q*3.2 + offset) - 0.5)*0.8 + land*alt*0.25 + (fbm(q*24.0) - 0.5)*0.1;
		float solid = smoothstep(ice_edge-0.05, ice_edge+0.2, reach);
		float floe = smoothstep(0.44, 0.60, fbm8(q*17.0 + offset.yzx));
		float ice = max(solid, smoothstep(ice_edge-0.24, ice_edge+0.04, reach)*floe*(1.0 - land*0.6));
		float snow = 0.0;
		if (ice > 0.001){
			vec3 drift = vec3(fbm(q*3.0 + 31.0), fbm(q*3.0 + 47.0), fbm(q*3.0 + 59.0)) - 0.5;
			snow = smoothstep(0.42, 0.68, fbm8(q*vec3(2.6, 5.5, 2.6) + drift*3.0));
			vec3 sea_ice = mix(vec3(0.11,0.24,0.38), vec3(0.34,0.50,0.64), smoothstep(0.36, 0.64, fbm8(q*6.0 + drift*2.0)));
			sea_ice = mix(sea_ice, vec3(0.62,0.68,0.74), snow*0.9);
			// 裂隙：兩組粗細不同的雜訊等值線
			float crack = smoothstep(0.022, 0.004, abs(noise(q*8.0 + drift*5.0) - 0.5));
			crack = max(crack, smoothstep(0.03, 0.006, abs(noise(q*19.0 + drift*9.0) - 0.5))*0.55);
			sea_ice = mix(sea_ice, vec3(0.035,0.13,0.24), crack*(1.0 - snow*0.75));
			vec3 land_snow = mix(vec3(0.44,0.55,0.68), vec3(0.68,0.72,0.76), smoothstep(0.05, 0.55, alt + drift.x*0.6));
			land_snow = mix(land_snow, rock*0.8, smoothstep(0.6, 1.0, alt)*smoothstep(0.55, 0.8, fbm(q*14.0))*0.6);
			vec3 frost = mix(sea_ice, land_snow, land*0.85);
			base = mix(base, frost*(0.97 + 0.06*fbm(q*12.0)), ice);
		}
		float lava = smoothstep(0.72, 0.9, temperature) * smoothstep(0.82, 0.98, ridge(q*5.0 + offset) + (temperature-0.8)*0.5);
		base = mix(base, vec3(0.08,0.035,0.02), smoothstep(0.72, 0.9, temperature)*0.6);
		nb = normalize(mix(nb, n, ice*mix(0.93, 0.78, land)));    // 積雪填平起伏，只留緩和的山勢
		float ndl = dot(n, L), day = max(dot(nb, L), 0.0)*smoothstep(-0.08, 0.2, ndl);
		vec3 c = base*(day*1.65 + 0.012);
		float sp = max(dot(reflect(-L, n), vec3(0,0,1)), 0.0);
		c += vec3(1.0,0.86,0.62)*(pow(sp, 90.0)*0.7 + pow(sp, 14.0)*0.12)*(1.0-land)*(1.0-ice)*(0.55+0.9*noise(q*90.0));
		// 冰面的寬柔反光，以及晨昏線透出的藍
		c += vec3(0.75,0.86,1.0) * pow(sp, 28.0)*0.22 * ice*(1.0 - land)*(1.0 - snow*0.8);
		c += vec3(0.03,0.09,0.2) * ice * smoothstep(-0.28, 0.12, ndl) * (1.0 - smoothstep(0.12, 0.55, ndl));
		c += vec3(1.6,0.45,0.08)*lava;
		float cl = clouds(turn(n, spin*0.052)), sd = clouds(turn(n + L*0.018, spin*0.052));
		c *= 1.0 - clamp(sd,0.0,1.0)*0.5*(1.0-cl*0.5);
		float relief = clamp(1.0 + (cl - sd)*0.9, 0.6, 1.35);
		vec3 sunset = mix(vec3(1.0,0.45,0.2), vec3(1.0), smoothstep(0.0, 0.45, ndl));
		c = mix(c, sunset*(max(ndl,0.0)*1.2 + 0.012)*relief, clamp(cl,0.0,1.0)*0.93);
		// 撞擊在地表：閃光照亮半球、貼著球面傳開的震波、灼熱的撞擊坑與放射狀拋出物
		if (impact.z >= T_IN){
			float ti = impact.z - T_IN, pw = impact.w;
			float th = acos(clamp(dot(q, impact_q), -1.0, 1.0));
			float ring_at = ti*0.28*(0.7 + 0.6*pw);
			float ring = exp(-pow((th - ring_at)/(0.018 + 0.012*pw + ti*0.004), 2.0)) * exp(-ti*0.4) * smoothstep(0.0, 0.2, ti);
			float flash = exp(-ti*2.6) * pw * pow(smoothstep(1.1, 0.0, th), 2.0);
			vec3 tv = normalize(cross(impact_q, vec3(0.0, 1.0, 0.01)));
			vec3 bv = cross(impact_q, tv);
			float az = atan(dot(q, bv), dot(q, tv));
			float rays = 0.35 + 0.65*smooth_noise(vec2(az*5.0 + 20.0, th*7.0));
			float ejecta = smoothstep(0.36*pw + 0.05, 0.0, th) * rays * smoothstep(0.3, 2.0, ti) * (1.0 - smoothstep(40.0, 80.0, ti));
			float crater = smoothstep(0.075*pw + 0.02, 0.0, th) * exp(-ti/12.0);
			c = mix(c, c*0.3 + vec3(0.03,0.02,0.015), ejecta*0.8);
			c = c*(1.0 + flash*4.0) + vec3(1.0,0.8,0.55)*flash*0.9;    // 閃光先照亮地形，再疊一層白熱
			c += vec3(1.0,0.78,0.55) * ring * 0.45 * pw * (0.5 + smooth_noise(vec2(az*10.0, ti*0.3)));
			c += vec3(1.6,0.5,0.1) * crater * (0.7 + 0.6*smooth_noise(q.xy*60.0 + TIME*0.7));
		}
		// 大氣塵埃：整顆星球蒙上一層暗褐色，慢慢散去
		float haze = clamp(air_dust*0.9, 0.0, 0.78);
		c = mix(c*(1.0 - haze*0.35), vec3(0.34,0.22,0.13)*(0.18 + 0.9*smoothstep(-0.2, 0.6, ndl)), haze*0.7);
		float rim = pow(1.0-n.z, 2.6), lit = smoothstep(-0.2, 0.55, ndl);
		c = mix(c, sky*1.15*lit, clamp(rim*0.9 + 0.045*lit, 0.0, 1.0));
		col = mix(col, c, smoothstep(1.004, 0.996, r));
	}
	vec4 smoke;
	vec3 flare = impact_overlay(screen, smoke);
	col = mix(col, smoke.rgb, smoke.a) + flare;
	col += star_light * star_front;
	COLOR = vec4(pow(vec3(1.0) - exp(-col*1.5), vec3(0.95)), 1.0);
}
