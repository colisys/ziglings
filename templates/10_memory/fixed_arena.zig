//! 10_memory/fixed_arena.zig — FixedBufferAllocator 与 ArenaAllocator
//
// 学习目标：
// 1. `FixedBufferAllocator.init(&buffer)` 从一块固定大小的栈缓冲区里分配；
//    内存不够时 `alloc` 返回 `error.OutOfMemory`（不会崩溃、不会向系统申请）。
// 2. `ArenaAllocator.init(backing)` 从后备分配器批量取内存；
//    所有小分配都从 arena 里切，最后必须 `defer arena.deinit();` **一次性**归还。
// 3. 漏掉 `arena.deinit()` 时，后备的 `std.testing.allocator` 会报告泄漏，
//    `zig test` 退出码 1。
//
// 任务：
// 第二个测试里忘记了 `defer arena.deinit();`，请补上。

// 知识铺垫（开始练习前先读）
// 有两种常见需求会让“每分配一次就配一次释放”变得很麻烦：一是“这一阶段产生的一堆小对象，等阶段结束一起扔掉”；二是“内存有限，只能用一块事先准备好的缓冲”。Zig 为此提供两种内置分配器：固定缓冲区分配器（从一块现成内存里切）和竞技场（把许多小块拼在一张大单上）。
//
// 基本示例：
//   var buf: [64]u8 = undefined;
//   var fba = std.heap.FixedBufferAllocator.init(&buf);
//   const a1 = fba.allocator(); // 从栈缓冲区切，无需 free
//   var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
//   defer arena.deinit();       // 一次性把整块内存归还后备分配器
//   const a2 = arena.allocator();
//
// 要点：
//  - `FixedBufferAllocator` 从你给的栈上缓冲区里切，内存不够就返回 `error.OutOfMemory`，不会崩溃也不会去问操作系统；因为没有向外借，所以它没有需要归还的动作。
//  - `ArenaAllocator` 从**后备分配器**那里批量借内存，再把小块分配摊在上面。对后备分配器来说，那一整笔账必须还——所以要有一个“整块归还”的动作，且只做一次。
//  - arena 的那些小分配不需要（也不应该）逐个 `free`；反过来说，漏掉整块归还时，后备的 `std.testing.allocator` 会把它记成泄漏。
//  - 同一个“内存从哪来”的问题，两种分配器的责任不一样：一个要你提供缓冲、不负责释放；一个要你给后备分配器、必须收尾。读练习时先分清是哪一种。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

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
    // TODO: 错误：缺少一次性释放，导致测试结束报 leaked memory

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
