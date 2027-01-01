// node build.mjs CHROME OUT ХТО [sheet] [рухи…] — малює кадри персонажа і пакує їх у OUT/ХТО (webp + skin.json)
import {page} from './srv.mjs'; import fs from 'fs'; import path from 'path'; import {execFileSync} from 'child_process';
const here = path.dirname(new URL(import.meta.url).pathname);
const [chrome, out, who, ...rest] = process.argv.slice(2);
const sheet = rest[0] === 'sheet'; const want = sheet ? rest.slice(1) : rest;
const work = path.join(here, 'work', who); fs.mkdirSync(work, {recursive: true});
const {p, end} = await page('rig.js', chrome);
try {
  const N = want.length ? want : await p.evaluate(() => names);
  for (const m of N) {
    const o = await p.evaluate((w, m, s) => render(w, m, s), who, m, sheet ? (process.env.PET_FRAMES || '0,6,12').split(',').map(Number) : null);
    const d = path.join(work, 'f_' + m); fs.rmSync(d, {recursive: true, force: true}); fs.mkdirSync(d);
    o.forEach((x, k) => fs.writeFileSync(path.join(d, String(k).padStart(3, '0') + '.png'), Buffer.from(x.split(',')[1], 'base64')));
    console.log(who, m, o.length);
  }
} finally { await end(); }
if (!sheet) execFileSync('python3', [path.join(here, 'pack.py'), work, path.join(out, who), who], {stdio: 'inherit'});
