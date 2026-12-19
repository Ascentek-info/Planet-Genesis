shader_type canvas_item;
// 以距離場做出高度，再由法線打光（移植自 style_study/real2）。mode 1 為博物學圖鑑上色。
uniform vec4 seg[8];
uniform int seg_count = 1;
uniform vec4 org[12];
uniform float view_size = 300.0;   // 控制項邊長（虛擬像素）
uniform vec2 view_rect = vec2(300.0, 300.0);
uniform float zoom = 1.0;
uniform vec2 pan = vec2(0.0);
uniform float time_s = 0.0;
uniform float seed = 0.0;
uniform vec3 tint : source_color = vec3(0.35, 0.82, 0.78);
uniform float transparency = 0.3;
uniform float lum = 0.3;
uniform bool shell = false;
uniform bool silicon = false;
uniform int symmetry = 0;
uniform int mode = 0;

float hash(vec3 p){ p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3)); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x){ vec3 i = floor(x), f = fract(x); f = f*f*(3.0-2.0*f);
	return mix(mix(mix(hash(i), hash(i+vec3(1,0,0)), f.x), mix(hash(i+vec3(0,1,0)), hash(i+vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i+vec3(0,0,1)), hash(i+vec3(1,0,1)), f.x), mix(hash(i+vec3(0,1,1)), hash(i+vec3(1,1,1)), f.x), f.y), f.z); }
float fbm(vec3 p){ float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++){ s += a*noise(p); p = p*2.03 + 7.1; a *= 0.5; } return s / 0.94; }
float smin(float a, float b, float k){ float h = clamp(0.5 + 0.5*(b-a)/k, 0.0, 1.0); return mix(b, a, h) - k*h*(1.0-h); }

float body_sdf(vec2 p){
	float d = 1e4;
	for (int i = 0; i < seg_count; i++){
		vec2 q = p - seg[i].xy, r = seg[i].zw;
		float a = atan(q.y, q.x), k = 1.0;
		if (symmetry >= 2) k += 0.085 * cos(float(symmetry) * a + seed);
		if (silicon){ float w = 6.28318 / 7.0; k *= cos(w*0.5) / cos(mod(a + seed, w) - w*0.5) * 1.07; }
		float di = (length(q / (r*k)) - 1.0) * min(r.x, r.y) * k;
		d = seg_count == 1 ? di : smin(d, di, 9.0);
	}
	float amp = silicon ? 1.0 : 9.0;
	return d + (noise(vec3(p*0.028, seed + time_s*0.35)) - 0.5) * amp;
}

float sq(float v){ return v * v; }

// 高度＝距離場做出的穹頂＋表面起伏。法線用固定間距取樣，避免螢幕微分的方塊顆粒。
float height_at(vec2 p, float th){
	float x = clamp(-body_sdf(p)/th, 0.0, 1.0), dome = sqrt(x*(2.0-x));
	vec3 q = vec3(p*0.055, seed + time_s*0.1);
	float h = dome*th*0.8 + ((fbm(q*0.8) - 0.5)*6.0 + (noise(q*3.0) - 0.5)*0.7)*dome;
	return silicon ? floor(h/9.0)*9.0*0.6 + h*0.4 : h;
}

