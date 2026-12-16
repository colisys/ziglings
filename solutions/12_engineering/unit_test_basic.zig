//! # 单元测试基础（unit tests）
//!
//! 任务：
//! 1. 下面有两个函数实现有 bug，测试会失败。
//! 2. 修正 `add`（应为加法）以及 `greet` 的行为，让所有断言通过。
//! 3. 运行 `zig test exercises/12_engineering/unit_test_basic.zig`。
//!
//! 提示：测试块隐式返回 `!void`，断言前请使用 `try`。

const std = @import("std");

fn add(a: i32, b: i32) i32 {
    return a + b;
}

fn greet(name: []const u8) ![]const u8 {
    if (name.len == 0) return error.EmptyName;
    return "Hello, Zig!";
}

test "add 应当做加法" {
    try std.testing.expectEqual(@as(i32, 3), add(1, 2));
}

test "greet 返回问候语" {
    try std.testing.expectEqualStrings("Hello, Zig!", try greet("world"));
}

test "greet 对空名字报错" {
    try std.testing.expectError(error.EmptyName, greet(""));
}

test "expect 与 expectEqualSlices" {
    try std.testing.expect(add(2, 2) == 4);
    try std.testing.expectEqualSlices(i32, &.{ 1, 3, 5 }, &.{ add(0, 1), add(1, 2), add(2, 3) });
}
