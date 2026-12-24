/**
 * 첫 화면이 얼마나 빨리 뜨는지 잰다(출시 기준: 10초 이내). 먼저 `npm run preview`.
 * 느린 휴대폰 흉내: CPU 4배 느리게, 회선 속도·지연 제한. gzip 유무를 함께 잰다. 약 40초.
 */
import { spawn } from 'node:child_process';
import { existsSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { dirname, extname, join, normalize } from 'node:path';
import { fileURLToPath } from 'node:url';
import { gzipSync } from 'node:zlib';

const dir = join(dirname(fileURLToPath(import.meta.url)), '../build/toss_preview');
const browser = [
  'C:/Program Files/Google/Chrome/Application/chrome.exe',
  'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
].find(existsSync);
if (!browser) throw new Error('Chrome 이나 Edge 를 찾지 못했어요');

const types = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.json': 'application/json', '.webp': 'image/webp', '.png': 'image/png' };
const zipped = new Map();
let gzip = true;
const server = createServer((q, s) => {
  const p = normalize(decodeURIComponent(q.url.split('?')[0])).replace(/[\\/]$/, '/index.html');
  const f = join(dir, p);
  if (!f.startsWith(normalize(dir)) || !existsSync(f)) return s.writeHead(404).end();
  let b = readFileSync(f);
  const h = { 'content-type': types[extname(f)] ?? 'application/octet-stream', 'cache-control': 'no-store' };
  if (gzip && /\.(js|wasm|json|html|ttf|otf|bin)$/.test(f)) {
    if (!zipped.has(f)) zipped.set(f, gzipSync(b));
    b = zipped.get(f); h['content-encoding'] = 'gzip';
  }
  s.writeHead(200, h).end(b);
}).listen(0, '127.0.0.1');
await new Promise((r) => server.once('listening', r));

const prof = mkdtempSync(join(tmpdir(), 'marmot-measure-'));
const proc = spawn(browser, ['--headless=new', '--remote-debugging-port=0', `--user-data-dir=${prof}`, '--no-first-run', '--window-size=390,844', 'about:blank']);
const port = await new Promise((r) => proc.stderr.on('data', (d) => { const m = /ws:\/\/127\.0\.0\.1:(\d+)/.exec(d); if (m) r(m[1]); }));
const page = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find((t) => t.type === 'page');
const ws = new WebSocket(page.webSocketDebuggerUrl);
await new Promise((r) => (ws.onopen = r));
let id = 0; const wait = new Map();
ws.onmessage = (m) => { const d = JSON.parse(m.data); wait.get(d.id)?.(d.result); wait.delete(d.id); };
const cmd = (method, params = {}) => new Promise((r) => { wait.set(++id, r); ws.send(JSON.stringify({ id, method, params })); });

try {
  await cmd('Network.enable'); await cmd('Page.enable');
  await cmd('Emulation.setCPUThrottlingRate', { rate: 4 });
  await cmd('Emulation.setDeviceMetricsOverride', { width: 390, height: 844, deviceScaleFactor: 3, mobile: true });
  for (const [name, mbps, latency, gz] of [
    ['LTE 20Mbps, 압축', 20, 60, true], ['LTE 20Mbps, 압축 없음', 20, 60, false],
    ['느린 회선 8Mbps, 압축', 8, 120, true], ['느린 회선 8Mbps, 압축 없음', 8, 120, false],
  ]) {
    gzip = gz;
    await cmd('Network.emulateNetworkConditions', { offline: false, latency, downloadThroughput: (mbps * 1e6) / 8, uploadThroughput: 1e6 });
    await cmd('Page.navigate', { url: 'about:blank' });
    await cmd('Page.navigate', { url: `http://127.0.0.1:${server.address().port}/` });
    let v;
    for (let i = 0; i < 300; i++) {
      await new Promise((r) => setTimeout(r, 100));
      v = (await cmd('Runtime.evaluate', { returnByValue: true, expression: `(()=>{const p=performance.getEntriesByName('first-contentful-paint')[0];return {fcp:p&&p.startTime,gone:!!document.querySelector('flutter-view')&&!document.getElementById('splash')&&performance.now()}})()` }))?.result?.value;
      if (v?.gone) break;
    }
    console.log(`${name}: 첫 그림 ${(v.fcp / 1000).toFixed(1)}초, 누를 수 있는 화면 ${v.gone ? (v.gone / 1000).toFixed(1) + '초' : '30초 넘음'}`);
  }
} finally {
  await cmd('Browser.close').catch(() => {});
  server.close();
  await new Promise((r) => setTimeout(r, 800));
  try { rmSync(prof, { recursive: true, force: true }); } catch {}
}
process.exit(0);
