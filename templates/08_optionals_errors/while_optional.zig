//! 08_optionals_errors / optionals_while：`while (可选值) |v|` 与错误联合循环。
//!
//! 任务：让下面的测试全部通过。
//!
//! 要点：
//!   - 序列生成函数（每次调用返回下一个值，结束后返回 `null`）可以用
//!     `while (seq()) |value| { ... }` 遍历。
//!   - 循环第一次拿到 `null` 就结束，此时 `else { ... }` 会执行一次。
//!   - 返回错误联合的序列写 `while (seq()) |value| { ... } else |err| { ... }`，
//!     错误作为 `err` 捕获。
//!   - 注意生成函数的终止条件：必须恰好产出 N 个非空值后再返回 `null`。
//!
// 提示：先读下面的「知识铺垫」并独立尝试；卡住时运行 `ziglings hint`，会按你的语言背景展示类比与引导式步骤。

// 知识铺垫（开始练习前先读）
// 很多序列没有现成的长度可查，只能一个接一个地向它要：每次要一个，要不到时它告诉你「没了」。让生成函数返回 `?T`，再用 `while (seq()) |v|` 去遍历，循环会在第一次拿到 `null` 时自动停下，正好表达「取到空为止」。失败时以错误收尾的序列也同理，只是把 `null` 换成错误值。
//
// 基本示例：
//   const Counter = struct {
//       i: u32 = 0,
//       fn next(self: *@This()) ?u32 {
//           if (self.i >= 3) return null;
//           self.i += 1;
//           return self.i;
//       }
//   };
//   var c: Counter = .{};
//   while (c.next()) |v| { _ = v; } // 第一次拿到 null 时结束
//
// 要点：
//  - 生成函数每次调用推进一次内部状态，取完返回 `null`（错误版本则返回一个错误值），调用方不用事先知道有几个。
//  - `while (seq()) |v| { ... }` 里，返回值不是 `null` 就进入循环体且 `v` 是解包后的值；是 `null` 时循环结束。
//  - `while ... else { ... }` 的 `else` 在循环正常结束（第一次拿到 `null`）时执行一次；错误联合版本的 `else |err|` 捕获那个终止错误，测试里的 `error.Done` 只是被当作「结束」信号的普通错误值。
//  - 生成函数自己的终止条件决定到底产出几个值：比较用的常数写差一，结果就会多见或少见一个，这类 off-by-one 非常常见。
//
// 运行 `ziglings hint` 可查看按你的语言背景（C/C++、Rust、零基础、其他语言）定制的类比。

const std = @import("std");

const Counter = struct {
    i: u32 = 0,

    /// 依次产出 1,2,3,4,5，第 6 次调用返回 null
    fn next(self: *Counter) ?u32 {
        // TODO: 终止条件写错了，当前只会产出 1..4。请改成产出 1..5。
        if (self.i >= 4) return null;
        self.i += 1;
        return self.i;
    }
};

test "while (optional) |value| 遍历序列" {
    var counter: Counter = .{};
    var count: u32 = 0;
    var sum: u32 = 0;
    var ran_else = false;

    while (counter.next()) |value| {
        count += 1;
        sum += value;
    } else {
        // 第一次拿到 null 时执行一次
        ran_else = true;
    }

    try std.testing.expectEqual(@as(u32, 5), count);
    try std.testing.expectEqual(@as(u32, 15), sum);
    try std.testing.expect(ran_else);
    try std.testing.expect(counter.next() == null);
}

const ErrorSeq = struct {
    i: u32 = 0,

    /// 依次产出 1,2,3，然后返回 error.Done
    fn next(self: *ErrorSeq) error{Done}!u32 {
        if (self.i >= 3) return error.Done;
        self.i += 1;
        return self.i;
    }
};

test "while (error union) |value| else |err|" {
    var seq: ErrorSeq = .{};
    var sum: u32 = 0;
    var caught: ?anyerror = null;

    while (seq.next()) |value| {
        sum += value;
    } else |err| {
        caught = err;
    }

    try std.testing.expectEqual(@as(u32, 6), sum);
    try std.testing.expect(caught != null);
    try std.testing.expectEqual(error.Done, caught.?);
}
