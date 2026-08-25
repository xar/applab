// CodeMirror 6 editor for ContentView.swift.

import { EditorView, keymap, lineNumbers, highlightActiveLine, highlightActiveLineGutter } from '@codemirror/view';
import { EditorState, Compartment } from '@codemirror/state';
import { StreamLanguage, indentUnit, bracketMatching, foldGutter } from '@codemirror/language';
import { swift } from '@codemirror/legacy-modes/mode/swift';
import { defaultKeymap, history, historyKeymap, indentWithTab } from '@codemirror/commands';
import { oneDark } from '@codemirror/theme-one-dark';
import { linter, lintGutter, setDiagnostics, type Diagnostic as CMDiagnostic } from '@codemirror/lint';
import type { Diagnostic } from './types.js';

const theme = EditorView.theme({
  '&': { height: '100%', fontSize: '13px', background: 'transparent' },
  '.cm-scroller': {
    fontFamily: 'ui-monospace, SFMono-Regular, "SF Mono", Menlo, Consolas, monospace',
    lineHeight: '1.62',
  },
  '.cm-content': { padding: '14px 0 40vh 0' },
  '.cm-gutters': { background: 'transparent', border: 'none', color: '#4a5163' },
  '.cm-activeLineGutter': { background: 'transparent', color: '#8b93a3' },
  '.cm-activeLine': { background: '#ffffff08' },
  '&.cm-focused': { outline: 'none' },
  '.cm-lintRange-error': { backgroundImage: 'none', borderBottom: '1.5px solid #ff5f56' },
  '.cm-lintRange-warning': { backgroundImage: 'none', borderBottom: '1.5px dotted #ffbd2e' },
});

export interface EditorHandle {
  view: EditorView;
  getSource(): string;
  setSource(text: string): void;
  showDiagnostics(diags: Diagnostic[]): void;
}

export function createEditor(
  parent: HTMLElement,
  opts: { onChange: () => void; onSave: () => void; readOnly?: boolean },
): EditorHandle {
  const lintCompartment = new Compartment();

  // Static mode has no compiler behind it, so the buffer is genuinely
  // read-only -- enforced by CodeMirror, not by a CSS trick that a keystroke
  // or a paste would walk straight through. `EditorState.readOnly` rejects
  // user-originated changes; `EditorView.editable` also removes the caret and
  // takes the content out of the tab order, so it reads as a document rather
  // than an editor that silently swallows typing. Programmatic dispatches
  // (setSource) are unaffected by either, which is what loads a template.
  const readOnly = opts.readOnly === true;

  const view = new EditorView({
    parent,
    state: EditorState.create({
      doc: '',
      extensions: [
        EditorState.readOnly.of(readOnly),
        EditorView.editable.of(!readOnly),
        lineNumbers(),
        highlightActiveLine(),
        highlightActiveLineGutter(),
        foldGutter(),
        bracketMatching(),
        history(),
        lintGutter(),
        // An empty linter source; diagnostics are pushed in from the build,
        // not computed client-side.
        lintCompartment.of(linter(() => [])),
        indentUnit.of('    '),
        StreamLanguage.define(swift),
        oneDark,
        theme,
        keymap.of(readOnly ? [] : [
          {
            key: 'Mod-s',
            preventDefault: true,
            run: () => { opts.onSave(); return true; },
          },
          indentWithTab,
          ...historyKeymap,
          ...defaultKeymap,
        ]),
        EditorView.updateListener.of((u) => { if (u.docChanged) opts.onChange(); }),
      ],
    }),
  });

  return {
    view,
    getSource: () => view.state.doc.toString(),
    setSource(text: string) {
      view.dispatch({ changes: { from: 0, to: view.state.doc.length, insert: text } });
    },
    showDiagnostics(diags: Diagnostic[]) {
      const doc = view.state.doc;
      const cm: CMDiagnostic[] = [];
      for (const d of diags) {
        if (!d.inEditor) continue;
        if (d.line < 1 || d.line > doc.lines) continue;
        const line = doc.line(d.line);
        // swiftc columns are 1-based and can point one past the last character.
        const from = Math.min(line.from + Math.max(0, d.column - 1), line.to);
        const to = Math.min(Math.max(from + 1, line.to), line.to);
        cm.push({ from, to: to > from ? to : from, severity: d.severity, message: d.message });
      }
      view.dispatch(setDiagnostics(view.state, cm));
    },
  };
}
