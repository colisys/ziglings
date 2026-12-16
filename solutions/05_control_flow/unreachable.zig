//! 练习 control_unreachable：unreachable 的语义与安全 panic（参考答案）
const std = @import("std");

/// 状态码 1 -> 10，2 -> 20，3 -> 30
fn classify(n: u32) u32 {
    return switch (n) {
        1 => 10,
        2 => 20,
        3 => 30,
        else => {
            @branchHint(.cold);
            unreachable;
        },
    };
}

/// 这里 unreachable 是真正不可能：调用方只会传 'A' 或 'B'
fn parseStatus(code: u8) i32 {
    return switch (code) {
        'A' => 1,
        'B' => 2,
        else => unreachable,
    };
}

test "classify 要覆盖 1/2/3" {
    try std.testing.expectEqual(@as(u32, 10), classify(1));
    try std.testing.expectEqual(@as(u32, 20), classify(2));
    try std.testing.expectEqual(@as(u32, 30), classify(3));
}

test "真正不可能到达的分支" {
    try std.testing.expectEqual(@as(i32, 1), parseStatus('A'));
    try std.testing.expectEqual(@as(i32, 2), parseStatus('B'));
}
