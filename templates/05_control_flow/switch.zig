//! 练习 control_switch：switch 表达式、多值、范围、else 穷尽与带标签的块
//
// 任务说明（模板有两处 bug）：
//  1. bucket() 里范围写成了 `5..100`（两点），Zig 会解析报错
//     `expected '=>', found '..'`。Zig 的 switch 范围是三个点：`5...100`。
//  2. label() 对 u8 做 switch 却没有 else 也没有覆盖全部 256 个值，
//     编译报 `switch must handle all possibilities`，请补上 else 分支。
//
// 修好后运行：
//     zig test exercises/05_control_flow/switch.zig

// 知识铺垫（开始练习前先读）
// 把“某个值对应什么结果”集中写成一个 `switch`，比一串 `else if` 更容易看清，也不容易漏。Zig 的 `switch` 是表达式，而且对整数、枚举这类有限取值要求**穷尽**：没列到的可能值必须用 `else` 兜底，否则直接编译报错——等于把“运行时才发现漏了一种情况”提前成编译期提醒。
//
// 基本示例：
//   const x: u8 = 7;
//   const label = switch (x) {
//       1, 2 => "few",
//       5...100 => "many", // 三个点表示含两端的范围
//       else => "other",
//   };
//
// 要点：
//  - 分支写成 `匹配值 => 结果`，`switch` 整体是表达式，可以直接 `return switch (x) { ... }`。
//  - 同一分支列多个匹配值用逗号隔开；**范围**用三个点 `5...100`（含两端），其他语言常见的两个点在这里是语法错误。
//  - 整数类型的可能值是固定且有限的（比如 `u8` 有 256 个），`switch` 必须覆盖全部可能；不想罗列就用 `else => ...` 兜底。
//  - 分支里要写多条语句再算出一个值时，用带标签的块 `blk: { ... break :blk 值; }`，`break :blk` 把结果带出来。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

/// 分桶：1/2/3 -> 0；5..=100 -> 1；其他 -> 9
fn bucket(a: u64) u8 {
    return switch (a) {
        1, 2, 3 => 0,
        5..100 => 1, // bug：Zig 的范围写法是 5...100（三个点）
        else => 9,
    };
}

/// 只有 0/1/2 有名字，其余都叫 "many"（bug：缺少 else，u8 有 256 个值）
fn label(a: u8) []const u8 {
    return switch (a) {
        0 => "zero",
        1, 2 => "few",
    };
}

/// switch 分支里可以用带标签的块来计算值
fn mixed(a: u32) u32 {
    return switch (a) {
        0 => 0,
        7 => blk: {
            const base = a * 2;
            break :blk base + 1;
        },
        8...10 => a,
        else => 9,
    };
}

test "多值与范围匹配" {
    try std.testing.expectEqual(@as(u8, 0), bucket(2));
    try std.testing.expectEqual(@as(u8, 1), bucket(5));
    try std.testing.expectEqual(@as(u8, 1), bucket(10));
    try std.testing.expectEqual(@as(u8, 1), bucket(100));
    try std.testing.expectEqual(@as(u8, 9), bucket(4));
    try std.testing.expectEqual(@as(u8, 9), bucket(101));
}

test "else 穷尽与带标签的块" {
    try std.testing.expectEqualStrings("zero", label(0));
    try std.testing.expectEqualStrings("few", label(2));
    try std.testing.expectEqualStrings("many", label(200));

    try std.testing.expectEqual(@as(u32, 15), mixed(7));
    try std.testing.expectEqual(@as(u32, 9), mixed(9));
    try std.testing.expectEqual(@as(u32, 9), mixed(42));
}
