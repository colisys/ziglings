//! 练习 control_for：for 遍历、索引、并行遍历、指针捕获与 for...else
//
// 任务说明：
//  bumpAll() 想把切片里每个元素都加 1，但模板用了值捕获 `|value|`：
//  捕获到的是元素的只读副本，`value += 1;` 编译报 `cannot assign to constant`。
//  请改成指针捕获：`for (items) |*value| { value.* += 1; }`
//  （注意：参数是切片时 items 本身就是指针，不需要再写 &items。）
//
// 修好后运行：
//     zig test exercises/05_control_flow/for.zig

// 知识铺垫（开始练习前先读）
// 遍历集合是最常见的操作。Zig 的 `for (slice) |value|` 默认把元素按**值副本**交给你：只能读、改了也不影响原集合，这就是编译器报“不能给常量赋值”的原因。想原地修改元素，就要让循环拿元素本身的指针，也就是“指针捕获”，改的时候再对指针解引用。弄清楚捕获到的是“值”还是“指针”，这个报错就不再神秘。
//
// 基本示例：
//   var items = [_]i32{ 1, 2, 3 };
//   for (&items) |*v| v.* += 1;       // 指针捕获才能原地修改
//   for (items, 0..) |v, i| {         // 同时拿元素和下标
//       _ = v; _ = i;
//   }
//
// 要点：
//  - `for (items) |value|` 捕获的 `value` 是元素的**值副本**，只读，改不到原切片。
//  - 写成 `|*value|` 是按指针捕获：变量里是一条指向元素的指针，要读/写它指向的东西得用 `value.*`。
//  - 切片参数 `[]T` 本身就是“指针 + 长度”，已经在访问原数组；不要再对 `items` 取地址。
//  - `for` 也能当表达式：`break 值` 提前返回值，`else 值` 在遍历自然走完、没被 break 时提供值；`for (values, 0..) |v, i|` 借 `0..` 拿到索引，`for (a, b)` 是等长序列的并行遍历。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

/// 把切片中每个元素都加 1（bug：值捕获是只读副本，不能修改原数组）
fn bumpAll(items: []i32) void {
    for (items) |value| {
        value += 1;
    }
}

test "指针捕获原地修改" {
    var items = [_]i32{ 1, 2, 3 };
    bumpAll(&items);
    try std.testing.expectEqualSlices(i32, &.{ 2, 3, 4 }, &items);
}

test "索引循环与并行遍历" {
    const values = [_]i32{ 10, 20, 30 };
    var idx_sum: usize = 0;
    // 0.. 是无限自增序列，配合 for 得到索引
    for (values, 0..) |v, i| {
        idx_sum += i * @as(usize, @intCast(v));
    }
    try std.testing.expectEqual(@as(usize, 80), idx_sum);

    // 两个等长序列可以并行遍历
    const a = [_]i32{ 1, 2, 3 };
    const b = [_]i32{ 4, 5, 6 };
    var products: i32 = 0;
    for (a, b) |x, y| {
        products += x * y;
    }
    try std.testing.expectEqual(@as(i32, 32), products);
}

test "for 作为表达式：break 值与 else" {
    const items = [_]i32{ 2, 4, 5, 6 };
    const found = for (items) |v| {
        if (v == 5) break v;
    } else 0;
    try std.testing.expectEqual(@as(i32, 5), found);

    const missing = for (items) |v| {
        if (v == 99) break v;
    } else 0;
    try std.testing.expectEqual(@as(i32, 0), missing);
}

test "带标签的 break" {
    var hit = false;
    outer: for (0..3) |i| {
        for (0..3) |j| {
            if (i * 3 + j == 4) {
                hit = true;
                break :outer;
            }
        }
    }
    try std.testing.expect(hit);
}
