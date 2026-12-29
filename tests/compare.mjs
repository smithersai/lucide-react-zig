// Render the public components in React, independently of the data exporter.
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { releases } from "./reference.mjs";

const executable = "./zig-out/bin/lucide-svg";
function invoke(args) {
  const result = spawnSync(executable, args, { encoding: "utf8", timeout: 10000 });
  if (result.error) throw result.error;
  return result;
}

const flags = {
  className: "class", strokeWidth: "stroke-width",
  absoluteStrokeWidth: "absolute-stroke-width", child: "title-child",
};
const cases = [
  { size: 12 }, { size: 14 }, { size: 17 }, { size: 20 }, { size: 4096 },
  { strokeWidth: 0 }, { size: 1, strokeWidth: 256 },
  { size: 13, absoluteStrokeWidth: true },
  { size: 16, strokeWidth: 3, color: "#468", absoluteStrokeWidth: true },
  { size: 4096, strokeWidth: 1, absoluteStrokeWidth: true },
  { color: "currentColor", fill: "blue" },
  { role: "img" }, { "aria-label": "A & B" },
  { "aria-hidden": false }, { "aria-hidden": true },
  { title: "Tooltip" }, { child: "A & <B>" }, { child: "" },
  { "aria-label": "", title: "" },
  { role: "" }, { title: "" }, { "aria-label": "" },
  { size: 4093, strokeWidth: 256, absoluteStrokeWidth: true },
  { role: "img", "aria-label": 'A < B & "C"', "aria-hidden": false, title: "Details", child: "✓" },
  { className: "x x lucide lucide-check y" },
  { className: "lucide-check" }, { className: "lucide" },
  { className: "  btn\tkey  btn \n" },
  { className: "x\u00A0y\u3000x\u2028" },
  { className: " \t " },
  { className: "焦点 вид", "aria-label": "Prêt ✓" },
  { color: "a&b", fill: '"><path/>', className: "sm:rotate-90 < & '\"", child: "</title><script>" },
];

let count = 0;
for (const { version, names, require, pkg } of releases) {
  const { createElement: h } = require("react");
  const { renderToStaticMarkup } = require("react-dom/server");
  const icons = require(pkg);
  const compare = (name, props) => {
    const args = [version, name];
    for (const [key, value] of Object.entries(props)) {
      args.push("--" + (flags[key] ?? key), String(value));
    }
    const { child, ...input } = props;
    if (child !== undefined) input.children = h("title", { key: "label" }, child);
    const expected = renderToStaticMarkup(h(icons[name], input)) + "\n";
    const { stdout, stderr, status } = invoke(args);
    const label = JSON.stringify(args);
    assert.equal(status, 0, label + " " + stderr);
    assert.equal(stderr, "", label);
    assert.equal(stdout, expected, label);
    count++;
  };
  for (const name of names) {
    compare(name, {});
    compare(name, { size: 16, className: "ui-icon", "aria-hidden": true });
  }
  for (const props of cases) compare("Check", props);
  if (names.includes("Loader2")) compare("Loader2", { className: "lucide-loader-2 x x" });
  if (names.includes("Trash2")) compare("Trash2", { className: "lucide-trash-2" });
}
console.log("PASS", count, "byte comparisons against React static markup");

const valid = ["1.94.0", "Check"];
const malformed = [
  [[], "ExpectedArguments"], [[...valid, "--size"], "ExpectedArguments"],
  [["1.94", "Check"], "UnknownVersion"], [["1.28.0", "Loader2"], "UnknownIcon"],
  [["1.94.0", "BookOpen"], "UnknownIcon"], [["1.94.0", "check"], "UnknownIcon"],
  [[...valid, "--size", "12", "--size", "13"], "DuplicateOption"],
  [[...valid, "--on-click", "x"], "UnknownOption"],
  [[...valid, "--size", "0"], "InvalidSize"], [[...valid, "--size", "4097"], "InvalidSize"],
  [[...valid, "--size", "12px"], "InvalidNumber"], [[...valid, "--size", "-1"], "InvalidNumber"],
  [[...valid, "--size", "70000"], "InvalidNumber"], [[...valid, "--stroke-width", "257"], "InvalidStrokeWidth"],
  [[...valid, "--aria-hidden", "0"], "InvalidBoolean"],
  [[...valid, "--title", "\x01"], "InvalidText"],
  [[...valid, "--class", "x".repeat(2049)], "TextTooLong"],
];
for (const [args, error] of malformed) {
  const result = invoke(args);
  assert.equal(result.status, 2);
  assert.equal(result.stdout, "");
  assert.equal(result.stderr.split("\n")[0], "lucide-svg: " + error);
}
const recovered = invoke(valid);
assert.equal(recovered.status, 0);
assert.ok(recovered.stdout.endsWith("</svg>\n"));
console.log("PASS", malformed.length, "malformed inputs and recovery");
