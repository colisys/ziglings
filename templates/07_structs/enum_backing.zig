//! 07_structs / enum_backing：0.17 的 `@backingInt` / `@fromBackingInt`。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - 0.17 用 `@backingInt(枚举值)` 取底层整数（替代旧的 `@intFromEnum`），
//!     用 `@fromBackingInt(整数值)` 构造枚举值（替代 `@enumFromInt`）。
//!   - `@fromBackingInt` 的运行时参数类型必须**恰好**是枚举的底层整数类型：
//!     `enum(u4)` 要 `u4`，传 `usize` 会报 `expected type 'u4', found 'usize'`；
//!     从 `usize` 转换需要先 `@intCast`。
//!   - 编译期字面量 `@fromBackingInt(2)` 由上下文决定类型，可以直接用。
//!   - 非穷尽枚举（带 `_`）允许构造未列出的值，只是不能用 `@tagName`。
//!
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 只要枚举要和外部世界对话——协议字节、文件里的整数、用户传来的数字——就必须能取出它的底层整数，也能从整数还原成枚举。Zig 0.17 用 `@backingInt` / `@fromBackingInt` 分别做这两件事。从整数造枚举是一条「绕过标签清单」的入口，所以它挑剔参数类型：你必须给恰好是底层整数类型的值，说清楚自己知道宽度够。
//
// 基本示例：
//   const Color = enum(u4) { red = 0, green = 1, blue = 2, _ };
//   const raw: u4 = @backingInt(Color.blue);        // 2
//   const c: Color = @fromBackingInt(@as(u4, 1));   // .green
//   fn toColor(n: usize) Color {
//       return @fromBackingInt(@intCast(n)); // 运行时先收窄到 u4
//   }
//
// 要点：
//  - 枚举的底层整数类型由声明决定（`enum(u8)` 的底层就是 `u8`）；穷尽枚举不写时，编译器挑一个刚好够用的最小宽度。
//  - `@backingInt(枚举值)` 取底层整数，`@fromBackingInt(整数)` 反过来构造枚举值；0.17 用它们替代了旧教程里的同名旧内建函数。
//  - 运行时值必须**恰好**是对应的整数类型：从更宽的类型（如 `usize`）传过去会报类型不匹配，需要先收窄，收窄放不下时安全检查会 panic。
//  - 编译期字面量由上下文补齐类型所以可以直接写；非穷尽枚举上 `@fromBackingInt` 允许造出未列出的值（接收外部输入的正常手段），但这类值不能拿去 `@tagName`。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

const Color = enum(u4) {
    red = 0,
    green = 1,
    blue = 2,
    _,
};

// TODO: 运行时参数 n 是 usize，而 Color 的底层整数是 u4。
// 请把 n 转成 u4 之后再交给 @fromBackingInt。
fn colorFromInt(n: usize) Color {
    return @fromBackingInt(n);
}

test "@backingInt 返回底层整数" {
    const c: Color = .blue;
    try std.testing.expectEqual(@as(u4, 2), @backingInt(c));
    try std.testing.expectEqual(@as(u4, 0), @backingInt(Color.red));
    try std.testing.expectEqual(@as(u4, 1), @backingInt(Color.green));
}

test "@fromBackingInt 构造枚举" {
    // 编译期字面量：由上下文（这里的 Color 比较）决定类型
    const from_lit: Color = @fromBackingInt(1);
    try std.testing.expectEqual(Color.green, from_lit);

    // 运行时值：必须先转成底层类型 u4
    try std.testing.expectEqual(Color.blue, colorFromInt(2));

    // 非穷尽枚举允许构造未列出的值
    const weird = colorFromInt(9);
    try std.testing.expectEqual(@as(u4, 9), @backingInt(weird));
    try std.testing.expect(weird != Color.blue);
}
