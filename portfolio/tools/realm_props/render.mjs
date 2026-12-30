// Renders the realm furniture modelled in scene.html with three.js, through
// the same camera as the Blender props: from 50 degrees up, no perspective.
//
//   npm i three playwright-core      (anywhere; needs Chrome installed)
//   NODE_PATH=... node tools/realm_props/render.mjs <three dir> <out dir> [name ...]
//
// Then `python tools/realm_props/pack.py <out dir>` crops the pictures into
// assets/dungeon/props and adds them to props.json.
import fs from 'fs';
import http from 'http';
import path from 'path';
import { createRequire } from 'module';
import { fileURLToPath } from 'url';

const [three, out, ...only] = process.argv.slice(2);
const { chromium } = createRequire(path.resolve(three, '../x.js'))('playwright-core');
const here = path.dirname(fileURLToPath(import.meta.url));
const stone = path.join(here, '../../assets/dungeon/env');
fs.mkdirSync(out, { recursive: true });

const types = { '.html': 'text/html', '.js': 'text/javascript', '.webp': 'image/webp' };
const server = http.createServer((q, r) => {
  const u = decodeURIComponent(q.url.split('?')[0]);
  const f = u.startsWith('/three/') ? path.join(three, u.slice(7))
    : u.startsWith('/stone/') ? path.join(stone, u.slice(7)) : path.join(here, 'scene.html');
  fs.readFile(f, (e, b) => { r.writeHead(e ? 404 : 200, { 'content-type': types[path.extname(f)] ?? '' }); r.end(b); });
}).listen(0);

const browser = await chromium.launch({ channel: 'chrome', args: ['--use-angle=d3d11', '--ignore-gpu-blocklist'] });
const page = await browser.newPage();
page.on('console', (m) => m.type() === 'error' && console.log(m.text().slice(0, 600)));
page.on('pageerror', (e) => console.log(String(e).slice(0, 600)));
await page.goto(`http://localhost:${server.address().port}/`);
await page.waitForFunction(() => window.ready, null, { timeout: 30000 });
const meta = {};
for (const name of await page.evaluate(() => window.names)) {
  if (only.length && !only.includes(name)) continue;
  for (const layer of ['base', 'glow']) {
    const { png, pivot } = await page.evaluate(([n, l]) => window.shoot(n, l), [name, layer]);
    fs.writeFileSync(path.join(out, `${name}.${layer}.png`), Buffer.from(png.split(',')[1], 'base64'));
    meta[name] = pivot;
  }
}
fs.writeFileSync(path.join(out, 'meta.json'), JSON.stringify(meta));
await browser.close();
server.close();
