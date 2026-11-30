// Swift types from components' interfaces (Ooidget's interface chapter): for each component, a <Name>State struct of
// its props - the screen's whole state, so a member misspelled, missing or of another type does not compile - and a
// <Name>Command enum of its events - so neither does a command the component does not send.
//   node swift-types.mjs <ui folder> <out.swift> <component>...
// (<out.swift> is written only when what it would hold differs: SwiftPM builds a rewritten file again.)
import { existsSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

const USAGE = "usage: node swift-types.mjs <ui folder> <out.swift> <component>...";

const KEYWORDS = new Set(
  ("Any as associatedtype await break case catch class continue default defer deinit do else enum extension fallthrough false " +
    "fileprivate for func guard if import in inout internal is let nil operator precedencegroup private protocol public " +
    "repeat rethrows return static struct subscript super switch throw throws true try typealias var where while").split(" "),
);
// (backticks do not make these members)
const UNUSABLE_MEMBERS = new Set(["self", "Self", "Type", "Protocol", "init"]);
// (a case of this name would be taken for the enum's raw value type)
const UNUSABLE_CASES = new Set([...UNUSABLE_MEMBERS, "RawValue"]);
// (a nested type of one of these names would hide the type the generated code means by it)
const UNUSABLE_TYPES = new Set(["Any", "Bool", "Double", "Equatable", "Int", "JSON", "Self", "String", "Type"]);

const SCALARS = {
  string: { swift: "String", read: "string", write: (v) => `.string(${v})` },
  number: { swift: "Double", read: "number", write: (v) => `.number(${v})` },
  integer: { swift: "Int", read: "number", write: (v) => `.number(Swift.Double(${v}))` },
  boolean: { swift: "Bool", read: "bool", write: (v) => `.bool(${v})` },
};
const TYPES = new Set([...Object.keys(SCALARS), "object", "array", "null"]);

/** "text_editor" as "TextEditor", "window.close" as "WindowClose". */
const typeName = (name) =>
  name
    .split(/[^A-Za-z0-9]+/)
    .filter(Boolean)
    .map((word) => word[0].toUpperCase() + word.slice(1))
    .join("");

const isName = (name) => /^[A-Za-z_][A-Za-z0-9_]*$/.test(name) && name !== "_";
const escaped = (name) => (KEYWORDS.has(name) ? `\`${name}\`` : name);

/** A JSON name as a Swift member; an error when it cannot be one under its own name. */
function member(name, where) {
  if (!isName(name) || UNUSABLE_MEMBERS.has(name)) throw new Error(`${where}: "${name}" cannot be a Swift name`);
  return escaped(name);
}

/** A nested type's name, one a scope: "Value" is added to a name the generated code needs ("type" is TypeValue). */
function claim(taken, wanted, where) {
  const name = UNUSABLE_TYPES.has(wanted) ? `${wanted}Value` : wanted;
  if (!isName(name) || taken.has(name)) throw new Error(`${where}: no Swift type name is free for it ("${name}")`);
  taken.add(name);
  return name;
}

/** A schema's type without "null", and whether it allows null. */
function typeOf(schema, where) {
  const types = [schema.type ?? []].flat();
  const unknown = types.find((t) => !TYPES.has(t));
  if (unknown !== undefined) throw new Error(`${where}: unknown type "${unknown}"`);
  const rest = types.filter((t) => t !== "null");
  // (several types, or none said: any JSON value)
  return { type: rest.length === 1 ? rest[0] : undefined, nullable: types.includes("null") };
}

/** A string enum's cases, when each value can be one. */
function casesOf(schema) {
  const values = [...new Set(schema.enum?.filter((v) => v !== null))];
  if (!values.length || !values.every((v) => typeof v === "string" && isName(v) && !UNUSABLE_CASES.has(v))) return undefined;
  return values;
}

const stringEnum = (name, values) => [`enum ${name}: String, Equatable {`, ...values.map((v) => `    case ${escaped(v)}`), "}"];
const indented = (lines) => lines.map((line) => (line ? `    ${line}` : line));

/** A value that is any JSON. */
const ANY = { swift: "JSON", write: (v) => v };

/**
 * How a schema's values are in Swift: { swift, write(expression) → its JSON, declarations (the types it needs, added
 * to the enclosing scope) }. `name` is the type name an object or enum of it gets.
 */
function valueType(schema, name, scope, where) {
  const { type } = typeOf(schema, where);
  if (type === "string" && casesOf(schema)) {
    const swift = claim(scope.taken, name, where);
    scope.declarations.push(stringEnum(swift, casesOf(schema)));
    return { swift, write: (v) => `.string(${v}.rawValue)` };
  }
  if (type === "object" && schema.properties) {
    const swift = claim(scope.taken, name, where);
    scope.declarations.push(struct(swift, schema.properties, new Set(schema.required ?? []), where));
    return { swift, write: (v) => `${v}.json` };
  }
  if (type === "array" && schema.items) {
    const item = valueType(schema.items, `${name}Item`, scope, `${where}[]`);
    // (an item that may be null stays null in its place)
    const optional = typeOf(schema.items, where).nullable && item !== ANY;
    const body = optional ? `{ element in element.map { ${item.write("$0")} } ?? .null }` : `{ ${item.write("$0")} }`;
    return { swift: `[${item.swift}${optional ? "?" : ""}]`, write: (v) => `.array(${v}.map ${body})` };
  }
  return SCALARS[type] ?? ANY;
}

/** One member of a struct: its declaration, its initialiser's parameter, and the statement putting it in the JSON. */
function field(key, schema, required, scope, where) {
  const name = member(key, where);
  const value = valueType(schema, typeName(key), scope, where);
  const { nullable } = typeOf(schema, where);
  // (JSON holds null itself: it is optional only when it may be left out)
  const optional = !required || (nullable && value !== ANY);
  const swift = optional ? `${value.swift}?` : value.swift;
  const entry = `members["${key}"]`;
  // (self: a member may be named like a local of `json`)
  let put = [`${entry} = ${value.write(`self.${name}`)}`];
  if (optional) {
    const set = `if let value = self.${name} { ${entry} = ${value.write("value")} }`;
    // (required and nil: null, said - a member left out would leave the window's old one)
    put = required ? [`${set} else { ${entry} = .null }`] : [set];
  }
  return { declaration: `let ${name}: ${swift}`, parameter: `${name}: ${swift}${required ? "" : " = nil"}`, put };
}

/** A struct of an object's properties, with `json`, its value. */
function struct(name, properties, required, where) {
  const scope = { taken: new Set([name]), declarations: [] };
  if (Object.hasOwn(properties, "json")) throw new Error(`${where}: "json" is the struct's own member`);
  const fields = Object.entries(properties).map(([key, schema]) => field(key, schema, required.has(key), scope, `${where}.${key}`));
  return [
    `struct ${name}: Equatable {`,
    ...indented([
      ...scope.declarations.flatMap((d) => [...d, ""]),
      ...fields.map((f) => f.declaration),
      "",
      "init(",
      ...indented(fields.map((f, i) => f.parameter + (i < fields.length - 1 ? "," : ""))),
      ") {",
      ...indented(fields.map((f) => f.declaration.replace(/^let (\S+):.*$/, "self.$1 = $1"))),
      "}",
      "",
      "var json: JSON {",
      ...indented([`${fields.length ? "var" : "let"} members: [String: JSON] = [:]`, ...fields.flatMap((f) => f.put), "return .object(members)"]),
      "}",
    ]),
    "}",
  ];
}

/** How a parameter's value is read from the command's JSON (`source`, an optional JSON). */
function reading(schema, name, scope, where, source) {
  const { type } = typeOf(schema, where);
  if (type === "string" && casesOf(schema)) {
    const swift = claim(scope.taken, name, where);
    scope.declarations.push(stringEnum(swift, casesOf(schema)));
    return { swift, read: `${source}?.string.flatMap(${swift}.init(rawValue:))` };
  }
  if (!SCALARS[type]) return { swift: "JSON", read: source };
  const read = `${source}?.${SCALARS[type].read}`;
  return { swift: SCALARS[type].swift, read: type === "integer" ? `${read}.flatMap({ Int(exactly: $0) })` : read };
}

/** A parameter's reading, with whether it may be null (JSON holds null itself). */
function parameter(schema, name, scope, where, source) {
  const value = reading(schema, name, scope, where, source);
  return { ...value, source, nullable: typeOf(schema, where).nullable && value.swift !== "JSON" };
}

/** An event's parameters: an object's properties each by name; any other schema, the parameters as one value. */
function parametersOf(event, schema, scope, where) {
  if (!schema) return [];
  if (typeOf(schema, where).type === "object" && schema.properties) {
    const required = new Set(schema.required ?? []);
    return Object.entries(schema.properties).map(([key, property]) => ({
      label: member(key, `${where}.${key}`),
      required: required.has(key),
      ...parameter(property, typeName(event) + typeName(key), scope, `${where}.${key}`, `params[${literal(key, where)}]`),
    }));
  }
  return [{ label: "", required: true, ...parameter(schema, `${typeName(event)}Params`, scope, where, "(params as JSON?)") }];
}

/** A JSON name as a Swift string literal; an error for one that would need escaping. */
function literal(name, where) {
  if (/["\\\u0000-\u001f]/.test(name)) throw new Error(`${where}: "${name}" cannot be written in Swift`);
  return `"${name}"`;
}

/** The guard's condition for a required parameter, and what the case is then given. */
function guardOf(p, i) {
  // (null is a value of a nullable one; its absence or another type is not)
  if (p.nullable) {
    const read = p.read.replace(`${p.source}?`, `value${i}`);
    return { condition: `let value${i} = ${p.source}, value${i} == .null || ${read} != nil`, passed: read };
  }
  return { condition: `let value${i} = ${p.read}`, passed: `value${i}` };
}

/** An event as the enum's case and the decoder's branch. */
function eventCase(event, definition, scope, where) {
  // ("window.close" is the case windowClose)
  const words = typeName(event);
  const name = member(isName(event) ? event : words.charAt(0).toLowerCase() + words.slice(1), where);
  if (scope.cases.has(name)) throw new Error(`${where}: another event is the case ${name} too`);
  scope.cases.add(name);
  const params = parametersOf(event, definition.params, scope, where);
  const label = literal(event, where);
  if (!params.length) return { declaration: `case ${name}`, branch: [`case ${label}: self = .${name}`] };
  const labelled = (p, text) => (p.label ? `${p.label}: ${text}` : text);
  // (locals of their own names: a parameter may be called "params")
  const types = params.map((p) => labelled(p, `${p.swift}${p.required && !p.nullable ? "" : "?"}`));
  const needed = params.map((p, i) => (p.required ? guardOf(p, i) : undefined));
  const conditions = needed.flatMap((n) => (n ? [n.condition] : []));
  const passed = params.map((p, i) => labelled(p, needed[i]?.passed ?? p.read));
  return {
    declaration: `case ${name}(${types.join(", ")})`,
    branch: [
      `case ${label}:`,
      ...indented([...(conditions.length ? [`guard ${conditions.join(", ")} else { return nil }`] : []), `self = .${name}(${passed.join(", ")})`]),
    ],
  };
}

/** The enum of a component's commands, made from a command's name and parameters. */
function commands(name, events, where) {
  const scope = { taken: new Set([name]), declarations: [], cases: new Set() };
  // (the host's own, window.*: done to the window already, and no screen's business)
  const own = Object.entries(events).filter(([event]) => !event.startsWith("window."));
  const cases = own.map(([event, definition]) => eventCase(event, definition, scope, `${where}.${event}`));
  const clash = [...scope.cases].find((c) => scope.taken.has(c));
  if (clash) throw new Error(`${where}: ${clash} is both a case and a type`);
  return [
    "/// A command the component sends; nil for one it does not declare (the host's window.* too), or without a",
    "/// parameter it requires.",
    `enum ${name}: Equatable {`,
    ...indented([
      ...scope.declarations.flatMap((d) => [...d, ""]),
      ...cases.map((c) => c.declaration),
      "",
      "init?(_ method: String, _ params: JSON) {",
      ...indented(["switch method {", ...cases.flatMap((c) => c.branch), "default: return nil", "}"]),
      "}",
    ]),
    "}",
  ];
}

/** A component's types: its state, when it declares props; its commands, when it declares events. */
export function componentTypes(name, component) {
  const { props, events } = component.interface ?? {};
  if (!props && !events) throw new Error(`${name}: no interface with props or events`);
  const blocks = [];
  if (props) {
    // (the whole state is pushed: every prop is a member that must be given)
    const state = struct(`${typeName(name)}State`, props, new Set(Object.keys(props)), `${name}.props`);
    blocks.push([`/// ${name}'s state, whole: what its screen pushes.`, ...state]);
  }
  if (events) blocks.push(commands(`${typeName(name)}Command`, events, `${name}.events`));
  return blocks;
}

/** The Swift file of `components` (name → component). */
export function swiftTypes(components) {
  const blocks = Object.entries(components).flatMap(([name, component]) => componentTypes(name, component));
  const lines = [
    "// swift-format-ignore-file",
    `// Generated by ooidget-swift's tools/swift-types.mjs from ${Object.keys(components).join(", ")}: do not edit.`,
    "import OoidgetKit",
    ...blocks.flatMap((block) => ["", ...block]),
  ];
  return lines.join("\n") + "\n";
}

function main([ui, out, ...names]) {
  if (!ui || !out || !names.length) {
    console.error(USAGE);
    process.exit(2);
  }
  const components = {};
  for (const name of names) {
    const file = join(ui, "src", `${name}.json`);
    try {
      components[name] = JSON.parse(readFileSync(file, "utf8"));
    } catch (e) {
      throw new Error(`${file}: ${e.message}`);
    }
  }
  const text = swiftTypes(components);
  if (!existsSync(out) || readFileSync(out, "utf8") !== text) {
    writeFileSync(out, text);
    console.log(`${out}: ${names.join(", ")}`);
  }
}

// (the real path: the kit may be reached through a link)
if (process.argv[1] && import.meta.url === pathToFileURL(realpathSync(process.argv[1])).href) {
  try {
    main(process.argv.slice(2));
  } catch (e) {
    console.error(`swift-types: ${e.message}`);
    process.exit(1);
  }
}
