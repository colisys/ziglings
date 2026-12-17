//! 练习 slices_basic：切片 []T 的创建、len/ptr、共享内存与已知长度切片
//
// 任务说明：
//  lastTwo() 想返回 array 的最后两个元素（索引 2 和 3），
//  但模板写成了 `array[2..5]`，编译报
//      end index 5 out of bounds for array of length 4
//  切片是左闭右开区间 [start..end)，end 不能超过数组长度，请修正边界。
//
// 要点：
//  - 切片 `[]T` = 指针 + 长度，`slice.ptr` 是底层多项指针 `[*]T`。
//  - 切片与原数组共享内存：改切片元素就是改原数组。
//  - 0.17 里长度编译期已知的切片可以直接 `slice.*` 变数组，
//    或赋给 `*const [N]T`。
//
// 修好后运行：
//     zig test exercises/06_pointers/slice_basic.zig

// 知识铺垫（开始练习前先读）
// 程序常常只关心数组的一部分，比如最后两个元素、去掉开头之后的尾部。Zig 用切片 `[]T` 表示“一段连续元素”，它是一个指针加一个长度，**不复制数据**，和原数组共享同一块内存。使用切片最关键的心智模型是下标区间：Zig 和多数语言一样是“含起点、不含终点”，右边界不能超过数组长度。
//
// 基本示例：
//   var arr = [_]i32{ 1, 2, 3, 4 };
//   const s: []i32 = arr[2..4]; // { 3, 4 }，与原数组共享内存
//   s[0] = 30;                  // arr[2] 也变成 30
//   const tail = arr[2..];      // 到末尾，len == 2
//
// 要点：
//  - `array[start..end]` 是左闭右开：取到 `start` 到 `end - 1`；`end` 等于数组长度就正好取到最后一个元素，**超过数组长度就报越界**。
//  - `array[2..]` 省略上界表示“从 2 一直到末尾”；`slice.len` 是元素个数，`slice.ptr` 是底层多项指针。
//  - 切片与原数组共享内存：写 `slice[i]` 就是改原数组对应位置。
//  - 长度在编译期已知的切片可以直接 `slice.*` 变回数组，也能赋给 `*const [N]T`；顺便记住 `&.{ ... }` 能创建匿名数组字面量再退成切片。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

/// 返回 array 的最后两个元素（bug：右边界写成了 5，数组长度只有 4）
fn lastTwo(array: *[4]i32) []i32 {
    return array[2..5];
}

test "切片共享内存" {
    var array = [_]i32{ 1, 2, 3, 4 };
    const slice = lastTwo(&array);
    try std.testing.expectEqual(@as(usize, 2), slice.len);
    try std.testing.expectEqual(@as(i32, 3), slice[0]);
    try std.testing.expectEqual(@as(i32, 4), slice[1]);

    // 改切片 == 改原数组
    slice[0] = 30;
    slice[1] = 40;
    try std.testing.expectEqual(@as(i32, 30), array[2]);
    try std.testing.expectEqual(@as(i32, 40), array[3]);

    // slice.ptr 指向 array[2]
    try std.testing.expectEqual(@as(usize, @intFromPtr(&array[2])), @intFromPtr(slice.ptr));
}

test "省略上界的切片语法" {
    var array = [_]i32{ 5, 6, 7, 8 };
    const tail = array[2..];
    try std.testing.expectEqual(@as(usize, 2), tail.len);
    try std.testing.expectEqual(@as(i32, 7), tail[0]);
}

test "已知长度切片转数组" {
    const known: []const u16 = &.{ 1, 2, 3 };
    const arr: [3]u16 = known.*; // 长度编译期已知，可以直接 .* 得到数组
    try std.testing.expectEqual(@as(u16, 2), arr[1]);

    const ptr: *const [3]u16 = known;
    try std.testing.expectEqual(@as(u16, 3), ptr[2]);
}
