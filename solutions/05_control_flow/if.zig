//! 练习 control_if：if / else if / else 与 if 表达式（参考答案）
const std = @import("std");

/// 把整数分类成字符串
fn classify(num: i32) []const u8 {
    if (num < 0) {
        return "negative";
    } else if (num == 0) {
        return "zero";
    } else if (num < 10) {
        return "small";
    } else {
        return "big";
    }
}

/// if 作为表达式：a != b 时取 47，相等时取 3089
fn pick(a: i32, b: i32) i32 {
    return if (a != b) 47 else 3089;
}

test "else if 链的分类结果" {
    try std.testing.expectEqualStrings("negative", classify(-3));
    try std.testing.expectEqualStrings("zero", classify(0));
    try std.testing.expectEqualStrings("small", classify(7));
    try std.testing.expectEqualStrings("big", classify(100));
}

test "if 表达式" {
    try std.testing.expectEqual(@as(i32, 47), pick(5, 4));
    try std.testing.expectEqual(@as(i32, 3089), pick(6, 6));

    const n: u8 = 9;
    const parity: []const u8 = if (n % 2 == 0) "even" else "odd";
    try std.testing.expectEqualStrings("odd", parity);

    try std.testing.expect(5 > 4);
    try std.testing.expect(!(5 < 4));
    try std.testing.expect(5 != 4);
}
