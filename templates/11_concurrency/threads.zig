//! # 线程与互斥锁（threads）
//!
//! 任务：
//! 1. 0.17 的 `std.Thread.Mutex` 已被移除，互斥锁改由 `std.Io.Mutex` 提供。
//! 2. 修复 `Counter`：把 mutex 类型改为 `std.Io.Mutex`，并在加锁/解锁时传入 `io`。
//! 3. 运行 `zig test exercises/11_concurrency/threads.zig`，让 4 个线程各加 1000 次后得到 4000。

// 知识铺垫（开始练习前先读）
// 多线程能让几件事同时做，但只要两个线程同时改一个共享变量，就可能有一方的修改被覆盖。互斥锁让同一时刻只有一个线程能进“临界区”，写完再放行其他线程。Zig 0.17 把互斥锁从 `std.Thread` 搬到了 `std.Io.Mutex`，因为加锁可能需要等待甚至被取消，而这类行为需要统一的 `std.Io` 上下文来管理。
//
// 基本示例：
//   const Counter = struct {
//       lock: std.Io.Mutex = .init,
//       value: usize = 0,
//       fn bump(self: *@This(), io: std.Io) std.Io.Cancelable!void {
//           try self.lock.lock(io);
//           defer self.lock.unlock(io);
//           self.value += 1;
//       }
//   };
//   var c: Counter = .{};
//   var t = try std.Thread.spawn(.{}, Counter.bump, .{ &c, io });
//   t.join(); // 等线程结束再断言
//
// 要点：
//  - 线程用 `std.Thread.spawn` 启动，函数和参数元组一起传进去；用 `join` 等它结束，否则主测试可能在它写完之前就断言。
//  - 结构体字段可以写默认值，`mutex: ... = .init` 就是声明时顺带给个初值，测试里 `.{}` 就能直接造出对象；`defer` 会在当前作用域退出时执行，把解锁放进 `defer`，即使中途提前返回也不会忘了放锁。
//  - 0.17 的 `std.Io.Mutex` 的加锁、解锁都要把 `io` 传回去，加锁还会返回可能被取消的错误联合，所以需要向上传播或处理错误；`bump` 的返回类型本身已经是可取消的错误联合，正好接得住。
//  - 如果锁没护住 `value += 1`，4 个线程各 1000 次的结果会小于 4000，这个偏小的数字就是竞态留下的痕迹。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

const Counter = struct {
    // BUG: 0.17 的 std.Thread 不再有 Mutex。
    mutex: std.Thread.Mutex = .init,
    value: usize = 0,

    fn bump(self: *@This(), io: std.Io) std.Io.Cancelable!void {
        _ = io; // 修复后会用它加锁/解锁，模板阶段先避免“未使用参数”报错。
        for (0..1000) |_| {
            // BUG: 0.17 的 std.Io.Mutex 需要 io 参数。
            self.mutex.lock();
            defer self.mutex.unlock();
            self.value += 1;
        }
    }
};

test "4 个线程各加 1000 次" {
    const io = std.testing.io;
    var counter: Counter = .{};
    var threads: [4]std.Thread = undefined;

    for (&threads) |*t| {
        t.* = try std.Thread.spawn(.{}, Counter.bump, .{ &counter, io });
    }
    for (threads) |t| {
        t.join();
    }

    try std.testing.expectEqual(@as(usize, 4000), counter.value);
}
