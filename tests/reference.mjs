// Pin React and React DOM for each reference release. No application sources.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { join } from "node:path";

export const releases = [
  ["0.574.0", "19.3.1", "lucide-legacy"],
  ["1.28.0", "19.2.7", "lucide-react"],
  ["1.94.0", "19.3.1", "lucide-react"],
].map(([version, react, pkg]) => {
  const dir = join(import.meta.dirname, "react" + react.split(".").slice(0, 2).join("."));
  const require = createRequire(join(dir, "package.json"));
  for (const [dep, expected] of [[pkg, version], ["react", react], ["react-dom", react]]) {
    const path = join(dir, "node_modules", dep, "package.json");
    assert.equal(JSON.parse(readFileSync(path)).version, expected);
  }
  const names = readFileSync(join(import.meta.dirname, version + ".txt"), "utf8").trim().split("\n");
  assert.deepEqual(names, [...new Set(names)].sort());
  for (const name of names) assert.match(name, /^[A-Z][A-Za-z0-9]{0,63}$/);
  return { version, names, require, pkg, root: join(dir, "node_modules", pkg) };
});
