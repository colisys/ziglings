//! 07_structs / enum_basic：枚举、底层整数类型、非穷尽枚举与 @tagName。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - `enum { red, green, blue }` 是穷尽枚举，标签从 0 开始编号；也可以显式指定值。
//!   - 带 `_` 的非穷尽枚举（以及带显式值的枚举）必须显式写底层整数类型：
//!     `enum(u4) { ..., _ }`，否则编译报 `missing integer tag type`。
//!   - 对非穷尽枚举做 `switch` 必须写 `_ => ...`（或 `else`），否则报
//!     `switch must handle all possibilities`。
//!   - `@tagName(color)` 返回标签名；`@backingInt(color)` 取底层整数值。
//!
//! 修复要点：给 `Color` 补底层类型 `u4`，给 `describe` 补 `_ => 0` 兜底分支。

const std = @import("std");

const Color = enum(u4) {
    red,
    green,
    blue = 8,
    _,
};

fn describe(color: Color) u8 {
    return switch (color) {
        .red => 1,
        .green => 2,
        .blue => 8,
        _ => 0,
    };
}

test "显式枚举值与 @tagName" {
    try std.testing.expectEqualStrings("red", @tagName(Color.red));
    try std.testing.expectEqualStrings("blue", @tagName(Color.blue));
    try std.testing.expectEqual(@as(u4, 8), @backingInt(Color.blue));
    try std.testing.expect(Color.green != Color.blue);
    const red_zero: Color = @fromBackingInt(0);
    try std.testing.expect(Color.red == red_zero);
}

test "穷尽与非穷尽的 switch" {
    try std.testing.expectEqual(@as(u8, 1), describe(.red));
    try std.testing.expectEqual(@as(u8, 2), describe(.green));
    try std.testing.expectEqual(@as(u8, 8), describe(.blue));

    // 非穷尽枚举可以承载未列出的值（此时不要拿它去调 @tagName）
    const unknown: Color = @fromBackingInt(@as(u4, 3));
    try std.testing.expectEqual(@as(u8, 0), describe(unknown));
}
