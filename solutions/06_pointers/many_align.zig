//! 练习 pointers_many_align：多项指针 [*]T、指针算术、地址互转与对齐（参考答案）
const std = @import("std");

fn wordAt(bytes: [*]const u8) *align(4) const u8 {
    const unaligned: *align(1) const u8 = &bytes[0];
    // @alignCast 断言“这块内存确实按 4 字节对齐”（运行时安全检查会验证）
    const aligned: *align(4) const u8 = @alignCast(unaligned);
    return aligned;
}

test "对齐与 @alignCast" {
    var bytes: [8]u8 align(4) = .{ 0x11, 0x22, 0x33, 0x44, 0, 0, 0, 0 };
    const p = wordAt(&bytes);
    try std.testing.expectEqual(@as(u8, 0x11), p.*);
    try std.testing.expectEqual(@as(usize, 0), @intFromPtr(p) % 4);
}

test "多项指针与指针算术" {
    const arr = [_]i32{ 10, 20, 30, 40 };
    const many: [*]const i32 = &arr;
    try std.testing.expectEqual(@as(i32, 20), (many + 1)[0]);
    try std.testing.expectEqual(@as(i32, 30), many[2]);

    const tail = many[2..arr.len];
    try std.testing.expectEqual(@as(usize, 2), tail.len);
    try std.testing.expectEqual(@as(i32, 40), tail[1]);
}

test "地址与指针互转、@allowzero" {
    var value: i32 = 9;
    const addr: usize = @intFromPtr(&value);
    const back: *i32 = @ptrFromInt(addr);
    back.* = 10;
    try std.testing.expectEqual(@as(i32, 10), value);

    const zero: *allowzero const u8 = @ptrFromInt(0);
    try std.testing.expectEqual(@as(usize, 0), @intFromPtr(zero));
}
