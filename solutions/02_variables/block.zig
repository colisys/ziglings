//! 练习 07 参考答案：块作用域与带标签的 break（run 模式）
//!
//! 块作为表达式时用 `label: { ... break :label value; }`；标签必须与块一致。

const std = @import("std");

pub fn main(init: std.process.Init) !void {
    var y: i32 = 123;

    // 给块加上标签 blk:，break :blk 才有目标。
    const x = blk: {
        y += 1;
        break :blk y;
    };

    var buf: [64]u8 = undefined;
    var w = std.Io.File.stdout().writer(init.io, &buf);
    const out = &w.interface;
    try out.print("x = {d}\n", .{x});
    try out.flush();
}
