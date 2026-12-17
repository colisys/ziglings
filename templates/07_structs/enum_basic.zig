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
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 很多状态只有少数几个合法取值：颜色是红绿蓝，结果是对或错。直接用整数表示时，代码里看不出含义，也拦不住别人传进一个莫名其妙的值。枚举把「有限的几个名字」做成一个独立类型，还能在 switch 时让编译器检查你有没有漏掉情况。有些协议将来还会追加标签，所以 Zig 允许写 `_` 表示「还有未列出的值」，这时它就必须知道你打算用多宽的整数来存标签。
//
// 基本示例：
//   const Color = enum(u4) { red, green, blue = 8, _ };
//   const name = @tagName(Color.red);       // "red"
//   const n: u4 = @backingInt(Color.blue);  // 8
//   const c: Color = @fromBackingInt(@as(u4, 3)); // 非穷尽枚举可装未列出的 3
//
// 要点：
//  - `enum { red, green, blue }` 是穷尽枚举，标签默认从 0 依次编号；写 `blue = 8` 可以显式指定整数值，后面的标签从它继续递增。
//  - 带 `_` 的是非穷尽枚举，可承载未列出的整数值；这时编译器必须知道用几位整数存标签，所以要求显式写底层整数类型，否则报 `missing integer tag type`。
//  - 对非穷尽枚举做 switch 必须覆盖具名标签并留一条 `_`（或 `else`）兜底；穷尽枚举的 switch 则必须一个不漏。
//  - `@tagName(x)` 取标签名字（只对确实存在的标签有意义），`@backingInt(x)` 取底层整数（0.17 替代了旧名字）；遇到「未列出的值」时读整数或做比较是安全的，取标签名就不安全了。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

// TODO(1): 带 `_` 的非穷尽枚举必须写底层整数类型，请补上 `(u4)`
const Color = enum {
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
        // TODO(2): 非穷尽枚举还可能有未列出的值，请补一条兜底分支 `_ => 0`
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
