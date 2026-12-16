//! 09_comptime/cast_bitcast_ptr.zig — @bitCast 的 0.17 语义与 @ptrCast 替代方案
//
// 学习目标：
// 1. 0.17 的 `@bitCast` 按**逻辑位**重新解释：整数从最低有效位开始，
//    数组/向量从第一个元素开始依次串接，与端序无关。
//    所以 `@as(u32, @bitCast([4]u8{1,2,3,4})) == 0x04030201`。
// 2. `@bitCast` 不再支持 `extern struct` / `extern union`。
// 3. type punning 的正规写法：对齐的 `@ptrCast`，或者
//    `std.mem.toBytes` + `std.mem.readInt`（显式端序，跨平台可靠）。

const std = @import("std");
const builtin = @import("builtin");

const Packet = extern struct {
    a: u16,
    b: u16,
};

// 用字节视图 + 显式端序读取，替代 extern struct 的 @bitCast
fn packetToU32(packet: Packet) u32 {
    const raw: [4]u8 = std.mem.toBytes(packet);
    return std.mem.readInt(u32, &raw, .little);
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
