//! 08_optionals_errors / optionals_basic：可选类型 `?T`。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - `?T` 的值要么是 `T`，要么是 `null`。
//!   - `x.?` 只在确定非空时使用；对 `null` 解包会运行时 panic
//!     `attempt to use null value`。
//!   - 安全写法：`maybe orelse 0` 提供回退值，或者 `if (maybe) |v| ... else ...`。
//!   - 想修改原值用指针捕获 `if (maybe) |*p| p.* += 1`。
//!   - `@typeInfo(?u32).optional.child == u32` 可得子类型（编译期）。
//!
//! 修复要点：把 `maybe.?` 改成 `maybe orelse 0`。

const std = @import("std");

test "可选值的安全解包" {
    var maybe: ?u32 = null;
    _ = &maybe;

    const value = maybe orelse 0;
    try std.testing.expectEqual(@as(u32, 0), value);
}

test "if 捕获与 orelse" {
    var maybe: ?u32 = null;
    _ = &maybe;

    // orelse 给回退值
    try std.testing.expectEqual(@as(u32, 7), maybe orelse 7);

    if (maybe) |v| {
        _ = v;
        return error.TestUnexpectedResult;
    } else {
        try std.testing.expect(maybe == null);
    }

    maybe = 5;
    try std.testing.expect(maybe != null);
    try std.testing.expectEqual(@as(u32, 5), maybe orelse 0);
    if (maybe) |v| {
        try std.testing.expectEqual(@as(u32, 5), v);
    } else {
        return error.TestUnexpectedResult;
    }
}

test "指针捕获修改原值" {
    var maybe: ?u32 = 5;
    _ = &maybe;
    if (maybe) |*p| p.* += 1;
    try std.testing.expectEqual(@as(u32, 6), maybe.?);
    maybe = null;
    try std.testing.expect(maybe == null);
}

test "编译期 optional 子类型" {
    try std.testing.expect(@typeInfo(?u32).optional.child == u32);
    try std.testing.expect(@typeInfo(?u32).optional.child != u64);
}
