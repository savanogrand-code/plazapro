// Packs the built Plaza web app so people download it once, and as little as possible.
//   node scripts/pack_web.mjs build/web
// The code, the drawing engine and the fonts and pictures each get a folder named after what is in them. Browsers keep
// those for good, and a new release only makes people download the folders that really changed.
// Everything is there twice: /b/<folder>/ as it is, and /b/z/<folder>/ pressed as small as brotli can (a quarter less
// than the host does on the fly). vercel.json labels the second kind; flutter_bootstrap.js checks that it works first.
import { createHash } from 'node:crypto';
import { readdirSync, readFileSync, writeFileSync, mkdirSync, renameSync, rmSync, statSync } from 'node:fs';
import { dirname, join, relative } from 'node:path';
import { promisify } from 'node:util';
import { brotliCompress, constants as c } from 'node:zlib';

const root = process.argv[2], press = promisify(brotliCompress);
const files = d => readdirSync(d, { withFileTypes: true }).flatMap(e => (e.isDirectory() ? files(join(d, e.name)) : [join(d, e.name)])).sort();

// Not used by this build, or only for finding faults in the engine
for (const f of files(join(root, 'canvaskit'))) if (/\.symbols$|\/(skwasm|wimp)[^/]*$|\/webparagraph\//.test(f)) rmSync(f);

const pack = (list, into = '') => {
  const h = createHash('sha256');
  for (const f of list) h.update(relative(root, f)).update('\0').update(readFileSync(f)).update('\0');
  const name = h.digest('hex').slice(0, 12);
  for (const f of list) {
    const to = join(root, 'b', name, into, relative(root, f));
    mkdirSync(dirname(to), { recursive: true });
    renameSync(f, to);
  }
  return name + '/';
};
const code = pack(readdirSync(root).filter(n => n.startsWith('main.dart.js')).sort().map(n => join(root, n)));
const engine = pack(files(join(root, 'canvaskit')));
const assets = pack(files(join(root, 'assets')));
for (const d of ['canvaskit', 'assets']) rmSync(join(root, d), { recursive: true, force: true });

writeFileSync(join(root, 'b/ok.json'), '{"ok":true}');
const all = files(join(root, 'b'));
let before = 0, after = 0;
await Promise.all(Array.from({ length: 4 }, async () => {
  for (let f; (f = all.shift());) {
    const raw = readFileSync(f), to = join(root, 'b/z', relative(join(root, 'b'), f));
    const small = await press(raw, { params: { [c.BROTLI_PARAM_QUALITY]: 11, [c.BROTLI_PARAM_LGWIN]: 24, [c.BROTLI_PARAM_SIZE_HINT]: raw.length } });
    mkdirSync(dirname(to), { recursive: true });
    writeFileSync(to, small);
    before += raw.length; after += small.length;
  }
}));

// A name that changes with any of the three: the page uses it to know whether this device has the app already
const fill = (file, pairs) => {
  let s = readFileSync(join(root, file), 'utf8');
  for (const [from, to] of pairs) {
    if (s.split(from).length !== 2) throw new Error(`${file}: "${from}" should be there once`);
    s = s.replace(from, to);
  }
  writeFileSync(join(root, file), s);
};
fill('flutter_bootstrap.js', [["const code = '', engine = '', assets = '';", `const code = '${code}', engine = '${engine}', assets = '${assets}';`]]);
fill('index.html', [["window.plazaRelease = '';", `window.plazaRelease = '${code}${engine}${assets}';`]]);
console.log(`code ${code} engine ${engine} assets ${assets} ${(before / 1048576).toFixed(1)} MB, pressed ${(after / 1048576).toFixed(1)} MB`);
