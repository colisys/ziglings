//! 练习 12：向量 @Vector(N, T)（test 模式）
//!
//! 目标：掌握向量的逐元素运算、@splat、索引、与数组互转，
//!       以及 @reduce / @select / @shuffle。
//!
//! 测试方式（在项目根目录执行）：
//!   zig 0.17.1 test exercises/03_types/vector.zig
//!
//! 任务：
//!   下面把 a、b 声明成了普通数组，然后直接做 `a + a`，
//!   编译报 `invalid operands to binary expression: 'array' and 'array'`。
//!   数组不支持逐元素运算，请把 a、b 改声明为向量 V。
//
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 向量 `@Vector(N, T)` 是长度 N、元素类型 T 固定的值，适合坐标、颜色、像素这类“每个元素同样处理”的数据。两个向量可以直接逐元素相加：`a + b` 得到每个分量分别相加的新向量。但标量不能直接混进向量运算：`a * 2` 会报 `mixed scalar and vector operands`，要先用 `@splat(2)` 造一个同长度向量再乘。普通数组 `[N]T` 也只是一排存放处，不支持这些逐元素运算，所以数组相加会编译失败。
//
// 基本示例：
//   const V = @Vector(4, i32);
//   const a: V = .{ 1, 2, 3, 4 };
//   const two = @as(V, @splat(2));        // 长度来自 V：{ 2, 2, 2, 2 }
//   const doubled = a * two;              // { 2, 4, 6, 8 }
//   const total: i32 = @reduce(.Add, doubled); // 20
//
// 要点：
//  - `@Vector(N, T)` 定义类型：`const V = @Vector(4, i32); const v: V = .{ 1, 2, 3, 4 };`；也可写 `@Vector(4, i32){ 1, 2, 3, 4 }`。N 与 T 必须编译期已知，`v[0]` 按下标取元素。
//  - `@splat(x)` 把同一个值 x 复制到每个分量，但它自己不知道要多少个：长度和元素类型来自结果位置，所以写 `const two: V = @splat(2);` 或 `@as(V, @splat(2))`。单独写 `const two = @splat(2);` 会因推不出长度而编译失败。
//  - 向量运算要求两边长度与元素类型一致；`a * 2` 不合法，正确写法是 `a * @as(V, @splat(2))`。数组不支持逐元素运算，但同长度、同元素类型的向量与数组可以互相赋值。
//  - `@reduce(.Add, v)` 把向量归约成一个标量；`@select(T, pred, a, b)` 的 pred 是布尔向量，真取 a、假取 b；`@shuffle(T, a, b, mask)` 中非负 mask 取 a[i]，负数取 b[-1-i]（-1 是 b[0]，-3 是 b[2]）。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

// 向量类型：长度与元素类型必须编译期已知。
const V = @Vector(4, i32);

test "向量逐元素运算" {
    // TODO: 数组不能做 + * 等逐元素运算，请把 a、b 改为向量声明：
    //       `const a: V = .{ 1, 2, 3, 4 };`
    const a = [4]i32{ 1, 2, 3, 4 };
    const b = [4]i32{ 5, 6, 7, 8 };

    const c = a + a; // 数组相加：编译失败
    try std.testing.expectEqual(@as(i32, 2), c[0]);
    try std.testing.expectEqual(@as(i32, 8), c[3]);

    const doubled = a * @as(V, @splat(2));
    try std.testing.expectEqual(@as(i32, 8), doubled[3]);

    // 向量可以直接赋给定长数组
    const arr: [4]i32 = a;
    try std.testing.expectEqual(@as(i32, 3), arr[2]);

    // @reduce 归约
    try std.testing.expectEqual(@as(i32, 10), @reduce(.Add, a));
    try std.testing.expect(@reduce(.And, a > @as(V, @splat(0))));

    // @select：pred 为真取 a，为假取 b
    const pred = a > @as(V, @splat(2));
    const picked = @select(i32, pred, a, b);
    try std.testing.expectEqual(@as(i32, 5), picked[0]);
    try std.testing.expectEqual(@as(i32, 3), picked[2]);

    // @shuffle：{a[0], b[0], a[2], b[2]}
    const sh = @shuffle(i32, a, b, @Vector(4, i32){ 0, -1, 2, -3 });
    try std.testing.expectEqual(@as(i32, 1), sh[0]);
    try std.testing.expectEqual(@as(i32, 5), sh[1]);
    try std.testing.expectEqual(@as(i32, 3), sh[2]);
    try std.testing.expectEqual(@as(i32, 7), sh[3]);
}
