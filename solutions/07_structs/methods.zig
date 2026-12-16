//! 07_structs / struct_methods：结构体方法、`@This()` 与指针接收者。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - 结构体里声明的函数（方法）第一个参数习惯叫 `self`。
//!   - `self: @This()` 是只读副本：要修改实例字段必须用指针接收者 `self: *@This()`，
//!     并在 `var` 实例上调用（Zig 会自动取地址）。
//!   - `@This()` 指代当前结构体类型，也可以写成 `const Self = @This();`。
//!
//! 修复要点：`grow` 的接收者从值改为指针 `*@This()`。

const std = @import("std");

const PI: f32 = 3.1415927;

const Circle = struct {
    radius: u32,

    pub fn init(radius: u32) Circle {
        return .{ .radius = radius };
    }

    pub fn grow(self: *@This()) void {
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
