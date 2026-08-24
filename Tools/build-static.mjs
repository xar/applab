// Precompiles every template to an optimised wasm module and assembles a
// static bundle. Used for the hosted build, where no Swift toolchain exists:
// the templates are already compiled, so everything except editing your own
// source still works -- taps, drags, scrolling, text input, animation.
//
//   node Tools/build-static.mjs [outDir]
import { execFileSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, writeFileSync, copyFileSync, rmSync, statSync, readFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { tmpdir } from 'node:os';
import { listTemplates } from './list-templates.mjs';

const REPO = resolve(import.meta.dirname, '..');
const OUT = resolve(process.argv[2] ?? join(REPO, 'deploy', 'public'));
const TOOLCHAIN = process.env.TOOLCHAINS ?? 'org.swift.631202604131a';
const SDK = 'swift-6.3.1-RELEASE_wasm';
const WASM_OPT = join(REPO, 'node_modules', '.bin', 'wasm-opt');

const ENTRY = `import SwiftUI

@main
struct TemplateApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}
`;

const manifestFor = (name) => `// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "${name}",
    dependencies: [.package(path: "${REPO}")],
    targets: [.executableTarget(
        name: "${name}",
        dependencies: [.product(name: "SwiftUI", package: "swift-ui-wasm")],
        path: "Sources",
        swiftSettings: [.enableExperimentalFeature("Extern"), .enableExperimentalFeature("Expose")])]
)
`;

function buildTemplate(t) {
  const work = mkdtempSync(join(tmpdir(), `static-${t.id}-`));
  try {
    mkdirSync(join(work, 'Sources'), { recursive: true });
    writeFileSync(join(work, 'Package.swift'), manifestFor('T'));
    writeFileSync(join(work, 'Sources', 'TemplateApp.swift'), ENTRY);
    writeFileSync(join(work, 'Sources', 'ContentView.swift'), t.source);

    execFileSync('swift', ['build', '-c', 'release', '--swift-sdk', SDK], {
      cwd: work, env: { ...process.env, TOOLCHAINS: TOOLCHAIN }, stdio: 'pipe',
    });

    const raw = join(work, '.build/wasm32-unknown-wasip1/release/T.wasm');
    const dest = join(OUT, 'wasm', `${t.id}.wasm`);
    // wasm-opt roughly halves the binary but takes ~25s, which is why it can
    // never run in the live edit loop -- only here, once, ahead of time.
    execFileSync(WASM_OPT, ['-Os', '--strip-debug', '--strip-producers', raw, '-o', dest], { stdio: 'pipe' });
    return { before: statSync(raw).size, after: statSync(dest).size };
  } finally {
    rmSync(work, { recursive: true, force: true });
  }
}

mkdirSync(join(OUT, 'wasm'), { recursive: true });
const templates = listTemplates(join(REPO, 'Templates'));
const index = [];

for (const t of templates) {
  process.stdout.write(`  ${t.id.padEnd(16)}`);
  const started = Date.now();
  try {
    const { before, after } = buildTemplate(t);
    index.push({ id: t.id, name: t.name, blurb: t.blurb, teaches: t.teaches, order: t.order, source: t.source, wasm: `/wasm/${t.id}.wasm`, bytes: after });
    console.log(`${(before / 1e6).toFixed(1)}MB -> ${(after / 1e6).toFixed(1)}MB  (${((Date.now() - started) / 1000).toFixed(0)}s)`);
  } catch (e) {
    console.log(`FAILED\n${(e.stderr ?? e.stdout ?? Buffer.from(String(e))).toString().split('\n').filter((l) => /error:/.test(l)).slice(0, 5).join('\n')}`);
    process.exitCode = 1;
  }
}

writeFileSync(join(OUT, 'templates.json'), JSON.stringify(index, null, 1));

for (const f of ['index.html', 'styles.css']) copyFileSync(join(REPO, 'web', f), join(OUT, f));
mkdirSync(join(OUT, 'dist'), { recursive: true });
copyFileSync(join(REPO, 'web', 'dist', 'main.js'), join(OUT, 'dist', 'main.js'));

const total = index.reduce((a, t) => a + t.bytes, 0);
console.log(`\n${index.length} templates, ${(total / 1e6).toFixed(1)}MB of wasm -> ${OUT}`);
