//! 练习 09 参考答案：浮点数及其转换（test 模式）
//!
//! 整数 <-> 浮点必须显式转换：@floatFromInt / @intFromFloat。

const std = @import("std");

test "浮点类型与转换" {
    const a: f32 = 1.5;
    const b: f32 = 2.25;
    try std.testing.expectEqual(@as(f32, 3.75), a + b);

    try std.testing.expectEqual(@as(usize, 4), @sizeOf(f32));
    try std.testing.expectEqual(@as(usize, 8), @sizeOf(f64));
    try std.testing.expectEqual(@as(u16, 32), @typeInfo(f32).float.bits);

    var n: i32 = 7;
    _ = &n;

    // 整数 -> 浮点
    const f: f32 = @floatFromInt(n);
    try std.testing.expectEqual(@as(f32, 7.0), f);

    // 浮点 -> 整数
    const back: i32 = @intFromFloat(f);
    try std.testing.expectEqual(@as(i32, 7), back);

    try std.testing.expectEqual(@as(f64, 2.5), 5.0 / 2.0);
}
