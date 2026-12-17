//! 练习 pointers_many_align：多项指针 [*]T、指针算术、地址互转与对齐
//
// 任务说明：
//  wordAt() 把一个 1 字节对齐的指针转成 4 字节对齐的指针，
//  模板用的是 `@ptrCast`，编译报
//      @ptrCast increases pointer alignment ... use @alignCast
//  `@ptrCast` 只能改子类型/常量性，不能在不做断言的情况下提高对齐；
//  请改用 `@alignCast(unaligned)`（表示“我保证底层内存真的按 4 字节对齐”）。
//
// 要点：
//  - 多项指针 `[*]T` 支持 `p + n`、`p - n`、`p[i]` 和 `p[a..b]` 切片化。
//  - `@intFromPtr(p)` 得到 usize，`@ptrFromInt(addr)` 还原指针；
//    0 地址需要 `*allowzero T` 才允许。
//
// 修好后运行：
//     zig test exercises/06_pointers/many_align.zig

// 知识铺垫（开始练习前先读）
// 操作一段连续内存（缓冲区、数组尾部）时，需要一种“知道从哪开始、但长度不定”的指针，这就是多项指针 `[*]T`，它能加减偏移、按下标取元素、切出带长度的切片。另一方面，硬件对数据地址有对齐要求；把一个只保证 1 字节对齐的指针当成 4 字节对齐来用，是向编译器做额外承诺，所以要专门的转换内建函数来“签字画押”，并在安全检查里验证。
//
// 基本示例：
//   const arr = [_]i32{ 10, 20, 30 };
//   const p: [*]const i32 = &arr; // 多项指针：指向连续元素
//   const second = p[1];          // 20
//   var bytes: [8]u8 align(4) = .{ 0x11, 0x22, 0x33, 0x44, 0, 0, 0, 0 };
//   const unaligned: *align(1) const u8 = &bytes[0];
//   const aligned: *align(4) const u8 = @alignCast(unaligned); // 提高对齐保证
//
// 要点：
//  - `[*]T` 指向一串连续的 T：支持 `p + n`、`p - n`、`p[i]`，也能用 `p[a..b]` 切出带长度的切片。
//  - `*align(N) T` 承诺“地址是 N 的倍数”；普通 `*T` 的默认对齐就是 `@alignOf(T)`。
//  - `@ptrCast` 只改指针的子类型和常量性；如果目标的对齐要求比原来高，编译器会阻止并要求用专门的对齐转换内建来显式确认，它在有安全检查的构建里会校验地址确实对齐。
//  - `@intFromPtr(p)` 把指针变成 `usize` 地址，`@ptrFromInt(addr)` 反向还原；地址 0 不是合法指针，要写成 `*allowzero` 才允许表示。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

fn wordAt(bytes: [*]const u8) *align(4) const u8 {
    const unaligned: *align(1) const u8 = &bytes[0];
    // bug：@ptrCast 把对齐从 1 提高到 4（编译报错），这里应该用 @alignCast
    const aligned: *align(4) const u8 = @ptrCast(unaligned);
    return aligned;
}

test "对齐与 @alignCast" {
    var bytes: [8]u8 align(4) = .{ 0x11, 0x22, 0x33, 0x44, 0, 0, 0, 0 };
    const p = wordAt(&bytes);
    try std.testing.expectEqual(@as(u8, 0x11), p.*);
    try std.testing.expectEqual(@as(usize, 0), @intFromPtr(p) % 4);
}

test "多项指针与指针算术" {
    const arr = [_]i32{ 10, 20, 30, 40 };
    const many: [*]const i32 = &arr;
    try std.testing.expectEqual(@as(i32, 20), (many + 1)[0]);
    try std.testing.expectEqual(@as(i32, 30), many[2]);

    // 切片化：得到 []const i32
    const tail = many[2..arr.len];
    try std.testing.expectEqual(@as(usize, 2), tail.len);
    try std.testing.expectEqual(@as(i32, 40), tail[1]);
}

test "地址与指针互转、@allowzero" {
    var value: i32 = 9;
    const addr: usize = @intFromPtr(&value);
    const back: *i32 = @ptrFromInt(addr);
    back.* = 10;
    try std.testing.expectEqual(@as(i32, 10), value);

    // 地址 0 不是合法指针，除非显式写 *allowzero
    const zero: *allowzero const u8 = @ptrFromInt(0);
    try std.testing.expectEqual(@as(usize, 0), @intFromPtr(zero));
}
