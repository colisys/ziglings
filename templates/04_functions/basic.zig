//! 练习 13：函数基础（test 模式）
//!
//! 目标：掌握函数参数、返回类型、return 语句、递归调用，
//!       以及返回错误联合 `!T` 的函数如何被调用。
//!
//! 测试方式（在项目根目录执行）：
//!   zig 0.17.1 test exercises/04_functions/basic.zig
//!
//! 任务：
//!   add 函数只把结果算出来存在局部常量里，却没有返回它，
//!   编译报 `unused local constant` 与
//!   `function with non-void return type 'u8' implicitly returns`。
//!   请让它真正返回结果。
//
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 函数把一段计算打包起来复用、与其他代码隔离：入口有参数，出口有返回类型。Zig 规定返回类型不是 `void` 的函数，每一条执行路径都必须真的交出一个值 —— 只算出局部变量却没 `return`，编译器会报“隐式返回”与“局部常量未使用”。函数也能通过返回 `!T` 表达“可能出错”，让调用方用 `try` 或 `catch` 处理。
//
// 基本示例：
//   fn add(a: u8, b: u8) u8 {
//       return a + b; // 返回类型不是 void，每条路径都要交出值
//   }
//
// 要点：
//  - 函数定义写成 `fn 名(参数: 类型) 返回类型 { ... }`；返回类型不是 `void` 时，每条路径都要 `return` 一个值。
//  - 算出来却只存在局部变量里、没有交出去，编译器会把“未使用常量”和“隐式返回”两条错误一起报给你。
//  - 递归函数要有终止条件与递推式；每次递归都要朝终止条件靠近，否则停不下来。
//  - 返回 `!T` 的函数调用后得到的是错误联合：`try` 成功取值、出错向上传播；`expectError(error.X, 调用)` 则断言它确实返回那个错误。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

// TODO: 算出了 r 却没有返回，请补上 return。
fn add(a: u8, b: u8) u8 {
    const r = a + b;
}

// 递归：n < 2 时返回 n，否则返回前两项之和。
fn fib(n: u32) u32 {
    if (n < 2) return n;
    return fib(n - 1) + fib(n - 2);
}

// 返回错误联合：奇数时返回 error.Odd。
fn half(n: u32) !u32 {
    if (n % 2 != 0) return error.Odd;
    return n / 2;
}

test "函数基本用法" {
    try std.testing.expectEqual(@as(u8, 3), add(1, 2));
    try std.testing.expectEqual(@as(u32, 55), fib(10));
    try std.testing.expectEqual(@as(u32, 6), try half(12));
    try std.testing.expectError(error.Odd, half(7));
}
