//! 练习 control_defer：defer 的执行时机与 LIFO 顺序（参考答案 · run 模式）
const std = @import("std");

/// 把一段文本写到 stdout（在 defer 中使用，因此吞掉错误）。
fn say(io: std.Io, msg: []const u8) void {
    std.Io.File.stdout().writeStreamingAll(io, msg) catch {};
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;

    // 先声明后执行：three → two → one
    defer say(io, "first\n");
    defer say(io, "second\n");
    defer say(io, "third\n");

    try std.Io.File.stdout().writeStreamingAll(io, "body\n");
}
