//! 练习 control_if：if / else if / else 与 if 表达式
//
// 任务说明：
//  1. classify() 的 else if 分支顺序写错了：0 会被 `num < 10` 先拦下，
//     于是返回 "small" 而不是 "zero"。请调整分支顺序，让分类正确：
//     负数 -> "negative"，0 -> "zero"，1..9 -> "small"，其余 -> "big"。
//  2. pick() 是 if 表达式（三元写法），条件写反了：a 与 b 不相等时应返回 47。
//
// 修好这两处后运行：
//     zig test exercises/05_control_flow/if.zig

// 知识铺垫（开始练习前先读）
// 程序经常要按条件挑不同的分支，而分类规则里的几个条件往往有重叠：先检查到的分支会把后面的值先抢走，所以**判断顺序本身就是规则的一部分**。另外 Zig 的 `if` 不只是语句，它还能直接当成表达式算出值，让“二选一”的写法更紧凑、不用专门的三元运算符。先理解这两点，再去看错误就不容易写成逻辑反转。
//
// 基本示例：
//   const n: i32 = 5;
//   const msg = if (n < 0) "negative" else if (n == 0) "zero" else "positive";
//
// 要点：
//  - `else if` 链是从上到下依次检查、**第一个为真就停下**，所以特殊、范围窄的条件要排在宽泛条件的前面。
//  - 每个分支对应的输入区间应当互不重叠，否则排前面的条件会吞掉本属于后面分支的值。
//  - Zig 的 `if (cond) a else b` 是表达式，可以直接出现在 `return`、`const` 初始化等位置，不需要 C 风格的三元写法；但两个分支值的类型要一致。
//  - 比较运算符有 `==`、`!=`、`<`、`>`、`<=`、`>=`；`!=` 就是“不相等”，正好对应“两数不同时取某个值”这类要求。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

/// 把整数分类成字符串（bug：0 的分支被 `num < 10` 抢先匹配了）
fn classify(num: i32) []const u8 {
    if (num < 0) {
        return "negative";
    } else if (num < 10) {
        return "small";
    } else if (num == 0) {
        return "zero";
    } else {
        return "big";
    }
}

/// if 作为表达式（bug：条件写反了）
fn pick(a: i32, b: i32) i32 {
    return if (a == b) 47 else 3089;
}

test "else if 链的分类结果" {
    try std.testing.expectEqualStrings("negative", classify(-3));
    try std.testing.expectEqualStrings("zero", classify(0));
    try std.testing.expectEqualStrings("small", classify(7));
    try std.testing.expectEqualStrings("big", classify(100));
}

test "if 表达式" {
    // a != b 时取 47，相等时取 3089
    try std.testing.expectEqual(@as(i32, 47), pick(5, 4));
    try std.testing.expectEqual(@as(i32, 3089), pick(6, 6));

    // if 表达式也可以直接用在 const 初始化里
    const n: u8 = 9;
    const parity: []const u8 = if (n % 2 == 0) "even" else "odd";
    try std.testing.expectEqualStrings("odd", parity);

    // 比较运算符：== != < > <= >=
    try std.testing.expect(5 > 4);
    try std.testing.expect(!(5 < 4));
    try std.testing.expect(5 != 4);
}
