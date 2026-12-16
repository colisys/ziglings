//! 练习 slices_basic：切片 []T 的创建、len/ptr、共享内存与已知长度切片（参考答案）
const std = @import("std");

/// 返回 array 的最后两个元素：左闭右开 2..4
fn lastTwo(array: *[4]i32) []i32 {
    return array[2..4];
}

test "切片共享内存" {
    var array = [_]i32{ 1, 2, 3, 4 };
    const slice = lastTwo(&array);
    try std.testing.expectEqual(@as(usize, 2), slice.len);
    try std.testing.expectEqual(@as(i32, 3), slice[0]);
    try std.testing.expectEqual(@as(i32, 4), slice[1]);

    slice[0] = 30;
    slice[1] = 40;
    try std.testing.expectEqual(@as(i32, 30), array[2]);
    try std.testing.expectEqual(@as(i32, 40), array[3]);

    try std.testing.expectEqual(@as(usize, @intFromPtr(&array[2])), @intFromPtr(slice.ptr));
}

test "省略上界的切片语法" {
    var array = [_]i32{ 5, 6, 7, 8 };
    const tail = array[2..];
    try std.testing.expectEqual(@as(usize, 2), tail.len);
    try std.testing.expectEqual(@as(i32, 7), tail[0]);
}

test "已知长度切片转数组" {
    const known: []const u16 = &.{ 1, 2, 3 };
    const arr: [3]u16 = known.*;
    try std.testing.expectEqual(@as(u16, 2), arr[1]);

    const ptr: *const [3]u16 = known;
    try std.testing.expectEqual(@as(u16, 3), ptr[2]);
}
