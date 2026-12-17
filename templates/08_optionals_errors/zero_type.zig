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
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 有些类型本身不携带任何信息，比如「没有返回值」的 `void`、只用来做标签的空结构体、只有一个取值的 `u0`。它们占 0 字节，却是类型系统里正式的类型：能当泛型参数、能做编译期判断、能承载方法。Zig 0.17 顺手清掉了这些零大小类型里几处没有意义的写法，让「零大小」这个概念更干净。
//
// 基本示例：
//   const v: void = {};
//   const Empty = struct {};
//   const e: Empty = .{};
//   var z: u0 = 0;
//   // @sizeOf(void)、@sizeOf(Empty)、@sizeOf(u0) 都是 0
//
// 要点：
//  - `void` 只有一个值，写出来就是空花括号 `{}`；旧教程里那种「关键字后面接花括号」的写法在 0.17 已被移除。
//  - `@sizeOf(void)`、`@sizeOf(struct {})`、`@sizeOf(u0)` 都是 0：零大小类型仍有类型身份，可参与编译期判断和泛型，但运行时不占内存。
//  - 整数类型名里的数字是位宽；无符号的 `u0` 表示宽度为 0 的整数（唯一取值是 0），有符号的 `i0` 没有意义，0.17 已禁止。
//  - 返回 `void` 的函数不必写 `return`（走到末尾自动返回），也可以写裸 `return;` 提前退出；空结构体 `struct {}` 则常用作「只作类型标记」的单例，初始化写 `.{ }`。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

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
    // TODO(1): 0.17 移除了 `void{}`，请改成 `{}`
    const v: void = void{};
    _ = v;

    try std.testing.expectEqual(@as(usize, 0), @sizeOf(void));
    try std.testing.expectEqual(@as(usize, 0), @sizeOf(Empty));

    var e: Empty = .{};
    _ = &e;
    try std.testing.expectEqual(@as(usize, 0), @sizeOf(@TypeOf(e)));
}

test "u0 是零大小的无符号整数" {
    // TODO(2): i0 已移除（signed integer cannot have bit width 0），请改成 u0
    var z: i0 = 0;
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
