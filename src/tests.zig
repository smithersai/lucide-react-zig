const std = @import("std");
const t = std.testing;
const ui = @import("root.zig");
const check: ui.Icon = .{ .v1_94_0 = .Check };

test "exact static markup" {
    var buf: [ui.max_svg_bytes]u8 = undefined;
    const expected =
        \\<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" class="lucide lucide-check" aria-hidden="true"><path d="M20 6 9 17l-5-5"></path></svg>
    ;
    try t.expectEqualStrings(expected, try ui.render(&buf, check, .{}));
}

fn contains(svg: []const u8, part: []const u8) bool {
    return std.mem.find(u8, svg, part) != null;
}

test "unsupported release, name or pair is rejected" {
    try t.expect(ui.Version.parse("1.28") == null);
    try t.expectEqual(ui.Version.v1_28_0, ui.Version.parse("1.28.0").?);
    try t.expect(ui.lookup(.v1_28_0, "Loader2") == null);
    try t.expect(ui.lookup(.v1_94_0, "BookOpen") == null);
    try t.expect(ui.lookup(.v1_94_0, "check") == null);
    try t.expect(ui.lookup(.v0_574_0, "Check").?.v0_574_0 == .Check);
}

test "release-specific shapes and aliases" {
    const first = ui.lookup(.v0_574_0, "BookOpen").?;
    const second = ui.lookup(.v1_28_0, "BookOpen").?;
    try t.expect(!std.mem.eql(u8, first.data().body, second.data().body));
    const loader = ui.lookup(.v1_94_0, "Loader2").?;
    try t.expectEqualStrings("lucide-loader-circle lucide-loader-2", loader.data().classes);
    try t.expectEqualStrings("lucide-loader-circle", ui.lookup(.v0_574_0, "Loader2").?.data().classes);
}

test "absolute width and accessible label" {
    var buf: [ui.max_svg_bytes]u8 = undefined;
    const svg = try ui.render(&buf, check, .{ .size = 16, .absolute_stroke_width = true, .aria_label = "Done" });
    try t.expect(contains(svg, "width=\"16\" height=\"16\""));
    try t.expect(contains(svg, "stroke-width=\"3\""));
    try t.expect(contains(svg, "aria-label=\"Done\""));
    try t.expect(!contains(svg, "aria-hidden="));
}

test "explicit hidden wins over default" {
    var buf: [ui.max_svg_bytes]u8 = undefined;
    const svg = try ui.render(&buf, check, .{ .aria_hidden = false });
    try t.expect(contains(svg, "aria-hidden=\"false\""));
    try t.expect(!contains(svg, "aria-hidden=\"true\""));
}

test "title child and class merge rules differ by release" {
    var buf: [ui.max_svg_bytes]u8 = undefined;
    const props: ui.Props = .{ .title_child = "Left < right", .class_name = "x x lucide" };
    const modern = try ui.render(&buf, check, props);
    try t.expect(contains(modern, "class=\"lucide lucide-check x\" aria-hidden=\"true\""));
    try t.expect(contains(modern, "<title>Left &lt; right</title>"));
    const older = try ui.render(&buf, .{ .v1_28_0 = .Check }, props);
    try t.expect(contains(older, "class=\"lucide lucide-check x x lucide\""));
    try t.expect(!contains(older, "aria-hidden="));
}

test "attribute and title text escaping" {
    var buf: [ui.max_svg_bytes]u8 = undefined;
    const svg = try ui.render(&buf, check, .{ .role = "a\"<>'&", .title_child = "</title><script>" });
    try t.expect(contains(svg, "role=\"a&quot;&lt;&gt;&#x27;&amp;\""));
    try t.expect(!contains(svg, "<script>"));
}

test "fixed destination handles exact size, overflow and recovery" {
    var buf: [ui.max_svg_bytes]u8 = undefined;
    const len = (try ui.render(&buf, check, .{})).len;
    try t.expectError(error.NoSpaceLeft, ui.render(buf[0 .. len - 1], check, .{}));
    try t.expectEqual(len, (try ui.render(buf[0..len], check, .{})).len);
}

test "limits include every text field and permit worst-case escaping" {
    var buf: [ui.max_svg_bytes]u8 = undefined;
    const max: [ui.max_text_bytes]u8 = @splat(34);
    const no_colors: ui.Props = .{ .fill = "", .color = "", .title = &max };
    _ = try ui.render(&buf, check, no_colors);
    try t.expectError(error.TextTooLong, ui.render(&buf, check, .{ .fill = "", .color = "", .title = &max, .class_name = "x" }));
    try t.expectError(error.InvalidText, ui.render(&buf, check, .{ .aria_label = "\xff" }));
    try t.expectError(error.InvalidText, ui.render(&buf, check, .{ .class_name = "\x00" }));
    try t.expectError(error.InvalidSize, ui.render(&buf, check, .{ .size = 0 }));
    try t.expectError(error.InvalidStrokeWidth, ui.render(&buf, check, .{ .stroke_width = 257 }));
}

test "every export fits the advertised buffer with maximum escaping" {
    var buf: [ui.max_svg_bytes]u8 = undefined;
    const quotes: [ui.max_text_bytes]u8 = @splat('"');
    var count: usize = 0;
    inline for (.{ "0.574.0", "1.28.0", "1.94.0" }) |release| {
        const version = comptime ui.Version.parse(release).?;
        const Names = @FieldType(ui.Icon, @tagName(version));
        for (std.enums.values(Names)) |key| {
            const name = @tagName(key);
            const icon = ui.lookup(version, name) orelse return error.MissingExport;
            const svg = try ui.render(&buf, icon, .{
                .size = 4093,
                .stroke_width = 256,
                .absolute_stroke_width = true,
                .color = "",
                .fill = "",
                .aria_hidden = false,
                .aria_label = "",
                .role = "",
                .title = "",
                .title_child = &quotes,
            });
            try t.expect(contains(svg, icon.data().body));
            try t.expect(std.mem.endsWith(u8, svg, "&quot;</title></svg>"));
            count += 1;
        }
    }
    try t.expectEqual(214, count);
}

test "Unicode class separators, duplicate tokens and limits" {
    var buf: [ui.max_svg_bytes]u8 = undefined;
    const svg = try ui.render(&buf, check, .{ .class_name = "a\t焦点\u{3000}a\u{a0}焦点 β" });
    try t.expect(contains(svg, "class=\"lucide lucide-check a 焦点 β\""));
    const long_name: [65]u8 = @splat('a');
    try t.expect(ui.lookup(.v1_94_0, &long_name) == null);
}
