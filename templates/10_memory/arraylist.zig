//! 10_memory/arraylist.zig — 0.17 的无管理 std.ArrayList(T)
//
// 学习目标：
// 1. 0.17 的 `std.ArrayList(T)` **不再保存 allocator**：用 `.empty` 初始化，
//    每个需要分配的操作都把 `gpa` 作为参数传进去。
//    （旧的 `std.ArrayList(T).init(gpa)` / `list.append(x)` / `list.deinit()` 已移除。）
// 2. 常用操作：`append(gpa, x)`、`appendSlice(gpa, items)`、`pop()` -> `?T`、
//    `last()` -> `?T`、`lastPtr()` -> `?*T`、`deinit(gpa)`、`items` 取切片。
// 3. 固定缓冲区版本：`var list: std.ArrayList(u8) = .initBuffer(&buf);`
//    配合 `appendBounded` / `appendSliceBounded`，不碰分配器，内存不足返回错误。
//
// 任务：
// 第一个测试沿用了旧的管理式 API，0.17 编译报
// `struct 'array_list.Aligned(i32,null)' has no member named 'init'`。
// 请迁移成 `.empty` 初始化，并把 `gpa` 传给 append / appendSlice / deinit。

// 知识铺垫（开始练习前先读）
// 数组的长度在编译期就定死了，可程序运行时常常要往里加东西。`ArrayList` 就是这样一个可增长的列表：它记着容量和长度，必要时向分配器要一块更大的内存、把旧内容搬过去。0.17 的 `std.ArrayList(T)` 刻意不保存分配器——分配器得在每次操作时传进来，这样“谁在什么时候用了哪个分配器”在调用点上一眼可见。
//
// 基本示例：
//   const gpa = std.testing.allocator;
//   var list: std.ArrayList(i32) = .empty; // 0.17 不保存 allocator
//   defer list.deinit(gpa);
//   try list.append(gpa, 42); // 分配器显式传入
//   const first = list.items[0]; // 42
//
// 要点：
//  - `std.ArrayList(T)` 是**无管理**的容器：它本身不记得自己用哪个分配器，所以初始化不需要参数，而是从一个“空列表”的起始状态开始。
//  - 凡是会分配或释放的方法（追加、清空、释放）都把分配器作为参数接收。看着啰嗦，好处是：只看调用点就知道这次操作会用哪个分配器、失败时怎么报错。
//  - `items` 是当前有效元素的切片，`len` 就是它的长度；`pop()` 与 `last()` 返回可选值（空的时候是 `null`），要原地改元素得拿 `lastPtr()` 那种返回指针的版本。
//  - 动态列表不一定非要在堆上：还有一个“固定缓冲”版本，建列表时传进一块缓冲，追加时不会去分配，缓冲满了才报错——和上一题的固定缓冲分配器是同一家族的思想。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

test "ArrayList unmanaged API" {
    const gpa = std.testing.allocator;

    // 错误：0.17 的 std.ArrayList(i32) 是无管理的，没有 .init(gpa)
    var list = std.ArrayList(i32).init(gpa);
    defer list.deinit();

    try list.append(42);
    try list.appendSlice(&.{ 1, 2, 3 });
    try std.testing.expectEqual(@as(usize, 4), list.items.len);
    try std.testing.expectEqualSlices(i32, &.{ 42, 1, 2, 3 }, list.items);

    // pop 返回 ?T
    const popped = list.pop();
    try std.testing.expectEqual(@as(?i32, 3), popped);

    // last 返回 ?T，lastPtr 返回 ?*T（可以原地修改）
    try std.testing.expectEqual(@as(?i32, 2), list.last());
    if (list.lastPtr()) |last_ptr| last_ptr.* = 20;
    try std.testing.expectEqual(@as(?i32, 20), list.last());
    try std.testing.expectEqual(@as(usize, 3), list.items.len);
}

test "ArrayList with fixed buffer" {
    var buf: [8]u8 = undefined;
    var list: std.ArrayList(u8) = .initBuffer(&buf);

    try list.appendBounded('a');
    try list.appendSliceBounded("bc");
    try std.testing.expectEqualStrings("abc", list.items);
}
