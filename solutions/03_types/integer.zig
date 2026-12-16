//! 练习 08 参考答案：整数字面量与整型值域（test 模式）
//!
//! u8 是 8 位无符号：0..255，所以 9 位二进制 511 装不下，改为 8 位即可。

const std = @import("std");

const dec: u32 = 1_000_000;
const bin: u8 = 0b1111_1111; // 255
const oct: u32 = 0o7_5_5; // 493
const hex: u64 = 0xFF_80_0000_0000_0000;

test "整数字面量与值域" {
    try std.testing.expectEqual(@as(u32, 1_000_000), dec);
    try std.testing.expectEqual(@as(u8, 255), bin);
    try std.testing.expectEqual(@as(u32, 493), oct);
    try std.testing.expectEqual(@as(u64, 0xFF_80_0000_0000_0000), hex);

    // u8 的最大值就是 8 个 1。
    const max_u8: u8 = 0b1111_1111;
    try std.testing.expectEqual(@as(u8, 255), max_u8);

    try std.testing.expectEqual(@as(u16, 65535), std.math.maxInt(u16));
    try std.testing.expectEqual(@as(usize, 1), @sizeOf(u8));
    try std.testing.expectEqual(@as(usize, 8), @sizeOf(u64));
}
