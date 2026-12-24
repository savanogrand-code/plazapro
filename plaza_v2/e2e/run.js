// node run.js [test …]   Runs the tests, a few at a time, and fails if any check does.
const fs = require('fs'), path = require('path'), os = require('os');
const { serve, open, W } = require('./kit');
const specs = require('./specs');

(async () => {
  const root = path.resolve(process.env.APP || path.join(__dirname, '../build/web'));
  if (!fs.existsSync(path.join(root, 'index.html'))) throw new Error(`No built app in ${root}. See README.md.`);
  fs.mkdirSync(path.join(__dirname, 'shots'), { recursive: true });
  const want = process.argv.slice(2), wrong = want.filter(n => !specs[n]);
  if (wrong.length) throw new Error(`No test called ${wrong}. There are: ${Object.keys(specs).join(', ')}`);
  const todo = want.length ? want : Object.keys(specs), server = await serve(root);
  let checks = 0, failed = 0;
  const worker = async () => {
    for (let n; (n = todo.shift());) {
      const b = await open(n, server.address().port);
      try { await specs[n](b.t); await b.finish(); } catch (e) { b.bad.push(`stopped: ${String(e).slice(0, 400)}`); await b.t.shot('stopped').catch(() => {}); }
      await b.close();
      checks += b.ok.length + b.bad.length; failed += b.bad.length;
      console.log(`${b.bad.length ? 'FAIL' : 'ok  '} ${n} (${b.ok.length}/${b.ok.length + b.bad.length})${b.bad.map(x => `\n       ✗ ${x}`).join('')}`);
    }
  };
  await Promise.all(Array.from({ length: Math.min(4, Math.max(1, os.cpus().length - 1)) }, worker));
  server.close();
  console.log(`\n${checks - failed} of ${checks} checks passed at ${W} px`);
  process.exit(failed ? 1 : 0);
})().catch(e => { console.error(String(e.message || e)); process.exit(1); });
