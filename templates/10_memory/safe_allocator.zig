//! 10_memory/safe_allocator.zig — 0.17 的 SafeAllocator（取代 DebugAllocator）
//
// 学习目标：
// 1. 0.17 用 `std.heap.SafeAllocator` 取代了旧的 `DebugAllocator`：
//    `var safe: std.heap.SafeAllocator = .init(backing_allocator, .{});`
//    （后备分配器必须存在变量里，不能直接传临时值/const。）
// 2. `safe.allocator()` 取出一个 `std.mem.Allocator` 供代码使用。
// 3. `safe.deinit()` 返回**泄漏数量（usize）**，不是枚举值；所以判断泄漏要写
//    `!= 0`，写 `== .leak` 会编译报 `incompatible types: 'usize' and '@EnumLiteral()'`。
// 4. 所有分配都用 `defer allocator.free(...)` 归还时，`deinit()` 返回 0。
//
// 任务：
// 第一个测试把 `deinit()` 的返回值和 `.leak` 比较，编译失败。
// 请改成用 `!= 0` 判断（defer 的顺序已排好：先释放、再检查）。

// 知识铺垫（开始练习前先读）
// 开发时想知道“有没有忘记释放”，最直接的办法是让分配器自己记账：每次分配都记下来，收尾时数一数还有几块没还。Zig 0.17 里这个带监控的分配器叫 `SafeAllocator`（取代了旧名字 `DebugAllocator`），它把“检查内存泄漏”变成换一个分配器就能做到的事。
//
// 基本示例：
//   var safe: std.heap.SafeAllocator = .init(std.heap.page_allocator, .{});
//   defer if (safe.deinit() != 0) @panic("leaked");
//   const alloc = safe.allocator();
//   const buf = try alloc.alloc(u8, 16);
//   defer alloc.free(buf); // LIFO：先 free，再执行 deinit 检查
//
// 要点：
//  - `SafeAllocator` 是一层包装：你给它一个后备分配器，它提供一套自己的分配接口；用 `allocator()` 取出来的那个 `std.mem.Allocator` 才是给普通代码用的。
//  - 后备分配器必须自己**存在于变量里**（不能传临时值或常量）：`SafeAllocator` 内部存着与它关联的状态，需要它活得比自己久。
//  - 它的 `deinit()` 交出的是一个数字——尚未归还的分配数量——而不是布尔值或枚举。判断“有没有泄漏”就要拿这个数字跟零比较。
//  - `defer` 是后进先出的：注册在后面的先执行。所以想让收尾检查看到“全部已归还”，负责释放的那条 `defer` 要注册在检查之后（也就是代码里写在后面）；练习里这个顺序已经排好了。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

test "SafeAllocator tracks leaks" {
    var safe: std.heap.SafeAllocator = .init(std.heap.page_allocator, .{});
    const alloc = safe.allocator();

    // 错误：deinit() 返回 usize（泄漏数量）
    defer if (safe.deinit() == .leak) @panic("leaked memory");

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
