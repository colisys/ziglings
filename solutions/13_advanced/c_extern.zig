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

const std = @import("std");

export fn c_add(a: c_int, b: c_int) c_int {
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
