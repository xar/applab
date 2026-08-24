// Quick-start template picker.
//
// Templates are curated example apps in Templates/*.swift, each carrying its
// own metadata header. The server rescans the directory per request, so a
// newly added file appears the next time the popover is opened -- this module
// therefore refetches on open rather than caching a list from boot.
//
// This file owns the popover UI and the localStorage session only. Whether an
// edit is "dirty" and what to do about it stays with the caller, because the
// editor buffer lives there.

export interface Template {
  id: string;
  file: string;
  name: string;
  blurb: string;
  teaches: string[];
  order: number;
  source: string;
}

/** What survives a page reload. */
export interface Session {
  /** id of the template the buffer started from, or null if it came from disk. */
  templateId: string | null;
  /** the template's untouched source, so "edited" is a real comparison. */
  pristine: string;
  /** the editor buffer as the user last left it. */
  buffer: string;
}

const KEY = 'swift-ui-wasm.session.v1';

export function loadSession(): Session | null {
  try {
    const raw = localStorage.getItem(KEY);
    if (!raw) return null;
    const s = JSON.parse(raw) as Partial<Session>;
    if (typeof s?.buffer !== 'string') return null;
    return {
      templateId: typeof s.templateId === 'string' ? s.templateId : null,
      pristine: typeof s.pristine === 'string' ? s.pristine : '',
      buffer: s.buffer,
    };
  } catch {
    // Private-mode / quota / corrupt JSON: a missing session is recoverable,
    // a thrown boot is not.
    return null;
  }
}

export function saveSession(s: Session): void {
  try {
    localStorage.setItem(KEY, JSON.stringify(s));
  } catch { /* storage unavailable; the app still works, just not across reloads */ }
}

export async function fetchTemplates(): Promise<Template[]> {
  const r = await fetch('/api/templates', { cache: 'no-store' });
  const j = (await r.json()) as { ok: boolean; templates?: Template[]; error?: string };
  if (!j.ok) throw new Error(j.error ?? 'template scan failed');
  return j.templates ?? [];
}

interface PickerOpts {
  button: HTMLButtonElement;
  label: HTMLElement;
  panel: HTMLElement;
  /** true when the buffer differs from the loaded template's pristine source. */
  isDirty: () => boolean;
  /** user chose a template (already confirmed if that was needed). */
  onPick: (t: Template) => void;
  /** user chose to throw away their edits and reload the current template. */
  onRevert: () => void;
}

export class TemplatePicker {
  private o: PickerOpts;
  private open = false;
  private current: Template | null = null;
  private templates: Template[] = [];
  // While the confirm step is showing, a background label refresh must not
  // yank it out from under the user.
  private mode: 'list' | 'confirm' = 'list';

