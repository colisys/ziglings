//! # 原子操作（atomic）
//!
//! 本练习演示 `std.atomic.Value(T)` 的常用操作与内存序。
//!
//! 任务：
//! 1. 观察 `fetchAdd` 的返回值：它返回的是“修改前”的旧值。
//! 2. 修复 `addAndGet`，让它返回加上 `n` 之后的**新值**。
//! 3. 运行 `zig test exercises/11_concurrency/atomic.zig` 让所有测试通过。

const std = @import("std");

/// 把 counter 原子地增加 n，并返回增加之后的新值。
fn addAndGet(counter: *std.atomic.Value(usize), n: usize) usize {
    // fetchAdd 返回旧值，加上 n 才是新值。
    return counter.fetchAdd(n, .monotonic) + n;
}

test "fetchAdd 返回旧值" {
    var counter: std.atomic.Value(usize) = .init(10);
    const old = counter.fetchAdd(1, .monotonic);
    try std.testing.expectEqual(@as(usize, 10), old);
    try std.testing.expectEqual(@as(usize, 11), counter.load(.acquire));
}

test "addAndGet 应返回新值" {
    var counter: std.atomic.Value(usize) = .init(10);
    try std.testing.expectEqual(@as(usize, 15), addAndGet(&counter, 5));
    try std.testing.expectEqual(@as(usize, 15), counter.load(.monotonic));
}

test "load/store 与 cmpxchgStrong" {
    var counter: std.atomic.Value(usize) = .init(0);
    counter.store(7, .release);
    try std.testing.expectEqual(@as(usize, 7), counter.load(.acquire));

    // 期望值是 7，与当前值相等，交换成功并返回 null。
    try std.testing.expectEqual(@as(?usize, null), counter.cmpxchgStrong(7, 42, .acq_rel, .monotonic));
    try std.testing.expectEqual(@as(usize, 42), counter.load(.monotonic));

    // 期望值 0 不匹配，交换失败并返回当前值 42。
    try std.testing.expectEqual(@as(?usize, 42), counter.cmpxchgStrong(0, 99, .acq_rel, .monotonic));

    // 自旋等待时可以调用 std.atomic.spinLoopHint()（这里仅演示调用）。
    std.atomic.spinLoopHint();
}
