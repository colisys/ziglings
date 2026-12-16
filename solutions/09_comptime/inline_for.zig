//! 09_comptime/inline_for.zig — inline for / inline while（编译期展开循环）
//
// 学习目标：
// 1. 普通 `for` 是**运行时**循环；一旦循环变量要参与类型层面的操作
//    （`@sizeOf(T)`、`@typeName(T)`、按类型 `switch` 等），就必须用 `inline for`，
//    让编译器把循环体按编译期索引逐次展开。
// 2. `inline while` 配合 `comptime var` 同样可以在编译期循环。

const std = @import("std");

test "inline for over types" {
    const types = [_]type{ u8, u16, u32 };
    var sum: usize = 0;

    // inline for 让 T 在每次展开时都是编译期已知的类型
    inline for (types) |T| {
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
