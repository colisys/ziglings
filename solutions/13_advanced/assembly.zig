//! # 内联汇编（assembly）
//!
//! 0.17 的内联汇编写法：
//!   return asm (
//!       \\ movq %[a], %[ret]
//!       \\ addq %[b], %[ret]
//!       : [ret] "=r" (-> u64),
//!       : [a] "r" (a), [b] "r" (b),
//!   );
//! 输出类型写作 `(-> T)`，`asm volatile` 表示有副作用、不能被优化掉。
//!
//! 任务：
//! 1. 模板的 `addAsm` 使用了 `subq`（减法），测试期望加法结果。
//! 2. 把助记符改为 `addq`。
//! 3. 运行 `zig test exercises/13_advanced/assembly.zig`。

const std = @import("std");
const builtin = @import("builtin");

fn addAsm(a: u64, b: u64) u64 {
    return asm (\\ movq %[a], %[ret]
        \\ addq %[b], %[ret]
        : [ret] "=r" (-> u64),
        : [a] "r" (a),
        [b] "r" (b),
    );
}

fn addAsmVolatile(a: u64, b: u64) u64 {
    return asm volatile (\\ movq %[a], %[ret]
        \\ addq %[b], %[ret]
        : [ret] "=r" (-> u64),
        : [a] "r" (a),
        [b] "r" (b),
    );
}

test "内联汇编实现加法" {
    if (builtin.target.cpu.arch != .x86_64) return error.SkipZigTest;
    try std.testing.expectEqual(@as(u64, 7), addAsm(3, 4));
    try std.testing.expectEqual(@as(u64, 30), addAsm(10, 20));
}

test "asm volatile 语法" {
    if (builtin.target.cpu.arch != .x86_64) return error.SkipZigTest;
    try std.testing.expectEqual(@as(u64, 3), addAsmVolatile(1, 2));
}
