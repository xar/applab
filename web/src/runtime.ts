// The wasm host. Implements docs/WASM-ABI.md on the browser side:
// a WASI preview1 environment, the `host.measure_text` import, and typed
// wrappers around every `su_*` export.
//
// Everything here is defensive on purpose. The Swift side is under active
// development, so any export may be missing at any moment; a missing export
// produces one clear console warning and a no-op, never a thrown exception
// that blanks the preview.

import { WASI, ConsoleStdout, OpenFile, File } from '@bjorn3/browser_wasi_shim';
import type { DisplayList } from './types.js';
import { FONT_STACK } from './painter.js';

// ---------------------------------------------------------------------------
// Text measurement
//
// `measure_text` is called synchronously from the Swift layout pass, many times
// per frame -- it is the known hot path of the whole system. Two caches:
//   1. utf8 decode cache, keyed by ptr|len, is NOT safe (memory is reused), so
//      we decode every call but keep it cheap with a single shared decoder.
//   2. width cache keyed by `size|weight|string`, which IS safe and is the one
//      that matters. Layout re-measures the same strings constantly.
// ---------------------------------------------------------------------------

const measureCanvas = document.createElement('canvas');
const measureCtx = measureCanvas.getContext('2d')!;
const widthCache = new Map<string, number>();
const decoder = new TextDecoder('utf-8');
const encoder = new TextEncoder();

let measureCalls = 0;
let measureMisses = 0;

export function measureStats(): { calls: number; misses: number; entries: number } {
  return { calls: measureCalls, misses: measureMisses, entries: widthCache.size };
}

export function resetMeasureStats(): void {
  measureCalls = 0;
  measureMisses = 0;
}

function measure(text: string, size: number, weight: number): number {
  measureCalls++;
  const key = `${size}|${weight}|${text}`;
  const hit = widthCache.get(key);
  if (hit !== undefined) return hit;
  measureMisses++;
  measureCtx.font = `${weight || 400} ${size}px ${FONT_STACK}`;
  const w = measureCtx.measureText(text).width;
  widthCache.set(key, w);
  return w;
}

// ---------------------------------------------------------------------------

export interface SuExports {
  memory: WebAssembly.Memory;
  _start?: () => void;
  su_render?: (w: number, h: number) => void;
  su_result_ptr?: () => number;
  su_result_len?: () => number;
  su_alloc?: (len: number) => number;
  su_free?: (ptr: number, len: number) => void;
  su_tap?: (x: number, y: number) => number;
  su_drag?: (x: number, y: number, phase: number) => number;
  su_scroll?: (dx: number, dy: number) => number;
  su_set_text?: (id: number, ptr: number, len: number) => number;
  su_tick?: (timeMs: number) => number;
  su_set_safe_area?: (top: number, leading: number, bottom: number, trailing: number) => void;
}

export type TrapHandler = (err: unknown, where: string) => void;

const REQUIRED = ['su_render', 'su_result_ptr', 'su_result_len'] as const;
const OPTIONAL = ['su_alloc', 'su_free', 'su_tap', 'su_drag', 'su_scroll', 'su_set_text', 'su_tick', 'su_set_safe_area'] as const;

export class WasmApp {
  readonly exports: SuExports;
  readonly missing: string[] = [];
  readonly exitCode: number;
  private trapped = false;
  private onTrap: TrapHandler;
  private warned = new Set<string>();

  private constructor(exports: SuExports, exitCode: number, onTrap: TrapHandler) {
    this.exports = exports;
    this.exitCode = exitCode;
    this.onTrap = onTrap;
    for (const name of [...REQUIRED, ...OPTIONAL]) {
      if (typeof (exports as unknown as Record<string, unknown>)[name] !== 'function') this.missing.push(name);
    }
    if (this.missing.length) {
      console.warn(
        `[runtime] wasm module is missing ${this.missing.length} su_* export(s): ` +
        `${this.missing.join(', ')}. Those features are disabled; everything else still works.`,
      );
    }
  }

