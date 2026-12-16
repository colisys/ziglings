//! # 多文件导入（multifile import）
//!
//! `@import("helper.zig")` 会把另一个文件当成结构体命名空间导入。
//! 只有标了 `pub` 的声明才能被其他文件访问。
//!
//! 任务：
//! 1. `helper.zig` 中的 `secretAdd` 忘记写 `pub`，导致本文件调用它时编译失败。
//! 2. 打开 `helper.zig`，把该函数改成 `pub fn secretAdd(...)`。
//! 3. 运行 `zig test exercises/12_engineering/multifile/main.zig` 让所有测试通过。

const std = @import("std");
const helper = @import("helper.zig");

test "导入 helper.zig 的 pub 函数" {
    try std.testing.expectEqual(@as(i32, 9), helper.square(3));
}

test "访问 helper.zig 的 pub 常量" {
    try std.testing.expect(helper.PI == 3.14);
}

test "调用 helper.zig 的加法函数" {
    try std.testing.expectEqual(@as(i32, 5), helper.secretAdd(2, 3));
}