void fragment(){
	vec2 p = (UV - 0.5) * view_rect / zoom + pan;
	float d = body_sdf(p);
	float th = max(seg[0].w, 30.0);
	float inside = smoothstep(1.2, -1.2, d);
	float x = clamp(-d/th, 0.0, 1.0), dome = sqrt(x*(2.0-x));
	vec3 q = vec3(p*0.055, seed + time_s*0.1);
	float grain = fbm(q*2.0), pit = noise(q*5.0);
	const float EPS = 1.2;
	float h0 = height_at(p, th);
	vec3 n = normalize(vec3(-(height_at(p + vec2(EPS, 0.0), th) - h0)/EPS*0.8, -(height_at(p + vec2(0.0, EPS), th) - h0)/EPS*0.8, 1.0));
	vec3 L = normalize(vec3(-0.6, -0.65, 0.48)), H = normalize(L + vec3(0,0,1));
	float wrap = clamp(dot(n,L)*0.5 + 0.5, 0.0, 1.0), diff = max(dot(n,L), 0.0);
	float fres = pow(1.0 - clamp(n.z, 0.0, 1.0), 2.2);
	float back = pow(max(dot(n.xy, -L.xy), 0.0), 1.5) * (1.0 - x*0.5);
	vec3 sheen = mix(tint, vec3(1.0), 0.55);
	vec3 body = tint*(0.035 + 0.42*wrap*wrap + 0.16*smoothstep(0.42, 0.72, grain)*wrap) + tint*tint*back*0.75;
	float codex_ink = 0.0;
	for (int i = 0; i < 12; i++){
		float fi = float(i), rr = org[i].z;
		vec2 v = (p - org[i].xy - n.xy*7.0) / rr;
		float k = length(v) + (noise(vec3(p*0.13, fi)) - 0.5)*0.22, blur = org[i].w;
		float m = smoothstep(1.0 + 0.3*blur, 0.86 - 0.2*blur, k) * inside;
		vec2 vc = v / max(length(v), 1.0);   // 夾在球面上，避免遠處像素算出無限大
		vec3 on = vec3(vc, sqrt(max(1.0 - dot(vc,vc), 0.0)));
		vec3 oc = mix(tint, vec3(1.0, 0.95, 0.85), 0.3)*(0.12 + 0.95*max(dot(on,L), 0.0)) + pow(max(dot(on,H), 0.0), 24.0)*0.45;
		oc += tint*0.35*pow(1.0 - on.z, 2.0);
		body *= 1.0 - 0.45*exp(-sq((length(v - vec2(0.3, 0.35)) - 0.9)*2.5))*(1.0 - blur);
		body = mix(body, oc, m*(0.9 - 0.3*transparency - 0.45*blur));
		codex_ink = max(codex_ink, exp(-sq((length(p - org[i].xy) - rr)/0.9)) * inside);
	}
	body += sheen*fres*(0.28 + 0.7*wrap);
	body += vec3(1.0, 0.97, 0.92)*(pow(max(dot(n,H), 0.0), 70.0)*0.55 + pow(max(dot(n,H), 0.0), 9.0)*0.13);
	body += sheen*smoothstep(0.72, 0.92, pit)*diff*0.07;
	body += tint*lum*(0.12 + 0.25*smoothstep(0.5, 0.8, grain));

	float rim = exp(-sq(d/(shell ? 2.6 : 1.3)));
	float inner_shell = shell ? exp(-sq((d + 8.0)/2.0)) : 0.0;
	if (mode == 0){
		body += sheen*(rim*(shell ? 0.7 : 0.3) + inner_shell*0.45);
		float a_in = mix(0.98, 0.55, transparency);
		float halo = exp(-max(d, 0.0)/(9.0 + 16.0*lum)) * (0.1 + 0.4*lum) * step(0.0, d);
		float a = max(max(inside*a_in, rim*0.55), halo);
		vec3 c = mix(tint, body + sheen*rim*0.2, clamp(inside + rim, 0.0, 1.0));
		COLOR = vec4(c, a);
	} else {
		vec3 wash = mix(vec3(0.95, 0.91, 0.82), tint*0.75 + 0.1, 0.55 - 0.3*transparency);
		wash *= 0.88 + 0.24*fbm(vec3(p*0.03, seed));
		float hatch = step(0.62, fract((p.x + p.y*1.3)/6.0)) * smoothstep(0.1, 0.9, dot(p/th, vec2(0.5, 0.7))) * (1.0 - smoothstep(0.0, 0.6, x));
		float line = max(max(exp(-sq(d/(shell ? 2.4 : 1.3))), inner_shell*0.8), codex_ink*0.8);
		vec3 ink = vec3(0.19, 0.14, 0.11);
		COLOR = vec4(mix(wash, ink, clamp(line + hatch*inside*0.6, 0.0, 1.0)), max(inside, line));
	}
}
