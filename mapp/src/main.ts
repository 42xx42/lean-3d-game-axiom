import "./style.css";
import { getSDK } from "@discourse-mini-app/sdk";
import type { MiniAppSDK, MiniAppTheme } from "@discourse-mini-app/sdk";
import createAxiomModule from "./axiom.js";
import messages from "./strings.json";

type MessageTable = Record<string, Record<string, string>>;
type MessageKey =
  | "eyebrow"
  | "title"
  | "downloading"
  | "compiling"
  | "note"
  | "retry"
  | "hostRequired"
  | "noRemotePermission"
  | "downloadFailed"
  | "startFailed";

const table = messages as MessageTable;

const elements = {
  root: document.getElementById("axiom") as HTMLElement,
  canvas: document.getElementById("canvas") as HTMLCanvasElement,
  veil: document.getElementById("axiom-veil") as HTMLElement,
  status: document.getElementById("axiom-status") as HTMLElement,
  note: document.getElementById("axiom-note") as HTMLElement,
  retry: document.getElementById("axiom-retry") as HTMLButtonElement,
};

let locale = "zh_CN";

function t(key: MessageKey): string {
  return table[locale]?.[key] ?? table.zh_CN[key] ?? key;
}

function localize() {
  document.querySelectorAll<HTMLElement>("[data-text]").forEach((node) => {
    node.textContent = t(node.dataset.text as MessageKey);
  });
}

function applyTheme(theme: MiniAppTheme) {
  if (Object.hasOwn(table, theme.locale)) locale = theme.locale;
  const style = document.documentElement.style;
  style.colorScheme = theme.mode;
  document.documentElement.dataset.mode = theme.mode;
  document.documentElement.dataset.reducedMotion = String(theme.reducedMotion);
  localize();
}

function setStatus(text: string) {
  elements.status.textContent = text;
}

function describe(error: unknown): string {
  if (error && typeof error === "object" && "code" in error) {
    const code = (error as { code?: unknown }).code;
    if (typeof code === "string") return code;
  }
  return error instanceof Error ? error.message : String(error);
}

function showError(title: string, detail?: string) {
  elements.root.dataset.state = "error";
  setStatus(title);
  if (detail) elements.note.textContent = detail;
  elements.retry.hidden = false;
  elements.veil.hidden = false;
}

function nextFrame(): Promise<void> {
  return new Promise((resolve) => {
    requestAnimationFrame(() => setTimeout(resolve, 0));
  });
}

/**
 * raylib's audio backend (miniaudio) opens an AudioContext while the module
 * starts, before any user gesture. The platform's sound switch controls that
 * context's output; resume it once the user interacts with the app.
 */
function installAudioUnlock() {
  const native = window.AudioContext;
  if (typeof native !== "function") return;
  const contexts: AudioContext[] = [];
  const Wrapped = new Proxy(native, {
    construct(target, args: ConstructorParameters<typeof AudioContext>) {
      const context = Reflect.construct(target, args) as AudioContext;
      contexts.push(context);
      return context;
    },
  });
  Object.defineProperty(window, "AudioContext", {
    value: Wrapped,
    configurable: true,
    writable: true,
  });
  const unlock = () => {
    for (const context of contexts) {
      if (context.state === "suspended") void context.resume().catch(() => {});
    }
    if (contexts.every((context) => context.state !== "suspended")) {
      window.removeEventListener("pointerdown", unlock, true);
      window.removeEventListener("keydown", unlock, true);
    }
  };
  window.addEventListener("pointerdown", unlock, true);
  window.addEventListener("keydown", unlock, true);
}

async function boot() {
  let sdk: MiniAppSDK;
  try {
    sdk = getSDK();
  } catch {
    showError(t("hostRequired"));
    return;
  }

  localize();
  elements.retry.addEventListener("click", () => location.reload());

  try {
    await sdk.ready;
  } catch {
    /* The host keeps its own diagnostics; the loader stays usable. */
  }

  if (sdk.permissions.has("theme.read")) {
    try {
      applyTheme(await sdk.theme.get());
      sdk.theme.onChange((theme) => applyTheme(theme));
    } catch {
      localize();
    }
  }

  // The loading screen is on screen: tell the host the first frame is ready.
  try {
    await sdk.lifecycle.ready();
  } catch {
    /* Nothing else to do if the host is already going away. */
  }

  if (!sdk.permissions.has("assets.remote")) {
    showError(t("noRemotePermission"));
    return;
  }

  setStatus(t("downloading"));
  await nextFrame();

  let wasm: Uint8Array;
  try {
    wasm = await sdk.assets.readBytes("wasm/axiom.wasm");
  } catch (error) {
    showError(t("downloadFailed"), describe(error));
    return;
  }

  setStatus(t("compiling"));
  await nextFrame();

  installAudioUnlock();
  try {
    await createAxiomModule({
      canvas: elements.canvas,
      wasmBinary: wasm,
      print: () => {},
      printErr: (text: string) => {
        if (text) console.warn("[axiom]", text);
      },
    });
  } catch (error) {
    showError(t("startFailed"), describe(error));
    return;
  }

  elements.root.dataset.state = "playing";
  elements.veil.hidden = true;
}

void boot();
