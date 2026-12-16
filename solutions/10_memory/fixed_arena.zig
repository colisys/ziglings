//! 10_memory/fixed_arena.zig — FixedBufferAllocator 与 ArenaAllocator
//
// 学习目标：
// 1. `FixedBufferAllocator.init(&buffer)` 从一块固定大小的栈缓冲区里分配；
//    内存不够时 `alloc` 返回 `error.OutOfMemory`（不会崩溃、不会向系统申请）。
// 2. `ArenaAllocator.init(backing)` 从后备分配器批量取内存；
//    所有小分配都从 arena 里切，最后必须 `defer arena.deinit();` **一次性**归还。
// 3. 漏掉 `arena.deinit()` 时，后备的 `std.testing.allocator` 会报告泄漏，
//    `zig test` 退出码 1。

const std = @import("std");

test "FixedBufferAllocator" {
    var buffer: [64]u8 = undefined;
    var fba = std.heap.FixedBufferAllocator.init(&buffer);
    const alloc = fba.allocator();

    const buf = try alloc.alloc(u8, 32);
    @memset(buf, 'a');
    try std.testing.expectEqual(@as(usize, 32), buf.len);
    try std.testing.expectEqual(@as(u8, 'a'), buf[31]);

    // 固定缓冲区不够时返回 error.OutOfMemory
    try std.testing.expectError(error.OutOfMemory, alloc.alloc(u8, 1024));
}

test "ArenaAllocator" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit(); // 一次性把整块内存归还给后备分配器

    const alloc = arena.allocator();

    const nums = try alloc.alloc(u32, 4);
    @memset(nums, 9);
    try std.testing.expectEqual(@as(u32, 9), nums[3]);

    const copy = try alloc.dupe(u8, "hello");
    try std.testing.expectEqualStrings("hello", copy);

    // 同一块内存可以在 arena 生命周期内连续分配很多次，无需逐个 free
    const more = try alloc.alloc(u8, 128);
    @memset(more, 'z');
    try std.testing.expectEqual(@as(u8, 'z'), more[127]);
}
