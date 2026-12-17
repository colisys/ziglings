//! 练习 slices_sentinel：哨兵数组 [N:0]T、哨兵切片 [:0]T
//
// 任务说明：
//  cString() 想返回 buf 前 len 个字节组成的“以 0 结尾”的切片，
//  但模板写的是 `return buf[0..len];`，类型是 `[]u8`，
//  与返回类型 `[:0]u8` 不匹配，编译报
//      expected type '[:0]u8', found '[]u8'（或 destination pointer requires '0' sentinel）
//  请改成 `buf[0..len :0]`：它表示“在索引 len 处放哨兵 0”，
//  并且会在运行时检查 buf[len] 是否真的是 0。
//
// 要点：
//  - 哨兵值不算进 len：`s.len == 2`，`s[s.len]`（即 s[2]）就是那个 0。
//  - 字符串字面量类型是 `*const [N:0]u8`，可以直接赋给 `[:0]const u8`。
//
// 修好后运行：
//     zig test exercises/06_pointers/slice_sentinel.zig

// 知识铺垫（开始练习前先读）
// C 风格的字符串靠“末尾那个 0”来标记结束，而 Zig 的切片默认靠长度知道多长。有时要把数据交给期待 0 结尾的接口，就需要一种“既知道多长，又保证后面紧跟着一个 0”的切片。哨兵值就是那个不算进长度、紧跟有效数据的结束标记；把这种保证写进类型，编译器才能真正替你把关。
//
// 基本示例：
//   var buf = [_]u8{ 'h', 'i', 0, 'x' };
//   const s: [:0]u8 = buf[0..2 :0]; // len == 2，s[2] 是哨兵 0
//   const arr: [3:0]u8 = .{ 'a', 'b', 'c' }; // len == 3，arr[3] == 0
//
// 要点：
//  - `[:0]T` 是哨兵切片：`len` 只算有效元素，`s[s.len]` 就是那个哨兵 0（可以读到，但不计入长度）。
//  - `[N:0]T` 是哨兵数组，类似地 `arr.len` 是 N，`arr[N]` 是哨兵。
//  - 普通切片 `[]T` 没有“索引 len 处是 0”的保证，所以不能自动变成 `[:0]T`；切片语法里上界之后还能附带一段哨兵说明，运行时安全检查会验证该位置真的是哨兵值。
//  - 字符串字面量自带 0 哨兵（类型是 `*const [N:0]u8`），可以直接赋给 `[:0]const u8`，这正是字符串能和 C 接口互操作的原因。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

/// 返回 buf 前 len 个字节的哨兵切片（bug：缺少 :0 哨兵说明）
fn cString(buf: []u8, len: usize) [:0]u8 {
    return buf[0..len];
}

test "带哨兵的切片" {
    var buf = [_]u8{ 'h', 'i', 0, 'x' };
    var len: usize = 2;
    _ = &len; // 让 len 保持为运行时值，哨兵检查发生在运行期

    const s = cString(&buf, len);
    try std.testing.expectEqual(@as(usize, 2), s.len); // 哨兵不算进 len
    try std.testing.expectEqual(@as(u8, 'h'), s[0]);
    try std.testing.expectEqual(@as(u8, 0), s[s.len]); // s[2] 就是哨兵
    try std.testing.expectEqual(@as(u8, 0), buf[len]);
}

test "字符串字面量与哨兵数组" {
    // "hello" 的类型是 *const [5:0]u8，可直接赋给 [:0]const u8
    const greeting: [:0]const u8 = "hello";
    try std.testing.expectEqual(@as(usize, 5), greeting.len);
    try std.testing.expectEqual(@as(u8, 0), greeting[5]);
    try std.testing.expectEqualStrings("hello", greeting);

    // [3:0]u8 是带 0 哨兵的数组，哨兵元素不在 len 内
    const arr: [3:0]u8 = .{ 'a', 'b', 'c' };
    try std.testing.expectEqual(@as(usize, 3), arr.len);
    try std.testing.expectEqual(@as(u8, 0), arr[3]);
}
