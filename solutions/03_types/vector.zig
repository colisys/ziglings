//! 练习 12 参考答案：向量 @Vector(N, T)（test 模式）
//!
//! 逐元素运算只对向量（或标量）有效，数组必须先变成向量。

const std = @import("std");

const V = @Vector(4, i32);

test "向量逐元素运算" {
    const a: V = .{ 1, 2, 3, 4 };
    const b: V = .{ 5, 6, 7, 8 };

    const c = a + a;
    try std.testing.expectEqual(@as(i32, 2), c[0]);
    try std.testing.expectEqual(@as(i32, 8), c[3]);

    const doubled = a * @as(V, @splat(2));
    try std.testing.expectEqual(@as(i32, 8), doubled[3]);

    // 向量可以直接赋给定长数组
    const arr: [4]i32 = a;
    try std.testing.expectEqual(@as(i32, 3), arr[2]);

    // @reduce 归约
    try std.testing.expectEqual(@as(i32, 10), @reduce(.Add, a));
    try std.testing.expect(@reduce(.And, a > @as(V, @splat(0))));

    // @select：pred 为真取 a，为假取 b
    const pred = a > @as(V, @splat(2));
    const picked = @select(i32, pred, a, b);
    try std.testing.expectEqual(@as(i32, 5), picked[0]);
    try std.testing.expectEqual(@as(i32, 3), picked[2]);

    // @shuffle：{a[0], b[0], a[2], b[2]}
    const sh = @shuffle(i32, a, b, @Vector(4, i32){ 0, -1, 2, -3 });
    try std.testing.expectEqual(@as(i32, 1), sh[0]);
    try std.testing.expectEqual(@as(i32, 5), sh[1]);
    try std.testing.expectEqual(@as(i32, 3), sh[2]);
    try std.testing.expectEqual(@as(i32, 7), sh[3]);
}
