//! 练习 slices_sentinel：哨兵数组 [N:0]T、哨兵切片 [:0]T（参考答案）
const std = @import("std");

/// 返回 buf 前 len 个字节的哨兵切片：`0..len :0` 表示索引 len 处是哨兵 0
fn cString(buf: []u8, len: usize) [:0]u8 {
    return buf[0..len :0];
}

test "带哨兵的切片" {
    var buf = [_]u8{ 'h', 'i', 0, 'x' };
    var len: usize = 2;
    _ = &len;

    const s = cString(&buf, len);
    try std.testing.expectEqual(@as(usize, 2), s.len);
    try std.testing.expectEqual(@as(u8, 'h'), s[0]);
    try std.testing.expectEqual(@as(u8, 0), s[s.len]);
    try std.testing.expectEqual(@as(u8, 0), buf[len]);
}

test "字符串字面量与哨兵数组" {
    const greeting: [:0]const u8 = "hello";
    try std.testing.expectEqual(@as(usize, 5), greeting.len);
    try std.testing.expectEqual(@as(u8, 0), greeting[5]);
    try std.testing.expectEqualStrings("hello", greeting);

    const arr: [3:0]u8 = .{ 'a', 'b', 'c' };
    try std.testing.expectEqual(@as(usize, 3), arr.len);
    try std.testing.expectEqual(@as(u8, 0), arr[3]);
}
