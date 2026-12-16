//! 08_optionals_errors / zero_type：零大小类型 `void`、`struct {}`、`u0`。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - `void` 和空结构体 `struct {}` 都是零大小类型：`@sizeOf == 0`。
//!   - `u0` 也是零大小类型；`i0` 没有意义，0.17 已移除
//!     （编译报 `signed integer cannot have bit width 0`）。
//!   - 0.17 移除了 `void{}`（报 `type 'void' does not support array initialization
//!     syntax`），`void` 的值直接写 `{}`。
//!   - 返回 `void` 的函数不需要 `return`（可以裸 `return;` 或省略）。
//!
//! 修复要点：`const v: void = {};` 与 `var z: u0 = 0;`。

const std = @import("std");

const Empty = struct {};

var counter: u32 = 0;

fn noop() void {
    counter += 1;
}

fn earlyReturn(flag: bool) void {
    if (flag) return;
    counter += 10;
}

test "void 与空结构体都是零大小" {
    const v: void = {};
    _ = v;

    try std.testing.expectEqual(@as(usize, 0), @sizeOf(void));
    try std.testing.expectEqual(@as(usize, 0), @sizeOf(Empty));

    var e: Empty = .{};
    _ = &e;
    try std.testing.expectEqual(@as(usize, 0), @sizeOf(@TypeOf(e)));
}

test "u0 是零大小的无符号整数" {
    var z: u0 = 0;
    _ = &z;
    try std.testing.expectEqual(@as(usize, 0), @sizeOf(u0));
    try std.testing.expectEqual(@as(u0, 0), @as(u0, 0));
}

test "返回 void 的函数" {
    counter = 0;
    noop();
    try std.testing.expectEqual(@as(u32, 1), counter);

    earlyReturn(true);
    try std.testing.expectEqual(@as(u32, 1), counter);

    earlyReturn(false);
    try std.testing.expectEqual(@as(u32, 11), counter);
}
