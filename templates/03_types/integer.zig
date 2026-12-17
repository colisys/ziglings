//! 练习 08：整数字面量与整型值域（test 模式）
//!
//! 目标：掌握二进制/八进制/十六进制字面量、`_` 数字分隔符，
//!       以及整型宽度与取值范围的关系。
//!
//! 测试方式（在项目根目录执行）：
//!   zig 0.17.1 test exercises/03_types/integer.zig
//!
//! 任务：
//!   测试里 max_u8 的字面量有 9 个二进制位（值 511），
//!   超出了 u8 能表示的范围 0..255，所以编译报
//!   `type 'u8' cannot represent integer value '511'`。
//!   请修正这个字面量（或类型），让断言表达的语义——u8 的最大值——成立。
//
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 计算机里的整数不是数学上无限大的数，而是一串固定宽度的位。Zig 把宽度直接写进类型名（`u8`、`u32`、`i64`），前缀还分无符号 `u` 和有符号 `i`。所以把一个数放进装不下它的类型时，编译器会当场拒绝，而不是悄悄截断。字面量支持 `0b` 二进制、`0o` 八进制、`0x` 十六进制，`_` 只是分组，不改变数值。
//
// 基本示例：
//   const dec: u32 = 1_000_000;
//   const bin: u8 = 0b1111_1111; // 255
//   const hex: u32 = 0xFF_00;    // 65280
//   // u8 只能装 0..255，写 256 会直接编译失败。
//
// 要点：
//  - `u` 是无符号（只能 ≥0），`i` 是有符号；后面的数字是位宽，`u8` 共 8 位，范围 0..255。
//  - 字面量可以按 `0b`、`0o`、`0x` 写；`_` 只为了看着清楚，数值不变。
//  - `u8` 的最大值是 8 位全为 1，即 255（可写 `0b1111_1111`）；9 位就是 511，装不进 `u8`。
//  - `std.math.maxInt(类型)` 能在编译期给出某类型的最大值，`@sizeOf(类型)` 给出占几字节。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

// 各种进制的字面量；下划线只是分组，不影响数值。
const dec: u32 = 1_000_000;
const bin: u8 = 0b1111_1111; // 255
const oct: u32 = 0o7_5_5; // 493
const hex: u64 = 0xFF_80_0000_0000_0000;

test "整数字面量与值域" {
    try std.testing.expectEqual(@as(u32, 1_000_000), dec);
    try std.testing.expectEqual(@as(u8, 255), bin);
    try std.testing.expectEqual(@as(u32, 493), oct);
    try std.testing.expectEqual(@as(u64, 0xFF_80_0000_0000_0000), hex);

    // TODO: 下面这个字面量有 9 位二进制（511），u8 装不下，请修正它。
    const max_u8: u8 = 0b1_1111_1111;
    try std.testing.expectEqual(@as(u8, 255), max_u8);

    // 常见整型的宽度与边界
    try std.testing.expectEqual(@as(u16, 65535), std.math.maxInt(u16));
    try std.testing.expectEqual(@as(usize, 1), @sizeOf(u8));
    try std.testing.expectEqual(@as(usize, 8), @sizeOf(u64));
}
