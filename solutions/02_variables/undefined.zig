//! 练习 05 参考答案：undefined（run 模式）
//!
//! undefined 只是“先不初始化”；要逐元素写入就必须声明为 var。
//! 读之前必须已经全部赋值。

const std = @import("std");

pub fn main(init: std.process.Init) !void {
    // 可变数组，先留空，再在循环里填满。
    var buf: [4]u8 = undefined;

    // 逐个元素写入 1、2、3、4。
    for (&buf, 1..) |*e, v| {
        e.* = @intCast(v);
    }

    var out_buf: [128]u8 = undefined;
    var w = std.Io.File.stdout().writer(init.io, &out_buf);
    const out = &w.interface;
    try out.print("buf = {any}\n", .{buf});
    try out.flush();
}
