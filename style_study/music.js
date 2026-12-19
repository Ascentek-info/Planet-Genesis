// 由 patch_real.js 從 mix_app.js 取出
const rng = s => () => ((s = (s + 0x6D2B79F5) | 0, s = Math.imul(s ^ (s >>> 15), 1 | s), s ^= s + Math.imul(s ^ (s >>> 7), 61 | s), (s ^ (s >>> 14)) >>> 0) / 4294967296);
const GENES = [{ seed:11, r:74, seg:1 }, { seed:23, r:50, seg:1 }, { seed:37, r:40, seg:5 }];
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

const $ = id => document.getElementById(id);
let ac = null, snd = null, timer = 0;
const toggle = () => {
  if (ac){ ac.close(); ac = snd = null; clearInterval(timer); $('bSound').textContent = '開啟音樂'; return; }
  ac = new AudioContext(); snd = engine(ac);
  const pump = () => snd.schedule(ac.currentTime + 4); pump(); timer = setInterval(pump, 1000);
  $('bSound').textContent = '關閉音樂';
};
const play = notes => notes.forEach((n, i) => snd && snd.bell(n, ac.currentTime + .03 + i*.17, .14));
$('bSound').onclick = toggle;
