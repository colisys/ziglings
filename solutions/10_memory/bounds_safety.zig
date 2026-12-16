//! 10_memory/bounds_safety.zig — 越界是 UB，靠运行时安全检查兜住
//
// 学习目标：
// 1. 切片/数组越界在 Debug 和 ReleaseSafe 模式（默认 `zig test` 就是）会触发
//    **运行时安全检查 panic**：`index out of bounds: index 100, len 4`。
// 2. 在关闭安全检查的优化模式（`-Ofast` / `-Osmall`）下，越界就是**未定义行为**。
// 3. 正确做法：先校验边界，或用 `arr[0..@min(n, arr.len)]` 把上界夹到合法范围。
//    （`std.lang.Optimize.runtimeSafety` 可查询当前构建是否开启安全检查。）

const std = @import("std");

fn sumFirst(arr: []const u8, n: usize) u32 {
    var total: u32 = 0;

    // 把上界夹到 arr.len 以内，越界的请求变成"取全部"
    const end = @min(n, arr.len);
    for (arr[0..end]) |byte| {
        total += byte;
    }

    return total;
}

test "slice bounds are checked" {
    const arr = [_]u8{ 1, 2, 3, 4 };

    // 正常边界
    try std.testing.expectEqual(@as(u32, 10), sumFirst(&arr, arr.len));
    try std.testing.expectEqual(@as(u32, 3), sumFirst(&arr, 2));

    // 传入比数组更长的 n：被安全地限制在 arr.len 之内，而不是 panic
    try std.testing.expectEqual(@as(u32, 10), sumFirst(&arr, 100));
}
