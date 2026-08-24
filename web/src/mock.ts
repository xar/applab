// Painter regression fixture.
//
// A hand-written display list that exercises EVERY op in docs/WASM-ABI.md.
// Open with `?mock=1` to paint this instead of the wasm module. It exists so
// the painter can be verified independently of the Swift side, and it stays
// useful afterwards as a visual regression fixture: if a change to painter.ts
// makes this page look different, something broke.

import type { DisplayList } from './types.js';

const BG = '#0f1115';
const CARD = '#1b1f27';
const ACCENT = '#4c9aff';
const TEXT = '#e8ecf3';
const DIM = '#8b93a3';

export function mockDisplayList(w: number, h: number): DisplayList {
  const ops: DisplayList['ops'] = [];
  const pad = 20;
  const cw = w - pad * 2;

  // Background
  ops.push({ op: 'rect', x: 0, y: 0, w, h, fill: BG });

  // ---- 1. text alignment: three lines in one full-width box -----------------
  ops.push({ op: 'rect', x: pad, y: 24, w: cw, h: 92, fill: CARD, radius: 14 });
  ops.push({ op: 'text', x: pad + 12, y: 34, w: cw - 24, h: 18, t: 'leading', size: 15, weight: 400, fill: TEXT, align: 'leading' });
  ops.push({ op: 'text', x: pad + 12, y: 58, w: cw - 24, h: 18, t: 'center (semibold)', size: 15, weight: 600, fill: ACCENT, align: 'center' });
  ops.push({ op: 'text', x: pad + 12, y: 82, w: cw - 24, h: 18, t: 'trailing (bold)', size: 15, weight: 700, fill: '#ffb02e', align: 'trailing' });

  // ---- 2. rect radii + ellipse + hairlines ----------------------------------
  let y = 132;
  ops.push({ op: 'rect', x: pad, y, w: 60, h: 60, fill: '#ff5f56' });             // radius omitted -> square
  ops.push({ op: 'rect', x: pad + 70, y, w: 60, h: 60, fill: '#ffbd2e', radius: 14 });
  ops.push({ op: 'rect', x: pad + 140, y, w: 60, h: 60, fill: '#27c93f', radius: 30 }); // capsule/circle
  ops.push({ op: 'ellipse', x: pad + 210, y, w: 80, h: 60, fill: ACCENT });        // wide ellipse, not a circle

  y = 204;
  ops.push({ op: 'line', x: pad, y, w: cw, h: 1, fill: '#333a47' });               // horizontal hairline
  ops.push({ op: 'line', x: w / 2, y: y + 8, w: 1, h: 28, fill: '#333a47' });      // vertical hairline

  // ---- 3. clip actually clips ----------------------------------------------
  y = 248;
  ops.push({ op: 'text', x: pad, y, w: cw, h: 14, t: 'clip: the red square is cut by a rounded window', size: 11, weight: 500, fill: DIM, align: 'leading' });
  ops.push({ op: 'clip', x: pad, y: y + 20, w: 120, h: 80, radius: 20 });
  ops.push({ op: 'rect', x: pad - 20, y: y + 4, w: 200, h: 120, fill: '#ff5f56' }); // deliberately overflows the clip
  ops.push({ op: 'text', x: pad, y: y + 48, w: 120, h: 16, t: 'CLIPPED', size: 13, weight: 700, fill: '#ffffff', align: 'center' });
  ops.push({ op: 'pop' });
  // Proof the clip was popped: this rect sits in the same band, unclipped.
  ops.push({ op: 'rect', x: pad + 132, y: y + 20, w: 80, h: 80, fill: '#27c93f', radius: 8 });

  // ---- 4. opacity, and nested opacity multiplying --------------------------
  ops.push({ op: 'opacity', x: 0, y: 0, w, h, a: 0.5 });
  ops.push({ op: 'rect', x: pad + 224, y: y + 20, w: 60, h: 80, fill: '#ffffff', radius: 8 });
  ops.push({ op: 'opacity', x: 0, y: 0, w, h, a: 0.5 });          // -> effective 0.25
  ops.push({ op: 'rect', x: pad + 292, y: y + 20, w: 60, h: 80, fill: '#ffffff', radius: 8 });
  ops.push({ op: 'pop' });
  ops.push({ op: 'pop' });

  // ---- 5. nested clip inside clip inside opacity ---------------------------
  y = 372;
  ops.push({ op: 'text', x: pad, y, w: cw, h: 14, t: 'nested clip ∩ clip, inside opacity 0.85', size: 11, weight: 500, fill: DIM, align: 'leading' });
  ops.push({ op: 'opacity', x: 0, y: 0, w, h, a: 0.85 });
  ops.push({ op: 'clip', x: pad, y: y + 20, w: 160, h: 70, radius: 12 });
  ops.push({ op: 'clip', x: pad + 40, y: y + 10, w: 160, h: 70, radius: 12 });   // intersection is the visible shape
  ops.push({ op: 'rect', x: 0, y: y, w, h: 120, fill: '#a56bff' });
  ops.push({ op: 'pop' });
  ops.push({ op: 'pop' });
  ops.push({ op: 'pop' });

  // ---- 6. symbols, mapped and unmapped -------------------------------------
  y = 470;
  ops.push({ op: 'text', x: pad, y, w: cw, h: 14, t: 'SF Symbol substitutes (last one is unmapped)', size: 11, weight: 500, fill: DIM, align: 'leading' });
  const syms = ['star', 'star.fill', 'heart', 'heart.fill', 'plus', 'minus', 'trash', 'checkmark'];
  syms.forEach((sym, i) => {
    ops.push({ op: 'image', x: pad + i * 44, y: y + 20, w: 30, h: 30, sym, fill: TEXT });
  });
  const syms2 = ['chevron.left', 'chevron.right', 'gear', 'person', 'magnifyingglass', 'bell'];
  syms2.forEach((sym, i) => {
    ops.push({ op: 'image', x: pad + i * 44, y: y + 60, w: 30, h: 30, sym, fill: ACCENT });
  });
  // MUST render as a loud magenta placeholder, never a plausible wrong glyph.
  ops.push({ op: 'image', x: pad + 6 * 44, y: y + 60, w: 44, h: 30, sym: 'sparkles.rectangle.stack', fill: TEXT });

  // ---- 7. native overlay ---------------------------------------------------
  y = 588;
  ops.push({ op: 'text', x: pad, y, w: cw, h: 14, t: 'native <input> overlay (id 1) — type into it', size: 11, weight: 500, fill: DIM, align: 'leading' });
  ops.push({ op: 'rect', x: pad, y: y + 20, w: cw, h: 40, fill: CARD, radius: 10 });
  ops.push({ op: 'rect', x: pad, y: y + 20, w: cw, h: 40, fill: '#00000000', radius: 10 });
  ops.push({ op: 'input', x: pad + 12, y: y + 30, w: cw - 24, h: 20, id: 1, text: '', placeholder: 'Search…', size: 15, fill: TEXT });

  // A second overlay, to prove pooling handles more than one id.
  ops.push({ op: 'rect', x: pad, y: y + 72, w: cw, h: 40, fill: CARD, radius: 10 });
  ops.push({ op: 'input', x: pad + 12, y: y + 82, w: cw - 24, h: 20, id: 2, text: 'prefilled', placeholder: '', size: 15, fill: ACCENT });

  // ---- 8. #rrggbbaa colour form -------------------------------------------
  y = 716;
  ops.push({ op: 'text', x: pad, y, w: cw, h: 14, t: '8-digit #rrggbbaa fills', size: 11, weight: 500, fill: DIM, align: 'leading' });
  ['#4c9affff', '#4c9affaa', '#4c9aff55', '#4c9aff22'].forEach((fill, i) => {
    ops.push({ op: 'rect', x: pad + i * 56, y: y + 20, w: 48, h: 48, fill, radius: 10 });
  });

  return { w, h, ops };
}
