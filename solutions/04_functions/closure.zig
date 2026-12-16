//! 练习 15 参考答案：函数类型与“闭包”工厂（test 模式）
//!
//! 内部结构体的函数只能捕获编译期值，所以基数必须是 comptime 参数。

const std = @import("std");

fn adder(comptime n: i32) fn (i32) i32 {
    return struct {
        pub fn add(x: i32) i32 {
            return x + n;
        }
    }.add;
}

test "comptime 闭包工厂" {
    const add5 = adder(5);
    try std.testing.expectEqual(@as(i32, 10), add5(5));

    const add100 = adder(100);
    try std.testing.expectEqual(@as(i32, 105), add100(5));

    // 函数值可以当函数指针使用
    const f: *const fn (i32) i32 = adder(3);
    try std.testing.expectEqual(@as(i32, 7), f(4));
}
