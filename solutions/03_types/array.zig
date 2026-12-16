//! 练习 11 参考答案：数组、@splat 与 ++（test 模式）
//!
//! 0.17 移除了 `**`：同值填充用 @splat（依赖结果类型），
//! 整个数组重复用 ++ 拼接。

const std = @import("std");

test "数组、@splat 与 ++" {
    // @splat 依赖结果类型：[4]u8 决定生成 4 个 0。
    const zeros: [4]u8 = @splat(0);
    try std.testing.expectEqual(@as(usize, 4), zeros.len);
    try std.testing.expectEqual(@as(u8, 0), zeros[3]);

    // 哨兵数组：4 个元素 + 哨兵 0。
    const line: [4:0]u8 = @splat('-');
    try std.testing.expectEqual(@as(usize, 4), line.len);
    try std.testing.expectEqual(@as(u8, 0), line[4]);

    // ++ 把整个数组串起来
    const small = [3]i8{ 1, 2, 3 };
    const big: [9]i8 = small ++ small ++ small;
    try std.testing.expectEqual(@as(i8, 3), big[2]);
    try std.testing.expectEqual(@as(i8, 1), big[3]);

    // 解构定长数组
    const pos = [2]i32{ 10, 20 };
    const x, const y = pos;
    try std.testing.expectEqual(@as(i32, 10), x);
    try std.testing.expectEqual(@as(i32, 20), y);

    // 用指针捕获原地修改元素
    var nums = [_]u8{ 1, 2, 3 };
    for (&nums, 0..) |*p, i| p.* = @intCast(i + 10);
    try std.testing.expectEqual(@as(u8, 10), nums[0]);
    try std.testing.expectEqual(@as(u8, 12), nums[2]);
}
