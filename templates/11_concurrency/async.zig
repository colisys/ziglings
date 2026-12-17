//! # std.Io 异步任务（async）
//!
//! 0.17 已经没有 `async`/`await` 关键字语法了，取而代之的是 `std.Io` 提供的
//! `io.async`、`future.await(io)` 与 `future.cancel(io)`。
//!
//! 任务：
//! 1. 把模板中旧的 `async`/`await` 写法迁移到 0.17 的 `std.Io` API。
//! 2. `fetch` 返回 `!u32`，所以 `await` 的结果需要用 `try` 解包。
//! 3. 运行 `zig test exercises/11_concurrency/async.zig` 让所有测试通过。

// 知识铺垫（开始练习前先读）
// 有时你想先发起一项工作，自己继续做别的，稍后再来取结果，或者中途不想要了就取消。Zig 0.17 已经删掉了 `async`/`await` 关键字，改为把异步任务交给一个 `std.Io` 上下文来调度：由它创建任务，返回一个任务句柄，之后凭这个句柄和 `io` 去取结果或取消。
//
// 基本示例：
//   var task = io.async(fetch, .{ io, 4 }); // 测试里 io = std.testing.io
//   defer _ = task.cancel(io) catch {};
//   const value = try task.await(io); // fetch 返回 !u32，用 try 解包
//
// 要点：
//  - 0.17 没有 `async`/`await` 语法，异步能力来自 `io` 上的方法，函数和参数以元组形式传入；`std.testing.io` 是测试环境提供的现成 `io` 实例。
//  - 任务句柄需要 `var` 绑定，因为取结果和取消都可能改变它的内部状态，而且这两个动作都要把 `io` 传回去。
//  - 被调函数返回 `!T` 时，取结果要去掉错误层（例如用 `try`）；返回 `T` 时直接就是结果。两个测试的差异正好在这里，而且两个动作（取结果与取消）的返回类型也不一样，清理时注意别硬套同一套写法。
//  - 任务用完要清理，用 `defer` 让清理在作用域退出时自动发生；即使你已经取走了结果，清理也应当是良性的。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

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

    // BUG: 0.17 没有 async/await 关键字，请改用 std.Io 的异步 API。
    const task = async fetch(io, 4);
    const value = await task;

    try std.testing.expectEqual(@as(u32, 40), value);
}

test "返回非错误值的任务" {
    const io = std.testing.io;

    // BUG: 同样需要迁移到 io.async / task.await(io)。
    const task = async answer(io, 41);
    const value = await task;

    try std.testing.expectEqual(@as(u32, 42), value);
}
