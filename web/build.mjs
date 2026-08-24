// esbuild bundle for the playground UI. `node web/build.mjs [--watch]`.

import { build, context } from 'esbuild';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const HERE = dirname(fileURLToPath(import.meta.url));

const options = {
  entryPoints: [join(HERE, 'src', 'main.ts')],
  outfile: join(HERE, 'dist', 'main.js'),
  bundle: true,
  format: 'esm',
  target: ['es2022', 'safari17', 'chrome120', 'firefox121'],
  sourcemap: true,
  logLevel: 'info',
  // CodeMirror ships its own CSS via JS; nothing to extract.
  loader: { '.ttf': 'file' },
  define: { 'process.env.NODE_ENV': '"development"' },
};

if (process.argv.includes('--watch')) {
  const ctx = await context(options);
  await ctx.watch();
  console.log('[esbuild] watching web/src …');
} else {
  await build(options);
}
