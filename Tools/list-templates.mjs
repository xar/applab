// Templates carry their own metadata in a header comment, so adding one is a
// single new file with nothing shared to edit -- the same property the
// component contract has.
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

const FIELDS = ['order', 'name', 'blurb', 'teaches'];

export function listTemplates(dir = 'Templates') {
  return readdirSync(dir)
    .filter((f) => f.endsWith('.swift'))
    .map((f) => {
      const source = readFileSync(join(dir, f), 'utf8');
      const meta = {};
      for (const line of source.split('\n')) {
        const m = /^\/\/\s*(\w+):\s*(.*)$/.exec(line.trim());
        if (!m) { if (line.trim().startsWith('//')) continue; else break; }
        if (FIELDS.includes(m[1])) meta[m[1]] = m[2].trim();
      }
      return {
        id: f.replace(/\.swift$/, ''),
        file: f,
        name: meta.name ?? f.replace(/\.swift$/, ''),
        blurb: meta.blurb ?? '',
        teaches: (meta.teaches ?? '').split(',').map((s) => s.trim()).filter(Boolean),
        order: Number(meta.order ?? 999),
        source,
      };
    })
    .sort((a, b) => a.order - b.order || a.name.localeCompare(b.name));
}

if (import.meta.url === `file://${process.argv[1]}`) {
  for (const t of listTemplates()) {
    console.log(`${String(t.order).padStart(3)}  ${t.id.padEnd(18)} ${t.name.padEnd(22)} ${t.teaches.length} concepts`);
    console.log(`     ${t.blurb}`);
  }
}
