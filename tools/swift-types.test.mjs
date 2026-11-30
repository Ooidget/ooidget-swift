// swift-types.mjs: what it refuses, and when it writes. That what it writes compiles and says the right JSON is the
// package's Swift tests' (KitSampleTypesTests, over Tests/types).
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { mkdirSync, mkdtempSync, readFileSync, rmSync, statSync, symlinkSync, utimesSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { swiftTypes } from "./swift-types.mjs";

const tool = fileURLToPath(new URL("swift-types.mjs", import.meta.url));
const of = (iface) => swiftTypes({ a_b: { interface: iface } });

test("names the types after the component", () => {
  const text = of({ props: { n: { type: "number" } }, events: { go: {} } });
  assert.match(text, /struct ABState: Equatable/);
  assert.match(text, /enum ABCommand: Equatable/);
});

test("leaves the host's window commands out", () => {
  assert.doesNotMatch(of({ events: { "window.close": {}, go: {} } }), /windowClose/);
});

test("refuses what it cannot say in Swift", () => {
  const refused = [
    [{}, /no interface/],
    [{ props: { "a-b": { type: "string" } } }, /cannot be a Swift name/],
    [{ props: { self: { type: "string" } } }, /cannot be a Swift name/],
    [{ props: { json: { type: "string" } } }, /struct's own member/],
    [{ props: { n: { type: "float" } } }, /unknown type "float"/],
    [{ props: { a: { type: "object", properties: {} }, A: { type: "object", properties: {} } } }, /no Swift type name is free/],
    [{ events: { 'row"x': {} } }, /cannot be written in Swift/],
    [{ events: { x: { params: { type: "string", enum: ["a"] } }, XParams: {} } }, /both a case and a type/],
    [{ events: { "row.add": {}, rowAdd: {} } }, /another event is the case rowAdd/],
  ];
  for (const [iface, message] of refused) assert.throws(() => of(iface), message);
});

test("writes the file only when it differs", () => {
  const ui = mkdtempSync(join(tmpdir(), "swift-types-"));
  try {
    mkdirSync(join(ui, "src"));
    writeFileSync(join(ui, "src", "a.json"), JSON.stringify({ interface: { events: { go: {} } } }));
    const out = join(ui, "Types.swift");
    const run = () => execFileSync(process.execPath, [tool, ui, out, "a"], { timeout: 30000 });
    run();
    const text = readFileSync(out, "utf8");
    const past = new Date(0);
    utimesSync(out, past, past);
    run();
    assert.equal(statSync(out).mtimeMs, 0);
    writeFileSync(out, "stale");
    run();
    assert.equal(readFileSync(out, "utf8"), text);
    // (run through a link to the tool, it still writes)
    const link = join(ui, "linked.mjs");
    symlinkSync(tool, link);
    rmSync(out);
    execFileSync(process.execPath, [link, ui, out, "a"], { timeout: 30000 });
    assert.equal(readFileSync(out, "utf8"), text);
  } finally {
    rmSync(ui, { recursive: true, force: true });
  }
});
