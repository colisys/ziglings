//! # 线程与互斥锁（threads）
//!
//! 任务：
//! 1. 0.17 的 `std.Thread.Mutex` 已被移除，互斥锁改由 `std.Io.Mutex` 提供。
//! 2. 修复 `Counter`：把 mutex 类型改为 `std.Io.Mutex`，并在加锁/解锁时传入 `io`。
//! 3. 运行 `zig test exercises/11_concurrency/threads.zig`，让 4 个线程各加 1000 次后得到 4000。

const std = @import("std");

const Counter = struct {
    mutex: std.Io.Mutex = .init,
    value: usize = 0,

    fn bump(self: *@This(), io: std.Io) std.Io.Cancelable!void {
        for (0..1000) |_| {
            try self.mutex.lock(io);
            defer self.mutex.unlock(io);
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
