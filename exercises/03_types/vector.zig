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
// 向量 `@Vector(N, T)` 是“长度固定、可整体做算术”的值：`a + a`、`a * 2` 都是逐元素进行的。普通数组 `[N]T` 只是一排存放处，并不带这种运算，所以把两个数组相加会编译失败。向量适合表达坐标、颜色、像素这类“每个元素同样处理”的数据。
//
// 要点：
//  - `@Vector(N, T)` 的 N 与 T 都必须编译期已知；向量字面量也能用 `.{ ... }` 的写法。
//  - 向量支持 `+ - *` 逐元素运算与下标取元素；数组不支持这些运算，但长度与元素类型相同时两者可互相赋值。
//  - `@splat` 生成同值向量，`@reduce(.Add, v)` 把所有元素归约成一个值，`@select` 按布尔向量在两组值里挑。
//  - `@shuffle` 的 mask 是下标表：非负 i 取第一个向量的第 i 个，负数取第二个（`-1` 对应 `b[0]`，`-3` 对应 `b[2]`）。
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
