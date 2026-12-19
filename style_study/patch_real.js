// real.html -> real2.html：接上 mix 版音樂，加強生物立體感與星球細節
const fs = require('fs'), rd = f => fs.readFileSync(__dirname + '/' + f, 'utf8').replace(/\r/g, '');
let h = rd('real.html');
const sub = (a, b) => { if (!h.includes(a)) throw new Error('missing: ' + a.slice(0, 60)); h = h.replace(a, () => b); };
const between = (a, b, v) => { const i = h.indexOf(a), j = h.indexOf(b); if (i < 0 || j < 0) throw new Error('missing block ' + a); h = h.slice(0, i) + v + h.slice(j); };

// 高解析度＋雜訊改查貼圖（編譯與運算都快很多）
sub('width="1400" height="760"', 'width="2100" height="1140"');
sub('precision highp float;', '#extension GL_OES_standard_derivatives : enable\nprecision highp float;\nuniform sampler2D N;');
between('float noise(vec3 x){', 'float fbm(vec3 p){', `float noise(vec3 x){ vec3 i = floor(x), f = fract(x); f = f*f*(3.-2.*f);
  vec2 rg = texture2D(N, (i.xy + vec2(37.,17.)*i.z + f.xy + .5)/256.).yx; return mix(rg.x, rg.y, f.z); }
`);
sub('mat2 rot(float a)', `float fbm8(vec3 p){ float a = .5, s = 0.; for (int i = 0; i < 8; i++){ s += a*noise(p); p = p.yzx*2.07 + 3.7; a *= .52; } return s; }
float ridge(vec3 p){ float a = .5, s = 0.; for (int i = 0; i < 6; i++){ float v = 1. - abs(noise(p)*2. - 1.); s += a*v*v; p = p.yzx*2.11 + 5.3; a *= .5; } return s; }
float terrain(vec3 q){ vec3 w = vec3(fbm(q*3.), fbm(q*3.+11.), fbm(q*3.+23.)); float c = fbm8(q*2.1 + (w-.5)*1.7);
  return c + smoothstep(.52,.68,c)*(ridge(q*7.+w)-.45)*.22; }
float clouds(vec3 q){
  for (int i = 0; i < 4; i++){ float fi = float(i);
    vec3 c = normalize(vec3(sin(fi*2.4+.6), sin(fi*1.7+2.)*.7, cos(fi*2.4+.6)));
    float k = smoothstep(.6, 0., length(q-c)), a = k*k*5.*(c.y > 0. ? 1. : -1.), s = sin(a), co = cos(a);
    q = q*co + cross(c,q)*s + c*dot(c,q)*(1.-co); }
  vec3 w = vec3(fbm(q*4.), fbm(q*4.+9.), fbm(q*4.+19.)) - .5;
  float band = fbm8(q*vec3(2.6,4.6,2.6) + w*2.6);
  return smoothstep(.49,.74,band) * (.45 + .75*fbm(q*17. + w*4.));
}
mat2 rot(float a)`);

