//! 练习 14 参考答案：泛型函数（test 模式）
//!
//! anytype 参数的返回类型用 @TypeOf(value) 跟随；
//! comptime T: type 声明类型参数。

const std = @import("std");

fn identity(value: anytype) @TypeOf(value) {
    return value;
}

fn max(comptime T: type, a: T, b: T) T {
    return if (a > b) a else b;
}

test "anytype 泛型" {
    try std.testing.expectEqual(@as(i32, 42), identity(42));
    const f: f32 = 1.5;
    try std.testing.expectEqual(f, identity(f));
    try std.testing.expectEqualStrings("hi", identity("hi"));
    try std.testing.expectEqual(true, identity(true));
}

test "comptime T: type 泛型" {
    try std.testing.expectEqual(@as(u8, 9), max(u8, 1, 9));
    try std.testing.expectEqual(@as(f32, 2.5), max(f32, 2.5, -1.0));
    try std.testing.expectEqual(@as(i32, 7), max(i32, 7, 7));
}
