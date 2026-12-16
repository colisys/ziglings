//! 练习 strings_mem：用 std.mem / std.ascii 处理字符串（参考答案）
const std = @import("std");

/// ASCII 大小写无关查找：0.17 用 findIgnoreCase（两个参数，返回 ?usize）
fn findIgnoreCase(haystack: []const u8, needle: []const u8) ?usize {
    return std.ascii.findIgnoreCase(haystack, needle);
}

test "findIgnoreCase 与 eqlIgnoreCase" {
    try std.testing.expectEqual(@as(?usize, 0), findIgnoreCase("Hello", "he"));
    try std.testing.expectEqual(@as(?usize, 6), findIgnoreCase("Hello World", "world"));
    try std.testing.expectEqual(@as(?usize, null), findIgnoreCase("hello", "zz"));
    try std.testing.expect(std.ascii.eqlIgnoreCase("AbC", "abc"));
    try std.testing.expect(!std.ascii.eqlIgnoreCase("abc", "abd"));
}

test "std.mem 常用函数" {
    try std.testing.expect(std.mem.eql(u8, "hello", "h\x65llo"));
    try std.testing.expect(!std.mem.eql(u8, "hello", "Hello"));
    try std.testing.expect(std.mem.startsWith(u8, "hello world", "hello"));
    try std.testing.expectEqual(@as(?usize, 6), std.mem.indexOf(u8, "hello world", "world"));
    try std.testing.expectEqual(@as(usize, 2), std.mem.count(u8, "banana", "an"));
}

test "tokenizeScalar 遍历" {
    var it = std.mem.tokenizeScalar(u8, "a,b,,c", ',');
    var count: usize = 0;
    while (it.next()) |tok| {
        try std.testing.expect(tok.len > 0);
        count += 1;
    }
    try std.testing.expectEqual(@as(usize, 3), count);
}
