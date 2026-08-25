// Playground shell: editor on the left, phone-framed canvas on the right,
// status/diagnostics strip along the bottom.

import { createEditor, type EditorHandle } from './editor.js';
import { paint, type PaintResult } from './painter.js';
import { OverlayLayer } from './overlays.js';
import { WasmApp } from './runtime.js';
import { measureStats } from './runtime.js';
import { mockDisplayList } from './mock.js';
import {
  TemplatePicker, loadSession, saveSession, detectBackend, staticWasmUrl,
  type BackendMode, type Template,
} from './templates.js';
import { exportProject, sanitizeProductName } from './export.js';
import type { BuildResult, Diagnostic, DisplayList } from './types.js';

// `safe` is the real portrait safe-area inset of each device, in logical
// points (docs/WASM-ABI.md, "Safe area"). It is handed to the kernel so root
// content lays out clear of the chrome the bezel paints over the canvas, which
// is what lets the Dynamic Island and home indicator be drawn opaque: nothing
// renders underneath them any more. `.ignoresSafeArea()` content legitimately
// passes back under the chrome, and the chrome stays on top.
const DEVICES = [
  { id: 'se', name: 'iPhone SE', w: 375, h: 667, radius: 34, notch: false, homeIndicator: false,
    safe: { top: 20, leading: 0, bottom: 0, trailing: 0 } },
  { id: '16', name: 'iPhone 16', w: 393, h: 852, radius: 52, notch: true, homeIndicator: true,
    safe: { top: 59, leading: 0, bottom: 34, trailing: 0 } },
  { id: 'ipad', name: 'iPad', w: 820, h: 1180, radius: 26, notch: false, homeIndicator: true,
    safe: { top: 24, leading: 0, bottom: 20, trailing: 0 } },
] as const;

type DeviceId = typeof DEVICES[number]['id'];

const MOCK = new URLSearchParams(location.search).get('mock') === '1';

// --- DOM -------------------------------------------------------------------

const $ = <T extends HTMLElement>(sel: string): T => {
  const el = document.querySelector<T>(sel);
  if (!el) throw new Error(`missing element ${sel}`);
  return el;
};

const canvas = $<HTMLCanvasElement>('#preview');
const stage = $<HTMLDivElement>('#stage');
const screen = $<HTMLDivElement>('#screen');
const phone = $<HTMLDivElement>('#phone');
const phoneSlot = $<HTMLDivElement>('#phone-slot');
const overlayHost = $<HTMLDivElement>('#overlays');
const statusText = $<HTMLSpanElement>('#status-text');
const statusDot = $<HTMLSpanElement>('#status-dot');
const statusMeta = $<HTMLSpanElement>('#status-meta');
const problemsEl = $<HTMLDivElement>('#problems');
const logEl = $<HTMLPreElement>('#log');
const reloadBtn = $<HTMLButtonElement>('#reload-module');
const buildBtn = $<HTMLButtonElement>('#build-now');
const deviceSel = $<HTMLSelectElement>('#device');
const tplButton = $<HTMLButtonElement>('#tpl-button');
const tplLabel = $<HTMLSpanElement>('#tpl-label');
const tplPanel = $<HTMLDivElement>('#tpl-panel');
const staticNote = $<HTMLSpanElement>('#static-note');
const staticHow = $<HTMLButtonElement>('#static-how');
const previewHint = $<HTMLParagraphElement>('#preview-hint');
const previewHintText = $<HTMLSpanElement>('#preview-hint-text');
const previewHintDismiss = $<HTMLButtonElement>('#preview-hint-dismiss');
const downloadBtn = $<HTMLButtonElement>('#download');
const exportNote = $<HTMLSpanElement>('#export-note');
const tabProblems = $<HTMLButtonElement>('#tab-problems');
const tabLog = $<HTMLButtonElement>('#tab-log');

const ctx = canvas.getContext('2d')!;

// --- state -----------------------------------------------------------------

let device: DeviceId = '16';
let mode: BackendMode = 'live';
let app: WasmApp | null = null;
let lastGoodWasmUrl: string | null = null;
let lastList: DisplayList | null = null;
let building = false;
let debounce: number | undefined;
let editor: EditorHandle;

// Template session. `pristine` is the untouched source of whatever the buffer
// started from; "edited" is buffer !== pristine, never a mutable flag that can
// drift out of sync with what is actually on screen.
let currentTemplate: Template | null = null;
let pristineSource = '';
let picker: TemplatePicker;

