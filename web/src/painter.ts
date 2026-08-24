// The painter. Dumb by design: it walks the flat op list in order and draws.
// It never computes layout, never decides hit results, never interprets view
// semantics. If something looks wrong on screen, the bug is upstream in Swift
// -- unless it is a bug in this file's reading of docs/WASM-ABI.md.

import type { DisplayList, DrawOp, InputOp } from './types.js';
import { compiledSymbol, symbolPaths } from './symbols.js';

export const FONT_STACK =
  '-apple-system, BlinkMacSystemFont, "SF Pro Text", "Helvetica Neue", Arial, sans-serif';

export function fontString(size: number, weight: number | undefined): string {
  return `${weight ?? 400} ${size}px ${FONT_STACK}`;
}

export interface PaintResult {
  /** Native overlay ops seen this frame, in paint order. */
  inputs: InputOp[];
  /** Ops we could not draw (unknown op names) -- surfaced, never swallowed. */
  unknownOps: string[];
  /** Symbol names with no substitute mapping -- painted as loud placeholders. */
  missingSymbols: string[];
  opCount: number;
}

function roundRectPath(
  ctx: CanvasRenderingContext2D,
  x: number, y: number, w: number, h: number, r: number,
): void {
  ctx.beginPath();
  const radius = Math.max(0, Math.min(r, Math.min(Math.abs(w), Math.abs(h)) / 2));
  if (radius <= 0) ctx.rect(x, y, w, h);
  else ctx.roundRect(x, y, w, h, radius);
}

export function paint(
  ctx: CanvasRenderingContext2D,
  list: DisplayList,
  logicalW: number,
  logicalH: number,
): PaintResult {
  const result: PaintResult = { inputs: [], unknownOps: [], missingSymbols: [], opCount: 0 };

  ctx.save();
  ctx.clearRect(0, 0, logicalW, logicalH);
  ctx.textBaseline = 'top';
  ctx.textAlign = 'left';

  // Depth of pushed save() frames from clip/opacity ops, so a malformed list
  // (more `pop`s than pushes, or unbalanced pushes at the end) cannot leak
  // canvas state into the next frame.
  let depth = 0;
  const ops = Array.isArray(list?.ops) ? list.ops : [];

  for (const op of ops as DrawOp[]) {
    result.opCount++;
    switch (op.op) {
      case 'rect': {
        ctx.fillStyle = op.fill;
        roundRectPath(ctx, op.x, op.y, op.w, op.h, op.radius ?? 0);
        ctx.fill();
        break;
      }
      case 'ellipse': {
        ctx.fillStyle = op.fill;
        ctx.beginPath();
        ctx.ellipse(op.x + op.w / 2, op.y + op.h / 2, Math.abs(op.w) / 2, Math.abs(op.h) / 2, 0, 0, Math.PI * 2);
        ctx.fill();
        break;
      }
      case 'line': {
        ctx.fillStyle = op.fill;
        // "1px hairline, fill the rect as-is". A degenerate axis would paint
        // nothing at all, so a zero extent becomes one logical px -- the only
        // place the painter substitutes a value.
        ctx.fillRect(op.x, op.y, op.w === 0 ? 1 : op.w, op.h === 0 ? 1 : op.h);
        break;
      }
      case 'text': {
        ctx.fillStyle = op.fill;
        ctx.font = fontString(op.size, op.weight);
        const align = op.align ?? 'leading';
        let tx = op.x;
        if (align === 'center') { ctx.textAlign = 'center'; tx = op.x + op.w / 2; }
        else if (align === 'trailing') { ctx.textAlign = 'right'; tx = op.x + op.w; }
        else { ctx.textAlign = 'left'; }
        ctx.fillText(op.t, tx, op.y);
        ctx.textAlign = 'left';
        break;
      }
      case 'image': {
        drawSymbol(ctx, op.sym, op.fill, op.x, op.y, op.w, op.h, result);
        break;
      }
      case 'clip': {
        ctx.save();
        depth++;
        roundRectPath(ctx, op.x, op.y, op.w, op.h, op.radius ?? 0);
        ctx.clip();
        break;
      }
      case 'opacity': {
        ctx.save();
        depth++;
        // "push global alpha MULTIPLIER" -- compose with whatever is in effect,
        // so nested opacity ops multiply the way SwiftUI's do.
        ctx.globalAlpha = ctx.globalAlpha * (typeof op.a === 'number' ? op.a : 1);
        break;
      }
      case 'pop': {
        if (depth > 0) { ctx.restore(); depth--; }
        else console.warn('[painter] unbalanced `pop` op — ignoring');
        break;
      }
      case 'input': {
        // Deliberately paints nothing: a real DOM <input> sits over this rect.
        result.inputs.push(op);
        break;
      }
      default: {
        const name = (op as { op?: string }).op ?? '<missing>';
        if (!result.unknownOps.includes(name)) result.unknownOps.push(name);
        break;
      }
    }
  }

  while (depth > 0) { ctx.restore(); depth--; }
  ctx.restore();
  return result;
}

