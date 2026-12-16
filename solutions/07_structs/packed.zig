//! 07_structs / struct_packed：packed struct 的位布局与 @bitCast。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - `packed struct` 的字段按位紧密排布，字段宽度之和决定 `@sizeOf`
//!     （8 位 = 1 字节）。
//!   - `@bitOffsetOf(T, "字段")` 返回位偏移；`@offsetOf` 返回字节偏移。
//!   - packed struct 可以和相同大小的整数/数组 `@bitCast`。
//!   - 0.17 的 `@bitCast` 按“逻辑位”解释：整数最低位在前、数组第一个元素在前，
//!     结果与目标平台端序无关。
//!
//! 修复要点：`c` 改成 `u2`，总位宽 3 + 3 + 2 = 8 位，`@sizeOf` 为 1 字节。

const std = @import("std");

const BitField = packed struct {
    a: u3,
    b: u3,
    c: u2,
};

test "packed 位布局与偏移" {
    try std.testing.expectEqual(@as(usize, 1), @sizeOf(BitField));
    try std.testing.expectEqual(@as(usize, 0), @bitOffsetOf(BitField, "a"));
    try std.testing.expectEqual(@as(usize, 3), @bitOffsetOf(BitField, "b"));
    try std.testing.expectEqual(@as(usize, 6), @bitOffsetOf(BitField, "c"));
    try std.testing.expectEqual(@as(usize, 0), @offsetOf(BitField, "c"));

    const f: BitField = .{ .a = 5, .b = 3, .c = 2 };
    try std.testing.expectEqual(@as(u3, 5), f.a);
}

const Full = packed struct {
    number: u16,
};

const Divided = packed struct {
    half1: u8,
    quarter3: u4,
    quarter4: u4,
};

test "packed struct 与整数的 @bitCast" {
    const full: Full = .{ .number = 0x1234 };
    const divided: Divided = @bitCast(full);
    try std.testing.expectEqual(@as(u8, 0x34), divided.half1);
    try std.testing.expectEqual(@as(u4, 0x2), divided.quarter3);
    try std.testing.expectEqual(@as(u4, 0x1), divided.quarter4);

    const back: Full = @bitCast(divided);
    try std.testing.expectEqual(@as(u16, 0x1234), back.number);
}

test "packed struct 与数组的 @bitCast（0.17 逻辑位）" {
    const full: Full = .{ .number = 0x1234 };
    const ord: [2]u8 = @bitCast(full);
    try std.testing.expectEqual(@as(u8, 0x34), ord[0]);
    try std.testing.expectEqual(@as(u8, 0x12), ord[1]);

    // 数组转整数同样按逻辑位：第一个元素是最低位
    const bytes = [2]u8{ 0x34, 0x12 };
    try std.testing.expectEqual(@as(u16, 0x1234), @as(u16, @bitCast(bytes)));
}