// Static mode: compiled modules keyed by template id. Caching the compiled
// WebAssembly.Module (not the instance) is what makes coming back to a
// template instant -- no 3.6MB refetch, no recompile -- while still handing
// the user a fresh instance with fresh @State.
const moduleCache = new Map<string, WebAssembly.Module>();
let loadSeq = 0;

function isDirty(): boolean {
  return editor !== undefined && editor.getSource() !== pristineSource;
}

function persistSession(): void {
  saveSession({
    templateId: currentTemplate?.id ?? null,
    pristine: pristineSource,
    // Static mode's buffer can never differ from pristine, so this stores the
    // template source verbatim -- which is exactly what should come back.
    buffer: editor.getSource(),
  });
}

/** Point the editor at a source and treat it as the new pristine baseline. */
function adoptSource(source: string, t: Template | null): void {
  currentTemplate = t;
  pristineSource = source;
  editor.setSource(source);   // fires onChange -> scheduleBuild + persist
  picker.setCurrent(t);
  persistSession();
}

function loadTemplate(t: Template): void {
  adoptSource(t.source, t);
  window.clearTimeout(debounce);
  setStatus('busy', `loading ${t.name}…`);
  if (mode === 'static') { void loadPrebuilt(t); return; }
  void build();
}

const overlays = new OverlayLayer(overlayHost, (id, value) => {
  if (!app) return;
  if (app.setText(id, value)) renderAndPaint();
});

// --- status ----------------------------------------------------------------

type StatusKind = 'ok' | 'busy' | 'error' | 'warn' | 'idle';

function setStatus(kind: StatusKind, text: string, meta = ''): void {
  statusDot.dataset.kind = kind;
  statusText.textContent = text;
  statusMeta.textContent = meta;
}

function selectTab(which: 'problems' | 'log'): void {
  const isProblems = which === 'problems';
  tabProblems.classList.toggle('active', isProblems);
  tabLog.classList.toggle('active', !isProblems);
  problemsEl.hidden = !isProblems;
  logEl.hidden = isProblems;
}
tabProblems.addEventListener('click', () => selectTab('problems'));
tabLog.addEventListener('click', () => selectTab('log'));

function showProblems(diags: Diagnostic[], note?: string): void {
  problemsEl.innerHTML = '';
  if (!diags.length) {
    const p = document.createElement('div');
    p.className = 'problem empty';
    p.textContent = note ?? 'No problems.';
    problemsEl.appendChild(p);
    return;
  }
  for (const d of diags) {
    const row = document.createElement('div');
    row.className = `problem ${d.severity}`;
    row.innerHTML =
      `<span class="sev">${d.severity}</span>` +
      `<span class="loc">${escapeHtml(shortFile(d.file))}:${d.line}:${d.column}</span>` +
      `<span class="msg"></span>`;
    row.querySelector('.msg')!.textContent = d.message;
    if (d.inEditor) {
      row.classList.add('clickable');
      row.addEventListener('click', () => jumpTo(d.line, d.column));
    }
    problemsEl.appendChild(row);
  }
}

function shortFile(f: string): string {
  const parts = f.split('/');
  return parts.length > 2 ? parts.slice(-2).join('/') : f;
}

function escapeHtml(s: string): string {
  return s.replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]!));
}

function jumpTo(line: number, column: number): void {
  const doc = editor.view.state.doc;
  if (line < 1 || line > doc.lines) return;
  const l = doc.line(line);
  const pos = Math.min(l.from + Math.max(0, column - 1), l.to);
  editor.view.dispatch({ selection: { anchor: pos }, scrollIntoView: true });
  editor.view.focus();
}

// --- canvas sizing ---------------------------------------------------------

function currentDevice() {
  return DEVICES.find((d) => d.id === device)!;
}

function sizeCanvas(): void {
  const d = currentDevice();
  const dpr = window.devicePixelRatio || 1;

  // CSS size is the LOGICAL size; the backing store is dpr times bigger and
  // the context is scaled so all painting stays in logical coordinates.
  canvas.style.width = `${d.w}px`;
  canvas.style.height = `${d.h}px`;
  canvas.width = Math.round(d.w * dpr);
  canvas.height = Math.round(d.h * dpr);
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);

  screen.style.width = `${d.w}px`;
  screen.style.height = `${d.h}px`;
  screen.style.borderRadius = `${d.radius}px`;
  screen.classList.toggle('has-notch', d.notch);
  screen.classList.toggle('has-home-indicator', d.homeIndicator);
  overlayHost.style.width = `${d.w}px`;
  overlayHost.style.height = `${d.h}px`;

  fitStage();
}

