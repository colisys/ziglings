//! 练习 control_while：while、continue、继续表达式与 while 表达式
//
// 任务说明：
//  sumWithoutFive() 想求 0..9 的和，但跳过 5，正确结果是 40；
//  模板里没有跳过逻辑，实际得到 45。
//  请在循环体里补上“i == 5 时 continue”。
//
// 要点：
//  - 继续表达式 `while (cond) : (i += 1)` 在每次迭代末尾执行，
//    即使循环体里执行了 continue 也会执行，所以 continue 不会死循环。
//  - while 也能当表达式用：`break 值` 提前结束并返回值，
//    `else 值` 在循环条件自然变假（没 break）时提供值。
//
// 修好后运行：
//     zig test exercises/05_control_flow/while.zig

// 知识铺垫（开始练习前先读）
// 循环让程序把同一件事重复做，直到条件不再成立。Zig 的 `while` 允许在头部带一个“继续表达式”，专门放自增这类收尾动作；把收尾放在头部而不是循环体最后，即使循环体中途 `continue` 跳走，计数器也会被正常更新、不会陷入死循环。Zig 的 `while` 还能当表达式用，用 `break 值` 提前结束并带回结果。
//
// 基本示例：
//   var i: usize = 0;
//   while (i < 3) : (i += 1) {
//       if (i == 1) continue; // 跳到下一轮前仍会执行 i += 1
//   }
//
// 要点：
//  - `while (cond) : (step)` 里的 `: (step)` 叫继续表达式，**每次循环体结束都会执行**，`continue` 之后也会执行。
//  - `continue` 结束本轮立刻进入下一轮；`break` 直接离开循环。
//  - `while` 是表达式：`break 值` 提供结果；`else 值` 在循环因条件变假自然结束（没走 break）时提供结果。
//  - 验证循环对不对，先算期望结果，再看当前结果差在哪个被漏掉的元素上，比盯着代码猜来得快。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

/// 求 0..9 中所有整数的和，但跳过 5（期望 40）。
fn sumWithoutFive() usize {
    var i: usize = 0;
    var sum: usize = 0;
    while (i < 10) : (i += 1) {
        // 任务：这里缺少“跳过 5”的逻辑（提示：if (i == 5) continue;）
        sum += i;
    }
    return sum;
}

/// while 作为表达式：在 items 中查找 number，找到返回 true，否则 false。
fn contains(items: []const i32, number: i32) bool {
    var i: usize = 0;
    return while (i < items.len) : (i += 1) {
        if (items[i] == number) break true;
    } else false;
}

test "跳过 5 后的和" {
    try std.testing.expectEqual(@as(usize, 40), sumWithoutFive());
}

test "while 表达式：break 值与 else" {
    const items = [_]i32{ 3, 9, 27 };
    try std.testing.expect(contains(&items, 9));
    try std.testing.expect(!contains(&items, 8));
}

test "普通 while：倒计时" {
    var countdown: u8 = 3;
    var steps: u8 = 0;
    while (countdown > 0) {
        countdown -= 1;
        steps += 1;
    }
    try std.testing.expectEqual(@as(u8, 3), steps);
}
