//! 练习 04：var 可变变量（run 模式）
//!
//! 目标：掌握 var 声明、类型标注与多次赋值。
//!
//! 运行方式（在项目根目录执行）：
//!   zig 0.17.1 run exercises/02_variables/var.zig
//!
//! 验收标准：stdout（trim 后）必须精确等于
//!   count = 3
//!
//! 任务：
//!   下面的代码给 count 赋了两次值，但从来没有声明过它，
//!   编译会报 use of undeclared identifier 'count'。
//!   请补上变量声明，让程序输出 count = 3。
//
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 变量要先“声明”后使用，编译器才知道这个名字存在、占多宽、初值是什么。Zig 不像有些语言那样看到第一次赋值就自动创建变量，所以使用一个没声明的 `count` 会报“未声明的标识符”。这里 `count` 会被反复赋值，所以要用可变的 `var`，而且类型宽度要装得下后面赋给它的值。
//
// 基本示例：
//   var count: u8 = 0; // 先声明名字、类型和初值
//   count += 1;        // 之后才能对它赋值或修改
//
// 要点：
//  - 先声明后使用，语法是 `var 名字: 类型 = 初值`，类型标注写在冒号后。
//  - 只赋一次值时用 `const` 更安全；要反复改才用 `var`。
//  - Zig 不会因为看到 `count = 0;` 就凭空造出变量；使用前没声明会直接报 `use of undeclared identifier`。
//  - 类型宽度要装得下赋进去的值；这里只需装下 3 这样的小整数，用 `u8` 就够。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

pub fn main(init: std.process.Init) !void {
    // TODO: 在这里声明可变变量 count（类型 u8，初值 0）。

    count = 0;
    count = 3;

    var buf: [64]u8 = undefined;
    var w = std.Io.File.stdout().writer(init.io, &buf);
    const out = &w.interface;
    try out.print("count = {d}\n", .{count});
    try out.flush();
}
