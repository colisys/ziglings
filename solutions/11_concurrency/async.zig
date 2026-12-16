//! # std.Io 异步任务（async）
//!
//! 0.17 已经没有 `async`/`await` 关键字语法了，取而代之的是 `std.Io` 提供的
//! `io.async`、`future.await(io)` 与 `future.cancel(io)`。
//!
//! 任务：
//! 1. 把模板中旧的 `async`/`await` 写法迁移到 0.17 的 `std.Io` API。
//! 2. `fetch` 返回 `!u32`，所以 `await` 的结果需要用 `try` 解包。
//! 3. 运行 `zig test exercises/11_concurrency/async.zig` 让所有测试通过。

const std = @import("std");

fn fetch(io: std.Io, n: u32) !u32 {
    _ = io;
    return n * 10;
}

fn answer(io: std.Io, n: u32) u32 {
    _ = io;
    return n + 1;
}

test "io.async 与 await" {
    const io = std.testing.io;

    var task = io.async(fetch, .{ io, 4 });
    defer _ = task.cancel(io) catch {};
    const value = try task.await(io);

    try std.testing.expectEqual(@as(u32, 40), value);
}

test "返回非错误值的任务" {
    const io = std.testing.io;

    var task = io.async(answer, .{ io, 41 });
    defer _ = task.cancel(io);
    const value = task.await(io);

    try std.testing.expectEqual(@as(u32, 42), value);
}
