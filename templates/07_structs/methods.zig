//! 07_structs / struct_methods：结构体方法、`@This()` 与指针接收者。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - 结构体里声明的函数（方法）第一个参数习惯叫 `self`。
//!   - `self: @This()` 是**只读副本**：读字段没问题，给字段赋值会报
//!     `cannot assign to constant`（或 `local variable is never mutated`）。
//!   - 要修改实例字段必须用指针接收者 `self: *@This()`，并在 `var` 实例上调用，
//!     Zig 会自动取地址。
//!   - `@This()` 指代当前结构体类型，也可以写成 `const Self = @This();`。
//!
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 把某个类型相关的操作写在类型定义旁边，读代码时一眼就能看到「这个类型能干什么」。Zig 没有 class 和构造函数，但写在结构体里的函数就是方法，第一个参数用来接收被调用的那个实例。问题是：接收者到底拿到的是实例本身，还是一份副本？拿到副本时改字段不会影响调用者，所以 Zig 把这件事写进参数类型，由你选，编译器来保证。
//
// 基本示例：
//   const Counter = struct {
//       value: u32 = 0,
//       pub fn addOne(self: *@This()) void { self.value += 1; }
//   };
//   var c: Counter = .{};
//   c.addOne(); // 调用时自动对 var 实例取地址
//
// 要点：
//  - 写在结构体里的函数就是方法，第一参数习惯叫 `self`，类型用 `@This()` 表示「当前结构体」；要跨文件调用得加 `pub`，`init` 也只是普通函数（习惯写 `Type.init(...)`）。
//  - `self: @This()` 是值接收者，拿到只读副本：读字段没问题，改字段既不影响原实例还可能报 `cannot assign to constant`。
//  - `self: *@This()` 是指针接收者，通过它改字段才会落到原实例上；调用写法不变（`c.grow()`），Zig 会对 `var` 实例自动取地址。
//  - 会改状态的方法只能在 `var` 实例上调用：`const` 实例不可变，编译器不允许从它身上取可变指针。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

const PI: f32 = 3.1415927;

const Circle = struct {
    radius: u32,

    pub fn init(radius: u32) Circle {
        return .{ .radius = radius };
    }

    // TODO: 值接收者不能修改字段，请改成指针接收者 `self: *@This()`
    pub fn grow(self: @This()) void {
        self.radius += 1;
    }

    /// 只读方法：值接收者就够，不会修改实例
    pub fn area(self: @This()) f32 {
        const r: f32 = @floatFromInt(self.radius);
        return r * r * PI;
    }
};

test "指针接收者修改字段" {
    var c = Circle.init(2);
    c.grow();
    try std.testing.expectEqual(@as(u32, 3), c.radius);
    c.grow();
    try std.testing.expectEqual(@as(u32, 4), c.radius);
}

test "只读方法计算面积" {
    const c = Circle.init(3);
    const a = c.area();
    try std.testing.expect(a > 28.2 and a < 28.4);
    try std.testing.expectEqual(@as(usize, 4), @sizeOf(Circle));
}

test "默认字段值构造实例" {
    var c: Circle = .{ .radius = 1 };
    c.grow();
    try std.testing.expectEqual(@as(u32, 2), c.radius);
}
