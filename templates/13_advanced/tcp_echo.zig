//! # TCP Echo 概念（tcp echo）
//!
//! 本练习不真正绑定/连接网络，只演示 0.17 的网络地址类型与内存回显。
//!
//! 任务：
//! 1. 0.17 已移除 `std.net`，网络 API 在 `std.Io.net` 下：
//!    - 地址：`const addr: std.Io.net.IpAddress = .{ .ip4 = .loopback(8080) };`
//!    - 解析：`try std.Io.net.IpAddress.parse("127.0.0.1", 9000)`
//!    - 格式化：`try addr.format(&writer)`（只接收 `*std.Io.Writer`）
//! 2. 修复 `Echo.echo`：它目前只回显了 1 个字节，应该回显全部数据。
//! 3. 运行 `zig test exercises/13_advanced/tcp_echo.zig`。
//!
//! 真实服务器会使用 `addr.listen(io, .{ .reuse_address = true })` 和
//! `server.accept(io)`，但测试中不要绑定端口。

// 知识铺垫（开始练习前先读）
// 网络程序的基础是“这个地址是谁”和“把字节读进来、原样写回去”。0.17 把网络相关类型收进了 `std.Io.net`（原来的 `std.net` 没了），并且强调读写走统一的缓冲接口 `Reader`/`Writer`，连地址格式化也是写进一个 `Writer` 而不是返回字符串。理解 `peek`（偷看）、`toss`（消费）、`writeAll`（整段写出）各有几字节，是做 echo 的基础。
//
// 基本示例：
//   const addr: std.Io.net.IpAddress = .{ .ip4 = .loopback(8080) };
//   var buf: [64]u8 = undefined;
//   var w = std.Io.Writer.fixed(&buf);
//   try addr.format(&w); // w.buffered() == "127.0.0.1:8080"
//   const data = try reader.peekGreedy(1); // 偷看但不消费
//   reader.toss(data.len);
//   try writer.writeAll(data); // 回写读到的全部字节
//
// 要点：
//  - `std.Io.net.IpAddress` 有两种常见来源：`try .parse(ip, port)`（可能失败，要 `try`）或按联合字面量直接构造 `.{ .ip4 = .loopback(8080) }`；`addr.format(&writer)` 会输出 `ip:port` 这样的文本。
//  - 格式化只接收 `*std.Io.Writer`；测试里用 `std.Io.Writer.fixed(&buf)` 造一个写进内存缓冲的 writer，再用 `.buffered()` 查看写了什么。
//  - `reader.peekGreedy(n)` 最多偷看 n 个字节但不消费，`reader.toss(len)` 消费掉 len 个字节，`writer.writeAll(slice)` 写整个切片，`flush` 让写入真正生效。
//  - 回显要写回“读到的全部数据”，而不是它的一小段；切片长度写错时测试会告诉你实际拿到的是几个字节。读写函数返回错误联合（`!void`），调用要加 `try`；像 `toss` 这样返回 `void` 的调用加 `try` 反而编译不过。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

const Echo = struct {
    fn echo(reader: *std.Io.Reader, writer: *std.Io.Writer) !void {
        const data = try reader.peekGreedy(1);
        reader.toss(data.len);
        // BUG: 只写回了第一个字节，应该回显全部 data。
        try writer.writeAll(data[0..1]);
        try writer.flush();
    }
};

test "IpAddress 构造与格式化" {
    // BUG: 0.17 没有 std.net，网络 API 在 std.Io.net。
    const addr = std.net.Address.parseIp4("127.0.0.1", 8080);
    var buf: [64]u8 = undefined;
    var w = std.Io.Writer.fixed(&buf);
    try addr.format(&w);
    try std.testing.expectEqualStrings("127.0.0.1:8080", w.buffered());
}

test "IpAddress.parse 解析并格式化" {
    var buf: [64]u8 = undefined;
    var w = std.Io.Writer.fixed(&buf);
    const addr = try std.Io.net.IpAddress.parse("127.0.0.1", 9000);
    try addr.format(&w);
    try std.testing.expectEqualStrings("127.0.0.1:9000", w.buffered());
}

test "内存中回显完整数据" {
    var reader = std.Io.Reader.fixed("ping pong");
    var buf: [64]u8 = undefined;
    var writer = std.Io.Writer.fixed(&buf);
    try Echo.echo(&reader, &writer);
    try std.testing.expectEqualStrings("ping pong", writer.buffered());
}