// The phone is laid out at true logical size and then CSS-scaled to fit the
// pane. Because the overlay layer lives inside the same scaled element, the
// <input> rects still line up with the canvas without any extra maths.
function fitStage(): void {
  const d = currentDevice();
  const pad = 48;
  const bezel = 2 * 12;
  const availW = stage.clientWidth - pad;
  const availH = stage.clientHeight - pad;
  const scale = Math.min(1, availW / (d.w + bezel), availH / (d.h + bezel));
  // Scale the phone from its top-left and give the slot the resulting size, so
  // the LAYOUT box shrinks with it. (A bare transform leaves the layout box at
  // full size, and grid/flex centering then clamps the overflow to the top.)
  phone.style.transform = `scale(${scale})`;
  phoneSlot.style.width = `${(d.w + bezel) * scale}px`;
  phoneSlot.style.height = `${(d.h + bezel) * scale}px`;
  stage.dataset.scale = scale.toFixed(3);
}

new ResizeObserver(() => fitStage()).observe(stage);

// devicePixelRatio can change when a window moves between displays.
let dprWatch: MediaQueryList | null = null;
function watchDpr(): void {
  dprWatch?.removeEventListener('change', onDprChange);
  dprWatch = matchMedia(`(resolution: ${window.devicePixelRatio}dppx)`);
  dprWatch.addEventListener('change', onDprChange);
}
function onDprChange(): void { watchDpr(); sizeCanvas(); renderAndPaint(); }
watchDpr();

deviceSel.addEventListener('change', () => {
  device = deviceSel.value as DeviceId;
  sizeCanvas();
  renderAndPaint();
});

// --- painting --------------------------------------------------------------

function paintList(list: DisplayList | null): void {
  const d = currentDevice();
  if (!list) return;
  let res: PaintResult;
  try {
    res = paint(ctx, list, d.w, d.h);
  } catch (e) {
    console.error('[painter] threw while painting:', e);
    setStatus('error', 'painter error', String(e));
    return;
  }
  overlays.sync(res.inputs);
  lastList = list;
  // Debug hook: `__su.list` in the console is the exact display list on screen.
  // Cheap, and the first thing you want when a frame looks wrong.
  (window as unknown as Record<string, unknown>).__su = { list, device: d, paint: res };

  const notes: string[] = [];
  if (res.unknownOps.length) notes.push(`unknown ops: ${res.unknownOps.join(', ')}`);
  if (res.missingSymbols.length) notes.push(`unmapped symbols: ${res.missingSymbols.join(', ')}`);
  if (notes.length) console.warn('[painter]', notes.join(' | '));

  const m = measureStats();
  statusMeta.textContent =
    `${res.opCount} ops · ${res.inputs.length} overlay${res.inputs.length === 1 ? '' : 's'}` +
    (m.calls ? ` · measure ${m.calls} calls / ${m.misses} miss` : '') +
    (notes.length ? ` · ⚠ ${notes.join(' | ')}` : '');
}

// The kernel keeps its insets across renders, so push them only when they can
// actually have changed: a freshly instantiated module (which starts at zero)
// or a different device. This runs before every render, so the very first
// `su_render` of a module already sees the right insets.
let safeAreaApp: WasmApp | null = null;
let safeAreaDevice: DeviceId | null = null;

function applySafeArea(): void {
  if (!app) return;
  if (app === safeAreaApp && device === safeAreaDevice) return;
  const { top, leading, bottom, trailing } = currentDevice().safe;
  app.setSafeArea(top, leading, bottom, trailing);
  safeAreaApp = app;
  safeAreaDevice = device;
}

function renderAndPaint(): void {
  const d = currentDevice();
  if (MOCK) { paintList(mockDisplayList(d.w, d.h)); return; }
  if (!app) return;
  applySafeArea();
  app.render(d.w, d.h);
  const list = app.displayList();
  if (list) paintList(list);
}

// --- events ----------------------------------------------------------------

