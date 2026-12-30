// Packages the built MApp front-end into dist/package/app.zip using the
// official SDK packer. The 86 MB wasm module is far above the 32 MiB package
// file limit, so it is declared as a pinned remote asset (developer CDN) and
// the manifest's remote_assets entry is generated from the actual build output.
import { createHash } from "node:crypto";
import { copyFile, readFile, writeFile } from "node:fs/promises";
import { pack } from "@discourse-mini-app/sdk/pack";

const WASM_VIRTUAL_PATH = "wasm/axiom.wasm";
const DEFAULT_WASM_BASE = "https://leangame.42x.shop/mapp/axiom";

const manifest = JSON.parse(await readFile("manifest.json", "utf8"));
manifest.id = process.env.MINI_APP_ID || manifest.id;
manifest.version = process.env.MINI_APP_VERSION || manifest.version;

const wasmPath = process.env.AXIOM_WASM || "../dist-mapp/axiom.wasm";
const wasmBytes = await readFile(wasmPath);
const sha256 = createHash("sha256").update(wasmBytes).digest("hex");
const wasmUrl = `${process.env.AXIOM_WASM_BASE || DEFAULT_WASM_BASE}-${sha256.slice(0, 12)}.wasm`;
manifest.remote_assets = {
  ...(manifest.remote_assets || {}),
  [WASM_VIRTUAL_PATH]: {
    url: wasmUrl,
    sha256,
    size: wasmBytes.byteLength,
    mime: "application/wasm",
  },
};

await copyFile("src/template.html", "dist/web/index.html");
await copyFile("src/strings.json", "dist/web/strings.json");

const files = {};
for (const name of ["index.html", "app.js", "app.css", "strings.json"]) {
  files[name] = await readFile(`dist/web/${name}`);
}
for (const path of manifest.assets || []) {
  if (
    !/^[a-zA-Z0-9_.\-/]{1,160}$/.test(path) ||
    path.split("/").some((part) => !part || part === "." || part === "..")
  ) {
    throw new Error(`Invalid package asset path: ${path}`);
  }
  files[path] = await readFile(`dist/web/${path}`);
}

const result = await pack({
  manifest,
  files,
  outputDirectory: "dist/package",
});

// Deployment metadata for the CDN upload step (not part of app.zip).
await writeFile(
  "dist/package/remote-asset.json",
  `${JSON.stringify(
    {
      virtualPath: WASM_VIRTUAL_PATH,
      fileName: wasmUrl.slice(wasmUrl.lastIndexOf("/") + 1),
      url: wasmUrl,
      sha256,
      size: wasmBytes.byteLength,
      source: wasmPath,
    },
    null,
    2
  )}\n`
);

console.log(
  `Created ${result.file} (${result.size} bytes, sha256 ${result.zipSha256}), app ${manifest.id}, version ${manifest.version}`
);
console.log(`Remote wasm: ${wasmUrl} (${wasmBytes.byteLength} bytes, sha256 ${sha256})`);
