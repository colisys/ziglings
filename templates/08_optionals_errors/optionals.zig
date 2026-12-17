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
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 一个值有时就是「没有」：查不到、还没配置、接口返回空。C 时代习惯拿特殊值（-1、0、NULL）来表示没有，可这样既容易忘记检查，又可能和真实的值撞车。可选类型 `?T` 把「可能是 T，也可能什么都没有」直接写进类型，于是编译器会提醒你先表态：是给一个回退值，还是分两种情况处理，还是亲口声明「我担保它非空」。
//
// 基本示例：
//   var maybe: ?u32 = null;
//   const v: u32 = maybe orelse 0; // null 时回退为 0
//   maybe = 5;
//   if (maybe) |n| { _ = n; }      // 非空时捕获到 n
//
// 要点：
//  - `?u32` 的值要么是一个 `u32`，要么是 `null`；它是包装后的类型，不能直接当 `u32` 用。
//  - `x.?` 是强制解包「我担保非空」：遇到 `null` 会在运行时安全 panic（`attempt to use null value`），所以它是最后手段而不是默认写法。
//  - `orelse 回退值` 给出替代算式；`if (x) |v| ... else ...` 按有没有值分支；写成 `if (x) |*p|` 时拿到的是原变量地址，要求它是 `var`。
//  - 给 `?T` 直接赋一个 `T` 会自动包装，赋 `null` 就清空；`@typeInfo(?u32).optional.child` 能在编译期拿到去掉可选层后的类型。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

test "可选值的安全解包" {
    var maybe: ?u32 = null;
    _ = &maybe;

    // TODO: `maybe` 现在是 null，直接 `.?` 会运行时 panic。
    // 请改成安全写法，例如 `maybe orelse 0`。
    const value = maybe.?;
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
