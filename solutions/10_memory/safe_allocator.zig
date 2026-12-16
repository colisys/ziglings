//! 10_memory/safe_allocator.zig — 0.17 的 SafeAllocator（取代 DebugAllocator）
//
// 学习目标：
// 1. 0.17 用 `std.heap.SafeAllocator` 取代了旧的 `DebugAllocator`：
//    `var safe: std.heap.SafeAllocator = .init(backing_allocator, .{});`
//    （后备分配器必须存在变量里，不能直接传临时值/const。）
// 2. `safe.allocator()` 取出一个 `std.mem.Allocator` 供代码使用。
// 3. `safe.deinit()` 返回**泄漏数量（usize）**，不是枚举值；判断泄漏要写 `!= 0`。
// 4. 所有分配都用 `defer allocator.free(...)` 归还时，`deinit()` 返回 0。

const std = @import("std");

test "SafeAllocator tracks leaks" {
    var safe: std.heap.SafeAllocator = .init(std.heap.page_allocator, .{});
    const alloc = safe.allocator();

    // deinit() 返回泄漏数量，非 0 就是有泄漏
    defer if (safe.deinit() != 0) @panic("leaked memory");

    // defer 是 LIFO：这里注册的 free 会先执行，然后才是上面的 deinit 检查
    const buf = try alloc.alloc(u8, 16);
    defer alloc.free(buf);

    @memset(buf, 0x11);
    try std.testing.expectEqual(@as(u8, 0x11), buf[15]);
}

test "SafeAllocator returns zero when everything is freed" {
    var safe: std.heap.SafeAllocator = .init(std.heap.page_allocator, .{});
    const alloc = safe.allocator();

    const buf = try alloc.alloc(u32, 4);
    @memset(buf, 7);
    try std.testing.expectEqual(@as(u32, 7), buf[3]);

    alloc.free(buf);

    // 全部归还后 deinit() 的返回值是 0（usize）
    try std.testing.expectEqual(@as(usize, 0), safe.deinit());
}
