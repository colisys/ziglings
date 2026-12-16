//! 练习 01 参考答案：Hello, world!（run 模式）
//!
//! 0.17 中 std.debug.print 写的是 stderr；写 stdout 要从 main 的
//! std.process.Init 参数里取 io，再用 std.Io.File.stdout()。

const std = @import("std");

pub fn main(init: std.process.Init) !void {
    // 直接写 stdout，不经过缓冲。
    try std.Io.File.stdout().writeStreamingAll(init.io, "Hello, world!\n");
}
