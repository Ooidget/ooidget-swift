// Packs an app's UI folder (<ui>/src) into the bundle the app and the web runtime load (<ui>/<id>.bundle.json), as
// Ooidget's document chapter defines a bundle: each name.json a component, each name.js beside it that component's code
// module (its "module"), and, when there, tokens.json the design tokens with their themes, styles.json the styles,
// fonts.json the font faces.
// A component used that the app does not have is the kit's (../kit) when it has one: the tokens that one names are the
// app's to define.
//   node pack.mjs <ui folder> <id>            (writes <ui>/<id>.bundle.json)
//   node pack.mjs <ui folder> <id> --check    (checks only: every name a component uses resolves, every { fn } is exported)
import { existsSync, readFileSync, readdirSync, writeFileSync } from "node:fs";
import { basename, dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const RESOURCES = ["tokens", "styles", "fonts"];
const KIT = join(dirname(fileURLToPath(import.meta.url)), "..", "kit");
const USAGE = "usage: node pack.mjs <ui folder> <id> [--check]";

const readJson = (file) => {
  try {
    return JSON.parse(readFileSync(file, "utf8"));
  } catch (e) {
    throw new Error(`${basename(file)}: ${e.message}`);
  }
};

/** A module's leading doc comment, as one line of text. */
const leadingDoc = (source) => {
  const doc = source.match(/^\/\*\*([\s\S]*?)\*\//);
  return doc ? doc[1].split("\n").map((l) => l.replace(/^\s*\* ?/, "").trim()).filter(Boolean).join(" ") : undefined;
};

/** A folder's components by name, each with its code module. */
function componentsIn(folder) {
  const files = readdirSync(folder).sort();
  const resources = RESOURCES.map((name) => `${name}.json`);
  const components = {};
  for (const f of files.filter((f) => f.endsWith(".json") && !resources.includes(f))) components[basename(f, ".json")] = readJson(join(folder, f));
  for (const f of files.filter((f) => f.endsWith(".js"))) {
    const name = basename(f, ".js");
    const module = readFileSync(join(folder, f), "utf8");
    // (a module with no component beside it is shared: the others import it; its leading doc comment is its about)
    components[name] = components[name] ? { ...components[name], module } : { about: leadingDoc(module), module };
  }
  return components;
}

/** The names a component uses: its children's, its use layers'. */
const used = (component) => [...walk(component.widget)].flatMap(([key, v]) => (key === "use" && typeof v === "string" ? [v] : []));

/** Adds the kit's components that are used and not the app's own, and those they use: their names. */
function addKit(components) {
  const kit = componentsIn(KIT);
  const added = [];
  const queue = Object.values(components);
  // (the queue grows as it is read)
  for (const component of queue)
    for (const name of used(component))
      if (Object.hasOwn(kit, name) && !Object.hasOwn(components, name)) {
        components[name] = kit[name];
        added.push(name);
        queue.push(kit[name]);
      }
  return added;
}

/** The source folder as a bundle: its components (each with its code module), the kit's they use, and the resources. */
function pack(src) {
  const components = componentsIn(src);
  const kit = addKit(components);
  const bundle = { spec: "0.1", components };
  for (const name of RESOURCES) {
    const file = join(src, `${name}.json`);
    if (existsSync(file)) bundle[name] = readJson(file);
  }
  return { bundle, kit };
}

/** Every value in a JSON tree, with the key it is held under. */
function* walk(value, key = "") {
  yield [key, value];
  if (Array.isArray(value)) for (const v of value) yield* walk(v, key);
  else if (value && typeof value === "object") for (const [k, v] of Object.entries(value)) yield* walk(v, k);
}

/**
 * What each theme of a token file may draw with, as [its id, token sets]: its own sets and those of the other groups'
 * themes (which of those is on is the host's to say). A file without themes is one set, under no id.
 */
function themeSets(tokens = {}) {
  const themes = tokens.$themes;
  if (!themes?.length) return [["", [tokens]]];
  const order = tokens.$metadata?.tokenSetOrder;
  // (a set the order does not list is not applied)
  const applied = (theme) =>
    Object.entries(theme.selectedTokenSets ?? {}).flatMap(([set, use]) => (use !== "disabled" && (order?.includes(set) ?? true) ? [tokens[set]] : []));
  return themes.map((theme) => {
    const others = themes.filter((other) => (other.group ?? "") !== (theme.group ?? ""));
    return [theme.group ? `${theme.group}/${theme.name}` : theme.name, [theme, ...others].flatMap(applied)];
  });
}

/** The tokens kit components name that a theme does not define. */
function missingTokens(bundle, kit) {
  const themes = themeSets(bundle.tokens);
  const defines = (set, token) => token.split(".").reduce((node, key) => node?.[key], set)?.$value !== undefined;
  return kit.flatMap((name) => {
    const named = [...walk(bundle.components[name].widget)].flatMap(([, v]) => (typeof v === "string" ? (v.match(/^\{([\w.-]+)\}$/)?.slice(1) ?? []) : []));
    return [...new Set(named)].flatMap((token) =>
      themes
        .filter(([, sets]) => !sets.some((set) => defines(set, token)))
        .map(([theme]) => `${name}: tokens.json defines no ${token}${theme && ` in the theme ${theme}`}`),
    );
  });
}

/** What a bundle refers to that it does not have: components a use layer or a child names, code a { fn } names. */
function problems(bundle) {
  const found = [];
  for (const [name, comp] of Object.entries(bundle.components)) {
    if (!comp.about) found.push(`${name}: no about`);
    const exports = new Set([...(comp.module || "").matchAll(/export\s+(?:function|const|let)\s+([A-Za-z_$][\w$]*)/g)].map((m) => m[1]));
    for (const [key, v] of walk(comp.widget)) {
      if (key === "use" && typeof v === "string" && !v.startsWith("$") && !bundle.components[v]) found.push(`${name}: uses ${v}, which is not in the bundle`);
      if (v && typeof v === "object" && typeof v.fn === "string" && !v.fn.includes("#") && !exports.has(v.fn)) found.push(`${name}: { fn: ${v.fn} } is not exported by ${name}.js`);
    }
  }
  return found;
}

const args = process.argv.slice(2);
const check = args.includes("--check");
const [ui, id, ...rest] = args.filter((a) => a !== "--check");
if (!ui || !id || rest.length) {
  console.error(USAGE);
  process.exit(2);
}
const { bundle, kit } = pack(join(ui, "src"));
const found = [...problems(bundle), ...missingTokens(bundle, kit)];
if (found.length) {
  console.error(found.join("\n"));
  process.exit(1);
}
if (!check) {
  const out = join(ui, `${id}.bundle.json`);
  writeFileSync(out, JSON.stringify(bundle, null, 1) + "\n");
  console.log(`${out}: ${Object.keys(bundle.components).length} components`);
}
