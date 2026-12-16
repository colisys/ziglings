//! 08_optionals_errors / errors_errdefer：`errdefer` 与 0.17 移除的 `errdefer |err|`。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - `errdefer cleanup();` 只在函数因错误返回时执行；正常返回不执行。
//!   - 0.17 移除了 `errdefer |err|` 捕获语法（解析报 `expected block or expression,
//!     found '|'`）。
//!   - 需要在错误返回时观察错误值：拆成两层函数 —— 内层保留不带捕获的 `errdefer`，
//!     外层用 `inner(...) catch |err| { ...; return err; }` 观察错误。
//!
//! 修复要点：内层改成 `errdefer cleanup_count += 1;`，外层用 `catch |err|` 记录错误名。

const std = @import("std");

var cleanup_count: usize = 0;
var last_error_name: []const u8 = "";

fn inner(fail: bool) !void {
    errdefer cleanup_count += 1;

    if (fail) return error.ConnectionReset;
    return;
}

fn outer(fail: bool) !void {
    inner(fail) catch |err| {
        last_error_name = @errorName(err);
        return err;
    };
}

test "错误返回触发 errdefer" {
    cleanup_count = 0;
    last_error_name = "";
    try std.testing.expectError(error.ConnectionReset, outer(true));
    try std.testing.expectEqual(@as(usize, 1), cleanup_count);
    try std.testing.expectEqualStrings("ConnectionReset", last_error_name);
}

test "正常返回不触发 errdefer" {
    cleanup_count = 0;
    last_error_name = "";
    try outer(false);
    try std.testing.expectEqual(@as(usize, 0), cleanup_count);
    try std.testing.expectEqualStrings("", last_error_name);
}
