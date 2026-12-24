/**
 * 토스 미니앱 묶음(.ait)을 만든다. `npm run build`
 * 게임 빌드 → 안 쓰는 파일 빼기 → 토스 다리 넣기 → ait build.
 * 올리기(ait deploy)는 하지 않는다.
 *
 * `npm run preview` 는 흉내 SDK(fake_sdk.ts)를 끼워 build/toss_preview 에 만든다. python tools/serve_web.py 8770 build/toss_preview
 */
import { execSync } from 'node:child_process';
import { cpSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { build } from 'esbuild';

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, '..');
const preview = process.argv.includes('--preview');
const out = preview ? join(root, 'build/toss_preview') : join(here, 'dist');
const run = (cmd, cwd) => execSync(cmd, { cwd, stdio: 'inherit' });

// 1. 게임. 그리기 엔진(CanvasKit)을 구글 서버에서 받지 않고 묶음에 함께 넣는다(외부 코드 실행 금지).
if (!process.argv.includes('--skip-flutter')) {
  run('flutter build web --release --pwa-strategy=none --no-web-resources-cdn --output build/toss_web', root);
}
rmSync(out, { recursive: true, force: true });
cpSync(join(root, 'build/toss_web'), out, { recursive: true });

// 2. 토스에서 쓰지 않는 파일
for (const f of [
  'flutter_service_worker.js', 'manifest.json', 'version.json', 'favicon.png', 'icons', '.last_build_id',
]) rmSync(join(out, f), { recursive: true, force: true });
for (const f of readdirSync(join(out, 'canvaskit'), { recursive: true })) {
  if (/skwasm|\.symbols$/.test(f)) rmSync(join(out, 'canvaskit', f), { force: true });
}

// 3. 토스 다리
await build({
  entryPoints: [join(here, 'bridge.ts')],
  outfile: join(out, 'toss_bridge.js'),
  bundle: true, minify: true, format: 'iife', target: ['es2020', 'safari15'], legalComments: 'none',
  alias: preview ? { '@apps-in-toss/web-framework': join(here, 'fake_sdk.ts') } : {},
});

// 4. index.html·시작 코드
const edit = (file, pairs) => {
  let s = readFileSync(join(out, file), 'utf8');
  for (const [from, to] of pairs) {
    if (s.search(from) < 0) throw new Error(`${file} 에서 바꿀 곳을 찾지 못했어요: ${from}`);
    s = s.replace(from, to);
  }
  writeFileSync(join(out, file), s);
};
edit('index.html', [
  [/ *<!-- 링크를 공유했을 때[\s\S]*?(?= *<!--\s*시작 속도)/, ''], // 공유 미리보기·홈 화면 아이콘은 토스가 맡는다
  [/ *<link rel="preconnect" href="https:\/\/www\.gstatic\.com"[^>]*>\r?\n/, ''],
  [/(?= *<\/style>)/, '    #splash .col { box-sizing: border-box; padding: var(--toss-top, 44px) 0 var(--toss-bottom, 0px); }\n'],
  [/(?= *<script src="flutter_bootstrap\.js")/, '  <script src="toss_bridge.js"></script>\n'],
]);
edit('flutter_bootstrap.js', [[/await _flutter\.loader\.load\(/, 'await window.marmotToss?.ready;\n    await _flutter.loader.load(']]);

// 5. 외부 주소가 남아 있지 않은지, 용량(풀린 크기 100MB 이하)을 확인한다.
if (/https?:\/\/(?!www\.w3\.org)/.test(readFileSync(join(out, 'index.html'), 'utf8'))) throw new Error('index.html 에 외부 주소가 남아 있어요');
const size = readdirSync(out, { recursive: true, withFileTypes: true })
  .filter((e) => e.isFile()).reduce((n, e) => n + statSync(join(e.parentPath, e.name)).size, 0);
console.log(`풀린 크기 ${(size / 1048576).toFixed(1)}MB (한도 100MB)`);
if (size > 100 * 1048576) throw new Error('100MB 를 넘었어요');

if (!preview) run('npx ait build', here);
