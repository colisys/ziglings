//! 练习 14：泛型函数（test 模式）
//!
//! 目标：掌握 `anytype` 泛型参数与 `@TypeOf` 推导返回类型，
//!       以及用 `comptime T: type` 声明类型参数的泛型函数。
//!
//! 测试方式（在项目根目录执行）：
//!   zig 0.17.1 test exercises/04_functions/generic.zig
//!
//! 任务：
//!   1) identity 的返回类型被硬编码成 i32，用 f32 或字符串调用时会编译失败；
//!      请让返回类型自动跟随参数类型。
//!   2) max 的比较写反了，返回的是较小值，断言会失败；请让它返回较大值。
//
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 同一个操作常常要对不同类型都生效（比如“原样返回”和“取较大值”）。Zig 用编译期参数实现泛型：`anytype` 表示“这个参数类型不确定”，`@TypeOf` 能取出实参的实际类型，`comptime T: type` 则把类型本身当参数传进来。每次不同类型都会生成一份专用版本。编写这类函数时要留意返回类型必须跟得上实参，否则换其他类型调用就会失败。
//
// 基本示例：
//   fn identity(value: anytype) @TypeOf(value) {
//       return value;
//   }
//   fn max(comptime T: type, a: T, b: T) T {
//       return if (a > b) a else b;
//   }
//   // identity("hi") 返回 "hi"；max(u8, 1, 9) 返回 9。
//
// 要点：
//  - `anytype` 参数接收任意类型，但返回类型不会自动跟变；需要用 `@TypeOf(参数)` 把实参类型写进返回类型。
//  - `comptime T: type` 是显式类型参数，调用时把类型实参放在参数表前面（例如 `f(u8, ...)`）。
//  - 泛型是编译期展开：不同的 `T` 会生成各自独立的一份代码，不是运行时多态。
//  - 字符串比较用 `expectEqualStrings`、数值比较用 `expectEqual`（往往要 `@as` 标类型）；写反会比较方向会让断言抓到逻辑错误。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

// TODO: 返回类型硬编码成 i32，请改成能跟随参数类型的写法。
fn identity(value: anytype) i32 {
    return value;
}

// TODO: 比较写反了，现在返回较小值，请改成返回较大值。
fn max(comptime T: type, a: T, b: T) T {
    return if (a < b) a else b;
}

test "anytype 泛型" {
    try std.testing.expectEqual(@as(i32, 42), identity(42));
    const f: f32 = 1.5;
    try std.testing.expectEqual(f, identity(f));
    try std.testing.expectEqualStrings("hi", identity("hi"));
    try std.testing.expectEqual(true, identity(true));
}

test "comptime T: type 泛型" {
    try std.testing.expectEqual(@as(u8, 9), max(u8, 1, 9));
    try std.testing.expectEqual(@as(f32, 2.5), max(f32, 2.5, -1.0));
    try std.testing.expectEqual(@as(i32, 7), max(i32, 7, 7));
}