function drawSymbol(
  ctx: CanvasRenderingContext2D,
  sym: string,
  fill: string,
  x: number, y: number, w: number, h: number,
  result: PaintResult,
): void {
  const paths = compiledSymbol(sym);

  if (!paths) {
    // NEVER guess. A magenta dashed box with the literal name is the contract.
    if (!result.missingSymbols.includes(sym)) result.missingSymbols.push(sym);
    ctx.save();
    ctx.strokeStyle = '#ff00cc';
    ctx.fillStyle = '#ff00cc';
    ctx.lineWidth = 1.5;
    ctx.setLineDash([3, 2]);
    ctx.strokeRect(x + 0.75, y + 0.75, Math.max(0, w - 1.5), Math.max(0, h - 1.5));
    ctx.setLineDash([]);
    ctx.font = fontString(Math.max(6, Math.min(9, h * 0.34)), 700);
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    const label = sym.length > 14 ? sym.slice(0, 13) + '…' : sym;
    ctx.fillText(label, x + w / 2, y + h / 2, Math.max(4, w - 4));
    ctx.restore();
    return;
  }

  // Glyphs are authored in a 24x24 box; fit them into the op rect, centred,
  // preserving aspect so a non-square rect never distorts the icon.
  const s = Math.min(w, h);
  const k = s / 24;
  ctx.save();
  ctx.translate(x + (w - s) / 2, y + (h - s) / 2);
  ctx.scale(k, k);
  ctx.strokeStyle = fill;
  ctx.fillStyle = fill;
  ctx.lineWidth = 2;         // Lucide's stroke width, in the 24-unit space
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  const meta = symbolMeta(sym);
  paths.forEach((p, i) => {
    const knocked = meta.knockout[i];
    if (knocked) { ctx.strokeStyle = KNOCKOUT; ctx.fillStyle = KNOCKOUT; }
    if (meta.filled[i]) ctx.fill(p);
    else ctx.stroke(p);
    if (knocked) { ctx.strokeStyle = fill; ctx.fillStyle = fill; }
  });
  ctx.restore();
}

// The colour a knocked-out subpath is drawn in. Canvas has no true knockout
// without a second layer, and every SF Symbol `.fill` variant sits on a light
// surface, so white is the honest approximation.
const KNOCKOUT = '#ffffff';

// Which subpaths of a glyph are filled rather than stroked, and which are
// knocked out of the layer beneath them.
interface SymbolMeta { filled: boolean[]; knockout: boolean[] }
const metaCache = new Map<string, SymbolMeta>();
function symbolMeta(sym: string): SymbolMeta {
  let m = metaCache.get(sym);
  if (!m) {
    const glyph = symbolPaths(sym);
    m = {
      filled: glyph ? glyph.paths.map((p) => p.filled === true) : [],
      knockout: glyph ? glyph.paths.map((p) => p.knockout === true) : [],
    };
    metaCache.set(sym, m);
  }
  return m;
}
