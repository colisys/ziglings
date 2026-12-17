//! 练习 03：const 常量（run 模式）
//!
//! 目标：掌握 const 常量声明与类型标注，理解常量的值初始化后不可再赋值。
//!
//! 运行方式（在项目根目录执行）：
//!   zig 0.17.1 run exercises/02_variables/const.zig
//!
//! 验收标准：stdout（trim 后）必须精确等于
//!   x = 666
//!
//! 任务：
//!   程序先声明了 `const x: u16 = 666;`，随后又对 x 重新赋值，
//!   编译会失败。请让程序只保留 666 这个值并正常输出。
//
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 程序里大多数名字一旦赋了值就不该再变，把“不可改”做成默认能帮编译器提前拦住手滑。Zig 因此把 `const` 和 `var` 分开：`const` 的值在初始化后固定，只有 `var` 才能重新赋值。模板先声明了 `const x: u16 = 666;`，后面又写了一次赋值语句，编译器必然拒绝；理解这一点后，这个练习就是决定保留哪个值。
//
// 基本示例：
//   const answer: u16 = 42;
//   // answer = 43;  // 编译错误：const 不能再次赋值
//   var n: u16 = 0;
//   n = 43;          // var 可以重新赋值
//
// 要点：
//  - 声明语法是 `名字: 类型 = 初值`，类型标注写在冒号后面。
//  - `const` 一旦初始化就不能再赋值；需要反复修改才用 `var`。
//  - 把 `const` 声明的名字放在赋值号左边，编译器就会报 `cannot assign to constant`。
//  - 输出里的 `{d}` 是按十进制打印整数的占位符；缓冲 writer 要 `flush` 才会真正写出。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

pub fn main(init: std.process.Init) !void {
    // 常量：一旦初始化就不能再改。
    const x: u16 = 666;

    // TODO: 下面这行对 const 重新赋值，会导致编译错误（cannot assign to constant），
    //       请把它删掉。
    x = 42;

    var buf: [64]u8 = undefined;
    var w = std.Io.File.stdout().writer(init.io, &buf);
    const out = &w.interface;
    try out.print("x = {d}\n", .{x});
    try out.flush();
}
