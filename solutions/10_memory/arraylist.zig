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

const std = @import("std");

test "ArrayList unmanaged API" {
    const gpa = std.testing.allocator;

    var list: std.ArrayList(i32) = .empty;
    defer list.deinit(gpa);

    try list.append(gpa, 42);
    try list.appendSlice(gpa, &.{ 1, 2, 3 });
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
