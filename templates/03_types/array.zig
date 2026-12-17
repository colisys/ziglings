//! 练习 11：数组、@splat 与 ++（test 模式）
//!
//! 目标：掌握数组类型 [N]T、len/索引、哨兵数组 [N:0]T 的写法，
//!       以及 0.17 中用 @splat 取代 `**` 填充、用 ++ 拼接数组。
//!
//! 测试方式（在项目根目录执行）：
//!   zig 0.17.1 test exercises/03_types/array.zig
//!
//! 任务：
//!   下面的代码用了 0.17 已移除的数组乘法 `**`，解析直接报错
//!   （`binary operator '*' ...`）。请改用 @splat 写出同值数组，
//!   并保持哨兵数组和 ++ 拼接的断言都能通过。
//
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 数组是一串类型相同、长度固定的元素，写成 `[N]T`，用 `.len` 取长度、用从 0 开始的下标访问。0.17 移除了旧式的“数组乘法重复”写法 `**`，要生成一排相同值得用 `@splat(值)`；它的长度不由参数决定，而是来自结果位置——左边必须已经知道目标数组类型。另外有些数组会在末尾带一个哨兵值（如 `[4:0]u8`），它不计入 `len`；数组之间还能用 `++` 整个拼接。
//
// 基本示例：
//   const zeros: [4]u8 = @splat(0);    // { 0, 0, 0, 0 }
//   const line: [4:0]u8 = @splat('-');   // 4 个 '-'，末尾哨兵 0，len == 4
//   const joined = zeros ++ line;         // 两个数组拼接，长度 8
//
// 要点：
//  - `[N]T` 的 N 是编译期长度；`arr.len` 取长度，`arr[0]` 取第一个元素，访问范围是 0 到 len-1。
//  - `@splat(值)` 把值填满目标数组：`const zeros: [4]u8 = @splat(0);` 得到 4 个 0。它本身不带长度，不能单独写 `const zeros = @splat(0);`（没有结果类型可推断）；`[4:0]u8` 同理，表示 4 个元素外加未计入 `len` 的哨兵 0。
//  - `++` 在编译期拼接数组，结果长度是两边长度之和：`[2]i32{ 1, 2 } ++ [1]i32{ 3 }` 得到 `[3]i32{ 1, 2, 3 }`。
//  - 数组字面量可写 `[3]i32{ 1, 2, 3 }`，左侧类型已知时可省略成 `const a: [3]i32 = .{ 1, 2, 3 };`。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

test "数组、@splat 与 ++" {
    // TODO: 0.17 移除了 `**`，请改用 @splat 生成 4 个 0。
    const zeros: [4]u8 = [_]u8{0} ** 4;
    try std.testing.expectEqual(@as(usize, 4), zeros.len);
    try std.testing.expectEqual(@as(u8, 0), zeros[3]);

    // TODO: 这里想要一个以 0 为哨兵、内容全是 '-' 的数组，同样用 @splat。
    const line: [4:0]u8 = [_]u8{'-'} ** 4;
    try std.testing.expectEqual(@as(usize, 4), line.len);
    try std.testing.expectEqual(@as(u8, 0), line[4]); // 哨兵位置

    // ++ 把整个数组串起来
    const small = [3]i8{ 1, 2, 3 };
    const big: [9]i8 = small ++ small ++ small;
    try std.testing.expectEqual(@as(i8, 3), big[2]);
    try std.testing.expectEqual(@as(i8, 1), big[3]);

    // 解构定长数组
    const pos = [2]i32{ 10, 20 };
    const x, const y = pos;
    try std.testing.expectEqual(@as(i32, 10), x);
    try std.testing.expectEqual(@as(i32, 20), y);

    // 用指针捕获原地修改元素
    var nums = [_]u8{ 1, 2, 3 };
    for (&nums, 0..) |*p, i| p.* = @intCast(i + 10);
    try std.testing.expectEqual(@as(u8, 10), nums[0]);
    try std.testing.expectEqual(@as(u8, 12), nums[2]);
}
