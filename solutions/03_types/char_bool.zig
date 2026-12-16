//! 练习 10 参考答案：字符与布尔（test 模式）
//!
//! '我' 的码点是 0x6211（25105），u21/u32 都能容纳。

const std = @import("std");

test "字符字面量与码点" {
    const me: u21 = '我';
    try std.testing.expectEqual(@as(u21, 0x6211), me);
    try std.testing.expectEqual(@as(u21, 25105), me);

    try std.testing.expectEqual(@as(u8, 97), 'a');
    try std.testing.expectEqual('a', '\x61');

    try std.testing.expectEqual(@as(u21, 128169), '\u{1f4a9}');

    try std.testing.expectEqual(@as(u8, 10), '\n');
    try std.testing.expectEqual(@as(u8, 92), '\\');
}

test "布尔运算" {
    const t = true;
    const f = false;
    try std.testing.expect(t and !f);
    try std.testing.expect(t or f);
    try std.testing.expect(!(t and f));
    try std.testing.expectEqual(@as(u8, 1), @intFromBool(t));
}
