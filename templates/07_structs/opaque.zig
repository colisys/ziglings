//! 07_structs / opaque_basic：不透明类型 `opaque`。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - `opaque {}` 的大小未知，不能 `@sizeOf`、也不能构造一个值
//!     （编译报 `no size available for uninstantiable type`）。
//!   - opaque 只能通过指针使用：`*Handle`、`?*Handle`。
//!   - opaque 也可以带命名空间声明（`pub fn release(h: *@This()) void`），
//!     像结构体方法一样调用 `h.release()`。
//!   - 编译期判断类型性质用 `@typeInfo(T) == .@"opaque"`（关键字字段要转义）。
//!
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 有些类型你只想让别人拿着、传递和调用上面几个函数，却不希望别人看到或者依赖它内部长什么样——典型例子是系统资源和 C 库给的句柄。`opaque` 就是「存在但内容永远不可见」的类型：编译器不知道它多大，也不允许你造出一个值，于是它只能以指针形式被使用，能用什么就只剩那几个声明的函数。
//
// 基本示例：
//   const Handle = opaque {
//       pub fn release(h: *@This()) void { _ = h; }
//   };
//   var dummy: u8 = 0;
//   const h: *Handle = @ptrCast(&dummy); // opaque 只能通过指针使用
//   h.release();                        // 方法调用与结构体相同
//
// 要点：
//  - `opaque {}` 定义不透明的类型；它的大小在编译期未知，求大小这类操作直接编译失败，也造不出该类型的值。
//  - 它只能通过指针出现：`*Handle`、`?*Handle`；既然从没真正分配过它，把别的东西的地址 `@ptrCast` 过来当句柄用是常见写法。
//  - opaque 也能带命名空间声明：在 `opaque { ... }` 里写 `pub fn`、第一参数用 `*@This()`，就能像结构体方法那样调用。
//  - `@typeInfo(T)` 能在编译期判断类型性质，`@typeInfo(*Handle).pointer.child` 拿到指针指向的类型；内建函数里带关键字的字段名要写成带引号的 `@"..."` 形式。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

const Handle = opaque {
    // TODO(2): 在这里加上 `pub fn release(h: *@This()) void { ... }`
};

fn useHandle(h: *Handle) void {
    // opaque 不能按值传递，只能传指针
    _ = h;
}

test "opaque 不能求大小" {
    // TODO(1): 下面两行编译报 `no size available for uninstantiable type`。
    // opaque 类型没有已知大小、也没有可构造的字面量，请直接删掉它们。
    const n = @sizeOf(Handle);
    try std.testing.expectEqual(@as(usize, 0), n);
}

test "opaque 在编译期可判断类型" {
    try std.testing.expect(@typeInfo(Handle) == .@"opaque");
    try std.testing.expect(@typeInfo(*Handle).pointer.child == Handle);
    try std.testing.expect(@typeInfo(*Handle).pointer.size == .one);
    try std.testing.expect(@sizeOf(*Handle) == @sizeOf(usize));
}

test "opaque 只能通过指针传递" {
    var dummy: u8 = 0;
    const h: *Handle = @ptrCast(&dummy);
    useHandle(h);

    // TODO(2): 给 opaque 加上 release 之后，把下面这行解开注释
    // h.release();

    // 可选指针也是常见的句柄写法
    const maybe: ?*Handle = null;
    try std.testing.expect(maybe == null);
}
