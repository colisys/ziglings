//! 练习 07：块作用域与带标签的 break（run 模式）
//!
//! 目标：理解块 `{ ... }` 也能作为表达式求值，
//!       写法是 `label: { ... break :label value; }`。
//!
//! 运行方式（在项目根目录执行）：
//!   zig 0.17.1 run exercises/02_variables/block.zig
//!
//! 验收标准：stdout（trim 后）必须精确等于
//!   x = 124
//!
//! 任务：
//!   下面的块想先把外层的 y 加 1，再把这个值作为块的结果赋给 x，
//!   但块没有写标签，`break :blk y` 找不到目标标签，编译失败。请修正它。
//
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 有时几条语句需要临时算一件事，但只想让整组代码交出一个结果给外面用。Zig 把 `{ ... }` 也可以当表达式看待：给它起个标签（比如 `blk:`），块内用 `break :blk 值;` 交出结果并结束块。如果块没有标签，`break` 就找不到目标，编译器会报未定义标签。模板里的 `break :blk y` 正是缺少那个块的标签。
//
// 基本示例：
//   const x = blk: {
//       const y = 7;
//       break :blk y * 2; // 把结果交给 blk
//   }; // x == 14
//
// 要点：
//  - 块 `{ ... }` 既划分作用域，也能作为表达式产出值；有标签时可用 `break :标签 值` 提前交值。
//  - `break` 冒号后的名字必须与块标签**完全一致**（拼写、大小写都要一样）。
//  - 块内能读写外层的 `var`（模板中的 `y += 1` 会改到外层 `y`），所以块交出的值应当是加过 1 的结果。
//  - 块也可以像普通表达式那样只写末尾的值来出值，但需要中途提前交出值时，`break :标签` 更常见。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

pub fn main(init: std.process.Init) !void {
    var y: i32 = 123;

    // TODO: 这个块缺少标签，导致 break :blk 无处可去（编译报未定义标签）。
    //       请给块加上标签 blk: （`const x = blk: { ... };`）。
    const x = {
        y += 1;
        break :blk y;
    };

    var buf: [64]u8 = undefined;
    var w = std.Io.File.stdout().writer(init.io, &buf);
    const out = &w.interface;
    try out.print("x = {d}\n", .{x});
    try out.flush();
}
