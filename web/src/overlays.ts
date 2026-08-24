// Native <input> overlays -- the kernel's escape hatch (docs/WASM-ABI.md).
//
// The canvas cannot host a caret, an IME, autofill, or accessibility, so an
// `input` op means "put a real DOM <input> here". We keep a pool keyed by the
// op's `id`, reposition it every frame, and remove any element whose id did
// not appear in the current frame.

import type { InputOp } from './types.js';
import { FONT_STACK } from './painter.js';

export type CommitText = (id: number, value: string) => void;

interface Entry {
  el: HTMLInputElement;
  /** Last value we pushed INTO the element, to avoid clobbering the caret. */
  lastPushed: string;
}

export class OverlayLayer {
  private pool = new Map<number, Entry>();

  constructor(
    private readonly container: HTMLElement,
    private readonly commit: CommitText,
  ) {}

  /** Reconcile the live DOM inputs against this frame's `input` ops. */
  sync(ops: InputOp[]): void {
    const seen = new Set<number>();

    for (const op of ops) {
      seen.add(op.id);
      let entry = this.pool.get(op.id);

      if (!entry) {
        const el = document.createElement('input');
        el.type = 'text';
        el.className = 'su-overlay-input';
        el.dataset.suId = String(op.id);
        el.autocomplete = 'off';
        el.spellcheck = false;
        el.addEventListener('input', () => {
          const e = this.pool.get(op.id);
          if (e) e.lastPushed = el.value;   // our own echo, don't fight the caret
          this.commit(op.id, el.value);
        });
        this.container.appendChild(el);
        entry = { el, lastPushed: '' };
        this.pool.set(op.id, entry);
      }

      const { el } = entry;
      el.style.left = `${op.x}px`;
      el.style.top = `${op.y}px`;
      el.style.width = `${op.w}px`;
      el.style.height = `${op.h}px`;
      el.style.font = `400 ${op.size}px ${FONT_STACK}`;
      el.style.color = op.fill;
      // The placeholder tints from the same fill (see styles.css) so it stays
      // legible on both light and dark app backgrounds.
      el.style.setProperty('--su-ph', op.fill);
      el.placeholder = op.placeholder ?? '';

      // Only write the value when Swift's idea of the text actually differs
      // from what we last handed it. Assigning .value unconditionally resets
      // the selection on every frame and makes typing feel broken.
      const next = op.text ?? '';
      if (next !== entry.lastPushed && next !== el.value) {
        el.value = next;
        entry.lastPushed = next;
      }
    }

    for (const [id, entry] of this.pool) {
      if (!seen.has(id)) {
        entry.el.remove();
        this.pool.delete(id);
      }
    }
  }

  /** Drop every overlay (used when the module is reloaded or mode changes). */
  clear(): void {
    for (const entry of this.pool.values()) entry.el.remove();
    this.pool.clear();
  }

  get count(): number { return this.pool.size; }
}
