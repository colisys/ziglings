//! 09_comptime/generics.zig — 泛型：返回类型的 comptime 函数
//
// 学习目标：
// 1. `fn List(comptime T: type) type { return struct { ... }; }` 是 Zig 的泛型写法：
//    函数返回一个**新生成的类型**，每次传入不同的 T 都会生成不同的结构体。
// 2. 生成出来的结构体内部用 `@This()` 引用"当前这个结构体类型"。
// 3. `comptime T: type` 说明 T 是编译期参数（写不写 `comptime` 都是编译期，写出来更清晰）。

const std = @import("std");

// 泛型容器：字段类型使用类型参数 T。
fn List(comptime T: type) type {
    return struct {
        items: []T,

        pub fn len(self: @This()) usize {
            return self.items.len;
        }
    };
}

// 对照：这是一个已经写对的泛型盒子，字段类型确实用到了 T。
fn Box(comptime T: type) type {
    return struct {
        value: T,

        pub fn get(self: @This()) T {
            return self.value;
        }
    };
}

test "comptime generics" {
    const IntList = List(i32);
    var ints = [_]i32{ 10, 20, 30 };
    const il: IntList = .{ .items = &ints };
    try std.testing.expectEqual(@as(usize, 3), il.len());

    const ByteList = List(u8);
    var bytes = [_]u8{ 1, 2 };
    const bl: ByteList = .{ .items = &bytes };
    try std.testing.expectEqual(@as(usize, 2), bl.len());

    // 不同的 T 生成彼此不同的类型。
    try comptime std.testing.expect(IntList != ByteList);

    // 泛型的显式调用方式：把第一个参数写成 IntList.len。
    try std.testing.expectEqual(@as(usize, 3), IntList.len(il));

    // 写对的 Box：u8 / []const u8 各生成一个实例。
    const int_box = Box(u8){ .value = 7 };
    try std.testing.expectEqual(@as(u8, 7), int_box.get());

    const str_box = Box([]const u8){ .value = "zig" };
    try std.testing.expectEqualStrings("zig", str_box.get());
}
