//! 练习 02 参考答案：注释（run 模式）
//!
//! Zig 没有 /* */ 块注释，只有单行注释：
//!   //  普通注释 · //! 文件级文档注释 · /// 声明级文档注释

// 原来那段块注释改写成行注释：
// 程序只需要把一行问候语写到 stdout。

const std = @import("std");

/// 程序入口。0.17 中 main 接收 std.process.Init，通过 init.io 取得 I/O 接口。
pub fn main(init: std.process.Init) !void {
    // 把问候语直接写到 stdout（writeStreamingAll 不经过缓冲，立即写出）。
    try std.Io.File.stdout().writeStreamingAll(init.io, "Hello, Zig!\n");
}
