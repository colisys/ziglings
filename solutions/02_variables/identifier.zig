//! 练习 06 参考答案：标识符与 @"..." 转义（run 模式）
//!
//! 含空格的特殊名字要写成 @"..."，声明处与使用处都用同一写法。

const std = @import("std");

pub fn main(init: std.process.Init) !void {
    // 用 @"..." 表示含空格的标识符。
    const @"my value": u8 = 42;

    var buf: [64]u8 = undefined;
    var w = std.Io.File.stdout().writer(init.io, &buf);
    const out = &w.interface;
    try out.print("value = {d}\n", .{@"my value"});
    try out.flush();
}
