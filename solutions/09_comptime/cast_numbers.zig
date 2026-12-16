//! 09_comptime/cast_numbers.zig — 数值转换与移位式取整
//
// 学习目标：
// 1. Zig 不做隐式窄化：运行时 `u32` 不能直接赋给 `u8`，必须 `@intCast(value)`
//    （结果类型由上下文决定；运行时越界会触发安全检查 panic）。
// 2. `@truncate(x)` 丢弃高位、保留低位；`@as(T, x)` 只用于已知安全的拓宽。
// 3. 整数与浮点之间必须用 `@floatFromInt` / `@intFromFloat`。
// 4. 0.17 新增 `@divCeil(a, b)`：向上取整的整数除法（`@divCeil(5, 3) == 2`、
//    `@divCeil(-5, 3) == -1`）。

const std = @import("std");

test "narrowing with @intCast" {
    // `_ = &wide;` 让 wide 成为运行时值（而不是被 comptime 折叠掉）。
    var wide: u32 = 200;
    _ = &wide;

    // 结果类型由 `const narrow: u8` 提供，越界会被安全检查抓住。
    const narrow: u8 = @intCast(wide);

    try std.testing.expectEqual(@as(u8, 200), narrow);
}

test "@truncate drops high bits" {
    var big: u16 = 0x1234;
    _ = &big;

    // 丢弃高位，只留低 8 位 -> 0x34
    const low: u8 = @truncate(big);
    try std.testing.expectEqual(@as(u8, 0x34), low);

    // 已知安全的拓宽可以直接 @as
    const small: u8 = 7;
    const wider: u32 = @as(u32, small);
    try std.testing.expectEqual(@as(u32, 7), wider);
}

test "int and float conversions" {
    var n: i32 = -3;
    _ = &n;

    const f: f32 = @floatFromInt(n);
    try std.testing.expectEqual(@as(f32, -3.0), f);

    const back: i32 = @intFromFloat(f);
    try std.testing.expectEqual(@as(i32, -3), back);

    // 浮点字面量可以直接初始化浮点类型（comptime_float）
    const half: f64 = 0.5;
    try std.testing.expectEqual(@as(f64, 0.5), half);
}

test "@divCeil rounds toward positive infinity" {
    var a: u32 = 5;
    var b: i32 = -5;
    _ = &a;
    _ = &b;

    const pages: u32 = @divCeil(a, 3);
    try std.testing.expectEqual(@as(u32, 2), pages);

    const negative: i32 = @divCeil(b, 3);
    try std.testing.expectEqual(@as(i32, -1), negative);
}
