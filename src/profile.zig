const std = @import("std");
const Io = std.Io;

pub const Background = enum {
    c_cpp,
    rust,
    beginner,
    other,
};

pub fn parse(value: []const u8) ?Background {
    const trimmed = std.mem.trim(u8, value, " \t\r\n");
    if (std.ascii.eqlIgnoreCase(trimmed, "c_cpp") or
        std.ascii.eqlIgnoreCase(trimmed, "cpp") or
        std.ascii.eqlIgnoreCase(trimmed, "c++") or
        std.ascii.eqlIgnoreCase(trimmed, "c"))
    {
        return .c_cpp;
    }
    if (std.ascii.eqlIgnoreCase(trimmed, "rust")) return .rust;
    if (std.ascii.eqlIgnoreCase(trimmed, "beginner") or
        std.ascii.eqlIgnoreCase(trimmed, "novice") or
        std.ascii.eqlIgnoreCase(trimmed, "newbie") or
        std.ascii.eqlIgnoreCase(trimmed, "none"))
    {
        return .beginner;
    }
    if (std.ascii.eqlIgnoreCase(trimmed, "other")) return .other;
    return null;
}

pub fn fromChoice(value: []const u8) ?Background {
    const trimmed = std.mem.trim(u8, value, " \t\r\n");
    if (std.mem.eql(u8, trimmed, "1")) return .c_cpp;
    if (std.mem.eql(u8, trimmed, "2")) return .rust;
    if (std.mem.eql(u8, trimmed, "3")) return .beginner;
    if (std.mem.eql(u8, trimmed, "4")) return .other;
    return parse(trimmed);
}

pub fn wireName(bg: Background) []const u8 {
    return switch (bg) {
        .c_cpp => "c_cpp",
        .rust => "rust",
        .beginner => "beginner",
        .other => "other",
    };
}

pub fn displayName(bg: Background) []const u8 {
    return switch (bg) {
        .c_cpp => "C / C++",
        .rust => "Rust",
        .beginner => "完全新手",
        .other => "其他语言",
    };
}

pub fn analogyLabel(bg: Background) []const u8 {
    return switch (bg) {
        .c_cpp => "给 C / C++ 背景的你",
        .rust => "给 Rust 背景的你",
        .beginner => "给零基础新手的直观类比",
        .other => "给其他语言背景的你",
    };
}

/// Ask for the learner's language background on an interactive terminal.
/// Returns null when not attached to a TTY or input reaches EOF.
pub fn ask(io: Io, out: anytype) !?Background {
    if (!out.tty) return null;
    const stdin = Io.File.stdin();
    const stdin_is_tty = stdin.isTty(io) catch false;
    if (!stdin_is_tty) return null;

    try out.setColor(.bold);
    try out.write("Ziglings 入门问卷 · 你的编程基础是什么？\n");
    try out.setColor(.reset);
    try out.write("  1) C / C++\n");
    try out.write("  2) Rust\n");
    try out.write("  3) 完全新手（还没学过编程）\n");
    try out.write("  4) 其他语言（Python / JS / Java / Go 等）\n");
    try out.write("我会按你的背景调整练习前的知识铺垫和类比，让新概念接在你已有的认知上。\n");
    try out.write("（以后可用 --background <c_cpp|rust|beginner|other> 指定或重新运行 init --force 更改。）\n\n");

    var input_buf: [256]u8 = undefined;
    var reader = stdin.readerStreaming(io, &input_buf);
    while (true) {
        try out.write("请选择 [1-4] 或直接输入背景名称: ");
        try out.flush();
        const raw = reader.interface.takeDelimiterExclusive('\n') catch |err| switch (err) {
            error.EndOfStream => return null,
            else => {
                try out.write("\nerror: 无法读取输入，跳过背景选择。\n");
                return null;
            },
        };
        const text = std.mem.trim(u8, raw, " \t\r");
        if (fromChoice(text)) |bg| {
            try out.setColor(.green);
            try out.print("已记录：{s}\n\n", .{displayName(bg)});
            try out.setColor(.reset);
            return bg;
        }
        try out.setColor(.yellow);
        try out.write("无效选择，请输入 1-4 或 c_cpp / rust / beginner / other。\n");
        try out.setColor(.reset);
    }
}

const testing = std.testing;

test "profile: parse aliases and labels" {
    try testing.expectEqual(Background.c_cpp, parse("C++").?);
    try testing.expectEqual(Background.c_cpp, parse("cpp").?);
    try testing.expectEqual(Background.rust, parse("Rust").?);
    try testing.expectEqual(Background.beginner, parse("novice").?);
    try testing.expectEqual(@as(?Background, null), parse("python"));
    try testing.expectEqual(Background.other, parse("other").?);
    try testing.expectEqual(Background.c_cpp, fromChoice("1").?);
    try testing.expectEqual(Background.rust, fromChoice("2").?);
    try testing.expectEqual(Background.beginner, fromChoice("3").?);
    try testing.expectEqual(Background.other, fromChoice("4").?);
    try testing.expectEqualStrings("c_cpp", wireName(.c_cpp));
    try testing.expectEqualStrings("Rust", displayName(.rust));
}
