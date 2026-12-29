//! Static SVG for a versioned subset of lucide-react.
//! All text is borrowed for the duration of render. The caller owns the output.
const std = @import("std");
const catalog = @import("catalog.zig");
const Writer = std.Io.Writer;
const Text = []const u8;

pub const Icon = catalog.Icon;
pub const Version = enum {
    v0_574_0,
    v1_28_0,
    v1_94_0,

    pub fn parse(text: Text) ?Version {
        if (std.mem.eql(u8, text, "0.574.0")) return .v0_574_0;
        if (std.mem.eql(u8, text, "1.28.0")) return .v1_28_0;
        if (std.mem.eql(u8, text, "1.94.0")) return .v1_94_0;
        return null;
    }
};

/// A name is resolved strictly within the supplied version.
pub fn lookup(version: Version, name: Text) ?Icon {
    if (name.len > 64) return null;
    return switch (version) {
        inline else => |v| blk: {
            const Names = @FieldType(Icon, @tagName(v));
            const key = std.meta.stringToEnum(Names, name) orelse return null;
            break :blk @unionInit(Icon, @tagName(v), key);
        },
    };
}

pub const Props = struct {
    size: u16 = 24,
    stroke_width: u16 = 2,
    absolute_stroke_width: bool = false,
    color: Text = "currentColor",
    fill: Text = "none",
    class_name: Text = "",
    role: ?Text = null,
    aria_label: ?Text = null,
    aria_hidden: ?bool = null,
    title: ?Text = null,
    title_child: ?Text = null,
};

pub const max_svg_bytes = 16384;
pub const max_text_bytes = 2048;
pub const RenderError = error{ InvalidSize, InvalidStrokeWidth, InvalidText, TextTooLong, NoSpaceLeft };

fn validate(p: Props) RenderError!void {
    if (p.size == 0 or p.size > 4096) return error.InvalidSize;
    if (p.stroke_width > 256) return error.InvalidStrokeWidth;
    var left: usize = max_text_bytes;
    for ([_]?Text{ p.color, p.fill, p.class_name, p.role, p.aria_label, p.title, p.title_child }) |maybe| {
        const value = maybe orelse continue;
        if (value.len > left) return error.TextTooLong;
        left -= value.len;
        if (!std.unicode.utf8ValidateSlice(value)) return error.InvalidText;
        for (value) |c| if (c < 32 and c != '\t' and c != '\n' and c != '\r') return error.InvalidText;
    }
}

/// Render one SVG into caller storage. Props must not overlap dest.
/// On error discard any bytes written to dest.
pub fn render(dest: []u8, icon: Icon, p: Props) RenderError!Text {
    try validate(p);
    var w = Writer.fixed(dest);
    write(&w, icon, p) catch return error.NoSpaceLeft;
    return w.buffered();
}

fn escaped(w: *Writer, value: Text) Writer.Error!void {
    var start: usize = 0;
    for (value, 0..) |byte, i| {
        const entity: Text = switch (byte) {
            '&' => "&amp;",
            '<' => "&lt;",
            '>' => "&gt;",
            '"' => "&quot;",
            39 => "&#x27;",
            else => continue,
        };
        try w.writeAll(value[start..i]);
        try w.writeAll(entity);
        start = i + 1;
    }
    try w.writeAll(value[start..]);
}

fn attribute(w: *Writer, comptime name: Text, value: Text) Writer.Error!void {
    try w.writeAll(" " ++ name ++ "=\"");
    try escaped(w, value);
    try w.writeByte('"');
}

fn write(w: *Writer, icon: Icon, p: Props) Writer.Error!void {
    const data = icon.data();
    const modern = icon == .v1_94_0;
    try w.print("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"{d}\" height=\"{d}\" viewBox=\"0 0 24 24\"", .{ p.size, p.size });
    try attribute(w, "fill", p.fill);
    try attribute(w, "stroke", p.color);
    const width: f64 = @floatFromInt(p.stroke_width);
    const size: f64 = @floatFromInt(p.size);
    const weight = if (p.absolute_stroke_width) width * 24 / size else width;
    try w.print(" stroke-width=\"{d}\" stroke-linecap=\"round\" stroke-linejoin=\"round\" class=\"lucide ", .{weight});
    try w.writeAll(data.classes);
    try classNames(w, modern, data.classes, p.class_name);
    try w.writeByte('"');

    if (p.role) |v| try attribute(w, "role", v);
    if (p.aria_label) |v| try attribute(w, "aria-label", v);
    if (p.aria_hidden) |v| {
        try attribute(w, "aria-hidden", if (v) "true" else "false");
    } else if (p.role == null and p.aria_label == null and p.title == null and (p.title_child == null or modern)) {
        try attribute(w, "aria-hidden", "true");
    }
    if (p.title) |v| try attribute(w, "title", v);
    try w.writeByte('>');
    try w.writeAll(data.body);
    if (p.title_child) |v| {
        try w.writeAll("<title>");
        try escaped(w, v);
        try w.writeAll("</title>");
    }
    try w.writeAll("</svg>");
}

test {
    _ = @import("tests.zig");
}

fn containsClass(list: Text, token: Text) bool {
    var it = std.mem.tokenizeScalar(u8, list, ' ');
    while (it.next()) |name| if (std.mem.eql(u8, name, token)) return true;
    return false;
}

fn classNames(w: *Writer, modern: bool, classes: Text, extra: Text) Writer.Error!void {
    if (extra.len == 0) return;
    // Keep byte offsets intact while recognizing ECMAScript whitespace.
    var scratch: [max_text_bytes]u8 = undefined;
    const normalized = scratch[0..extra.len];
    @memcpy(normalized, extra);
    var it = std.unicode.Utf8View.initUnchecked(extra).iterator();
    var start: usize = 0;
    while (it.nextCodepoint()) |cp| {
        switch (cp) {
            9...13, 32, 0xa0, 0x1680, 0x2000...0x200a, 0x2028, 0x2029, 0x202f, 0x205f, 0x3000, 0xfeff => @memset(normalized[start..it.i], ' '),
            else => {},
        }
        start = it.i;
    }
    if (!modern) {
        // Older versions merge whole class arguments and trim the result.
        const end = std.mem.trimEnd(u8, normalized, " ").len;
        if (end != 0 and !containsClass(classes, extra)) {
            try w.writeByte(' ');
            try escaped(w, extra[0..end]);
        }
        return;
    }
    var tokens = std.mem.tokenizeScalar(u8, normalized, ' ');
    while (tokens.next()) |token| {
        const offset = @intFromPtr(token.ptr) - @intFromPtr(normalized.ptr);
        if (std.mem.eql(u8, token, "lucide") or containsClass(classes, token) or containsClass(normalized[0..offset], token)) continue;
        try w.writeByte(' ');
        try escaped(w, token);
    }
}
