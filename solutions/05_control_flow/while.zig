//! 练习 control_while：while、continue、继续表达式与 while 表达式（参考答案）
const std = @import("std");

/// 求 0..9 中所有整数的和，但跳过 5（结果 40）
fn sumWithoutFive() usize {
    var i: usize = 0;
    var sum: usize = 0;
    while (i < 10) : (i += 1) {
        if (i == 5) continue; // 继续表达式 : (i += 1) 在 continue 后仍会执行
        sum += i;
    }
    return sum;
}

/// while 作为表达式：在 items 中查找 number，找到返回 true，否则 false。
fn contains(items: []const i32, number: i32) bool {
    var i: usize = 0;
    return while (i < items.len) : (i += 1) {
        if (items[i] == number) break true;
    } else false;
}

test "跳过 5 后的和" {
    try std.testing.expectEqual(@as(usize, 40), sumWithoutFive());
}

test "while 表达式：break 值与 else" {
    const items = [_]i32{ 3, 9, 27 };
    try std.testing.expect(contains(&items, 9));
    try std.testing.expect(!contains(&items, 8));
}

test "普通 while：倒计时" {
    var countdown: u8 = 3;
    var steps: u8 = 0;
    while (countdown > 0) {
        countdown -= 1;
        steps += 1;
    }
    try std.testing.expectEqual(@as(u8, 3), steps);
}
