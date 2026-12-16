//! 练习 13 参考答案：函数基础（test 模式）
//!
//! 非 void 返回类型的函数必须真正 return；递归函数要有终止条件。

const std = @import("std");

fn add(a: u8, b: u8) u8 {
    const r = a + b;
    return r;
}

fn fib(n: u32) u32 {
    if (n < 2) return n;
    return fib(n - 1) + fib(n - 2);
}

fn half(n: u32) !u32 {
    if (n % 2 != 0) return error.Odd;
    return n / 2;
}

test "函数基本用法" {
    try std.testing.expectEqual(@as(u8, 3), add(1, 2));
    try std.testing.expectEqual(@as(u32, 55), fib(10));
    try std.testing.expectEqual(@as(u32, 6), try half(12));
    try std.testing.expectError(error.Odd, half(7));
}
