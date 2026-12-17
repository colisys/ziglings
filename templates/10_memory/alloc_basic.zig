//! 10_memory/alloc_basic.zig — 分配器基础：alloc / free / defer / 泄漏检测
//
// 学习目标：
// 1. `allocator.alloc(T, n)` 返回 `[]T`，必须用**同一个分配器**的 `free` 释放。
// 2. `defer gpa.free(slice);` 保证任何返回路径都会释放内存。
// 3. `std.testing.allocator` 会自动记录泄漏：只要忘记释放，即使所有断言都通过，
//    `zig test` 也会报 `1 tests leaked memory` 并以退出码 1 失败。
// 4. `@memset` 填充、`@memcpy` 复制（要求等长且不重叠）。
//
// 任务：
// 下面的 `bytes` 分配后从未释放，测试会因内存泄漏失败。
// 请在分配之后立刻加上 `defer gpa.free(bytes);`。

// 知识铺垫（开始练习前先读）
// 程序运行时经常要处理“长度事先不知道”的数据，这时必须向一个**分配器**（allocator）要到一块内存，用完再还回去。Zig 没有隐藏的内存管理，也没有垃圾回收帮你兜底，所以分配和释放都要写在代码里。练习里出现“断言全过但测试仍然失败”，讲的就是“借了没还”这件事。
//
// 基本示例：
//   const gpa = std.testing.allocator;
//   const bytes = try gpa.alloc(u8, 8); // 得到 []u8
//   defer gpa.free(bytes);              // 必须用同一个分配器释放
//   @memset(bytes, 0);
//
// 要点：
//  - 分配器是一个你可以拿在手里、传来传去的**值**，而不是全局设施。这就是 Zig 里“这块内存由谁负责释放”能写在函数签名里的原因。
//  - `alloc` 拿到一段切片、`create` 拿到单个值的指针；与它们配对的分别是 `free` 和 `destroy`。释放必须用**同一个**分配器，用错了不是“没释放”而是直接出问题。
//  - `std.testing.allocator` 会记录每一次分配：只要有没配对的释放，测试结束时就报 `leaked memory` 并让 `zig test` 以非零退出码失败。所以“断言全过却失败”往往不是逻辑错，而是账没平。
//  - `defer` 把一条语句推迟到当前作用域结束时执行，无论函数是正常返回、提前返回还是出错返回都覆盖——这是 Zig 里最常用的清理方式，也是“清理要注册在分配之后”这个习惯的由来。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

test "alloc and free" {
    const gpa = std.testing.allocator;

    const bytes = try gpa.alloc(u8, 8);
    // 错误：这里缺少释放 -> `zig test` 报 leaked memory

    try std.testing.expectEqual(@as(usize, 8), bytes.len);

    @memset(bytes, 0x7a);
    try std.testing.expectEqual(@as(u8, 0x7a), bytes[7]);
}

test "alloc, memcpy, defer" {
    const gpa = std.testing.allocator;

    const text = try gpa.alloc(u8, 4);
    defer gpa.free(text); // 正确示范：defer 保证释放

    @memcpy(text, "zig!");
    try std.testing.expectEqualStrings("zig!", text);

    // 单个值用 create / destroy 配对
    const one = try gpa.create(u32);
    defer gpa.destroy(one);
    one.* = 42;
    try std.testing.expectEqual(@as(u32, 42), one.*);
}
