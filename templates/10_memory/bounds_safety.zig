//! 10_memory/bounds_safety.zig — 越界是 UB，靠运行时安全检查兜住
//
// 学习目标：
// 1. 切片/数组越界在 Debug 和 ReleaseSafe 模式（默认 `zig test` 就是）会触发
//    **运行时安全检查 panic**：`index out of bounds: index 100, len 4`。
// 2. 在关闭安全检查的优化模式（`-Ofast` / `-Osmall`）下，越界就是**未定义行为**，
//    程序可能读到垃圾数据甚至崩溃，所以永远不要依赖"运气"。
// 3. 正确做法：先校验边界，或用 `arr[0..@min(n, arr.len)]` 把上界夹到合法范围。
//    （`std.lang.Optimize.runtimeSafety` 可查询当前构建是否开启安全检查；
//      `@setRuntimeSafety(false)` 可局部关闭——教学里不要用它掩盖 bug。）
//
// 任务：
// 下面的 `sumFirst` 直接对 `arr[0..n]` 切片，测试传入 `n = 100`（数组只有 4 个元素）
// 时运行时 panic。请把上界限制在 `arr.len` 以内，让第二个断言也能通过。

// 知识铺垫（开始练习前先读）
// 访问数组或切片的下标，是一次越界的机会：长度只有 4 的数组，`arr[100]` 到底读到了什么？在 C 里这是未定义行为——可能读到隔壁的内存，也可能看不出错。Zig 的做法是：在开发构建里打开边界检查，越界就明确 panic 并把长度打出来；在关掉检查的发布构建里，那就还是未定义行为。因此代码本身必须保证边界合法，而不是指望检查。
//
// 基本示例：
//   const arr = [_]u8{ 1, 2, 3, 4 };
//   const n: usize = 100;
//   const end = @min(n, arr.len); // 先把上界夹到合法范围
//   for (arr[0..end]) |b| { _ = b; }
//   // 安全构建里 arr[100] 会 panic: index out of bounds, len 4
//
// 要点：
//  - 默认的 `zig test` 就是带安全检查的构建：数组、切片下标越界会触发运行时 panic，信息里写着 index 和 len——这是最重要的调试线索。
//  - 在关闭安全检查的优化构建（`-Ofast` 等）里，同样的越界是未定义行为，可能安静地读到垃圾数据。“开发时没崩”不等于“生产不会出错”。
//  - 有检查不等于自动安全：`arr[0..n]` 在 n 超过长度时照样 panic。要让请求不越界，就得在切片前把上界显式夹到两者较小值（例如用 `@min`），或者先校验再走别的路径。
//  - `@setRuntimeSafety(false)` 能局部关掉检查，但那只是把报警器摘掉，并不是把火灭掉——教学和真实代码里都不该用它掩盖 bug。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

fn sumFirst(arr: []const u8, n: usize) u32 {
    var total: u32 = 0;

    // 错误：n 可能大于 arr.len -> 越界切片 -> 运行时安全检查 panic
    for (arr[0..n]) |byte| {
        total += byte;
    }

    return total;
}

test "slice bounds are checked" {
    const arr = [_]u8{ 1, 2, 3, 4 };

    // 正常边界
    try std.testing.expectEqual(@as(u32, 10), sumFirst(&arr, arr.len));
    try std.testing.expectEqual(@as(u32, 3), sumFirst(&arr, 2));

    // 传入比数组更长的 n：应被安全地限制在 arr.len 之内，而不是 panic
    try std.testing.expectEqual(@as(u32, 10), sumFirst(&arr, 100));
}
