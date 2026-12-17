//! 练习 05：undefined（run 模式）
//!
//! 目标：理解 undefined 表示“先不初始化、稍后再写”，
//!       以及变量在读取之前必须已经被赋过值。
//!
//! 运行方式（在项目根目录执行）：
//!   zig 0.17.1 run exercises/02_variables/undefined.zig
//!
//! 验收标准：stdout（trim 后）必须精确等于
//!   buf = { 1, 2, 3, 4 }
//!
//! 任务：
//!   下面声明了一个 undefined 的数组，再在循环里逐元素写入 1..4。
//!   但声明用了 const，元素无法被赋值，编译会失败。
//!   请修正声明，并把数组完整输出。
//
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 有时想先占一块存储、稍后再填内容；若编译器强迫你立刻给每个位置一个确定值，反而多此一举。`undefined` 就是“我暂时不提供值”的占位标记，意思是你在读取之前负责把它写完。但它不是 0、也不是“空”，读到未写入的位置就是错误。要能在循环里逐格赋值，数组本身必须可改，这正是需要 `var` 的地方。
//
// 基本示例：
//   var buf: [3]u8 = undefined;
//   buf[0] = 1; buf[1] = 2; buf[2] = 3;
//   // 写满前不要读取；读取未初始化内容会触发安全检查 panic。
//
// 要点：
//  - `undefined` 是“暂不初始化”的占位，不是数值 0；在安全构建里读取未写过的位置会触发 panic。
//  - 给数组元素赋值要求数组本身可变，所以声明得用 `var`；`const` 的限制同样覆盖元素。
//  - `for (&buf, 1..) |*e, v|` 并行遍历元素地址与递增整数；`*e` 是指针捕获，所以改元素要写 `e.*` 这样解引用。
//  - `@intCast` 把较宽的范围整数转成元素类型；结果类型由上下文（赋值的目标）决定，放不下时安全检查会 panic。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

pub fn main(init: std.process.Init) !void {
    // TODO: 要修改数组元素就必须是 var —— 现在的 const 不允许赋值。
    const buf: [4]u8 = undefined;

    // 逐个元素写入 1、2、3、4；这时数组才真正被初始化。
    for (&buf, 1..) |*e, v| {
        e.* = @intCast(v);
    }

    var out_buf: [128]u8 = undefined;
    var w = std.Io.File.stdout().writer(init.io, &out_buf);
    const out = &w.interface;
    try out.print("buf = {any}\n", .{buf});
    try out.flush();
}
