//! 09_comptime/cast_numbers.zig — 数值转换与移位式取整
//
// 学习目标：
// 1. Zig 不做隐式窄化：运行时 `u32` 不能直接赋给 `u8`，必须 `@intCast(value)`
//    （结果类型由上下文决定；运行时越界会触发安全检查 panic）。
// 2. `@truncate(x)` 丢弃高位、保留低位；`@as(T, x)` 只用于已知安全的拓宽。
// 3. 整数与浮点之间必须用 `@floatFromInt` / `@intFromFloat`。
// 4. 0.17 新增 `@divCeil(a, b)`：向上取整的整数除法（`@divCeil(5, 3) == 2`、
//    `@divCeil(-5, 3) == -1`）。
//
// 任务：
// 下面 `const narrow: u8 = wide;` 编译报 `expected type 'u8', found 'u32'`。
// 请用 `@intCast` 完成这条窄化转换。

// 知识铺垫（开始练习前先读）
// Zig 对“不同类型的数值”格外严格：它不会悄悄替你截短、补位或换成浮点。原因很实际——数值一旦悄悄变窄还可能越界，程序就会安静地算出错误结果。所以像“`u32` 要变 `u8`”这种事，必须写代码明确表达“我知道我在做什么，以及放不下时该怎么办”。
//
// 基本示例：
//   var wide: u32 = 200;
//   const narrow: u8 = @intCast(wide); // 目标类型由左侧 u8 提供
//   var big: u16 = 0x1234;
//   const low: u8 = @truncate(big);     // 只留低 8 位：0x34
//   const f: f32 = @floatFromInt(narrow);
//   const back: i32 = @intFromFloat(f);
//
// 要点：
//  - `@intCast`、`@truncate` 这些内建函数都不带类型参数：它们的**结果类型由上下文决定**——变量声明上的类型标注、函数返回类型或显式 `@as`。
//  - `_ = &x;` 这类写法会把 `x` 变成运行时值，让编译器没法把它当常量折叠掉；练习里这么做通常是为了让“运行时检查真的会执行”，而不是语法本身的要求。
//  - 窄化与截断解决的是不同问题：一个要“保证值没变，真放不下就报错”，另一个故意“扔掉高位只留低位”。选错语义，数值会静默改变，最后只能靠断言发现。
//  - 整数和浮点之间没有任何隐式转换（要写 `@floatFromInt` / `@intFromFloat`）；而浮点字面量是编译期值，可以直接赋给 `f32`/`f64`，精度按目标类型补足。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

test "narrowing with @intCast" {
    // `_ = &wide;` 让 wide 成为运行时值（而不是被 comptime 折叠掉）。
    var wide: u32 = 200;
    _ = &wide;

    // 错误：运行时窄化必须显式转换
    const narrow: u8 = wide;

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
