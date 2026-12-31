// srv.mjs — локальна сторінка у прихованому Chrome (WebGL), щоб малювати кадри
import http from 'http'; import fs from 'fs'; import path from 'path'; import os from 'os'; import puppeteer from 'puppeteer-core'; import {execFileSync} from 'child_process';
const here = path.dirname(new URL(import.meta.url).pathname);
export async function page(js, chrome) {
  execFileSync(path.join(here, 'node_modules/.bin/esbuild'), [path.join(here, js), '--bundle', '--format=iife', '--outfile=' + path.join(here, 'out.js'), '--log-level=error']);
  const s = http.createServer((q, a) => {
    const u = path.normalize(decodeURIComponent(q.url.split('?')[0])).replace(/^\/+/, '');
    if (!u) { a.setHeader('content-type', 'text/html'); return a.end('<body style="margin:0"><script src="/out.js"></script>'); }
    const f = path.join(here, u); if (!f.startsWith(here + path.sep)) { a.statusCode = 403; return a.end(); }
    fs.readFile(f, (e, d) => { if (e) { a.statusCode = 404; a.end(); } else a.end(d); });
  }).listen(0, '127.0.0.1');
  await new Promise(r => s.on('listening', r));
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'voltix-pet-'));
  const b = await puppeteer.launch({executablePath: chrome, headless: true, userDataDir: dir, protocolTimeout: 300000,
    args: ['--use-angle=gl-egl', '--ignore-gpu-blocklist', '--enable-webgl', '--enable-unsafe-swiftshader', '--no-first-run']});
  const p = await b.newPage();
  p.on('console', m => console.error('[page]', m.text().slice(0, 200))); p.on('pageerror', e => console.error('[error]', e.message));
  await p.goto(`http://127.0.0.1:${s.address().port}/`);
  return {p, end: async () => { await b.close(); s.close(); fs.rmSync(dir, {recursive: true, force: true}); }};
}
