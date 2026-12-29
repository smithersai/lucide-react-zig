# Lucide React icons in Zig

Render a Lucide icon as static inline SVG for a page or a generated report.
Pick the same release and export name as the React component you are
replacing. The catalog contains 181 names across 214 release/name pairs.
The native library and CLI build offline and need no JavaScript runtime.

## Render a check mark

Start with Git, Bash and Zig 0.17.1 on Linux x86-64.

```sh
git clone https://github.com/smithersai/lucide-react-zig.git
cd lucide-react-zig
zig build
zig build test --summary all
zig-out/bin/lucide-svg 1.94.0 Check --size 16 --role img --aria-label Done
```

Expect 12 passing tests and one SVG on standard output, followed by a newline.

```html
<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" class="lucide lucide-check" role="img" aria-label="Done"><path d="M20 6 9 17l-5-5"></path></svg>
```

Try a name outside the selected release's catalog.

```sh
zig-out/bin/lucide-svg 1.28.0 Loader2
```

Expect exit code 2, an empty standard output and `lucide-svg: UnknownIcon`
on standard error. Run `zig-out/bin/lucide-svg 1.94.0 Loader2` to see
the two class names `lucide-loader-circle` and `lucide-loader-2`.
Lookup is case-sensitive and never crosses releases.

| Lucide React | React + React DOM used for comparison | Included exports |
| --- | --- | --- |
| 0.574.0 | 19.3.1 | [165 names](tests/0.574.0.txt) |
| 1.28.0 | 19.2.7 | [34 names](tests/1.28.0.txt) |
| 1.94.0 | 19.3.1 | [15 names](tests/1.94.0.txt) |

## Write several icons to one file

Run the commands in order when they share an output file. A grouped
redirect opens the file once. Each command starts at the position left
by the preceding command. Use `>>` to append from a later shell command.

After `zig build`, run `sh tests/redirection.sh` from the repository root.
It compares a group of two commands and an append with the same three
results saved independently. Success is silent. The check uses a temporary
directory and removes it on exit. Repeat it after upgrading before using
grouped output. To roll back, restore the old revision and build again.
With the older executable, save each result separately and concatenate
the files in order.

## Use the Zig library

In an empty directory next to `lucide-react-zig`, run `zig init`. Add
this entry to `.dependencies` in the new project's `build.zig.zon`.

```zig
.lucide_react = .{ .path = "../lucide-react-zig" },
```

In `build.zig`, insert these lines after creating `exe`.

```zig
const dep = b.dependency("lucide_react", .{ .target = target, .optimize = optimize });
exe.root_module.addImport("lucide_react", dep.module("lucide_react"));
```

Replace `src/main.zig` with this program.

```zig
const std = @import("std");
const icons = @import("lucide_react");

pub fn main() !void {
    var buf: [icons.max_svg_bytes]u8 = undefined;
    const icon: icons.Icon = .{ .v1_94_0 = .Check };
    const svg = try icons.render(&buf, icon, .{
        .size = 16,
        .role = "img",
        .aria_label = "Done",
    });
    std.debug.print("{s}\n", .{svg});
}
```

Run `zig build run`. Expect the same SVG on standard error. Change
`.size` to 24 and run again to see both dimensions change. Restore 16
to reproduce the first output. For dynamic names, use
`icons.Version.parse("1.94.0")` and `icons.lookup(.v1_94_0, "Check")`.
Both return null on a miss.

The renderer allocates no heap memory. The returned slice borrows the
supplied buffer and ends at `</svg>`. Keep input strings separate from
the buffer. A smaller destination can fail with `error.NoSpaceLeft`.
Discard any partial bytes on failure and retry with `max_svg_bytes`
(16 KiB).

## Props and limits

Each CLI option takes one value and can appear once. The renderer
serializes extra attributes in the order role, aria-label, aria-hidden,
title. Use that prop order for byte comparisons with React.

| CLI | Zig field | Values and defaults |
| --- | --- | --- |
| `--size` | `size` | Integer 1–4096, default 24 |
| `--stroke-width` | `stroke_width` | Integer 0–256, default 2 |
| `--absolute-stroke-width` | `absolute_stroke_width` | true or false, default false. Scales width by 24 divided by size |
| `--color`, `--fill` | `color`, `fill` | Default currentColor and none |
| `--class` | `class_name` | Extra CSS classes, default empty |
| `--role`, `--aria-label` | `role`, `aria_label` | Optional text |
| `--aria-hidden` | `aria_hidden` | Explicit true or false overrides automatic hiding |
| `--title` | `title` | Optional title attribute |
| `--title-child` | `title_child` | Optional text in a final SVG title element |

Text fields together can contain 2,048 UTF-8 bytes including defaults.
C0 controls other than tab, LF and CR are rejected. The renderer escapes
text and attribute values. Choose trusted paint values and classes.
Escaping does not constrain CSS behavior or external resource references.

Decorative icons default to `aria-hidden="true"`. A role, label or title
attribute suppresses automatic hiding. A title **child** alone does so
only on the two older versions. Give meaningful icons an accessible name
and check the surrounding control. Version 1.94.0 removes duplicate
class tokens. The two older releases merge whole class strings.

The supported output is static SVG. React context, arbitrary props,
event handlers, refs, hydration, custom children and browser behavior
are outside this package. Keep those components in the host application.

## Check compatibility and update

From the repository root, use Node 24.22.2 or 26.15.1 and npm for the
optional reference tests. Only the fetch step needs registry access.

```sh
zig fmt --check build.zig build.zig.zon src tests
zig build
zig build test -Doptimize=ReleaseSafe --summary all
bash tests/fetch.sh
bash tests/compare.sh
```

The comparison regenerates the catalog and license bytes in memory
from the locked npm packages. It then compares the CLI's output with
React's `renderToStaticMarkup` for every listed export and focused prop
cases. Expect 528 exact comparisons, 17 malformed inputs and recovery.
To change the selection, edit the sorted name lists, run
`node tests/catalog.mjs --write`, review the generated files and rerun
the checks on both Node versions. Keep each upstream notice intact.

Pin the reviewed revision and the Lucide release used by your page.
Before updating, save a sample SVG and compare it again after rebuilding.
To roll back, restore the previous revision and release, rebuild, then
repeat the sample. There is no persistent state to migrate. Remove
`zig-out`, `.zig-cache` and the two test `node_modules` directories
to clean up the build and reference dependencies.

The Zig code and scripts use the [MIT license](LICENSE). Generated
icon data carries the original Lucide ISC and Feather MIT notices for
[0.574.0](licenses/lucide-react-0.574.0.txt),
[1.28.0](licenses/lucide-react-1.28.0.txt) and
[1.94.0](licenses/lucide-react-1.94.0.txt).
