const cv = document.getElementById('cv'), c = cv.getContext('2d');
const $ = id => document.getElementById(id);
let view = 0, child = { ...G[2] }, gen = 1, hit = -1, hitAt = -9, now = 0;

// ── 聲音：D 大調五聲，柔和長音＋鐘琴，全部即時合成 ──
const SCALE = [0, 2, 4, 7, 9];
const freq = n => 146.83 * 2 ** ((Math.floor(n / 5) * 12 + SCALE[((n % 5) + 5) % 5]) / 12);
const CHORDS = [[0, 3, 7], [-1, 2, 6], [-2, 3, 5], [1, 4, 8]];   // 五聲音階上的級數
function engine(ac){
  const out = ac.createGain(), comp = ac.createDynamicsCompressor(); out.gain.value = .8; out.connect(comp).connect(ac.destination);
  const verb = ac.createConvolver(), len = ac.sampleRate * 4 | 0, ir = ac.createBuffer(2, len, ac.sampleRate), R = rng(99);
  for (let ch = 0; ch < 2; ch++){ const d = ir.getChannelData(ch); for (let i = 0; i < len; i++) d[i] = (R()*2 - 1) * (1 - i/len) ** 3; }
  verb.buffer = ir; const wet = ac.createGain(); wet.gain.value = .22; verb.connect(wet).connect(out);
  const tone = (f, t, dur, vol, attack, type = 'sine') => {
    const o = ac.createOscillator(), g = ac.createGain(); o.type = type; o.frequency.value = f;
    g.gain.setValueAtTime(0, t); g.gain.linearRampToValueAtTime(vol, t + attack); g.gain.exponentialRampToValueAtTime(.0001, t + dur);
    o.connect(g); g.connect(out); g.connect(verb); o.start(t); o.stop(t + dur + .05);
  };
  const bell = (n, t, vol = .11) => { tone(freq(n), t, 2.6, vol, .006); tone(freq(n) * 4.0, t, .5, vol * .16, .004); };
  const pad = (i, t) => { for (const n of CHORDS[i % 4]){ tone(freq(n), t, 11, .04, 3.5, 'triangle'); tone(freq(n) * 1.004, t, 11, .025, 4); }
                          tone(freq(CHORDS[i % 4][0] - 5), t, 11, .07, 3); };
  const M = rng(17); let bar = 0, next = 0;
  return { bell, schedule(until){
    while (next < until){
      pad(bar, next);
      for (let k = 0; k < 8; k++) if (M() < .34) bell(10 + CHORDS[bar % 4][M()*3 | 0] + (M() < .3 ? 1 : 0), next + k + M()*.05, .05 + M()*.04);
      next += 8; bar++;
    } } };
}
// 音型由基因決定：節數＝音數，體型＝音高，seed＝走向
function motif(g){
  const R = rng(g.seed), n = Math.max(3, Math.min(g.seg > 1 ? g.seg : 4, 7));
  let v = g.r > 60 ? 5 : g.r > 45 ? 8 : 11;
  return Array.from({ length:n }, () => (v += (R()*5 | 0) - 2));
}
const childMotif = () => { const m = motif(G[2]); if (gen > 1){ const R = rng(gen * 31); m[R()*m.length | 0] += R() < .5 ? -1 : 1; } while (m.length < child.seg) m.push(m[m.length - 1] + 2); return m.slice(0, Math.max(3, child.seg)); };

let ac = null, snd = null, timer = 0;
$('bSound').onclick = () => {
  if (ac){ ac.close(); ac = snd = null; clearInterval(timer); $('bSound').textContent = '開啟音樂'; return; }
  ac = new AudioContext(); snd = engine(ac);
  const pump = () => snd.schedule(ac.currentTime + 4); pump(); timer = setInterval(pump, 1000);
  $('bSound').textContent = '關閉音樂';
};
const play = notes => notes.forEach((n, i) => snd && snd.bell(n, ac.currentTime + .03 + i*.17, .14));
for (const [id, v] of [['bA', 0], ['bB', 1]]) $(id).onclick = () => { view = v; $('bA').classList.toggle('on', !v); $('bB').classList.toggle('on', !!v); };
$('bMut').onclick = () => {
  const R = rng(++gen * 101);
  child = { ...child, seg: Math.max(3, Math.min(8, child.seg + (R() < .6 ? 1 : -1))), hue:(child.hue + (R()*50 - 25) + 360) % 360, shell: R() < .25 ? !child.shell : child.shell };
  child.app = child.seg; hit = 3; hitAt = now; play(childMotif());
};

const SPOTS = [[190, 310, 1.45], [520, 180, 1.1], [860, 180, 1.1], [690, 450, .95]];
const NAMES = ['星球', '球形體', '鞭毛體', '分節體'];
cv.onclick = e => {
  const b = cv.getBoundingClientRect(), x = (e.clientX - b.left) * 1200 / b.width, y = (e.clientY - b.top) * 620 / b.height;
  const i = SPOTS.findIndex(s => Math.hypot(x - s[0], y - s[1]) < 140);
  if (i < 0) return;
  hit = i; hitAt = now; play(i === 0 ? [0, 3, 5, 7] : i === 3 ? childMotif() : motif(G[i - 1]));
};
function draw(t){
  now = t; const st = STYLES[view];
  c.save(); st.bg(c, 1200, 620); c.restore();
  SPOTS.forEach(([x, y, s], i) => {
    const age = t - hitAt;
    if (i === hit && age < 1.6){ c.beginPath(); c.arc(x, y, 70 + age*80, 0, TAU); c.strokeStyle = view ? `rgba(70,55,35,${.5*(1 - age/1.6)})` : `rgba(190,240,255,${.6*(1 - age/1.6)})`; c.lineWidth = 2; c.stroke(); }
    c.save(); c.translate(x, y); c.scale(s, s);
    if (i === 0) st.planet(c, t); else { const g = i === 3 ? child : G[i - 1]; st.life(c, g, body(g, t)); }
    c.restore();
    if (view){ c.fillStyle = '#4a3a2a'; c.font = '20px "DFKai-SB","KaiTi",serif'; c.textAlign = 'center';
      c.fillText(`圖 ${i + 1}　${NAMES[i]}${i === 3 ? `（第 ${gen} 代）` : ''}`, x, i ? y + 140 : y + 215); }
  });
}
(function loop(ms){ draw((ms || 0) / 1000); requestAnimationFrame(loop); })();

// 自我檢查：?check 離線算 24 秒音訊，回報峰值與 RMS
if (location.search === '?check'){
  const off = new OfflineAudioContext(2, 44100 * 24, 44100), s = engine(off); s.schedule(24);
  off.startRendering().then(b => { const d = b.getChannelData(0); let p = 0, q = 0; for (const v of d){ p = Math.max(p, Math.abs(v)); q += v*v; } document.title = `peak=${p.toFixed(3)} rms=${Math.sqrt(q / d.length).toFixed(3)}`; });
}
