//! 09_comptime/basics.zig — comptime（编译期求值）基础
//
// 学习目标：
// 1. `comptime` 让表达式在**编译阶段**而不是运行时求值。
// 2. 顶层 `const` 的值如果来自函数调用，该函数会在编译期被完整求值。
// 3. 编译期断言 `comptime std.testing.expect(cond)` 若为假，编译就失败。
// 4. 编译期求值步骤太多时，可用 `@setEvalBranchQuota` 提高配额。

const std = @import("std");

// 这个函数既能在编译期调用，也能在运行期调用。
fn fibonacci(index: u32) u32 {
    if (index < 2) return index;
    return fibonacci(index - 1) + fibonacci(index - 2);
}

// 顶层常量：初始化的表达式在编译期求值。
const fib7: u32 = fibonacci(7);

test "comptime basics" {
    // 编译期断言：条件为假时 zig test 直接编译失败（不会走到运行时）。
    try comptime std.testing.expect(fibonacci(7) == 13);
    try comptime std.testing.expect(@sizeOf(u32) == 4);

    // 顶层常量在编译期就算好了，运行时只读一个常量。
    try std.testing.expectEqual(@as(u32, 13), fib7);

    // 同样的函数也能在运行时调用，结果一致。
    try std.testing.expectEqual(@as(u32, 55), fibonacci(10));

    // 用 comptime 强制某个表达式在编译期求值。
    const v = comptime fibonacci(8);
    try std.testing.expectEqual(@as(u32, 21), v);

    // 编译期循环/递归步骤很多时，提高求值配额（默认只有几百步）。
    @setEvalBranchQuota(10_000);
    try std.testing.expectEqual(@as(u32, 144), comptime fibonacci(12));
}
