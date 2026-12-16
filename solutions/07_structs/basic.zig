//! 07_structs / struct_basic：结构体定义、具名字面量初始化与字段默认值。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - `Point` 用 `struct { x: i32, y: i32 }` 定义。字段没有默认值时，
//!     字面量初始化必须把所有字段都写上。
//!   - 给字段一个默认值（`y: i32 = 0`）之后，初始化时就可以省略它。
//!   - 类型上下文已知时，`.{ .x = 10 }` 等价于 `Point{ .x = 10, .y = 0 }`。
//!   - `@typeInfo(Point).@"struct"` 可以拿到字段名/字段类型（0.17 是数组风格）。
//!
//! 修复要点：`y` 有默认值 `0` 后，`Point{ .x = 1 }` 与 `. { .x = 5 }` 都能省略 `y`。

const std = @import("std");

const Point = struct {
    x: i32,
    y: i32 = 0,

    /// 结构体方法：通过 `self` 读取字段
    fn sum(self: @This()) i32 {
        return self.x + self.y;
    }
};

test "具名字面量与默认字段值" {
    const p = Point{ .x = 1 };
    try std.testing.expectEqual(@as(i32, 1), p.x);
    try std.testing.expectEqual(@as(i32, 0), p.y);
    try std.testing.expectEqual(@as(i32, 1), p.sum());

    const q = Point{ .x = 3, .y = 4 };
    try std.testing.expectEqual(@as(i32, 7), q.sum());
}

test "省略类型的 .{} 初始化" {
    const p: Point = .{ .x = 10, .y = 20 };
    try std.testing.expectEqual(@as(i32, 30), p.sum());

    // 类型来自声明，字段用默认值
    const d: Point = .{ .x = 5 };
    try std.testing.expectEqual(@as(i32, 0), d.y);
}

test "反射字段名与类型大小" {
    const info = @typeInfo(Point).@"struct";
    try std.testing.expectEqual(@as(usize, 2), info.field_names.len);
    try std.testing.expectEqualStrings("x", info.field_names[0]);
    try std.testing.expectEqualStrings("y", info.field_names[1]);
    try std.testing.expectEqual(@as(usize, 8), @sizeOf(Point));
    try std.testing.expect(std.mem.endsWith(u8, @typeName(Point), "Point"));
}
