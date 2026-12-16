//! 练习 control_for：for 遍历、索引、并行遍历、指针捕获与 for...else（参考答案）
const std = @import("std");

/// 把切片中每个元素都加 1：指针捕获才能在原地修改元素
fn bumpAll(items: []i32) void {
    for (items) |*value| {
        value.* += 1;
    }
}

test "指针捕获原地修改" {
    var items = [_]i32{ 1, 2, 3 };
    bumpAll(&items);
    try std.testing.expectEqualSlices(i32, &.{ 2, 3, 4 }, &items);
}

test "索引循环与并行遍历" {
    const values = [_]i32{ 10, 20, 30 };
    var idx_sum: usize = 0;
    for (values, 0..) |v, i| {
        idx_sum += i * @as(usize, @intCast(v));
    }
    try std.testing.expectEqual(@as(usize, 80), idx_sum);

    const a = [_]i32{ 1, 2, 3 };
    const b = [_]i32{ 4, 5, 6 };
    var products: i32 = 0;
    for (a, b) |x, y| {
        products += x * y;
    }
    try std.testing.expectEqual(@as(i32, 32), products);
}

test "for 作为表达式：break 值与 else" {
    const items = [_]i32{ 2, 4, 5, 6 };
    const found = for (items) |v| {
        if (v == 5) break v;
    } else 0;
    try std.testing.expectEqual(@as(i32, 5), found);

    const missing = for (items) |v| {
        if (v == 99) break v;
    } else 0;
    try std.testing.expectEqual(@as(i32, 0), missing);
}

test "带标签的 break" {
    var hit = false;
    outer: for (0..3) |i| {
        for (0..3) |j| {
            if (i * 3 + j == 4) {
                hit = true;
                break :outer;
            }
        }
    }
    try std.testing.expect(hit);
}
