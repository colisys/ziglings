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
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 现实中的数据常常要几个相关值绑在一起，比如一个点有横纵两个坐标。结构体就是把这些值打包成一个新类型的写法：每个字段有名字也有类型，取用时写 `p.x` 而不是靠位置数。Zig 还允许在声明处给字段一个默认值，这样使用方只写自己关心的字段，其余交给类型自己补上，不必在每个构造点重复填同一个常量。
//
// 基本示例：
//   const Point = struct { x: i32, y: i32 = 0 };
//   const p = Point{ .x = 3 };            // 省略 y，使用默认值 0
//   const q: Point = .{ .x = 1, .y = 4 }; // 类型来自左侧标注
//
// 要点：
//  - 结构体字面量按名字初始化：`.{ .x = 1, .y = 2 }`，字段顺序无关，比按位置对齐更少出错。
//  - 字段没有默认值时字面量必须写全；编译器不会偷偷补 0 或 null——「没写」在 Zig 里是编译错误，不是默认值。
//  - 只有**声明处**写了默认值的字段才能在使用处省略，这个便利属于类型定义者而不是调用者；省略类型名的 `.{ ... }` 靠变量标注、函数参数等上下文推断类型。
//  - `@typeInfo(T)` 是编译期反射入口；0.17 里 `.@"struct"` 给出的是数组风格的数据（如 `field_names` 切片），顺序与声明一致。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

const Point = struct {
    x: i32,
    y: i32,
    // TODO: 给 y 加上默认值 0，让 `Point{ .x = 1 }` 也能构造出来。

    /// 结构体方法：通过 `self` 读取字段
    fn sum(self: @This()) i32 {
        return self.x + self.y;
    }
};

test "具名字面量与默认字段值" {
    const p = Point{ .x = 1 }; // 现在编译报错：missing struct field: y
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
