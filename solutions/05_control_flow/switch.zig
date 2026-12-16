//! 练习 control_switch：switch 表达式、多值、范围、else 穷尽与带标签的块（参考答案）
const std = @import("std");

/// 分桶：1/2/3 -> 0；5..=100 -> 1；其他 -> 9
fn bucket(a: u64) u8 {
    return switch (a) {
        1, 2, 3 => 0,
        5...100 => 1, // 范围用三个点
        else => 9,
    };
}

/// 只有 0/1/2 有名字，其余都叫 "many"
fn label(a: u8) []const u8 {
    return switch (a) {
        0 => "zero",
        1, 2 => "few",
        else => "many",
    };
}

/// switch 分支里可以用带标签的块来计算值
fn mixed(a: u32) u32 {
    return switch (a) {
        0 => 0,
        7 => blk: {
            const base = a * 2;
            break :blk base + 1;
        },
        8...10 => a,
        else => 9,
    };
}

test "多值与范围匹配" {
    try std.testing.expectEqual(@as(u8, 0), bucket(2));
    try std.testing.expectEqual(@as(u8, 1), bucket(5));
    try std.testing.expectEqual(@as(u8, 1), bucket(10));
    try std.testing.expectEqual(@as(u8, 1), bucket(100));
    try std.testing.expectEqual(@as(u8, 9), bucket(4));
    try std.testing.expectEqual(@as(u8, 9), bucket(101));
}

test "else 穷尽与带标签的块" {
    try std.testing.expectEqualStrings("zero", label(0));
    try std.testing.expectEqualStrings("few", label(2));
    try std.testing.expectEqualStrings("many", label(200));

    try std.testing.expectEqual(@as(u32, 15), mixed(7));
    try std.testing.expectEqual(@as(u32, 9), mixed(9));
    try std.testing.expectEqual(@as(u32, 9), mixed(42));
}
