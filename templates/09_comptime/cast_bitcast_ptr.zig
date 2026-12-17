//! 09_comptime/cast_bitcast_ptr.zig — @bitCast 的 0.17 语义与 @ptrCast 替代方案
//
// 学习目标：
// 1. 0.17 的 `@bitCast` 按**逻辑位**重新解释：整数从最低有效位开始，
//    数组/向量从第一个元素开始依次串接，与端序无关。
//    所以 `@as(u32, @bitCast([4]u8{1,2,3,4})) == 0x04030201`。
// 2. `@bitCast` 不再支持 `extern struct` / `extern union`，会报
//    `cannot @bitCast from 'Packet'`。
// 3. type punning 的正规写法：对齐的 `@ptrCast`，或者
//    `std.mem.toBytes` + `std.mem.readInt`（显式端序，跨平台可靠）。
//
// 任务：
// 下面的 `packetToU32` 对 `extern struct` 用了 `@bitCast`。
// 请改用 `std.mem.toBytes` + `std.mem.readInt(..., .little)` 得到小端视图。

// 知识铺垫（开始练习前先读）
// 有时内存里本来就是“几块字节”，你想按另一种类型去读它（比如把 4 个字节当一个 `u32`）——这叫 type punning。Zig 不禁止这件事，但它把本该明确的问题摆到明面上：这些位到底是怎么摆的？同一个字节序列，在小端机器和大端机器上读出来的整数并不一样。
//
// 基本示例：
//   const bytes = [4]u8{ 1, 2, 3, 4 };
//   const word: u32 = @bitCast(bytes); // 0x04030201（逻辑位，首字节最低位）
//   const Packet = extern struct { a: u16, b: u16 };
//   const packet = Packet{ .a = 0x1234, .b = 0x5678 };
//   const raw: [4]u8 = std.mem.toBytes(packet);
//   const n = std.mem.readInt(u32, &raw, .little); // 显式指定端序
//
// 要点：
//  - `@bitCast` 的含义是“位不变、重新解释成另一个类型”，要求源和目标大小完全一致；它不是转换数值，而是换一种看法。
//  - 0.17 的 `@bitCast` 只在**逻辑位**层面重排：整数从最低有效位开始、数组或向量从第一个元素开始依次串接，与本机端序无关——所以它适用于数组、向量，而不再接受 `extern struct` / `extern union`。
//  - 想让一段字节有确定的数值含义，就得把端序交代清楚：`std.mem.toBytes` 负责把值摆成字节，`std.mem.readInt` 显式接收 `.little`/`.big` 后读出整数。
//  - 指针路径（`@ptrCast`）也能看同一块内存的另一种视图，但结果跟着本机端序走；而且内存必须真的按目标类型对齐——指针强转不会让内存变得对齐。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");
const builtin = @import("builtin");

const Packet = extern struct {
    a: u16,
    b: u16,
};

// 错误：extern struct 不能 @bitCast
fn packetToU32(packet: Packet) u32 {
    return @bitCast(packet);
}

test "bitCast works on arrays (logical bits)" {
    const bytes = [4]u8{ 1, 2, 3, 4 };
    const word: u32 = @bitCast(bytes);
    try std.testing.expectEqual(@as(u32, 0x04030201), word);

    const two = [2]u8{ 0x34, 0x12 };
    const n: u16 = @bitCast(two);
    try std.testing.expectEqual(@as(u16, 0x1234), n);

    try std.testing.expectEqual(@as(u32, 0x56781234), packetToU32(.{ .a = 0x1234, .b = 0x5678 }));
}

test "extern struct via std.mem and @ptrCast" {
    const packet = Packet{ .a = 0x1234, .b = 0x5678 };

    // 字节视图 + 明确端序
    const raw: [4]u8 = std.mem.toBytes(packet);
    try std.testing.expectEqual(@as(u32, 0x56781234), std.mem.readInt(u32, &raw, .little));

    // 对齐的 extern struct 可以用 @ptrCast 做 type punning（结果依赖本机端序）
    var p: Packet align(4) = .{ .a = 0x1234, .b = 0x5678 };
    _ = &p;
    const ptr: *const u32 = @ptrCast(&p);
    const native: u32 = ptr.*;
    const expected: u32 = if (builtin.cpu.arch.endian() == .little) 0x56781234 else 0x12345678;
    try std.testing.expectEqual(expected, native);
}
