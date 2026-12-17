//! 07_structs / struct_packed：packed struct 的位布局与 @bitCast。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - `packed struct` 的字段按位紧密排布，字段宽度之和决定 `@sizeOf`
//!     （8 位 = 1 字节）。
//!   - `@bitOffsetOf(T, "字段")` 返回位偏移；`@offsetOf` 返回字节偏移。
//!   - packed struct 可以和**相同大小**的整数/数组 `@bitCast`。
//!   - 0.17 的 `@bitCast` 按“逻辑位”解释：整数最低位在前、数组第一个元素在前，
//!     结果与目标平台端序无关。
//!
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 硬件寄存器、文件头、网络包这类格式规定的是「第几位的值表示什么」。用普通结构体表达时，字段会按对齐规则排布，中间还可能塞进看不见的填充，布局就不可控了。`packed struct` 换一种排法：字段按位紧挨着放，不要求整字节对齐，于是总位宽直接决定类型大小，还能和整数、字节数组互相重新解释同一串位。
//
// 基本示例：
//   const Flags = packed struct { a: u3, b: u3, c: u2 };
//   const f: Flags = .{ .a = 5, .b = 3, .c = 2 };
//   // @sizeOf(Flags) == 1；@bitOffsetOf(Flags, "c") == 6
//   const raw: u8 = @bitCast(f); // 同一串位重新解释，要求大小相同
//
// 要点：
//  - 普通 `struct` 的每个字段占整字节并遵守对齐，中间还可能有看不见的填充；`packed struct` 则按位首尾相接，总位数向上取整到整字节才决定 `@sizeOf`。
//  - `packed struct` 允许不满一字节的整数类型（如 `u3`、`u2`）；把某个字段的位宽改大一位，总大小就可能从 1 字节跳到 2 字节。
//  - `@bitOffsetOf(类型, "字段名")` 给位偏移，`@offsetOf` 给字节偏移（packed 结构里常常都是 0）。
//  - `@bitCast` 要求两边**大小完全相同**，是重新解释同一串位而非数值转换（数值转换是 `@intCast` 那类）；0.17 按「逻辑位」解释：最低位在前、数组第一个元素在前，与端序无关。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

const BitField = packed struct {
    a: u3,
    b: u3,
    // TODO: u4 让总位宽变成 10 位（@sizeOf 不再是 1）。请改成 u2。
    c: u4,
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
