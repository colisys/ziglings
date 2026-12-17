//! 练习 control_unreachable：unreachable 的语义与安全 panic
//
// 任务说明：
//  classify() 的协议里 1/2/3 三种状态码分别对应 10/20/30，
//  但模板漏掉了 `3 => 30`，用 `else => unreachable` 把未处理的值掩盖了。
//  测试调用 classify(3) 时程序会 panic：reached unreachable code。
//  请为 3 补上正确分支（30），只在真正不可能到达的分支保留 unreachable。
//
// 要点：
//  - `unreachable` 不是“默认分支”，而是向编译器断言这条路径永远不会发生。
//  - 在 Debug/ReleaseSafe 下真的走到 unreachable 会触发安全 panic；
//    关闭安全检查的优化模式下则是未定义行为（UB）。
//  - parseStatus() 里的 unreachable 是“真的不可能”：调用方只允许传 'A'/'B'。
//
// 修好后运行：
//     zig test exercises/05_control_flow/unreachable.zig

// 知识铺垫（开始练习前先读）
// 编译器做穷尽检查时需要你承诺“这条路径绝不会走到”，于是有了 `unreachable`。它不是默认分支，而是一句断言：程序执行到这里就代表逻辑已经坏了。拿它来掩盖“还没实现的输入”，测试一跑就会安全 panic 把 bug 暴露出来；如果误以为它是“默认值”，就会既违背语义又坑自己。
//
// 基本示例：
//   return switch (code) {
//       'A' => 1,
//       'B' => 2,
//       else => unreachable, // 断言走不到；安全构建里走到会 panic
//   };
//
// 要点：
//  - `unreachable` 是给编译器的断言：走到这里意味着程序逻辑被破坏。Debug/ReleaseSafe 会安全 panic，关闭安全检查的构建里则是未定义行为。
//  - 不能把 `unreachable` 当成兜底来应付还没处理的输入——真正需要兜底时应返回一个正常的值或补上分支。
//  - 只有调用约定能保证不可能出现的情况（比如调用方只会传两种字符）才配保留 `unreachable`。
//  - 因为 `switch` 要求穷尽，把缺失的映射补全后，剩余的 `else => unreachable` 才站得住脚；`@branchHint(.cold)` 只是提示编译器这条冷路径很少走，不改变语义。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

/// 状态码 1 -> 10，2 -> 20，3 -> 30（bug：模板漏了 3）
fn classify(n: u32) u32 {
    return switch (n) {
        1 => 10,
        2 => 20,
        else => {
            @branchHint(.cold);
            unreachable;
        },
    };
}

/// 这里 unreachable 是真正不可能：调用方只会传 'A' 或 'B'
fn parseStatus(code: u8) i32 {
    return switch (code) {
        'A' => 1,
        'B' => 2,
        else => unreachable,
    };
}

test "classify 要覆盖 1/2/3" {
    try std.testing.expectEqual(@as(u32, 10), classify(1));
    try std.testing.expectEqual(@as(u32, 20), classify(2));
    try std.testing.expectEqual(@as(u32, 30), classify(3));
}

test "真正不可能到达的分支" {
    try std.testing.expectEqual(@as(i32, 1), parseStatus('A'));
    try std.testing.expectEqual(@as(i32, 2), parseStatus('B'));
}