function toLogical(ev: PointerEvent | WheelEvent): { x: number; y: number } {
  const d = currentDevice();
  const r = canvas.getBoundingClientRect();
  // rect is in post-CSS-transform space, so dividing by its size and
  // multiplying by the logical size undoes the fit scale exactly.
  return {
    x: ((ev.clientX - r.left) / r.width) * d.w,
    y: ((ev.clientY - r.top) / r.height) * d.h,
  };
}

let dragging = false;
let downAt = { x: 0, y: 0 };
let moved = false;

canvas.addEventListener('pointerdown', (ev) => {
  canvas.setPointerCapture(ev.pointerId);
  dragging = true;
  moved = false;
  downAt = toLogical(ev);
  if (app?.drag(downAt.x, downAt.y, 0)) renderAndPaint();
});

canvas.addEventListener('pointermove', (ev) => {
  if (!dragging) return;
  const p = toLogical(ev);
  if (Math.hypot(p.x - downAt.x, p.y - downAt.y) > 3) moved = true;
  if (app?.drag(p.x, p.y, 1)) renderAndPaint();
});

function endDrag(ev: PointerEvent): void {
  if (!dragging) return;
  dragging = false;
  const p = toLogical(ev);
  let dirty = app?.drag(p.x, p.y, 2) ?? false;
  // A pointer that never travelled is a tap. Swift owns hit testing; we only
  // decide which of the two raw gestures this was.
  if (!moved) dirty = (app?.tap(p.x, p.y) ?? false) || dirty;
  if (dirty) renderAndPaint();
}
canvas.addEventListener('pointerup', endDrag);
canvas.addEventListener('pointercancel', endDrag);

canvas.addEventListener('wheel', (ev) => {
  ev.preventDefault();
  if (app?.scroll(ev.deltaX, ev.deltaY)) renderAndPaint();
}, { passive: false });

// rAF loop: always running, but it only repaints when su_tick says something
// actually changed. A module with no su_tick export costs one property check.
function frame(t: number): void {
  if (app && app.tick(t)) renderAndPaint();
  requestAnimationFrame(frame);
}
requestAnimationFrame(frame);

// --- wasm loading ----------------------------------------------------------

function onTrap(err: unknown, where: string): void {
  setStatus('error', `wasm trap in ${where}`, String(err));
  reloadBtn.hidden = false;
  // The last painted frame stays on screen on purpose: a blank preview tells
  // you nothing, a frozen one plus a trap message tells you where you were.
}

async function loadWasm(url: string): Promise<boolean> {
  try {
    const res = await fetch(url, { cache: 'no-store' });
    if (!res.ok) throw new Error(`${res.status} ${res.statusText}`);
    const bytes = await res.arrayBuffer();
    overlays.clear();
    app = await WasmApp.instantiate(bytes, onTrap);
    lastGoodWasmUrl = url;
    reloadBtn.hidden = false;
    renderAndPaint();
    return true;
  } catch (e) {
    console.error('[runtime] failed to load wasm:', e);
    setStatus('error', 'could not load wasm module', String(e));
    logEl.textContent = String(e instanceof Error ? e.stack ?? e.message : e);
    return false;
  }
}

reloadBtn.addEventListener('click', async () => {
  if (!lastGoodWasmUrl) return;
  setStatus('busy', 'reloading module…');
  if (await loadWasm(lastGoodWasmUrl)) setStatus('ok', 'module reloaded');
});

// --- static mode -----------------------------------------------------------
//
// No compiler behind the page: every template was compiled ahead of time by
// Tools/build-static.mjs and is served as a finished module. Loading one is a
// download plus an instantiate, and from there it joins the EXACT same runtime
// path as a live build -- painter, overlays, safe area, events, su_tick are
// none of them aware which mode they are in.

const HINT_KEY = 'swift-ui-wasm.hint.v1';

function mb(bytes: number | undefined): string {
  return bytes ? `${(bytes / 1e6).toFixed(1)} MB` : '';
}

