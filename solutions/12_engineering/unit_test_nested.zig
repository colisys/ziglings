//! # 嵌套单元测试（nested tests）
//!
//! 任务：
//! 1. 容器（struct）内的 `test` 需要被顶层测试引用才会执行，这里用
//!    `std.testing.refAllDecls(Suite)` 来引用。
//! 2. 修复 `Suite.slowAdd`：它应当返回 `a + b`，而不是 `a + b + 1`。
//! 3. 运行 `zig test exercises/12_engineering/unit_test_nested.zig`。
//!    注意：`return error.SkipZigTest;` 的测试会被报告为 SKIP，整个命令仍退出 0。

const std = @import("std");
const builtin = @import("builtin");

const Suite = struct {
    fn slowAdd(a: i32, b: i32) i32 {
        return a + b;
    }

    test "嵌套的 add 测试" {
        try std.testing.expectEqual(@as(i32, 4), slowAdd(2, 2));
    }
};

test {
    // 顶层测试引用 Suite 的声明，让里面的 test 被发现并执行。
    std.testing.refAllDecls(Suite);
}

test "expectEqualSlices 比较切片" {
    const expected = [_]i32{ 1, 2, 3 };
    const actual = [_]i32{ 1, 2, 3 };
    try std.testing.expectEqualSlices(i32, &expected, &actual);
}

test "测试构建中 is_test 为 true" {
    try std.testing.expect(builtin.is_test);
}

test "演示跳过测试" {
    return error.SkipZigTest;
}
