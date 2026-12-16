//! 练习 strings_utf8：字符串字面量是 UTF-8 字节数组的哨兵指针（参考答案）
const std = @import("std");

/// 返回消息长度：字符串字面量只能传给 []const u8
fn show(msg: []const u8) usize {
    return msg.len;
}

test "字符串字面量的类型" {
    const bytes = "hello";
    try std.testing.expect(@TypeOf(bytes) == *const [5:0]u8);
    try std.testing.expectEqual(@as(usize, 5), bytes.len);
    try std.testing.expectEqual(@as(u8, 0), bytes[5]);

    try std.testing.expectEqual(@as(usize, 5), show("hello"));
}

test "UTF-8 字节" {
    const s = "Hello 世界";
    try std.testing.expectEqual(@as(usize, 12), s.len);
    try std.testing.expectEqual(@as(u8, 0xE4), s[6]);
    try std.testing.expectEqual(@as(u8, 0xB8), s[7]);
    try std.testing.expectEqual(@as(u8, 0x96), s[8]);

    try std.testing.expectEqual(@as(usize, 4), "💯".len);
}

test "转义、多行字符串与拼接" {
    try std.testing.expectEqual(@as(u8, 'A'), @as(u8, '\x41'));
    try std.testing.expectEqual(@as(u21, 128169), @as(u21, '\u{1f4a9}'));

    const multi =
        \\line1
        \\line2
    ;
    try std.testing.expectEqualStrings("line1\nline2", multi);

    const joined = "hello" ++ " world";
    try std.testing.expectEqual(@as(usize, 11), joined.len);
}
