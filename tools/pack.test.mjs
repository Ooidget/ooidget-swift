// node --test tools/pack.test.mjs (test.sh runs it)
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";

const PACK = join(dirname(fileURLToPath(import.meta.url)), "pack.mjs");

/** pack.mjs run on a UI folder holding `files` (src/'s): how it ended, and the bundle it wrote. */
function packed(files, ...flags) {
  const ui = mkdtempSync(join(tmpdir(), "ooidget-pack-"));
  try {
    mkdirSync(join(ui, "src"));
    for (const [name, text] of Object.entries(files)) writeFileSync(join(ui, "src", name), text);
    const run = spawnSync(process.execPath, [PACK, ui, "demo", ...flags], { encoding: "utf8", timeout: 30_000 });
    const out = join(ui, "demo.bundle.json");
    return { status: run.status, errors: run.stderr, bundle: existsSync(out) ? JSON.parse(readFileSync(out, "utf8")) : null };
  } finally {
    rmSync(ui, { recursive: true, force: true });
  }
}

const page = JSON.stringify({ about: "A page.", widget: { layers: [{ use: "mark" }, { box: { fn: "place" } }] } });
const mark = JSON.stringify({ about: "A mark.", widget: {} });

test("components, their modules, shared modules and the resources there are", () => {
  const { status, bundle } = packed({
    "page.json": page,
    "page.js": "export function place() {}\n",
    "mark.json": mark,
    "shared.js": "/**\n * What the others share.\n */\nexport const one = 1;\n",
    "tokens.json": "{}",
    "styles.json": '{"body":{}}',
  });
  assert.equal(status, 0);
  assert.deepEqual(Object.keys(bundle), ["spec", "components", "tokens", "styles"]);
  assert.match(bundle.components.page.module, /function place/);
  assert.equal(bundle.components.shared.about, "What the others share.");
});

test("a name nothing resolves fails the pack, and nothing is written", () => {
  const { status, errors, bundle } = packed({ "page.json": page });
  assert.equal(status, 1);
  assert.match(errors, /uses mark, which is not in the bundle/);
  assert.match(errors, /\{ fn: place \} is not exported by page\.js/);
  assert.equal(bundle, null);
});

test("--check writes nothing", () => {
  const { status, bundle } = packed({ "mark.json": mark }, "--check");
  assert.equal(status, 0);
  assert.equal(bundle, null);
});

test("a file that is not JSON is named", () => {
  const { status, errors } = packed({ "mark.json": "{" });
  assert.notEqual(status, 0);
  assert.match(errors, /mark\.json/);
});
