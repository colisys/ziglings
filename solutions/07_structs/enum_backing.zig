//! 07_structs / enum_backing：0.17 的 `@backingInt` / `@fromBackingInt`。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - 0.17 用 `@backingInt(枚举值)` 取底层整数（替代旧的 `@intFromEnum`），
//!     用 `@fromBackingInt(整数值)` 构造枚举值（替代 `@enumFromInt`）。
//!   - `@fromBackingInt` 的运行时参数类型必须恰好是枚举的底层整数类型：
//!     `enum(u4)` 要 `u4`，传 `usize` 会报 `expected type 'u4', found 'usize'`；
//!     从 `usize` 转换需要先 `@intCast`。
//!   - 编译期字面量 `@fromBackingInt(2)` 由上下文决定类型，可以直接用。
//!   - 非穷尽枚举（带 `_`）允许构造未列出的值，只是不能用 `@tagName`。
//!
//! 修复要点：`return @fromBackingInt(@intCast(n));`

const std = @import("std");

const Color = enum(u4) {
    red = 0,
    green = 1,
    blue = 2,
    _,
};

fn colorFromInt(n: usize) Color {
    return @fromBackingInt(@intCast(n));
}

test "@backingInt 返回底层整数" {
    const c: Color = .blue;
    try std.testing.expectEqual(@as(u4, 2), @backingInt(c));
    try std.testing.expectEqual(@as(u4, 0), @backingInt(Color.red));
    try std.testing.expectEqual(@as(u4, 1), @backingInt(Color.green));
}

test "@fromBackingInt 构造枚举" {
    // 编译期字面量：由上下文（这里的 Color 别名）决定类型
    const from_lit: Color = @fromBackingInt(1);
    try std.testing.expectEqual(Color.green, from_lit);

    // 运行时值：必须先转成底层类型 u4
    try std.testing.expectEqual(Color.blue, colorFromInt(2));

    // 非穷尽枚举允许构造未列出的值
    const weird = colorFromInt(9);
    try std.testing.expectEqual(@as(u4, 9), @backingInt(weird));
    try std.testing.expect(weird != Color.blue);
}
