// The export gate. Takes every template, runs it through the SAME export code
// the browser uses, unzips it, and builds it with xcodebuild against Apple's
// real SwiftUI. Without this we ship zips that don't open, which fails the one
// stated goal of the project.
//
//   node Tools/verify-export.mjs [templateId ...]
import { execFileSync } from 'node:child_process';
import { mkdtempSync, rmSync, writeFileSync, mkdirSync } from 'node:fs';
import { join, resolve, dirname } from 'node:path';
import { tmpdir } from 'node:os';
import { listTemplates } from './list-templates.mjs';

const REPO = resolve(import.meta.dirname, '..');

// Bundle the TypeScript export module so Node runs the identical code path the
// browser does. One implementation, one thing to keep correct.
const bundleDir = mkdtempSync(join(tmpdir(), 'export-bundle-'));
const bundlePath = join(bundleDir, 'export.mjs');
execFileSync(join(REPO, 'node_modules/.bin/esbuild'), [
  join(REPO, 'web/src/export.ts'), '--bundle', '--format=esm', '--platform=neutral',
  `--outfile=${bundlePath}`,
], { stdio: 'pipe' });
const { exportProject, projectFiles, sanitizeProductName } = await import(bundlePath);

const only = process.argv.slice(2);
const templates = listTemplates(join(REPO, 'Templates')).filter((t) => !only.length || only.includes(t.id));
let failed = 0;

for (const t of templates) {
  const product = sanitizeProductName(t.id);
  const work = mkdtempSync(join(tmpdir(), `export-${product}-`));
  process.stdout.write(`  ${t.id.padEnd(16)}`);
  try {
    const bytes = exportProject({ productName: product, source: t.source });
    const zipPath = join(work, `${product}.zip`);
    writeFileSync(zipPath, bytes);

    // Unzip with the system tool, not our own reader: if `unzip` can't read it,
    // neither can Finder, and Finder is what the user will actually use.
    execFileSync('unzip', ['-q', zipPath, '-d', work], { stdio: 'pipe' });

    const listed = projectFiles({ productName: product, bundleIdentifier: 'x', deploymentTarget: '17.0', source: '' })
      .map((f) => f.path).length;

    execFileSync('xcodebuild', [
      '-project', join(work, product, `${product}.xcodeproj`),
      '-scheme', product,
      '-destination', 'generic/platform=iOS',
      '-derivedDataPath', join(work, 'dd'),
      'CODE_SIGNING_ALLOWED=NO',
      '-quiet', 'build',
    ], { stdio: 'pipe', env: { ...process.env, TOOLCHAINS: '' } });

    console.log(`${(bytes.length / 1024).toFixed(1)} KB, ${listed} files — BUILD SUCCEEDED`);
  } catch (e) {
    failed++;
    const out = (e.stderr?.toString() || '') + (e.stdout?.toString() || '') || String(e);
    console.log('FAILED');
    console.log(out.split('\n').filter((l) => /error:|warning: .*not/i.test(l)).slice(0, 8).map((l) => '    ' + l).join('\n') || '    ' + out.slice(0, 400));
  } finally {
    rmSync(work, { recursive: true, force: true });
  }
}
rmSync(bundleDir, { recursive: true, force: true });

if (failed) { console.log(`\nEXPORT GATE FAILED (${failed}/${templates.length})`); process.exit(1); }
console.log(`\nAll ${templates.length} exports open and build.`);
