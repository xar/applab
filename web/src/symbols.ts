// SF Symbols substitution.
//
// Apple's SF Symbols are licensed for Apple platforms only and must never be
// shipped to a browser. The kernel emits a symbol *name*; we map it to a
// freely licensed substitute glyph drawn from Lucide (ISC/MIT, © Lucide
// Contributors -- https://lucide.dev). Paths are inlined here on purpose: no
// runtime CDN dependency, no network fetch on the paint path.
//
// PROJECT RULE: an unmapped name must paint a loud placeholder, never a
// plausible-looking wrong glyph. The preview is not allowed to silently lie.

export interface SymbolPath {
  d: string;
  /** true = fill the path, false = stroke it (Lucide's default) */
  filled?: boolean;
  /** Draw in the knockout colour instead of the tint, for a glyph layered on
   *  top of a filled base -- a checkmark inside a filled disc, say. Without
   *  this the overlay is the same colour as the disc and vanishes. */
  knockout?: boolean;
}

export interface SymbolGlyph {
  /** All paths are authored in a 24x24 viewBox. */
  paths: SymbolPath[];
}

const STAR_D =
  'M11.525 2.295a.53.53 0 0 1 .95 0l2.31 4.679a2.123 2.123 0 0 0 1.595 1.16l5.166.756a.53.53 0 0 1 ' +
  '.294.904l-3.736 3.638a2.123 2.123 0 0 0-.611 1.878l.882 5.14a.53.53 0 0 1-.771.56l-4.618-2.428a2.122 ' +
  '2.122 0 0 0-1.973 0L6.396 21.11a.53.53 0 0 1-.77-.56l.881-5.139a2.122 2.122 0 0 0-.611-1.879L2.16 ' +
  '9.795a.53.53 0 0 1 .294-.906l5.165-.755a2.122 2.122 0 0 0 1.597-1.16z';

const HEART_D =
  'M19 14c1.49-1.46 3-3.21 3-5.5A5.5 5.5 0 0 0 16.5 3c-1.76 0-3 .5-4.5 2-1.5-1.5-2.74-2-4.5-2A5.5 5.5 ' +
  '0 0 0 2 8.5c0 2.3 1.5 4.05 3 5.5l7 7Z';

const GEAR_D =
  'M12.22 2h-.44a2 2 0 0 0-2 2v.18a2 2 0 0 1-1 1.73l-.43.25a2 2 0 0 1-2 0l-.15-.08a2 2 0 0 0-2.73.73l-.22.38a2 ' +
  '2 0 0 0 .73 2.73l.15.1a2 2 0 0 1 1 1.72v.51a2 2 0 0 1-1 1.74l-.15.09a2 2 0 0 0-.73 2.73l.22.38a2 2 0 0 0 ' +
  '2.73.73l.15-.08a2 2 0 0 1 2 0l.43.25a2 2 0 0 1 1 1.73V20a2 2 0 0 0 2 2h.44a2 2 0 0 0 2-2v-.18a2 2 0 0 1 ' +
  '1-1.73l.43-.25a2 2 0 0 1 2 0l.15.08a2 2 0 0 0 2.73-.73l.22-.39a2 2 0 0 0-.73-2.73l-.15-.08a2 2 0 0 ' +
  '1-1-1.74v-.5a2 2 0 0 1 1-1.74l.15-.09a2 2 0 0 0 .73-2.73l-.22-.38a2 2 0 0 0-2.73-.73l-.15.08a2 2 0 0 ' +
  '1-2 0l-.43-.25a2 2 0 0 1-1-1.73V4a2 2 0 0 0-2-2z';

const CIRCLE_D = 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18z';

const SYMBOLS: Record<string, SymbolGlyph> = {
  'star':            { paths: [{ d: STAR_D }] },
  'star.fill':       { paths: [{ d: STAR_D, filled: true }] },
  'heart':           { paths: [{ d: HEART_D }] },
  'heart.fill':      { paths: [{ d: HEART_D, filled: true }] },
  'plus':            { paths: [{ d: 'M5 12h14M12 5v14' }] },
  'minus':           { paths: [{ d: 'M5 12h14' }] },
  'trash':           { paths: [{ d: 'M3 6h18M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2M10 11v6M14 11v6' }] },
  'checkmark':       { paths: [{ d: 'M20 6 9 17l-5-5' }] },
  'chevron.right':   { paths: [{ d: 'm9 18 6-6-6-6' }] },
  'chevron.left':    { paths: [{ d: 'm15 18-6-6 6-6' }] },
  'gear':            { paths: [{ d: GEAR_D }, { d: 'M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z' }] },
  'person':          { paths: [{ d: 'M19 21v-2a4 4 0 0 0-4-4H9a4 4 0 0 0-4 4v2' }, { d: 'M12 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8z' }] },
  'magnifyingglass': { paths: [{ d: 'M11 19a8 8 0 1 0 0-16 8 8 0 0 0 0 16z' }, { d: 'm21 21-4.35-4.35' }] },
  'bell':            { paths: [{ d: 'M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9' }, { d: 'M10.3 21a1.94 1.94 0 0 0 3.4 0' }] },
  'circle':          { paths: [{ d: CIRCLE_D }] },
  'circle.fill':     { paths: [{ d: CIRCLE_D, filled: true }] },
  'checkmark.circle': { paths: [{ d: CIRCLE_D }, { d: 'm8.5 12.5 2.5 2.5 4.5-5' }] },
  'checkmark.circle.fill': { paths: [{ d: CIRCLE_D, filled: true }, { d: 'm8.5 12.5 2.5 2.5 4.5-5', knockout: true }] },
  'xmark':           { paths: [{ d: 'M18 6 6 18M6 6l12 12' }] },
  'xmark.circle.fill': { paths: [{ d: CIRCLE_D, filled: true }, { d: 'M15 9l-6 6M9 9l6 6', knockout: true }] },
  'square':          { paths: [{ d: 'M4 4h16v16H4z' }] },
  'arrow.right':     { paths: [{ d: 'M5 12h14M12 5l7 7-7 7' }] },
  'arrow.left':      { paths: [{ d: 'M19 12H5M12 19l-7-7 7-7' }] },
  'chevron.up':      { paths: [{ d: 'm18 15-6-6-6 6' }] },
  'chevron.down':    { paths: [{ d: 'm6 9 6 6 6-6' }] },
  'house':           { paths: [{ d: 'M3 10.5 12 3l9 7.5V20a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z' }] },
  'ellipsis':        { paths: [{ d: 'M6 12h.01M12 12h.01M18 12h.01' }] },
  'pencil':          { paths: [{ d: 'M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622l4.353-1.32a2 2 0 0 0 .83-.497z' }] },
  'clock':           { paths: [{ d: CIRCLE_D }, { d: 'M12 6v6l4 2' }] },
};

// Path2D construction is not free; cache the compiled shapes by symbol name.
const compiled = new Map<string, Path2D[] | null>();

export function symbolPaths(name: string): SymbolGlyph | undefined {
  return SYMBOLS[name];
}

export function compiledSymbol(name: string): Path2D[] | null {
  if (compiled.has(name)) return compiled.get(name)!;
  const glyph = SYMBOLS[name];
  const result = glyph ? glyph.paths.map((p) => new Path2D(p.d)) : null;
  compiled.set(name, result);
  return result;
}

export const knownSymbolNames = Object.keys(SYMBOLS).sort();