/** Streams the module so a 3.6MB download reports progress instead of hanging. */
async function fetchModule(url: string, expected: number | undefined): Promise<WebAssembly.Module> {
  // Deliberately NOT no-store: on a static host the whole point is that the
  // browser's HTTP cache keeps the module across reloads.
  const res = await fetch(url);
  if (!res.ok) throw new Error(`${res.status} ${res.statusText}`);
  const total = Number(res.headers.get('content-length')) || expected || 0;
  if (!res.body) return WebAssembly.compile(await res.arrayBuffer());

  const reader = res.body.getReader();
  const chunks: Uint8Array[] = [];
  let got = 0;
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    chunks.push(value);
    got += value.length;
    statusMeta.textContent = total
      ? `${(got / 1e6).toFixed(1)} / ${(total / 1e6).toFixed(1)} MB`
      : `${(got / 1e6).toFixed(1)} MB`;
  }
  const bytes = new Uint8Array(got);
  let off = 0;
  for (const c of chunks) { bytes.set(c, off); off += c.length; }
  return WebAssembly.compile(bytes);
}

async function loadPrebuilt(t: Template): Promise<void> {
  const seq = ++loadSeq;                 // a fast second pick wins
  const url = staticWasmUrl(t);
  const cached = moduleCache.get(t.id);
  const started = performance.now();

  setStatus('busy', cached ? `starting ${t.name}…` : `downloading ${t.name}…`, cached ? 'cached' : mb(t.bytes));

  try {
    const module = cached ?? await fetchModule(url, t.bytes);
    if (seq !== loadSeq) return;
    moduleCache.set(t.id, module);

    overlays.clear();
    app = await WasmApp.instantiate(module, onTrap);
    if (seq !== loadSeq) return;
    lastGoodWasmUrl = url;
    reloadBtn.hidden = false;
    renderAndPaint();

    const ms = Math.round(performance.now() - started);
    setStatus('ok', `${t.name} running`, cached ? `from cache · ${ms} ms` : `${mb(t.bytes)} precompiled · ${ms} ms`);
  } catch (e) {
    if (seq !== loadSeq) return;
    console.error('[static] failed to load prebuilt module:', e);
    setStatus('error', `could not load ${t.name}`, String(e));
    logEl.textContent = `GET ${url}\n${String(e)}`;
    selectTab('log');
  }
}

/** The honest replacement for the build log in a mode that never builds. */
function staticExplainer(): void {
  problemsEl.innerHTML = '';
  const box = document.createElement('div');
  box.className = 'static-explain';
  box.innerHTML =
    '<p><strong>This build cannot compile Swift.</strong> It is a static site: ' +
    'all templates were compiled to WebAssembly ahead of time, so the preview is ' +
    'real and fully interactive, but the editor is read-only.</p>' +
    '<p>To edit the Swift and watch it rebuild, run the playground locally — ' +
    'that needs the swift.org toolchain, which is what <code>make setup</code> installs:</p>' +
    '<pre class="static-cmd">git clone the repo\nmake setup\nnpm run dev   # then open http://localhost:5173</pre>' +
    '<p class="static-foot">See the README for the full setup. Xcode\u2019s bundled Swift ' +
    'cannot target wasm; the swift.org toolchain can.</p>';
  problemsEl.appendChild(box);
}

function enterStaticMode(): void {
  // The Build button does not exist here -- not disabled, not hidden-but-focusable.
  buildBtn.remove();
  staticNote.hidden = false;
  staticHow.addEventListener('click', () => { selectTab('problems'); staticExplainer(); });

  document.body.classList.add('static-mode');
  tabProblems.textContent = 'About';
  tabLog.textContent = 'Log';
  staticExplainer();
  logEl.textContent =
    'Static build. Modules were precompiled by Tools/build-static.mjs (swift build -c release, ' +
    'then wasm-opt -Os). There is no compiler in the browser.';

  // First-run hint: one line, near the preview, dismissible for good.
  let dismissed = false;
  try { dismissed = localStorage.getItem(HINT_KEY) === 'dismissed'; } catch { /* private mode */ }
  if (!dismissed) {
    previewHintText.textContent =
      'That phone is running real SwiftUI — the Swift on the left, compiled to WebAssembly. Tap, drag and scroll it.';
    previewHint.hidden = false;
    previewHintDismiss.addEventListener('click', () => {
      previewHint.hidden = true;
      try { localStorage.setItem(HINT_KEY, 'dismissed'); } catch { /* ignore */ }
    });
  }
}

// --- Xcode export ----------------------------------------------------------
//
// Identical in both modes, and server-free in both: exportProject() builds the
// zip bytes in the page. Static mode's buffer is read-only, so it exports the
// template verbatim; live mode exports whatever is in the buffer RIGHT NOW,
// which is the entire promise of the button.

