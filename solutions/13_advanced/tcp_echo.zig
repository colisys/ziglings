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

const std = @import("std");

const Echo = struct {
    fn echo(reader: *std.Io.Reader, writer: *std.Io.Writer) !void {
        const data = try reader.peekGreedy(1);
        reader.toss(data.len);
        try writer.writeAll(data);
        try writer.flush();
    }
};

test "IpAddress 构造与格式化" {
    const addr: std.Io.net.IpAddress = .{ .ip4 = .loopback(8080) };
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
