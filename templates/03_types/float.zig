//! 练习 09：浮点数及其转换（test 模式）
//!
//! 目标：掌握浮点类型（f16/f32/f64/f128）、浮点运算，
//!       以及整数与浮点之间必须显式转换的规则。
//!
//! 测试方式（在项目根目录执行）：
//!   zig 0.17.1 test exercises/03_types/float.zig
//!
//! 任务：
//!   下面把一个运行时整数 n 直接赋给了 f32 变量，编译报
//!   `expected type 'f32', found 'i32'`。Zig 不做隐式数值转换，
//!   请用内置转换内建函数让两个方向都能通过。
//
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 浮点数是带小数的数字，计算机用有限位近似表示它们，Zig 提供 `f16/f32/f64/f128`，宽度决定精度。关键规则是 Zig 不做隐式的整数与浮点互转：整数转浮点可能丢精度，浮点转整数会截掉小数，这种损失必须由你显式承担。所以两个方向都要调用内建函数，而且结果类型靠上下文决定。
//
// 基本示例：
//   var n: i32 = 7;
//   const f: f32 = @floatFromInt(n);      // 7.0
//   const back: i32 = @intFromFloat(3.9); // 3，向零截断
//   // 结果类型由左侧标注决定。
//
// 要点：
//  - 整数→浮点用 `@floatFromInt`，浮点→整数用 `@intFromFloat`（向零截断，不会四舍五入）。
//  - `@floatFromInt` / `@intFromFloat` 的**结果类型由上下文决定**（左边的类型标注、函数返回类型或显式 `@as`），不是由参数自动决定的，所以要给足类型线索。
//  - 浮点字面量（如 `1.5`）是编译期已知的，可以直接赋给 `f32`/`f64`，不需要额外的转换。
//  - `_ = &n;` 把 `n` 变成运行期值，避免编译器把运算折叠成常量、把问题藏起来；不要把它当无用代码删掉。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

test "浮点类型与转换" {
    // 浮点字面量默认是 comptime_float，能直接放进具体浮点类型。
    const a: f32 = 1.5;
    const b: f32 = 2.25;
    try std.testing.expectEqual(@as(f32, 3.75), a + b);

    // 类型的宽度
    try std.testing.expectEqual(@as(usize, 4), @sizeOf(f32));
    try std.testing.expectEqual(@as(usize, 8), @sizeOf(f64));
    try std.testing.expectEqual(@as(u16, 32), @typeInfo(f32).float.bits);

    var n: i32 = 7;
    _ = &n; // 让它成为运行时的值，避免被 comptime 折叠

    // TODO: 整数不能隐式变成浮点，请改成显式转换（@floatFromInt）。
    const f: f32 = n;
    try std.testing.expectEqual(@as(f32, 7.0), f);

    // TODO: 浮点也不能隐式变回整数，请改成显式转换（@intFromFloat）。
    const back: i32 = f;
    try std.testing.expectEqual(@as(i32, 7), back);

    // 浮点除法不会像整数除法那样截断
    try std.testing.expectEqual(@as(f64, 2.5), 5.0 / 2.0);
}
