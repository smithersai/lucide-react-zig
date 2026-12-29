//! Render a single SVG, writing only complete results to stdout.
const std = @import("std");
const lucide = @import("lucide_react");

fn number(value: []const u8) !u16 {
    if (value.len == 0) return error.InvalidNumber;
    for (value) |byte| if (!std.ascii.isDigit(byte)) return error.InvalidNumber;
    return std.fmt.parseInt(u16, value, 10) catch error.InvalidNumber;
}

fn boolean(value: []const u8) !bool {
    if (std.mem.eql(u8, value, "true")) return true;
    if (std.mem.eql(u8, value, "false")) return false;
    return error.InvalidBoolean;
}

const Option = enum {
    size,
    color,
    fill,
    @"stroke-width",
    @"absolute-stroke-width",
    class,
    role,
    @"aria-label",
    @"aria-hidden",
    title,
    @"title-child",
};

fn run(args: []const [:0]const u8, buf: []u8) ![]const u8 {
    if (args.len < 2 or args.len % 2 != 0) return error.ExpectedArguments;
    const version = lucide.Version.parse(args[0]) orelse return error.UnknownVersion;
    const icon = lucide.lookup(version, args[1]) orelse return error.UnknownIcon;
    var props: lucide.Props = .{};
    var seen: std.EnumSet(Option) = .empty;
    var i: usize = 2;
    while (i < args.len) : (i += 2) {
        const flag = args[i];
        if (!std.mem.startsWith(u8, flag, "--")) return error.UnknownOption;
        const option = std.meta.stringToEnum(Option, flag[2..]) orelse return error.UnknownOption;
        if (seen.contains(option)) return error.DuplicateOption;
        seen.insert(option);
        const value = args[i + 1];
        switch (option) {
            .size => props.size = try number(value),
            .color => props.color = value,
            .fill => props.fill = value,
            .@"stroke-width" => props.stroke_width = try number(value),
            .@"absolute-stroke-width" => props.absolute_stroke_width = try boolean(value),
            .class => props.class_name = value,
            .role => props.role = value,
            .@"aria-label" => props.aria_label = value,
            .@"aria-hidden" => props.aria_hidden = try boolean(value),
            .title => props.title = value,
            .@"title-child" => props.title_child = value,
        }
    }
    return lucide.render(buf, icon, props);
}

pub fn main(init: std.process.Init) !u8 {
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    var buffer: [lucide.max_svg_bytes]u8 = undefined;
    const svg = run(args[1..], &buffer) catch |err| {
        std.debug.print("lucide-svg: {s}\n", .{@errorName(err)});
        if (err == error.ExpectedArguments) std.debug.print("Usage: lucide-svg VERSION NAME [--option value]...\n", .{});
        return 2;
    };
    var outbuf: [4096]u8 = undefined;
    var out = std.Io.File.stdout().writerStreaming(init.io, &outbuf);
    try out.interface.writeAll(svg);
    try out.interface.writeByte('\n');
    try out.interface.flush();
    return 0;
}
