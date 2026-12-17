//! 09_comptime/inline_for.zig — inline for / inline while（编译期展开循环）
//
// 学习目标：
// 1. 普通 `for` 是**运行时**循环；一旦循环变量要参与类型层面的操作
//    （`@sizeOf(T)`、`@typeName(T)`、按类型 `switch` 等），就必须用 `inline for`，
//    让编译器把循环体按编译期索引逐次展开。
// 2. `inline while` 配合 `comptime var` 同样可以在编译期循环。
//
// 任务：
// 下面的 `for (types) |T|` 是运行时循环，而 `@sizeOf(T)` 要求 T 编译期已知，
// 编译会报：values of type 'type' must be comptime-known, but index value is runtime-known。
// 请把这一处 `for` 改成 `inline for`（另一个测试里的 `inline while` 已经是正确写法，可参考）。

// 知识铺垫（开始练习前先读）
// 既然“类型”只存在于编译阶段，那么“遍历一堆类型”这种动作也只能在编译阶段做完。可普通的 `for` 是运行时循环，它的循环变量要到程序跑起来才有值，装不下类型。`inline for` 就是给这类场景准备的：它让编译器把循环体按每次迭代复制展开。
//
// 基本示例：
//   const types = [_]type{ u8, u16, u32 };
//   var total: usize = 0;
//   inline for (types) |T| {
//       total += @sizeOf(T); // T 每次展开都是编译期已知类型
//   }
//   // total == 1 + 2 + 4 == 7
//
// 要点：
//  - 普通 `for`/`while` 是运行时循环，循环变量的值运行时才确定；`inline for`/`inline while` 让编译期把循环逐次展开，每次迭代都是一个独立的编译期上下文。
//  - 只有涉及“属于类型世界”的操作（`@sizeOf(T)`、`@typeName(T)`、按类型 `switch`、把 T 当类型用）时才需要 `inline`；纯粹累加数字的循环用普通 `for` 更清楚、也不吃亏。
//  - `inline while` 通常配一个 `comptime var` 的循环变量；如果循环变量本身是运行时变量，`inline while` 就退化回普通循环。
//  - 常见误解：以为 `inline for` 只是性能优化。它首先要解决的是“这段代码能不能通过编译期类型检查”，性能反而是顺带的好处。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

test "inline for over types" {
    const types = [_]type{ u8, u16, u32 };
    var sum: usize = 0;

    // 错误：运行时 for 遍历 type 数组，循环变量 T 是 runtime-known，无法用于 @sizeOf
    for (types) |T| {
        sum += @sizeOf(T);
    }
    try std.testing.expectEqual(@as(usize, 7), sum); // 1 + 2 + 4
}

test "inline while with comptime var" {
    // 正确示范：comptime var 作为循环变量 + inline while 在编译期展开
    comptime var i: usize = 0;
    var total: usize = 0;
    inline while (i < 4) : (i += 1) {
        total += i;
    }
    try std.testing.expectEqual(@as(usize, 6), total); // 0 + 1 + 2 + 3
}

test "inline for with comptime index" {
    // inline for 也能遍历编译期范围，i 是 comptime 值
    var names: usize = 0;
    inline for (0..3) |idx| {
        if (idx == 2) names += @typeName(@TypeOf(idx)).len;
    }
    try std.testing.expect(names > 0);
}
