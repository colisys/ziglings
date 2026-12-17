//! # 原子操作（atomic）
//!
//! 本练习演示 `std.atomic.Value(T)` 的常用操作与内存序。
//!
//! 任务：
//! 1. 观察 `fetchAdd` 的返回值：它返回的是“修改前”的旧值。
//! 2. 修复 `addAndGet`，让它返回加上 `n` 之后的**新值**。
//! 3. 运行 `zig test exercises/11_concurrency/atomic.zig` 让所有测试通过。

// 知识铺垫（开始练习前先读）
// 多个线程同时修改同一个值时，普通的“读出来、算一算、写回去”三步可能被打断，两个线程会互相覆盖，结果比预期少。原子操作把这类读改写收成一个不可分割的动作，并让你决定“别的线程什么时候能看到这笔修改”，也就是内存序。它解决的核心问题是共享数据在多线程下行为不可预测。
//
// 基本示例：
//   var counter: std.atomic.Value(usize) = .init(10);
//   const old = counter.fetchAdd(1, .monotonic); // 返回旧值 10，现值为 11
//   counter.store(7, .release);
//   const now = counter.load(.acquire); // 7
//   const r = counter.cmpxchgStrong(7, 42, .acq_rel, .monotonic); // null，现值 42
//
// 要点：
//  - 共享的可变值不是裸基础类型，而是包装成 `std.atomic.Value(usize)` 这样的原子类型，初始值写在 `.init(...)` 里，读写通过它提供的方法进行。
//  - 读和写分别有 `load`、`store`；要在一次操作里完成“改并知道结果”，有 `fetchAdd`、`cmpxchgStrong` 等算子，它们多数会带一个内存序参数（如 `.monotonic`、`.acquire`、`.release`）。
//  - 很多 `fetch*` 算子的惯例返回值是修改**之前**的旧值，方便调用方知道“抢到的是哪一号”；如果你需要新值，得自己由旧值推算，而不是指望方法直接交出新值。
//  - 内存序是“何时向其他线程保证可见”的约定，`.monotonic` 只保证这一步原子、不替你做顺序同步；单线程的测试里各种内存序都能过，所以别把测试通过当成并发安全的证明。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

/// 把 counter 原子地增加 n，并返回增加之后的新值。
fn addAndGet(counter: *std.atomic.Value(usize), n: usize) usize {
    // BUG: fetchAdd 返回的是修改前的旧值，不是新值。
    return counter.fetchAdd(n, .monotonic);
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
