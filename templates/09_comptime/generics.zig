//! 09_comptime/generics.zig — 泛型：返回类型的 comptime 函数
//
// 学习目标：
// 1. `fn List(comptime T: type) type { return struct { ... }; }` 是 Zig 的泛型写法：
//    函数返回一个**新生成的类型**，每次传入不同的 T 都会生成不同的结构体。
// 2. 生成出来的结构体内部用 `@This()` 引用"当前这个结构体类型"。
// 3. `comptime T: type` 说明 T 是编译期参数（写不写 `comptime` 都是编译期，写出来更清晰）。
//
// 任务：
// 下面的 `List` 把字段硬编码成了 `items: []u32`，完全忽略了类型参数 T，
// 只好用 `_ = T;` 把"未使用参数"的错误压下去。
// 于是 `List(u8)` 配上 `[]u8` 时编译报错：expected type '[]u32', found '[]u8'。
// 请让字段类型真正使用 T（`items: []T`），并删掉 `_ = T;`。

// 知识铺垫（开始练习前先读）
// 需要“对多种类型都适用”的容器时，很多语言走专门语法（尖括号、`<T>`）。Zig 换了个更朴素的做法：既然类型本身也是编译期就知道的值，那就把它当普通参数传给一个函数，让这个函数**返回一个类型**。于是“泛型”在 Zig 里就是一次普通的函数调用，只是返回值是 `type`。
//
// 基本示例：
//   fn Box(comptime T: type) type {
//       return struct {
//           value: T,
//           pub fn get(self: @This()) T { return self.value; }
//       };
//   }
//   const IntBox = Box(i32); // 每个不同的 T 生成一个独立类型
//
// 要点：
//  - 在 Zig 里 `type` 是一等值：可以作为参数传、可以作为返回值交；`comptime T: type` 只是在强调 T 必须是编译期确定的。
//  - 这种函数每次收到不同的 T 都会生成一个**全新**的结构体类型：`List(u8)` 和 `List(i32)` 在编译器看来是两个互不相等、各自有布局和方法的东西——这也是 Zig 没有“类型擦除”的原因。
//  - 生成出来的结构体内部，`@This()` 表示“正在被定义的这个类型自身”，方法的接收者类型就写它。
//  - 如果声明了参数却完全没用上，编译器会报“未使用参数”；用 `_ = T;` 把它压下去只是把问题藏起来，真正的用法应该出现在字段类型或函数逻辑里。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

// 有 bug 的泛型函数：字段类型忽略了 T。
fn List(comptime T: type) type {
    _ = T; // 错误：靠这句掩盖"忽略了类型参数"的问题
    return struct {
        items: []u32,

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