const EXPORT_IDLE_NOTE = 'Real Xcode project, not a source dump.';
let exportNoteTimer: number | undefined;

function setExportNote(state: 'idle' | 'done' | 'error', text: string, holdMs = 0): void {
  window.clearTimeout(exportNoteTimer);
  exportNote.dataset.state = state;
  exportNote.textContent = text;
  if (holdMs) {
    exportNoteTimer = window.setTimeout(
      () => setExportNote('idle', EXPORT_IDLE_NOTE),
      holdMs,
    );
  }
}

/**
 * Entry count straight out of the zip's end-of-central-directory record, so
 * the confirmation counts what is actually in the file the user just got
 * rather than a number kept in sync by hand.
 */
function zipEntryCount(bytes: Uint8Array): number {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  // Store-only, no archive comment: the EOCD is the last 22 bytes. Scan a
  // little anyway so a future comment or padding cannot silently mislead.
  for (let at = bytes.length - 22; at >= 0 && at > bytes.length - 512; at--) {
    if (view.getUint32(at, true) === 0x06054b50) return view.getUint16(at + 10, true);
  }
  return 0;
}

/** The Xcode product name, and therefore the folder and zip name. */
function exportName(): string {
  return sanitizeProductName(currentTemplate?.name ?? 'MyApp');
}

function downloadZip(): void {
  const product = exportName();
  let bytes: Uint8Array;
  try {
    bytes = exportProject({ productName: product, source: editor.getSource() });
  } catch (e) {
    console.error('[export] failed to build the zip:', e);
    setExportNote('error', `export failed — ${String(e)}`, 8000);
    return;
  }

  const url = URL.createObjectURL(new Blob([bytes as BlobPart], { type: 'application/zip' }));
  const a = document.createElement('a');
  a.href = url;
  a.download = `${product}.zip`;
  // Not appended to the DOM: a detached anchor still activates, and this way a
  // stray element can never survive a failure between here and revoke().
  a.click();
  // Revoking synchronously can race the download in some engines; a task turn
  // is enough for every browser to have taken the blob.
  setTimeout(() => URL.revokeObjectURL(url), 60_000);

  const files = zipEntryCount(bytes);
  setExportNote('done', `${product}.zip · ${files} files · opens in Xcode 16+`, 12_000);
}

downloadBtn.addEventListener('click', downloadZip);

// --- build loop ------------------------------------------------------------

async function build(): Promise<void> {
  if (MOCK) return;
  // Belt and braces: static mode never reaches here (no Build button, no
  // Cmd-S, read-only buffer), and if it somehow did, POSTing /api/build to a
  // file host would fail with a misleading "dev server unreachable".
  if (mode === 'static') return;
  if (building) return;                 // the server coalesces; don't pile up
  building = true;
  buildBtn.disabled = true;
  const started = performance.now();
  setStatus('busy', 'building…');

  try {
    const res = await fetch('/api/build', {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ source: editor.getSource() }),
    });
    const result = (await res.json()) as BuildResult;
    logEl.textContent = result.raw ?? '(no compiler output)';
    const diags = result.diagnostics ?? [];
    editor.showDiagnostics(diags);

    if (result.ok) {
      showProblems(diags, 'No problems.');
      const errs = diags.filter((d) => d.severity === 'error').length;
      const warns = diags.length - errs;
      await loadWasm(result.wasmUrl!);
      if (!app) return;
      setStatus(warns ? 'warn' : 'ok', warns ? `built with ${warns} warning${warns === 1 ? '' : 's'}` : 'built');
      statusMeta.textContent = `${result.ms ?? Math.round(performance.now() - started)} ms`;
      selectTab(warns ? 'problems' : 'problems');
    } else {
      // KEEP the last good module rendering. Never blank the preview.
      showProblems(diags, 'Build failed — see the build log tab.');
      const inEditor = diags.filter((d) => d.inEditor && d.severity === 'error').length;
      setStatus('error', inEditor ? `${inEditor} error${inEditor === 1 ? '' : 's'}` : 'build failed');
      statusMeta.textContent = app ? 'showing last good build' : 'no build yet';
      selectTab(diags.length ? 'problems' : 'log');
    }
  } catch (e) {
    setStatus('error', 'dev server unreachable', String(e));
    logEl.textContent = String(e);
  } finally {
    building = false;
    buildBtn.disabled = false;
  }
}

