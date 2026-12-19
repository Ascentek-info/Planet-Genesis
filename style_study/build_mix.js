// 由 index.html 取出幾何與風格程式，接上 A／B 切換與生成音樂
const fs = require('fs');
const src = fs.readFileSync(__dirname + '/index.html', 'utf8');
const core = src.slice(src.indexOf('const TAU'), src.indexOf('const W = 1500'));
const app = fs.readFileSync(__dirname + '/mix_app.js', 'utf8');
fs.writeFileSync(__dirname + '/mix.html', `<!doctype html>
<html lang="zh-Hant"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Planet Genesis A＋B 與音樂試作</title>
<style>
body{margin:0;background:#101216;color:#eee;font:15px/1.6 "Microsoft JhengHei",system-ui,sans-serif;text-align:center}
nav{display:flex;gap:10px;justify-content:center;flex-wrap:wrap;margin:14px}
button{font:inherit;min-height:44px;padding:6px 18px;border-radius:22px;border:1px solid #667;background:#1d222b;color:#eee;cursor:pointer}
button.on{background:#d9e8e4;color:#14222a}
canvas{width:96%;max-width:1200px;border-radius:10px;cursor:pointer}
p{color:#9aa;margin:8px}
</style>
<nav><button id="bSound">開啟音樂</button><button id="bA" class="on">觀察（A）</button><button id="bB">圖鑑（B）</button><button id="bMut">突變一次</button></nav>
<canvas id="cv" width="1200" height="620"></canvas>
<p>點生物或星球會發出牠的音型。突變後的子代沿用親代旋律，只做小幅改動；節數越多，音越多。</p>
<script>
${core}
${app}
</script></html>`);