  /**
   * `source` may be raw bytes or an already-compiled `WebAssembly.Module`.
   * Static mode caches the compiled module per template, so switching back to
   * one skips both the 3.6MB download and the compile, while still getting a
   * FRESH instance -- a cached instance would restore whatever @State the user
   * left behind, which is not what picking a template from the list means.
   */
  static async instantiate(source: BufferSource | WebAssembly.Module, onTrap: TrapHandler): Promise<WasmApp> {
    // stdin is an empty file; stdout/stderr go to the browser console. Swift
    // `print` is the primary debugging channel for the kernel, so this matters.
    const wasi = new WASI(
      ['playground.wasm'],
      [],
      [
        new OpenFile(new File(new Uint8Array())),
        ConsoleStdout.lineBuffered((line) => console.log('%c[swift]', 'color:#f8a', line)),
        ConsoleStdout.lineBuffered((line) => console.warn('%c[swift]', 'color:#f66', line)),
      ],
      // browser_wasi_shim's Debug.enable() treats `undefined` as TRUE, so
      // omitting this option floods the console with `wasi:` syscall traces.
      { debug: false },
    );

    // The import closes over a mutable holder because the instance does not
    // exist yet at import-construction time.
    let memory: WebAssembly.Memory | null = null;

    const imports: WebAssembly.Imports = {
      wasi_snapshot_preview1: wasi.wasiImport as unknown as WebAssembly.ModuleImports,
      host: {
        measure_text(ptr: number, len: number, size: number, weight: number): number {
          if (!memory) return 0;
          // CRITICAL: memory.buffer is REPLACED (detached and swapped) whenever
          // wasm memory grows. Caching a Uint8Array view across calls gives you
          // a detached buffer and silent zeros. Always re-read .buffer here.
          const bytes = new Uint8Array(memory.buffer, ptr, len);
          return measure(decoder.decode(bytes), size, weight);
        },
      },
    };

    const module = source instanceof WebAssembly.Module ? source : await WebAssembly.compile(source);

    // Report unsatisfied imports by name rather than letting the raw
    // LinkError bubble up -- the raw message is close to useless.
    const provided = new Set(Object.keys(imports).flatMap((m) => Object.keys(imports[m]).map((f) => `${m}.${f}`)));
    const unsatisfied = WebAssembly.Module.imports(module)
      .map((i) => `${i.module}.${i.name}`)
      .filter((n) => !provided.has(n));
    if (unsatisfied.length) {
      throw new Error(
        `wasm module imports ${unsatisfied.length} function(s) the host does not provide: ` +
        `${unsatisfied.slice(0, 12).join(', ')}${unsatisfied.length > 12 ? ' …' : ''}`,
      );
    }

    const instance = await WebAssembly.instantiate(module, imports);
    const exports = instance.exports as unknown as SuExports;
    memory = exports.memory;

    // The module is a WASI *command*. `_start` runs @main, which performs the
    // first render, and then typically calls proc_exit -- which is NORMAL here,
    // not an error. browser_wasi_shim turns proc_exit into a WASIProcExit that
    // wasi.start() catches and returns as an exit code. Linear memory survives
    // intact, so every su_* export stays callable afterwards. Do NOT treat a
    // non-zero exit as fatal; Swift's exit(0) path still lands here.
    let exitCode = 0;
    if (typeof exports._start === 'function') {
      exitCode = wasi.start(instance as unknown as { exports: { memory: WebAssembly.Memory; _start: () => unknown } });
      if (exitCode !== 0) console.warn(`[runtime] _start exited with code ${exitCode} (instance kept alive)`);
    } else {
      console.warn('[runtime] module has no _start export — skipping WASI command startup');
      wasi.initialize(instance as unknown as { exports: { memory: WebAssembly.Memory } });
    }

    return new WasmApp(exports, exitCode, onTrap);
  }

  get isTrapped(): boolean { return this.trapped; }

  private call<T>(name: string, fn: (() => T) | undefined, fallback: T): T {
    if (this.trapped) return fallback;
    if (typeof fn !== 'function') {
      if (!this.warned.has(name)) {
        this.warned.add(name);
        console.warn(`[runtime] ${name} is not exported by the module — ignoring`);
      }
      return fallback;
    }
    try {
      return fn();
    } catch (e) {
      this.trapped = true;
      console.error(`[runtime] trap in ${name}:`, e);
      this.onTrap(e, name);
      return fallback;
    }
  }

