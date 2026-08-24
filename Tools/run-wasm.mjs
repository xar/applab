// Runs a wasip1 module under Node and forwards stdout. Stand-in for the
// browser host until M1 wires up the real canvas painter.
import { WASI } from 'node:wasi';
import { readFile } from 'node:fs/promises';

const path = process.argv[2];
const wasi = new WASI({ version: 'preview1', args: [path], env: {}, returnOnExit: true });
const wasm = await WebAssembly.compile(await readFile(path));
const instance = await WebAssembly.instantiate(wasm, wasi.getImportObject());
process.exitCode = wasi.start(instance);
