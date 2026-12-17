//! # 与 C 互操作（C extern）
//!
//! 任务：
//! 1. `export fn` 会把函数以 C ABI 导出为链接符号，其它代码（包括 `@extern`）
//!    才能按符号名找到它。
//! 2. 模板里的 `c_add` 只是普通 Zig 函数，没有导出符号，链接时会报
//!    `undefined symbol: c_add`。
//! 3. 给 `c_add` 加上 `export`，让所有测试通过：
//!    `zig test exercises/13_advanced/c_extern.zig`
//!
//! 注意：0.17 已移除 `@cImport`；C 头文件需要先用 translate-c 翻译成 Zig 模块。

// 知识铺垫（开始练习前先读）
// 真实项目里常常要调用 C 写的库，或者让自己的函数被 C 调用。两种语言要能互通，必须对两件事达成一致：参数怎么传（调用约定，也就是 ABI）和函数在目标文件里叫什么（链接符号名）。普通 Zig 函数只是内部实现，符号名不按 C 的规矩暴露；`@extern` 则是反过来，按符号名去链接一个外部函数。
//
// 基本示例：
//   export fn c_add(a: c_int, b: c_int) c_int { return a + b; }
//   const alias: *const fn (c_int, c_int) callconv(.c) c_int = @extern(
//       *const fn (c_int, c_int) callconv(.c) c_int,
//       .{ .name = "c_add" },
//   );
//
// 要点：
//  - `export fn` 一次做到两件事：以 C 调用约定（`callconv(.c)`）生成函数，并把同名符号导出到目标文件，让 C 代码或 `@extern` 能按名字找到它。
//  - `@extern(类型, .{ .name = "符号名" })` 只在链接期按名字解析外部符号；它有类型、不产生定义，所以找不到符号会在**链接阶段**报 `undefined symbol`，而不是编译阶段。
//  - 要检查调用约定可以用 `@TypeOf(f)` 与 `fn (...) callconv(.c) ...` 比较；`c_int` 这类 C 兼容类型标准库里已有。
//  - 0.17 已移除 `@cImport`，C 头文件要先用 `zig translate-c` 翻译成 Zig 模块，再用普通的 `@import` 引入。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

// BUG: 缺少 export，链接器找不到名为 "c_add" 的 C 符号。
fn c_add(a: c_int, b: c_int) c_int {
    return a + b;
}

test "直接调用 C ABI 函数" {
    try std.testing.expectEqual(@as(c_int, 5), c_add(2, 3));
}

test "@extern 按 C 符号名引用" {
    const c_add_alias: *const fn (c_int, c_int) callconv(.c) c_int = @extern(
        *const fn (c_int, c_int) callconv(.c) c_int,
        .{ .name = "c_add" },
    );
    try std.testing.expectEqual(@as(c_int, 5), c_add_alias(2, 3));
}

test "导出函数的类型具有 C 调用约定" {
    try std.testing.expect(@TypeOf(c_add) == fn (c_int, c_int) callconv(.c) c_int);
}
