//! 练习 04 参考答案：var 可变变量（run 模式）
//!
//! 变量必须先声明后使用；需要修改值就要用 var。

const std = @import("std");

pub fn main(init: std.process.Init) !void {
    // 可变变量：类型 u8，初值 0。
    var count: u8 = 0;

    count = 0;
    count = 3;

    var buf: [64]u8 = undefined;
    var w = std.Io.File.stdout().writer(init.io, &buf);
    const out = &w.interface;
    try out.print("count = {d}\n", .{count});
    try out.flush();
}
