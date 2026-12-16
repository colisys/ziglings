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
//! 修复要点：删掉 `@sizeOf(Handle)` 那两行；给 `Handle` 加上 `release` 并调用它。

const std = @import("std");

const Handle = opaque {
    pub fn release(h: *@This()) void {
        _ = h;
    }
};

fn useHandle(h: *Handle) void {
    // opaque 不能按值传递，只能传指针
    _ = h;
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
    h.release();

    // 可选指针也是常见的句柄写法
    const maybe: ?*Handle = null;
    try std.testing.expect(maybe == null);
}
