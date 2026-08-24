// Display-list types. Mirrors docs/WASM-ABI.md exactly. Do not extend without
// changing the ABI doc first -- the Swift side is written against the same table.

export interface OpBase {
  x: number;
  y: number;
  w: number;
  h: number;
}

export interface RectOp extends OpBase { op: 'rect'; fill: string; radius?: number }
export interface EllipseOp extends OpBase { op: 'ellipse'; fill: string }
export interface LineOp extends OpBase { op: 'line'; fill: string }
export interface TextOp extends OpBase {
  op: 'text';
  t: string;
  size: number;
  weight?: number;
  fill: string;
  align?: 'leading' | 'center' | 'trailing';
}
export interface ImageOp extends OpBase { op: 'image'; sym: string; fill: string }
export interface ClipOp extends OpBase { op: 'clip'; radius?: number }
export interface OpacityOp extends OpBase { op: 'opacity'; a: number }
export interface PopOp extends Partial<OpBase> { op: 'pop' }
export interface InputOp extends OpBase {
  op: 'input';
  id: number;
  text: string;
  placeholder?: string;
  size: number;
  fill: string;
}

export type DrawOp =
  | RectOp | EllipseOp | LineOp | TextOp | ImageOp
  | ClipOp | OpacityOp | PopOp | InputOp;

export interface DisplayList {
  w: number;
  h: number;
  ops: DrawOp[];
}

export interface Diagnostic {
  file: string;
  line: number;
  column: number;
  severity: 'error' | 'warning';
  message: string;
  inEditor: boolean;
}

export interface BuildResult {
  ok: boolean;
  ms?: number;
  wasmUrl?: string;
  diagnostics?: Diagnostic[];
  raw?: string;
}
