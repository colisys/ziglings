//! 练习 15：函数类型与“闭包”工厂（test 模式）
//!
//! 目标：掌握函数类型 `fn (i32) i32` / 函数指针 `*const fn (i32) i32`，
//!       以及用 comptime 参数实现的“返回函数的函数”。
//!
//! 测试方式（在项目根目录执行）：
//!   zig 0.17.1 test exercises/04_functions/closure.zig
//!
//! 任务：
//!   adder 想生成一个“加上 n”的函数，但 n 是运行时参数，
//!   内部结构体的函数无法捕获运行时外层变量，编译报
//!   `unable to resolve comptime value`。
//!   请把基数改成编译期已知（comptime 参数，并传入编译期常量）。
//
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 有时想“给出一个参数，拿回一个专门做某事的函数”，像一个小工厂：`adder(5)` 应该返回一个“加 5”的函数。Zig 能在编译期按参数生成新函数，但内部结构体里的函数**不会捕获外层运行时变量**，只能引用编译期已知的值。所以 `n` 必须是 `comptime` 参数，调用处也只能传编译期常量；每个不同的 `n` 会生成一套新的结构体与函数。
//
// 基本示例：
//   fn adder(comptime n: i32) fn (i32) i32 {
//       return struct {
//           pub fn add(x: i32) i32 { return x + n; }
//       }.add;
//   }
//   const add5 = adder(5); // add5(5) == 10；n 必须是编译期值
//
// 要点：
//  - 函数类型写作 `fn (参数类型) 返回类型`；函数指针写作 `*const fn (...) ...`，两者可以互相赋值。
//  - 内部结构体里的函数只能访问编译期已知的信息；捕获运行时变量会报 `unable to resolve comptime value`。
//  - 把参数标成 `comptime` 就让它是编译期值；调用处也要传编译期常量，`var` 的运行时值不行。
//  - 每个不同的编译期参数都会生成一份新的结构体与函数，这就是 Zig 的“编译期闭包”，不是运行时闭包。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

// TODO: n 是运行时参数，内部函数捕获不到。改成 comptime 参数。
fn adder(n: i32) fn (i32) i32 {
    return struct {
        pub fn add(x: i32) i32 {
            return x + n;
        }
    }.add;
}

test "comptime 闭包工厂" {
    // TODO: base 是运行时变量，不能作为 comptime 参数传进去。
    //       请直接传编译期常量 5。
    var base: i32 = 5;
    _ = &base;
    const add5 = adder(base);
    try std.testing.expectEqual(@as(i32, 10), add5(5));

    const add100 = adder(100);
    try std.testing.expectEqual(@as(i32, 105), add100(5));

    // 函数值可以当函数指针使用
    const f: *const fn (i32) i32 = adder(3);
    try std.testing.expectEqual(@as(i32, 7), f(4));
}
