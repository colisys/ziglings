//! 练习 01：Hello, world!（run 模式）
//!
//! 目标：写出最小可运行的 Zig 程序，理解 `zig run` 的入口、
//!       `main(init: std.process.Init)` 与标准输出（stdout）的正确写法。
//!
//! 运行方式（在项目根目录执行）：
//!   zig 0.17.1 run exercises/01_intro/hello.zig
//!
//! 验收标准：stdout（trim 后）必须精确等于
//!   Hello, world!
//! 并且 stderr 必须为空。
//!
//! 任务：
//!   下面的程序能编译、能运行，但输出被写到了 stderr（标准错误），
//!   stdout 是空的，所以验收失败。请改用 0.17 的 std.Io 标准输出 API。
//
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 每个程序都需要一个入口，Zig 的入口是 `main`。在 0.17 中，`main` 可以接收一个 `init: std.process.Init` 参数，运行环境提供的能力（尤其是 I/O 接口 `init.io`）就从这里拿到，写标准输出必须用到它。返回类型写成 `!void` 表示“成功时什么都不返回，失败时带一个错误返回”，调用时用 `try` 把错误往上交。还要分清楚：`std.debug.print` 写的是 stderr，程序的正式输出应该写到 stdout，否则验收看不到。
//
// 基本示例：
//   pub fn main(init: std.process.Init) !void {
//       try std.Io.File.stdout().writeStreamingAll(init.io, "hi\n");
//   }
//   // main 接收 init，I/O 通过 init.io；!void 表示可能出错，try 把错误向上传播。
//
// 要点：
//  - `main` 由运行时调用，`pub` 让它对外可见，`zig run` 靠它作为入口。
//  - `init: std.process.Init` 是 0.17 的进程环境；`init.io` 提供 I/O 操作接口，文件输出都要用它。
//  - `!void` 是错误联合的简写：`!T` 意思是“要么成功得到一个 `T`，要么失败带一个 error”；`void` 表示“没有值”。`try` 遇到 error 会立刻把错误返回，不再往下执行。
//  - `std.debug.print` 对应“写 stderr”，调试信息走它；正常输出要写 stdout。直接写出和“缓冲 writer 加 flush”两种写法别混用，否则缓冲和直写会互相覆盖。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

pub fn main() void {
    // TODO: 这里的输出跑到 stderr 去了，请改成写 stdout。
    std.debug.print("Hello, world!\n", .{});
}
