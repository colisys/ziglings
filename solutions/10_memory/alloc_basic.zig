//! 10_memory/alloc_basic.zig — 分配器基础：alloc / free / defer / 泄漏检测
//
// 学习目标：
// 1. `allocator.alloc(T, n)` 返回 `[]T`，必须用**同一个分配器**的 `free` 释放。
// 2. `defer gpa.free(slice);` 保证任何返回路径都会释放内存。
// 3. `std.testing.allocator` 会自动记录泄漏：只要忘记释放，即使所有断言都通过，
//    `zig test` 也会报 `1 tests leaked memory` 并以退出码 1 失败。
// 4. `@memset` 填充、`@memcpy` 复制（要求等长且不重叠）。

const std = @import("std");

test "alloc and free" {
    const gpa = std.testing.allocator;

    const bytes = try gpa.alloc(u8, 8);
    defer gpa.free(bytes); // 与 alloc 使用同一个分配器释放

    try std.testing.expectEqual(@as(usize, 8), bytes.len);

    @memset(bytes, 0x7a);
    try std.testing.expectEqual(@as(u8, 0x7a), bytes[7]);
}

test "alloc, memcpy, defer" {
    const gpa = std.testing.allocator;

    const text = try gpa.alloc(u8, 4);
    defer gpa.free(text); // 正确示范：defer 保证释放

    @memcpy(text, "zig!");
    try std.testing.expectEqualStrings("zig!", text);

    // 单个值用 create / destroy 配对
    const one = try gpa.create(u32);
    defer gpa.destroy(one);
    one.* = 42;
    try std.testing.expectEqual(@as(u32, 42), one.*);
}