  /**
   * Tells the kernel how much of each edge the host paints device chrome over.
   * Must be called before the first `su_render` and again whenever the device
   * changes. A module built before this export existed simply lays out across
   * the full viewport, exactly as it did before.
   */
  setSafeArea(top: number, leading: number, bottom: number, trailing: number): boolean {
    const f = this.exports.su_set_safe_area;
    if (typeof f !== 'function') {
      if (!this.warned.has('su_set_safe_area')) {
        this.warned.add('su_set_safe_area');
        console.warn('[runtime] su_set_safe_area missing — laying out across the full viewport');
      }
      return false;
    }
    let ok = false;
    this.call('su_set_safe_area', () => { f(top, leading, bottom, trailing); ok = true; }, undefined);
    if (ok) console.log(`[runtime] su_set_safe_area(top=${top}, leading=${leading}, bottom=${bottom}, trailing=${trailing})`);
    return ok;
  }

  render(w: number, h: number): void {
    const { su_render } = this.exports;
    this.call('su_render', su_render && (() => su_render(w, h)), undefined);
  }

  /** Reads the JSON display list produced by the last `su_render`. */
  displayList(): DisplayList | null {
    const { su_result_ptr, su_result_len, memory } = this.exports;
    if (typeof su_result_ptr !== 'function' || typeof su_result_len !== 'function') {
      if (!this.warned.has('su_result')) {
        this.warned.add('su_result');
        console.warn('[runtime] su_result_ptr/su_result_len missing — nothing to paint');
      }
      return null;
    }
    const raw = this.call('su_result', () => {
      const ptr = su_result_ptr();
      const len = su_result_len();
      if (!len) return '';
      // Re-read memory.buffer: it may have been replaced by a grow during the
      // render that just ran.
      return decoder.decode(new Uint8Array(memory.buffer, ptr, len));
    }, '');
    if (!raw) return null;
    try {
      return JSON.parse(raw) as DisplayList;
    } catch (e) {
      console.error('[runtime] su_render produced invalid JSON:', e, raw.slice(0, 400));
      return null;
    }
  }

  tap(x: number, y: number): boolean {
    const f = this.exports.su_tap;
    return this.call('su_tap', f && (() => f(x, y)), 0) === 1;
  }

  drag(x: number, y: number, phase: 0 | 1 | 2): boolean {
    const f = this.exports.su_drag;
    return this.call('su_drag', f && (() => f(x, y, phase)), 0) === 1;
  }

  scroll(dx: number, dy: number): boolean {
    const f = this.exports.su_scroll;
    return this.call('su_scroll', f && (() => f(dx, dy)), 0) === 1;
  }

  tick(timeMs: number): boolean {
    const f = this.exports.su_tick;
    if (typeof f !== 'function') return false;  // silent: polled every frame
    if (this.trapped) return false;
    try {
      return f(timeMs) === 1;
    } catch (e) {
      this.trapped = true;
      console.error('[runtime] trap in su_tick:', e);
      this.onTrap(e, 'su_tick');
      return false;
    }
  }

  /** Copies a JS string into wasm memory and hands it to the text binding. */
  setText(id: number, text: string): boolean {
    const { su_alloc, su_free, su_set_text, memory } = this.exports;
    if (typeof su_alloc !== 'function' || typeof su_set_text !== 'function') {
      if (!this.warned.has('su_set_text')) {
        this.warned.add('su_set_text');
        console.warn('[runtime] su_alloc/su_set_text missing — overlay edits cannot reach Swift');
      }
      return false;
    }
    return this.call('su_set_text', () => {
      const bytes = encoder.encode(text);
      const ptr = su_alloc(bytes.length);
      if (!ptr && bytes.length) throw new Error('su_alloc returned null');
      // Fresh view AFTER su_alloc: allocation can grow memory and replace the
      // buffer, so a view taken beforehand would be detached.
      new Uint8Array(memory.buffer, ptr, bytes.length).set(bytes);
      const changed = su_set_text(id, ptr, bytes.length);
      if (typeof su_free === 'function') su_free(ptr, bytes.length);
      return changed === 1;
    }, false);
  }
}
