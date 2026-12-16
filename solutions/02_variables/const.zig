//! 练习 03 参考答案：const 常量（run 模式）
//!
//! const 初始化后不可再赋值，删掉多余的赋值语句即可。
//! 输出用带缓冲的 writer：interface.print + flush。

const std = @import("std");

pub fn main(init: std.process.Init) !void {
    // 常量：一旦初始化就不能再改。
    const x: u16 = 666;

    var buf: [64]u8 = undefined;
    var w = std.Io.File.stdout().writer(init.io, &buf);
    const out = &w.interface;
    try out.print("x = {d}\n", .{x});
    try out.flush();
}
