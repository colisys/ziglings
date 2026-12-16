//! 练习 pointers_basic：取地址 &、解引用 .*、通过指针修改值与 *const T（参考答案）
const std = @import("std");

/// 给 ptr 指向的整数加 1：修改的是 ptr.*，不是指针本身
fn bump(ptr: *i32) void {
    const p = ptr;
    p.* = p.* + 1;
}

/// 通过 *const T 只读访问，不能通过它修改值
fn readOnly(ptr: *const i32) i32 {
    return ptr.*;
}

test "通过指针修改值" {
    var x: i32 = 666;
    bump(&x);
    try std.testing.expectEqual(@as(i32, 667), x);
    try std.testing.expectEqual(@as(i32, 667), readOnly(&x));
}

test "可变指针与只读指针的类型" {
    var n: i32 = 1;
    const mutable_ptr = &n;
    try std.testing.expect(@TypeOf(mutable_ptr) == *i32);

    // 指针本身是 const，但它指向的值可以改
    mutable_ptr.* = 5;
    try std.testing.expectEqual(@as(i32, 5), n);

    const c: i32 = 7;
    try std.testing.expect(@TypeOf(&c) == *const i32);
    try std.testing.expectEqual(@as(i32, 7), readOnly(&c));
}