function scheduleBuild(): void {
  if (mode === 'static') { persistSession(); picker.renderLabel(); return; }
  window.clearTimeout(debounce);
  debounce = window.setTimeout(build, 500);
  setStatus('idle', 'edited');
  // Cheap enough to do per keystroke, and it means a reload never loses work
  // even if the tab dies between builds.
  persistSession();
  picker.renderLabel();
}

buildBtn.addEventListener('click', () => { window.clearTimeout(debounce); void build(); });

// --- boot ------------------------------------------------------------------

async function boot(): Promise<void> {
  // Probe FIRST: everything below branches on the answer, and it is one
  // request that both backends answer in a few milliseconds. `mock` skips it
  // -- the mock painter talks to neither backend.
  if (!MOCK) {
    try {
      mode = await detectBackend();
    } catch {
      mode = 'live';   // unreachable in practice; detectBackend swallows.
    }
    console.log(`[boot] backend: ${mode}`);
  }

  editor = createEditor($('#editor'), {
    onChange: scheduleBuild,
    onSave: () => { window.clearTimeout(debounce); void build(); },
    readOnly: mode === 'static',
  });
  if (mode === 'static') enterStaticMode();

  deviceSel.innerHTML = DEVICES
    .map((d) => `<option value="${d.id}"${d.id === device ? ' selected' : ''}>${d.name} · ${d.w}×${d.h}</option>`)
    .join('');
  sizeCanvas();

  picker = new TemplatePicker({
    button: tplButton,
    label: tplLabel,
    panel: tplPanel,
    isDirty,
    onPick: (t) => loadTemplate(t),
    onRevert: () => { if (currentTemplate) loadTemplate(currentTemplate); },
  });

  await seedEditor();
  picker.renderLabel();

  if (mode === 'static') return;   // seedEditor already loaded the module

  if (MOCK) {
    document.body.classList.add('mock');
    setStatus('warn', 'mock painter', 'painting mock.ts — the wasm module is not loaded');
    showProblems([], 'Mock mode: ?mock=1 in the URL. Remove it to build real Swift.');
    logEl.textContent = 'Mock mode. The display list comes from web/src/mock.ts.';
    renderAndPaint();
    // Overlay edits have nowhere to go in mock mode, but the pool still runs
    // so overlay positioning is verifiable here.
    return;
  }

  await build();
}

// Decide what the editor opens on:
//   1. the buffer the user last left, restored verbatim (edits included);
//   2. otherwise the first template by `order` -- a working example beats an
//      empty pane on a first visit;
//   3. otherwise whatever is on disk, which is the pre-template behaviour.
async function seedEditor(): Promise<void> {
  let templates: Template[] = [];
  let scanError: unknown = null;
  try {
    templates = await picker.preload();
  } catch (e) {
    scanError = e;
    console.warn('[templates] scan failed:', e);
  }

  // Static mode: the buffer is read-only, so "restore the buffer verbatim" has
  // no meaning. Restore the CHOICE of template instead and load its module.
  if (mode === 'static') {
    const wanted = loadSession()?.templateId ?? null;
    const t = templates.find((x) => x.id === wanted) ?? templates[0] ?? null;
    if (!t) {
      setStatus('error', 'no templates', scanError ? String(scanError) : 'templates.json listed nothing');
      return;
    }
    adoptSource(t.source, t);
    await loadPrebuilt(t);
    return;
  }

  const session = loadSession();
  if (session) {
    const t = templates.find((x) => x.id === session.templateId) ?? null;
    currentTemplate = t;
    // Prefer the template's CURRENT source as the pristine baseline: if the
    // file changed on disk since the session was stored, the stale copy would
    // otherwise mark an untouched buffer as edited forever.
    pristineSource = t ? t.source : session.pristine;
    editor.setSource(session.buffer);
    picker.setCurrent(t);
    return;
  }

  if (templates.length) {
    adoptSource(templates[0]!.source, templates[0]!);
    return;
  }

  try {
    const r = await fetch('/api/source');
    const j = (await r.json()) as { ok: boolean; source: string };
    adoptSource(j.source ?? '', null);
  } catch (e) {
    if (!MOCK) setStatus('error', 'could not read ContentView.swift', String(e));
  }
}

void boot();
