// Headless driver for the wasm module: same ABI as the browser host, with a
// crude text metric. Used for smoke tests and, later, the conformance harness.
import { WASI } from 'node:wasi';
import { readFile } from 'node:fs/promises';

export async function load(path) {
  const wasi = new WASI({ version: 'preview1', args: [path], env: {}, returnOnExit: true });
  const mod = await WebAssembly.compile(await readFile(path));
  let inst;
  const dec = new TextDecoder();
  const imports = {
    ...wasi.getImportObject(),
    host: {
      // NOTE: memory.buffer is replaced when wasm memory grows, so it must be
      // re-read on every call rather than captured once.
      measure_text: (ptr, len, size, weight) => {
        const s = dec.decode(new Uint8Array(inst.exports.memory.buffer, ptr, len));
        let w = 0;
        for (const ch of s) w += /[iljtfr.,:;'!|]/.test(ch) ? 0.32 : /[mwMW@]/.test(ch) ? 0.88 : /[A-Z0-9]/.test(ch) ? 0.62 : 0.53;
        return w * size * (weight >= 600 ? 1.04 : 1);
      },
    },
  };
  inst = await WebAssembly.instantiate(mod, imports);
  wasi.start(inst);

  const e = inst.exports;
  const readResult = () =>
    JSON.parse(dec.decode(new Uint8Array(e.memory.buffer, e.su_result_ptr(), e.su_result_len())));

  return {
    exports: e,
    render(w = 393, h = 852) { e.su_render(w, h); return readResult(); },
    tap(x, y) { return e.su_tap(x, y) === 1; },
    drag(x, y, phase) { return e.su_drag(x, y, phase) === 1; },
    scroll(dx, dy) { return e.su_scroll(dx, dy) === 1; },
    setText(id, text) {
      const bytes = new TextEncoder().encode(text);
      const ptr = e.su_alloc(bytes.length);
      new Uint8Array(e.memory.buffer, ptr, bytes.length).set(bytes);
      const changed = e.su_set_text(id, ptr, bytes.length) === 1;
      e.su_free(ptr, bytes.length);
      return changed;
    },
    tick(ms) { return e.su_tick(ms) === 1; },
    metrics() { return { lookups: e.su_metrics_lookups(), misses: e.su_metrics_misses() }; },
  };
}

if (import.meta.url === `file://${process.argv[1]}`) {
  // Content-agnostic smoke test: renders the current Playground app, dumps the
  // display list, then exercises every export in the ABI against whatever the
  // app happens to contain.
  const app = await load(process.argv[2] ?? '.build/wasm32-unknown-wasip1/debug/Playground.wasm');
  let frame = app.render();

  console.log(`frame ${frame.w}x${frame.h} -- ${frame.ops.length} ops`);
  for (const o of frame.ops) {
    const g = `${o.x},${o.y} ${o.w}x${o.h}`.padEnd(26);
    if (o.op === 'text') console.log(`  text   ${g} "${o.t}"  ${o.size}px/${o.weight} ${o.fill} ${o.align}`);
    else if (o.op === 'input') console.log(`  INPUT  ${g} #${o.id} "${o.text}" placeholder="${o.placeholder}"`);
    else if (o.op === 'image') console.log(`  symbol ${g} ${o.sym} ${o.fill}`);
    else if (o.op === 'pop') console.log(`  pop`);
    else console.log(`  ${o.op.padEnd(7)}${g} ${o.fill ?? ''}${o.radius ? ' r' + o.radius : ''}${o.a !== undefined ? ' a' + o.a : ''}`);
  }

  const counts = frame.ops.reduce((a, o) => ((a[o.op] = (a[o.op] ?? 0) + 1), a), {});
  console.log('\nop mix:', Object.entries(counts).map(([k, v]) => `${k}=${v}`).join(' '));

  // Probe a grid of points for tap targets rather than assuming any layout.
  let taps = 0, before = JSON.stringify(frame.ops);
  for (let y = 4; y < frame.h; y += 17) {
    for (let x = 4; x < frame.w; x += 29) if (app.tap(x, y)) { taps++; x = frame.w; }
  }
  const after = JSON.stringify(app.render().ops);
  console.log(`taps that changed state: ${taps}  (display list ${before === after ? 'UNCHANGED -- suspicious' : 'changed'})`);

  frame = app.render();
  const input = frame.ops.find(o => o.op === 'input');
  if (input) {
    console.log(`overlay #${input.id}: setText -> ${app.setText(input.id, 'harness')}`);
    const echoed = app.render().ops.find(o => o.op === 'input');
    console.log(`  reads back: "${echoed?.text}"`);
  } else console.log('no native overlay in this app');

  console.log(`scroll(0,120) -> ${app.scroll(0, 120)}`);
  app.drag(100, 400, 0); app.drag(100, 360, 1); app.drag(100, 360, 2);

  let animating = 0;
  for (let t = 0; t <= 1000; t += 50) if (app.tick(t)) animating++;
  console.log(`animation frames requested over 1s: ${animating}`);

  const m = app.metrics();
  console.log(`text metrics: ${m.lookups} lookups, ${m.misses} misses (${(100 * (1 - m.misses / m.lookups)).toFixed(1)}% cached)`);
}
