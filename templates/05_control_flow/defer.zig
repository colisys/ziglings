//! 练习 control_defer：defer 的执行时机与 LIFO 顺序（run 模式）
//
// 任务说明：
//  程序应该把结果写到 stdout，期望输出（trim 后）是：
//      body
//      third
//      second
//      first
//  但模板里 first / second / third 是普通调用，输出顺序是
//      body / first / second / third
//  请给这三条调用加上 `defer`，让它们延后到 main 返回前执行，
//  于是后声明的 third 先执行，得到 third -> second -> first。
//
// 要点：
//  - defer 在当前块结束（函数返回或块退出）时执行，同一作用域里先声明后执行。
//  - defer 只在“真正进入过”的块里注册：`if (false) { defer ... }` 永远不会执行。
//  - defer 里不能用 try 传播错误，模板的 say() 用 catch {} 吞掉了错误。
//  - 0.17 里 std.debug.print 写的是 stderr，写 stdout 要用 std.Io.File.stdout()。
//
// 运行方式：
//     zig run exercises/05_control_flow/defer.zig

// 知识铺垫（开始练习前先读）
// 有些收尾动作（释放资源、打印、关文件）需要“不管函数从哪个分支退出都执行”，但函数有多个返回点时很容易漏写。`defer` 让你在写下资源的地方顺手记一句“离开当前块时做这件事”，由编译器保证它发生在块结束时。理解它的执行时机和先后顺序，才能写出可靠的收尾逻辑。
//
// 基本示例：
//   defer cleanup();       // 离开当前块时最后执行
//   defer log("first");    // 后注册先执行
//   defer log("second");   // 顺序：second -> first -> cleanup
//
// 要点：
//  - `defer 语句;` 把这条语句推迟到**当前块结束**时执行——函数返回到调用方前，或者块 `}` 退出时。
//  - 同一作用域里多条 `defer` 按**后注册先执行**（栈式 LIFO）：最后写的那条最先跑。
//  - `defer` 只在真正进入过的块里注册，所以 `if (false) { defer ... }` 里的永远不会执行。
//  - 别靠脑补顺序：把期望输出和当前输出逐行对比，看哪几行被“提前”了，倒过来正好就是 defer 的 LIFO 效果。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

/// 把一段文本写到 stdout（在 defer 中使用，因此吞掉错误）。
fn say(io: std.Io, msg: []const u8) void {
    std.Io.File.stdout().writeStreamingAll(io, msg) catch {};
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;

    try std.Io.File.stdout().writeStreamingAll(io, "body\n");

    // bug：这三条是普通调用，按书写顺序立即执行。
    // 请改成 `defer say(io, "...");`，输出顺序就会反过来。
    say(io, "first\n");
    say(io, "second\n");
    say(io, "third\n");
}
