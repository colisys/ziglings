//! 练习 pointers_basic：取地址 &、解引用 .*、通过指针修改值与 *const T
//
// 任务说明：
//  bump() 里写的是 `p = p.* + 1;`，即给一个 const 指针重新赋值，
//  编译报 `cannot assign to constant`。指针变量本身不能改，
//  应该修改它指向的值：`p.* = p.* + 1;`。
//
// 要点：
//  - `&x` 得到 `*T`（可变指针），`&const_var` 得到 `*const T`（只读指针）。
//  - `ptr.*` 读取/写入被指向的值；`const ptr` 只表示指针变量本身不可改。
//  - 通过 `*const T` 写 `ptr.* = ...` 是编译错误，只读路径用 readOnly()。
//
// 修好后运行：
//     zig test exercises/06_pointers/basic.zig

// 知识铺垫（开始练习前先读）
// 函数需要修改调用者的变量，或者把大数据交出去而不复制时，就要用指针：它记的是“那个值放在哪里”。`&x` 取得地址，`ptr.*` 表示“它指向的那个值”。初学者最容易混的，是“给指针变量本身赋值”（换成了指向别处）和“给它指向的值赋值”（真的改到了原变量）——看懂等号左边是哪一层，报错就解释得通。
//
// 基本示例：
//   var x: i32 = 5;
//   const p: *i32 = &x; // p 保存 x 的地址
//   p.* = 9;            // 修改 p 指向的值，x 变成 9
//
// 要点：
//  - `&x` 得到指向 x 的指针 `*T`；如果 x 本身是常量，得到的是只读指针 `*const T`。
//  - `ptr.*` 是解引用：读写在它指向的那个值上，可以当左值。
//  - `const ptr = ...` 只限制**指针变量本身**不能被重新赋值；它指向的值仍然可以通过 `ptr.*` 修改（前提是指针类型不是 `*const T`）。
//  - 参数写成 `*const T` 表示“只借用看看、保证不改”；报错 `cannot assign to constant` 时，先问等号左边是指针本身还是它指向的值。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

/// 给 ptr 指向的整数加 1（bug：给 p 本身赋值，应该写 p.* = p.* + 1）
fn bump(ptr: *i32) void {
    const p = ptr;
    p = p.* + 1;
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
    // 注意：对 *const T 写 `p.* = ...` 是编译错误，所以这里只演示读取。
}
