// Copies the Emscripten glue (dist-mapp/axiom.js) to src/axiom.js and makes it
// safe for the single-file IIFE bundle: the ES-module build reads
// `import.meta.url`, which does not exist in a classic script. The wasm bytes
// are supplied through `wasmBinary`, so the base URL is only a harmless fallback.
import { readFile, writeFile } from "node:fs/promises";

const source = process.env.AXIOM_GLUE || "../dist-mapp/axiom.js";
const target = "src/axiom.js";
const text = await readFile(source, "utf8");
const patched = text
  .split("import.meta.url")
  .join("(document.currentScript && document.currentScript.src) || document.baseURI");
await writeFile(target, patched);
console.log(`Prepared ${target} from ${source} (${patched.length} chars)`);
