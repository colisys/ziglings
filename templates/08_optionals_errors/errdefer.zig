//! 08_optionals_errors / errors_errdefer：`errdefer` 与 0.17 移除的 `errdefer |err|`。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - `errdefer cleanup();` 只在函数**因错误返回**时执行；正常返回不执行。
//!   - 同一作用域的多个 `defer` / `errdefer` 按声明的逆序（LIFO）执行。
//!   - 0.17 移除了 `errdefer |err|` 捕获语法，写它会解析报错
//!     `expected block or expression, found '|'`。
//!   - 需要在错误返回时观察错误值：拆成两层函数 —— 内层保留不带捕获的
//!     `errdefer`，外层用 `inner(...) catch |err| { ...; return err; }` 观察错误。
//!
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 拿到资源之后如果中途出错，就得把已经申请的东西还回去，否则会泄漏。`defer` 在离开作用域时执行，适合正常路径的回收；而 `errdefer` 只在函数因为错误返回时才执行，正好对应「出错才需要善后」。Zig 0.17 去掉了在 `errdefer` 里顺便捕获错误值的写法，于是想在错误返回时记录错误名，就得拆成两层：里层照常登记清理，外层捕获错误、记下名字，再把错误原样传上去。
//
// 基本示例：
//   var cleaned: usize = 0;
//   fn inner(fail: bool) !void {
//       errdefer cleaned += 1; // 仅错误返回时执行，正常返回不执行
//       if (fail) return error.Broken;
//   }
//   // 0.17 不能写 errdefer |err|；要拿错误值，外层用 catch |err|。
//
// 要点：
//  - `defer 语句` 在离开当前作用域时执行；`errdefer 语句` 只在因为错误离开作用域时执行，正常返回时不会执行。
//  - 同一作用域里多个 `defer` / `errdefer` 按声明的逆序执行（后进先出），所以「后申请的资源先释放」写起来很自然。
//  - 0.17 起 `errdefer` 后面只能跟一个语句或块，拿不到错误值；写捕获语法会直接解析失败。
//  - 在调用处用 `catch |err| { ...; return err; }` 既能看到错误值、又能把错误原样向上传；清理属于「拥有资源的函数」的职责，记录错误名属于调用方的职责，分开写反而更清楚。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

var cleanup_count: usize = 0;
var last_error_name: []const u8 = "";

fn inner(fail: bool) !void {
    // TODO(1): 0.17 不再允许 `errdefer |err|`。请改成不带捕获的
    // `errdefer cleanup_count += 1;`
    errdefer |err| {
        _ = err;
        cleanup_count += 1;
        last_error_name = @errorName(err);
    }

    if (fail) return error.ConnectionReset;
    return;
}

fn outer(fail: bool) !void {
    // TODO(2): 在这里用 `inner(fail) catch |err| { last_error_name = @errorName(err); return err; };`
    // 观察错误值后再把错误原样向上返回。
    try inner(fail);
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