  constructor(opts: PickerOpts) {
    this.o = opts;
    opts.button.addEventListener('click', (e) => {
      e.stopPropagation();
      void this.toggle();
    });
    // Click-away and Escape, the two things a popover must get right.
    //
    // composedPath(), not contains(): a row's own handler may have already
    // replaced the panel's contents (picking a template, or swapping in the
    // confirm step) by the time this bubbles to the document, at which point
    // the clicked node is detached and contains() says false -- closing the
    // popover on the very click that was meant to open the confirm step.
    // composedPath is captured at dispatch, so it still names the panel.
    document.addEventListener('click', (e) => {
      if (!this.open) return;
      const path = e.composedPath();
      if (path.includes(opts.panel) || path.includes(opts.button)) return;
      this.close();
    });
    document.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && this.open) { this.close(); opts.button.focus(); }
    });
  }

  /** Templates fetched so far — used at boot to resolve a restored session. */
  known(): Template[] { return this.templates; }

  async preload(): Promise<Template[]> {
    this.templates = await fetchTemplates();
    return this.templates;
  }

  setCurrent(t: Template | null): void {
    this.current = t;
    this.renderLabel();
  }

  /** Call whenever the dirty flag may have flipped. */
  renderLabel(): void {
    const dirty = this.o.isDirty();
    const name = this.current?.name ?? 'ContentView.swift';
    this.o.label.textContent = dirty ? `${name} — edited` : name;
    this.o.button.classList.toggle('edited', dirty);
    this.o.button.title = this.current
      ? `Template: ${this.current.file}${dirty ? ' (edited)' : ''}`
      : 'No template loaded';
    if (this.open && this.mode === 'list') this.renderList();
  }

  private async toggle(): Promise<void> {
    if (this.open) { this.close(); return; }
    this.open = true;
    this.o.panel.hidden = false;
    this.o.button.setAttribute('aria-expanded', 'true');
    this.o.panel.innerHTML = '<div class="tpl-empty">Scanning Templates/…</div>';
    try {
      // Rescan on open: another process may have added a template since boot.
      this.templates = await fetchTemplates();
    } catch (e) {
      this.o.panel.innerHTML = '';
      const err = document.createElement('div');
      err.className = 'tpl-empty';
      err.textContent = `Could not list templates: ${String(e)}`;
      this.o.panel.appendChild(err);
      return;
    }
    this.renderList();
  }

  private close(): void {
    this.open = false;
    this.mode = 'list';
    this.o.panel.hidden = true;
    this.o.button.setAttribute('aria-expanded', 'false');
  }

  // An inline confirmation step inside the popover, rather than a native
  // confirm(). It keeps the question in the place the user is already looking,
  // says exactly what is about to be lost, and puts the safe option first.
  private confirmStep(message: string, confirmLabel: string, go: () => void): void {
    const panel = this.o.panel;
    this.mode = 'confirm';
    panel.innerHTML = '';

    const box = document.createElement('div');
    box.className = 'tpl-confirm';

    const msg = document.createElement('div');
    msg.className = 'tpl-confirm-msg';
    msg.textContent = message;
    box.appendChild(msg);

    const row = document.createElement('div');
    row.className = 'tpl-confirm-row';

    const cancel = document.createElement('button');
    cancel.type = 'button';
    cancel.className = 'tpl-confirm-cancel';
    cancel.textContent = 'Keep editing';
    cancel.addEventListener('click', () => this.renderList());
    row.appendChild(cancel);

    const ok = document.createElement('button');
    ok.type = 'button';
    ok.className = 'tpl-confirm-ok';
    ok.textContent = confirmLabel;
    ok.addEventListener('click', () => { this.close(); go(); });
    row.appendChild(ok);

    box.appendChild(row);
    panel.appendChild(box);
    cancel.focus();
  }

  private renderList(): void {
    const panel = this.o.panel;
    this.mode = 'list';
    panel.innerHTML = '';

    const head = document.createElement('div');
    head.className = 'tpl-head';
    head.textContent = this.templates.length
      ? `${this.templates.length} quick-start template${this.templates.length === 1 ? '' : 's'}`
      : 'No templates found in Templates/';
    panel.appendChild(head);

    for (const t of this.templates) {
      const row = document.createElement('button');
      row.className = 'tpl-row';
      row.type = 'button';
      if (t.id === this.current?.id) row.classList.add('current');

      const top = document.createElement('div');
      top.className = 'tpl-top';
      const nm = document.createElement('span');
      nm.className = 'tpl-name';
      nm.textContent = t.name;
      top.appendChild(nm);
      if (t.id === this.current?.id) {
        const badge = document.createElement('span');
        badge.className = 'tpl-badge';
        badge.textContent = this.o.isDirty() ? 'edited' : 'loaded';
        top.appendChild(badge);
      }
      row.appendChild(top);

      if (t.blurb) {
        const b = document.createElement('div');
        b.className = 'tpl-blurb';
        b.textContent = t.blurb;
        row.appendChild(b);
      }

      if (t.teaches.length) {
        const tags = document.createElement('div');
        tags.className = 'tpl-tags';
        for (const c of t.teaches) {
          const tag = document.createElement('span');
          tag.className = 'tpl-tag';
          tag.textContent = c;
          tags.appendChild(tag);
        }
        row.appendChild(tags);
      }

      row.addEventListener('click', () => {
        // Only ask when there is something real to lose: the buffer differs
        // from the template it was loaded from. Re-picking the template you
        // are already on, unedited, is a no-op worth allowing silently.
        if (this.o.isDirty()) {
          this.confirmStep(
            `You have unsaved edits to ${this.current?.name ?? 'this buffer'}. Loading ${t.name} will discard them.`,
            `Discard and load ${t.name}`,
            () => this.o.onPick(t),
          );
          return;
        }
        this.close();
        this.o.onPick(t);
      });

      panel.appendChild(row);
    }

    if (this.current && this.o.isDirty()) {
      const revert = document.createElement('button');
      revert.type = 'button';
      revert.className = 'tpl-revert';
      revert.textContent = `Revert to pristine ${this.current.name}`;
      revert.addEventListener('click', () => {
        const name = this.current!.name;
        this.confirmStep(
          `This restores ${name} exactly as it ships and throws away your edits.`,
          `Revert to pristine ${name}`,
          () => this.o.onRevert(),
        );
      });
      panel.appendChild(revert);
    }
  }
}