between('// ── 星球 ──', '// ── 顯微生物', `// ── 星球 ──
vec3 planet(vec2 p, float R, vec3 col){
  vec3 L = normalize(vec3(-.65, .5, .55));
  float r = length(p)/R;
  float side = dot(normalize(vec3(p,0.)+1e-5), L);
  col += (vec3(.2,.48,1.)*exp(-max(r-1.,0.)*34.) + vec3(.08,.2,.55)*exp(-max(r-1.,0.)*9.)*.5) * step(1.,r) * (.08 + .92*smoothstep(-.35,.7,side));
  if (r > 1.004) return col;
  vec3 n = vec3(p/R, sqrt(max(1.-r*r, 0.)));
  vec3 q = n; q.xz *= rot(T*.035);
  float h = terrain(q), sl = .535;
  float land = smoothstep(sl-.002, sl+.003, h), e = .0035;
  vec3 tx = normalize(cross(vec3(0,1,0), n) + 1e-4), ty = cross(n, tx);
  vec3 qx = n + tx*e, qy = n + ty*e; qx.xz *= rot(T*.035); qy.xz *= rot(T*.035);
  vec3 nb = normalize(n - (tx*(terrain(qx)-h) + ty*(terrain(qy)-h)) / e * .2 * land);
  float alt = clamp((h - sl)*6.5, 0., 1.), lat = abs(q.y);
  float wet = fbm(q*3.6 + 3.) + (noise(q*40.)-.5)*.08;
  float arid = smoothstep(.42,.58, wet + .18*exp(-pow((lat-.33)*6.,2.)));
  vec3 ground = mix(vec3(.025,.085,.022), vec3(.09,.15,.045), noise(q*24.));
  ground = mix(ground, mix(vec3(.42,.29,.14), vec3(.55,.42,.23), fbm(q*14.)), arid);
  ground = mix(ground, vec3(.19,.145,.11), smoothstep(.25,.6,alt));
  ground = mix(ground, vec3(.86,.89,.93), smoothstep(.72,.95, alt + lat*.25 + (noise(q*60.)-.5)*.2));
  ground *= .65 + .7*fbm(q*46.);
  float shelf = smoothstep(sl-.045, sl, h);
  vec3 sea = mix(vec3(.003,.018,.062), vec3(.008,.052,.12), smoothstep(.38,.52,h));
  sea = mix(sea, vec3(.025,.21,.24), shelf*shelf) * (.9 + .2*noise(q*30.));
  vec3 base = mix(sea, ground, land);
  base = mix(base, vec3(.8,.87,.93), smoothstep(.79,.83, lat + (fbm8(q*11.)-.5)*.42));
  float ndl = dot(n,L), day = max(dot(nb,L), 0.) * smoothstep(-.08,.2,ndl);
  vec3 c = base*(day*1.65 + .012);
  float sp = max(dot(reflect(-L,n), vec3(0,0,1)), 0.);
  c += vec3(1.,.86,.62) * (pow(sp,90.)*.7 + pow(sp,14.)*.12) * (1.-land) * (.55 + .9*noise(q*90.));
  vec3 cq = n; cq.xz *= rot(T*.052);
  float cl = clouds(cq), sd = clouds(cq + L*.018);
  c *= 1. - clamp(sd,0.,1.)*.5*(1.-cl*.5);
  float relief = clamp(1. + (cl - sd)*.9, .6, 1.35);
  vec3 sunset = mix(vec3(1.,.45,.2), vec3(1.), smoothstep(0.,.45,ndl));
  c = mix(c, sunset*(max(ndl,0.)*1.2 + .012)*relief, clamp(cl,0.,1.)*.93);
  float rim = pow(1.-n.z, 2.6), lit = smoothstep(-.2,.55,ndl);
  c = mix(c, vec3(.27,.56,1.)*lit, clamp(rim*.9 + .045*lit, 0., 1.));
  c += vec3(1.,.38,.12)*pow(1.-n.z,1.4)*exp(-pow(ndl*6.,2.))*.3;
  return mix(col, c, smoothstep(1.004,.996,r));
}

`);

// 生物：由距離場做出高度，算法線打光；胞器畫成立體小球
between('vec3 cell(vec3 col', 'vec3 hairline(', `vec3 cell(vec3 col, vec2 p, float d, float seed, vec3 tint, float th, float spread){
  float inside = smoothstep(1.2, -1.2, d);
  float x = clamp(-d/th, 0., 1.), dome = sqrt(x*(2.-x));
  vec3 q = vec3(p*.055, seed + T*.1);
  float grain = fbm(q*2.), pit = noise(q*5.);
  float height = dome*th*.8 + (fbm(q*.8)-.5)*7.*dome + (pit-.5)*.55*dome;
  vec3 n = normalize(vec3(-dFdx(height)*1.5, dFdy(height)*1.5, 1.));
  vec3 L = normalize(vec3(-.6,-.65,.48)), H3 = normalize(L + vec3(0,0,1));
  float diff = max(dot(n,L), 0.), wrap = clamp(dot(n,L)*.5+.5, 0., 1.);
  float fres = pow(1.-clamp(n.z,0.,1.), 2.2);
  float back = pow(max(dot(n.xy, -L.xy), 0.), 1.5) * (1.-x*.5);
  vec3 body = tint*(.035 + .42*wrap*wrap + .16*smoothstep(.42,.72,grain)*wrap);
  body += tint*tint*back*.75;
  // 內部胞器：依深度遮蔽，各自受光
  for (int i = 0; i < 11; i++){
    float fi = float(i);
    vec2 o = (vec2(hash(vec3(seed,fi,1.)), hash(vec3(seed,fi,2.))) - .5) * vec2(spread, th*1.15);
    if (spread > 150.) o = vec2((fi/10.-.5)*spread + (hash(vec3(seed,fi,1.))-.5)*14., (hash(vec3(seed,fi,2.))-.5)*th*.8);
    o += 2.2*vec2(sin(T*.7+fi*2.), cos(T*.9+fi));
    float rr = i == 0 && spread < 150. ? th*.36 : 4. + 8.*hash(vec3(seed,fi,3.));
    vec2 v = (p - o - n.xy*7.)/rr;
    float k = length(v) + (noise(vec3(p*.13, fi))-.5)*.22;
    float blur = hash(vec3(seed,fi,4.));
    float m = smoothstep(1.+.3*blur, .86-.2*blur, k) * inside;
    vec3 on = vec3(v, sqrt(max(1.-dot(v,v), 0.)));
    float od = max(dot(on,L), 0.);
    vec3 oc = mix(tint, vec3(1.,.95,.85), .3)*(.12 + .95*od) + pow(max(dot(on,H3),0.), 24.)*.45;
    oc += tint*.35*pow(1.-on.z, 2.);
    oc *= .7 + .6*noise(vec3(p*.3, fi+seed));
    body *= 1. - .45*exp(-pow((length(v-vec2(.3,.35))-.9)*2.5, 2.))*(1.-blur);
    body = mix(body, oc, m*(.97-.35*blur));
  }
  // 表膜：菲涅耳、高光、凹凸反光
  vec3 sheen = mix(tint, vec3(1.), .55);
  body += sheen*fres*(.28 + .7*wrap);
  body += vec3(1.,.97,.92)*(pow(max(dot(n,H3),0.), 70.)*.55 + pow(max(dot(n,H3),0.), 9.)*.13);
  body += sheen*smoothstep(.72,.92,pit)*diff*.07;
  col = mix(col, col*(.2+.5*x*0.) + body, inside*.96);
  col += sheen*exp(-pow(d/1.3, 2.))*.3;
  col += tint*exp(-max(d,0.)/13.)*step(0.,d)*.16;
  return col;
}
`);
sub('r - R + wob(p, 11.), 11., tint, 62.)', 'r - R + wob(p, 11.), 11., tint, 66., 118.)');
sub('d, 23., tint, 47.)', 'd, 23., tint, 45., 120.)');
sub('37., tint, 42.)', '37., tint, 36., 208.)');

sub('vec2 px = vec2(gl_FragCoord.x, H - gl_FragCoord.y);', 'vec2 px = vec2(gl_FragCoord.x, H*1.5 - gl_FragCoord.y)/1.5;');
sub("hash(vec3(px, fract(T))) - .5)*.022", "hash(vec3(px, fract(T))) - .5)*.016");

// 貼圖、編譯時間、音樂
sub("const sh = (type, src)", "gl.getExtension('OES_standard_derivatives');\nconst t0 = performance.now();\nconst sh = (type, src)");
sub("const T = gl.getUniformLocation(pr, 'T');", `const T = gl.getUniformLocation(pr, 'T');
{ const R = rng(1), base = Uint8Array.from({ length:65536 }, () => R()*256), px = new Uint8Array(262144);
  for (let y = 0; y < 256; y++) for (let x = 0; x < 256; x++){ const i = y*256 + x; px[i*4] = base[i]; px[i*4+1] = base[((y-17)&255)*256 + ((x-37)&255)]; px[i*4+3] = 255; }
  gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
  gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, 256, 256, 0, gl.RGBA, gl.UNSIGNED_BYTE, px);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR); }`);
sub("const still = new URLSearchParams", `cv.onclick = e => {
  const b = cv.getBoundingClientRect(), x = (e.clientX-b.left)*1400/b.width, y = (e.clientY-b.top)*760/b.height;
  const i = [[285,380,220],[720,215,120],[1140,240,140],[925,560,170]].findIndex(s => Math.hypot(x-s[0], y-s[1]) < s[2]);
  if (i >= 0){ if (!ac) toggle(); play(i ? motif(GENES[i-1]) : [0,3,5,7]); }
};
draw(0); const px1 = new Uint8Array(4); gl.readPixels(0,0,1,1,gl.RGBA,gl.UNSIGNED_BYTE,px1);
if (!document.title.startsWith('ERR')) document.title = 'ready ' + Math.round(performance.now()-t0) + 'ms';
const still = new URLSearchParams`);
sub('<script>\nconst FS', '<script src="music.js"></script>\n<script>\nconst FS');
sub('<canvas id="cv"', '<button id="bSound">開啟音樂</button>\n<canvas id="cv"');
sub('body{margin:0;', 'button{font:inherit;min-height:44px;margin-top:12px;padding:6px 22px;border-radius:22px;border:1px solid #567;background:#141c24;color:#eee;cursor:pointer}body{margin:0;');
sub('全部由 Shader 即時計算，沒有圖片素材。', '畫面與音樂都是即時計算。點星球或生物會發出牠的旋律。');
fs.writeFileSync(__dirname + '/real2.html', h);

// 音樂引擎原樣取自 mix_app.js
const m = rd('mix_app.js');
const eng = m.slice(m.indexOf('// ── 聲音'), m.indexOf('const childMotif'));
const ctl = m.slice(m.indexOf('let ac = null'), m.indexOf('for (const [id, v]'));
fs.writeFileSync(__dirname + '/music.js', `// 由 patch_real.js 從 mix_app.js 取出
const rng = s => () => ((s = (s + 0x6D2B79F5) | 0, s = Math.imul(s ^ (s >>> 15), 1 | s), s ^= s + Math.imul(s ^ (s >>> 7), 61 | s), (s ^ (s >>> 14)) >>> 0) / 4294967296);
const GENES = [{ seed:11, r:74, seg:1 }, { seed:23, r:50, seg:1 }, { seed:37, r:40, seg:5 }];
${eng}
const $ = id => document.getElementById(id);
${ctl.replace("$('bSound').onclick = () => {", "const toggle = () => {")}$('bSound').onclick = toggle;
`);
