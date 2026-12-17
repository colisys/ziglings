const std = @import("std");
const profile = @import("profile.zig");

pub const version = "0.1.0";

pub const default_timeout_ms: u32 = 30_000;
pub const default_poll_ms: u32 = 300;

pub const ColorMode = enum { auto, always, never };

pub const ListOptions = struct { unsolved_only: bool = false };
pub const InitOptions = struct { force: bool = false };
pub const ResetOptions = struct { name: ?[]const u8 = null, all: bool = false };

pub const Command = union(enum) {
    watch: ?[]const u8,
    run: ?[]const u8,
    list: ListOptions,
    hint: ?[]const u8,
    reset: ResetOptions,
    check_all,
    init: InitOptions,
    solution: struct { name: ?[]const u8 = null, path_only: bool = false },
    dev_check: struct { require_solutions: bool = false },
    help: ?[]const u8,
    version,
};

pub const ParsedArgs = struct {
    command: Command = .{ .watch = null },
    root: ?[]const u8 = null,
    color: ColorMode = .auto,
    zig_exe: ?[]const u8 = null,
    timeout_ms: ?u32 = null,
    poll_ms: u32 = default_poll_ms,
    auto_advance: bool = true,
    background: ?profile.Background = null,

    pub fn effectiveTimeoutMs(self: ParsedArgs) u32 {
        return self.timeout_ms orelse default_timeout_ms;
    }

    pub fn zigExeOrDefault(self: ParsedArgs, environ: ?*const std.process.Environ.Map) []const u8 {
        if (self.zig_exe) |z| return z;
        if (environ) |env| {
            if (env.get("ZIGLINGS_ZIG")) |z| {
                if (z.len != 0) return z;
            }
        }
        return "zig";
    }
};

pub const ParseError = error{ UnknownCommand, UnknownFlag, MissingValue, InvalidValue, UnexpectedArgument };

pub fn errorText(err: ParseError) []const u8 {
    return switch (err) {
        error.UnknownCommand => "未知命令",
        error.UnknownFlag => "未知或当前命令不支持的选项",
        error.MissingValue => "选项缺少参数值",
        error.InvalidValue => "选项参数值无效",
        error.UnexpectedArgument => "多余的参数",
    };
}

pub const CommandTag = enum {
    watch,
    run,
    list,
    hint,
    reset,
    check_all,
    init,
    solution,
    dev_check,
    help,
    version,
};

pub fn usage(comptime cmd: ?CommandTag) []const u8 {
    const tag = cmd orelse return top_usage;
    return switch (tag) {
        .watch => watch_usage,
        .run => run_usage,
        .list => list_usage,
        .hint => hint_usage,
        .reset => reset_usage,
        .check_all => check_all_usage,
        .init => init_usage,
        .solution => solution_usage,
        .dev_check => dev_check_usage,
        .help => help_usage,
        .version => version_usage,
    };
}

pub fn usageFor(cmd: ?[]const u8) []const u8 {
    const name = cmd orelse return top_usage;
    if (std.mem.eql(u8, name, "watch")) return watch_usage;
    if (std.mem.eql(u8, name, "run")) return run_usage;
    if (std.mem.eql(u8, name, "list")) return list_usage;
    if (std.mem.eql(u8, name, "hint")) return hint_usage;
    if (std.mem.eql(u8, name, "reset")) return reset_usage;
    if (std.mem.eql(u8, name, "check-all") or
        std.mem.eql(u8, name, "verify") or
        std.mem.eql(u8, name, "check_all")) return check_all_usage;
    if (std.mem.eql(u8, name, "init")) return init_usage;
    if (std.mem.eql(u8, name, "solution")) return solution_usage;
    if (std.mem.eql(u8, name, "dev") or
        std.mem.eql(u8, name, "dev-check") or
        std.mem.eql(u8, name, "dev_check") or
        std.mem.eql(u8, name, "dev check")) return dev_check_usage;
    if (std.mem.eql(u8, name, "help")) return help_usage;
    if (std.mem.eql(u8, name, "version")) return version_usage;
    return top_usage;
}

const top_usage = std.fmt.comptimePrint(
    \\ziglings {s} — 学习 Zig 的交互式练习工具
    \\
    \\用法:
    \\  ziglings [选项] [命令] [参数]
    \\
    \\命令:
    \\  (无命令)              进入 watch 模式（stdout 不是终端时显示 list）
    \\  watch [name]          监视当前或指定练习；失败时按 h 提示 / x 知识铺垫 / a 成就 / r 刷新
    \\  run [name]            验证当前或指定练习
    \\  list [--unsolved]     列出全部练习与进度
    \\  hint [name]           显示当前或指定练习的提示
    \\  reset [name]          用 templates/ 中的原始文件重置当前或指定练习
    \\  reset --all           恢复全部练习到 templates/ 并清空进度
    \\  check-all, verify     依次验证全部练习
    \\  init [--force]        初始化 .ziglings-state.json（已存在时需 --force）
    \\  solution [name]       查看当前或指定练习的参考答案
    \\  dev check [--require-solutions]  维护者命令：校验清单与练习文件
    \\  help [command]        显示帮助（可指定命令名）
    \\  --version             显示版本
    \\
    \\全局选项:
    \\  --root <dir>          指定项目根目录（默认从当前目录向上查找）
    \\  --color <auto|always|never>  控制彩色输出（默认 auto）
    \\  --no-color            等同于 --color never
    \\  --zig <exe>           指定 zig 可执行文件（默认 $ZIGLINGS_ZIG 或 "zig"）
    \\  --timeout-ms <n>      单次验证超时毫秒数（默认 30000）
    \\  --poll-ms <n>         watch 轮询间隔毫秒数（默认 300）
    \\  --background <kind>   指定语言背景：c_cpp | rust | beginner | other
    \\  --no-auto-advance     watch 通过后不自动前进到下一题
    \\  --                    停止解析选项，其后参数按位置参数处理
    \\
    \\使用 "ziglings help <command>" 查看各命令的详细用法。
    \\
, .{version});

const watch_usage =
    \\用法: ziglings watch [name]
    \\
    \\监视当前或指定练习：文件变化时自动重新验证并显示结果。
    \\需要 stdout 是终端（TTY）；否则请使用 "ziglings run" 或 "ziglings list"。
    \\验证失败时默认只显示错误。按键可切换对应面板并重绘界面：
    \\  h 显示/隐藏提示；x 显示/隐藏知识铺垫；a 显示/隐藏成就；r 重新验证刷新。
    \\
    \\选项:
    \\  --poll-ms <n>        轮询间隔毫秒数（默认 300）
    \\  --no-auto-advance    通过后停留在当前练习，不自动前进
    \\  --root, --color, --no-color, --zig, --timeout-ms 等全局选项同样可用
;

const run_usage =
    \\用法: ziglings run [name]
    \\
    \\验证指定的练习；省略 name 时验证当前或下一道未完成练习。
    \\通过后标记为已完成并前进到下一题；失败时显示输出/错误并以退出码 1 结束，
    \\不会立即显示提示；需要时运行 "ziglings hint" 查看知识铺垫与提示。
    \\
;

const list_usage =
    \\用法: ziglings list [--unsolved]
    \\
    \\按 topic 分组列出全部练习、完成进度和下一道未完成练习。
    \\只读操作，不修改状态文件。
    \\
    \\选项:
    \\  --unsolved           只显示未完成的练习
    \\
;

const hint_usage =
    \\用法: ziglings hint [name]
    \\
    \\显示当前或指定练习的提示。只读操作，不会修改当前练习或状态文件。
    \\
;

const reset_usage =
    \\用法: ziglings reset [name] [--all]
    \\
    \\将练习文件恢复为 templates/ 下的原始内容，并标记为未完成。
    \\指定名字时只重置该练习；--all 会重建整个 exercises/ 并清空全部完成进度
    \\(保留语言背景设置)。
    \\
    \\选项:
    \\  --all                从 templates/ 恢复所有练习，清空 .ziglings-state.json 的 done 列表
    \\
;

const check_all_usage =
    \\用法: ziglings check-all       （别名: ziglings verify）
    \\
    \\依次验证全部练习并更新进度。全部通过时退出码为 0，否则为 1。
    \\
;

const init_usage =
    \\用法: ziglings init [--force]
    \\
    \\校验工作区布局与 zig 工具链，并创建新的 .ziglings-state.json。
    \\状态文件已存在时会报错；使用 --force 会先备份为 .ziglings-state.json.bak 再重建。
    \\
    \\选项:
    \\  --force              覆盖已存在的状态文件（先备份）
    \\
;

const solution_usage =
    \\用法: ziglings solution [name] [--path-only]
    \\
    \\显示当前或指定练习的参考答案。只读操作。
    \\
    \\选项:
    \\  --path-only          只显示参考答案文件路径，不输出内容
    \\
;

const dev_check_usage =
    \\用法: ziglings dev check [--require-solutions]
    \\
    \\维护者命令：校验 info.json 清单、练习/模板/参考答案文件以及未登记的孤立文件。
    \\
    \\选项:
    \\  --require-solutions  同时要求每个练习都有参考答案文件
    \\
;

const help_usage =
    \\用法: ziglings help [command]
    \\
    \\显示顶层的用法说明；提供 command 时显示该命令的帮助。
    \\也可使用 "ziglings --help"、"-h" 或 "ziglings <command> --help"。
    \\
;

const version_usage =
    \\用法: ziglings --version
    \\
    \\显示版本号。
    \\
;

const RawFlags = struct {
    root: ?[]const u8 = null,
    color: ?ColorMode = null,
    zig_exe: ?[]const u8 = null,
    timeout_ms: ?u32 = null,
    poll_ms: ?u32 = null,
    background: ?profile.Background = null,
    auto_advance: bool = true,
    unsolved: bool = false,
    all: bool = false,
    force: bool = false,
    path_only: bool = false,
    require_solutions: bool = false,
    help: bool = false,
    version: bool = false,
};

const AllowedFlags = struct {
    unsolved: bool = false,
    all: bool = false,
    force: bool = false,
    path_only: bool = false,
    require_solutions: bool = false,
    watch_only: bool = false,
};

fn checkFlags(raw: RawFlags, allowed: AllowedFlags) ParseError!void {
    if (raw.unsolved and !allowed.unsolved) return error.UnknownFlag;
    if (raw.all and !allowed.all) return error.UnknownFlag;
    if (raw.force and !allowed.force) return error.UnknownFlag;
    if (raw.path_only and !allowed.path_only) return error.UnknownFlag;
    if (raw.require_solutions and !allowed.require_solutions) return error.UnknownFlag;
    if ((raw.poll_ms != null or !raw.auto_advance) and !allowed.watch_only) return error.UnknownFlag;
}

fn takeValue(
    name: []const u8,
    inline_value: ?[]const u8,
    argv: []const [:0]const u8,
    index: *usize,
) ParseError![]const u8 {
    _ = name;
    if (inline_value) |value| {
        if (value.len == 0) return error.MissingValue;
        return value;
    }
    const next = index.* + 1;
    if (next >= argv.len) return error.MissingValue;
    const value: []const u8 = argv[next];
    if (value.len == 0 or std.mem.startsWith(u8, value, "--")) return error.MissingValue;
    index.* = next;
    return value;
}

fn parseColorMode(value: []const u8) ParseError!ColorMode {
    if (std.mem.eql(u8, value, "auto")) return .auto;
    if (std.mem.eql(u8, value, "always")) return .always;
    if (std.mem.eql(u8, value, "never")) return .never;
    return error.InvalidValue;
}

fn parseU32(value: []const u8) ParseError!u32 {
    return std.fmt.parseUnsigned(u32, value, 10) catch error.InvalidValue;
}

fn rejectInlineValue(inline_value: ?[]const u8) ParseError!void {
    if (inline_value != null) return error.InvalidValue;
}

fn parseLongFlag(
    raw: *RawFlags,
    name: []const u8,
    inline_value: ?[]const u8,
    argv: []const [:0]const u8,
    index: *usize,
) ParseError!void {
    if (std.mem.eql(u8, name, "root")) {
        raw.root = try takeValue(name, inline_value, argv, index);
    } else if (std.mem.eql(u8, name, "color")) {
        raw.color = try parseColorMode(try takeValue(name, inline_value, argv, index));
    } else if (std.mem.eql(u8, name, "no-color")) {
        try rejectInlineValue(inline_value);
        raw.color = .never;
    } else if (std.mem.eql(u8, name, "zig")) {
        raw.zig_exe = try takeValue(name, inline_value, argv, index);
    } else if (std.mem.eql(u8, name, "timeout-ms")) {
        raw.timeout_ms = try parseU32(try takeValue(name, inline_value, argv, index));
    } else if (std.mem.eql(u8, name, "poll-ms")) {
        raw.poll_ms = try parseU32(try takeValue(name, inline_value, argv, index));
    } else if (std.mem.eql(u8, name, "background")) {
        const value = try takeValue(name, inline_value, argv, index);
        raw.background = profile.parse(value) orelse return error.InvalidValue;
    } else if (std.mem.eql(u8, name, "no-auto-advance")) {
        try rejectInlineValue(inline_value);
        raw.auto_advance = false;
    } else if (std.mem.eql(u8, name, "unsolved")) {
        try rejectInlineValue(inline_value);
        raw.unsolved = true;
    } else if (std.mem.eql(u8, name, "all")) {
        try rejectInlineValue(inline_value);
        raw.all = true;
    } else if (std.mem.eql(u8, name, "force")) {
        try rejectInlineValue(inline_value);
        raw.force = true;
    } else if (std.mem.eql(u8, name, "path-only")) {
        try rejectInlineValue(inline_value);
        raw.path_only = true;
    } else if (std.mem.eql(u8, name, "require-solutions")) {
        try rejectInlineValue(inline_value);
        raw.require_solutions = true;
    } else if (std.mem.eql(u8, name, "help")) {
        try rejectInlineValue(inline_value);
        raw.help = true;
    } else if (std.mem.eql(u8, name, "version")) {
        try rejectInlineValue(inline_value);
        raw.version = true;
    } else {
        return error.UnknownFlag;
    }
}

pub fn parse(arena: std.mem.Allocator, argv: []const [:0]const u8) ParseError!ParsedArgs {
    _ = arena;
    var raw: RawFlags = .{};
    var positionals: [8][]const u8 = undefined;
    var positional_count: usize = 0;
    var end_of_flags = false;

    var i: usize = 1;
    while (i < argv.len) : (i += 1) {
        const arg: []const u8 = argv[i];
        if (!end_of_flags and std.mem.eql(u8, arg, "--")) {
            end_of_flags = true;
            continue;
        }
        if (!end_of_flags and arg.len > 2 and arg[0] == '-' and arg[1] == '-') {
            var name = arg[2..];
            var inline_value: ?[]const u8 = null;
            if (std.mem.indexOfScalar(u8, name, '=')) |eq| {
                inline_value = name[eq + 1 ..];
                name = name[0..eq];
            }
            try parseLongFlag(&raw, name, inline_value, argv, &i);
            continue;
        }
        if (!end_of_flags and arg.len >= 2 and arg[0] == '-') {
            if (std.mem.eql(u8, arg, "-h")) {
                raw.help = true;
                continue;
            }
            return error.UnknownFlag;
        }
        if (positional_count == positionals.len) return error.UnexpectedArgument;
        positionals[positional_count] = arg;
        positional_count += 1;
    }

    var result: ParsedArgs = .{
        .root = raw.root,
        .color = raw.color orelse .auto,
        .zig_exe = raw.zig_exe,
        .timeout_ms = raw.timeout_ms,
        .poll_ms = raw.poll_ms orelse default_poll_ms,
        .auto_advance = raw.auto_advance,
        .background = raw.background,
    };

    if (raw.help) {
        var topic: ?[]const u8 = null;
        if (positional_count > 0) {
            if (std.mem.eql(u8, positionals[0], "help")) {
                if (positional_count > 1) topic = positionals[1];
            } else {
                topic = positionals[0];
            }
        }
        result.command = .{ .help = topic };
        return result;
    }
    if (raw.version) {
        result.command = .version;
        return result;
    }

    if (positional_count == 0) {
        try checkFlags(raw, .{ .watch_only = true });
        result.command = .{ .watch = null };
        return result;
    }

    const cmd = positionals[0];
    const rest = positionals[1..positional_count];

    if (std.mem.eql(u8, cmd, "watch")) {
        if (rest.len > 1) return error.UnexpectedArgument;
        try checkFlags(raw, .{ .watch_only = true });
        result.command = .{ .watch = if (rest.len == 1) rest[0] else null };
    } else if (std.mem.eql(u8, cmd, "run")) {
        if (rest.len > 1) return error.UnexpectedArgument;
        try checkFlags(raw, .{});
        result.command = .{ .run = if (rest.len == 1) rest[0] else null };
    } else if (std.mem.eql(u8, cmd, "list")) {
        if (rest.len > 0) return error.UnexpectedArgument;
        try checkFlags(raw, .{ .unsolved = true });
        result.command = .{ .list = .{ .unsolved_only = raw.unsolved } };
    } else if (std.mem.eql(u8, cmd, "hint")) {
        if (rest.len > 1) return error.UnexpectedArgument;
        try checkFlags(raw, .{});
        result.command = .{ .hint = if (rest.len == 1) rest[0] else null };
    } else if (std.mem.eql(u8, cmd, "reset")) {
        if (rest.len > 1) return error.UnexpectedArgument;
        try checkFlags(raw, .{ .all = true });
        if (raw.all and rest.len > 0) return error.UnexpectedArgument;
        result.command = .{ .reset = .{ .name = if (rest.len == 1) rest[0] else null, .all = raw.all } };
    } else if (std.mem.eql(u8, cmd, "check-all") or std.mem.eql(u8, cmd, "verify")) {
        if (rest.len > 0) return error.UnexpectedArgument;
        try checkFlags(raw, .{});
        result.command = .check_all;
    } else if (std.mem.eql(u8, cmd, "init")) {
        if (rest.len > 0) return error.UnexpectedArgument;
        try checkFlags(raw, .{ .force = true });
        result.command = .{ .init = .{ .force = raw.force } };
    } else if (std.mem.eql(u8, cmd, "solution")) {
        if (rest.len > 1) return error.UnexpectedArgument;
        try checkFlags(raw, .{ .path_only = true });
        result.command = .{
            .solution = .{
                .name = if (rest.len == 1) rest[0] else null,
                .path_only = raw.path_only,
            },
        };
    } else if (std.mem.eql(u8, cmd, "dev")) {
        if (rest.len == 0) return error.UnknownCommand;
        if (!std.mem.eql(u8, rest[0], "check")) return error.UnknownCommand;
        if (rest.len > 1) return error.UnexpectedArgument;
        try checkFlags(raw, .{ .require_solutions = true });
        result.command = .{ .dev_check = .{ .require_solutions = raw.require_solutions } };
    } else if (std.mem.eql(u8, cmd, "help")) {
        if (rest.len > 1) return error.UnexpectedArgument;
        try checkFlags(raw, .{});
        result.command = .{ .help = if (rest.len == 1) rest[0] else null };
    } else {
        return error.UnknownCommand;
    }
    return result;
}

const testing = std.testing;

fn parseOk(argv: []const [:0]const u8) !ParsedArgs {
    var arena = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena.deinit();
    return parse(arena.allocator(), argv);
}

test "cli: no args defaults to watch" {
    const parsed = try parseOk(&.{"ziglings"});
    try testing.expectEqual(@as(?[]const u8, null), parsed.command.watch);
    try testing.expectEqual(@as(?[]const u8, null), parsed.root);
    try testing.expectEqual(ColorMode.auto, parsed.color);
    try testing.expectEqual(@as(?[]const u8, null), parsed.zig_exe);
    try testing.expectEqual(@as(?u32, null), parsed.timeout_ms);
    try testing.expectEqual(@as(u32, 300), parsed.poll_ms);
    try testing.expect(parsed.auto_advance);
    try testing.expectEqual(@as(u32, 30_000), parsed.effectiveTimeoutMs());
}

test "cli: run and watch optional names" {
    const run_none = try parseOk(&.{ "ziglings", "run" });
    try testing.expectEqual(@as(?[]const u8, null), run_none.command.run);
    const run_named = try parseOk(&.{ "ziglings", "run", "03_variables" });
    try testing.expectEqualStrings("03_variables", run_named.command.run.?);

    const watch_none = try parseOk(&.{ "ziglings", "watch" });
    try testing.expectEqual(@as(?[]const u8, null), watch_none.command.watch);
    const watch_named = try parseOk(&.{ "ziglings", "watch", "03_variables" });
    try testing.expectEqualStrings("03_variables", watch_named.command.watch.?);
}

test "cli: simple commands" {
    const hint_none = try parseOk(&.{ "ziglings", "hint" });
    try testing.expectEqual(@as(?[]const u8, null), hint_none.command.hint);
    const hint_named = try parseOk(&.{ "ziglings", "hint", "01_hello" });
    try testing.expectEqualStrings("01_hello", hint_named.command.hint.?);

    const reset_none = try parseOk(&.{ "ziglings", "reset" });
    try testing.expectEqual(@as(?[]const u8, null), reset_none.command.reset.name);
    try testing.expect(!reset_none.command.reset.all);
    const reset_named = try parseOk(&.{ "ziglings", "reset", "01_hello" });
    try testing.expectEqualStrings("01_hello", reset_named.command.reset.name.?);
    try testing.expect(!reset_named.command.reset.all);
    const reset_all = try parseOk(&.{ "ziglings", "reset", "--all" });
    try testing.expect(reset_all.command.reset.all);
    try testing.expectEqual(@as(?[]const u8, null), reset_all.command.reset.name);
    try testing.expectError(error.UnknownFlag, parseOk(&.{ "ziglings", "list", "--all" }));
    try testing.expectError(error.UnexpectedArgument, parseOk(&.{ "ziglings", "reset", "--all", "01_hello" }));

    const check = try parseOk(&.{ "ziglings", "check-all" });
    try testing.expect(check.command == .check_all);
    const verify = try parseOk(&.{ "ziglings", "verify" });
    try testing.expect(verify.command == .check_all);
}

test "cli: list options before and after command" {
    const list_plain = try parseOk(&.{ "ziglings", "list" });
    try testing.expect(!list_plain.command.list.unsolved_only);
    const list_after = try parseOk(&.{ "ziglings", "list", "--unsolved" });
    try testing.expect(list_after.command.list.unsolved_only);
    const list_before = try parseOk(&.{ "ziglings", "--unsolved", "list" });
    try testing.expect(list_before.command.list.unsolved_only);
}

test "cli: init options before and after command" {
    const init_plain = try parseOk(&.{ "ziglings", "init" });
    try testing.expect(!init_plain.command.init.force);
    const init_force_after = try parseOk(&.{ "ziglings", "init", "--force" });
    try testing.expect(init_force_after.command.init.force);
    const init_force_before = try parseOk(&.{ "ziglings", "--force", "init" });
    try testing.expect(init_force_before.command.init.force);
}

test "cli: solution options" {
    const sol = try parseOk(&.{ "ziglings", "solution", "02_output", "--path-only" });
    try testing.expectEqualStrings("02_output", sol.command.solution.name.?);
    try testing.expect(sol.command.solution.path_only);

    const sol_before = try parseOk(&.{ "ziglings", "--path-only", "solution", "02_output" });
    try testing.expectEqualStrings("02_output", sol_before.command.solution.name.?);
    try testing.expect(sol_before.command.solution.path_only);

    const sol_none = try parseOk(&.{ "ziglings", "solution" });
    try testing.expectEqual(@as(?[]const u8, null), sol_none.command.solution.name);
    try testing.expect(!sol_none.command.solution.path_only);
}

test "cli: dev check subcommand" {
    const dev = try parseOk(&.{ "ziglings", "dev", "check" });
    try testing.expect(!dev.command.dev_check.require_solutions);
    const dev_req = try parseOk(&.{ "ziglings", "dev", "check", "--require-solutions" });
    try testing.expect(dev_req.command.dev_check.require_solutions);
    const dev_req_before = try parseOk(&.{ "ziglings", "--require-solutions", "dev", "check" });
    try testing.expect(dev_req_before.command.dev_check.require_solutions);

    try testing.expectError(error.UnknownCommand, parseOk(&.{ "ziglings", "dev" }));
    try testing.expectError(error.UnknownCommand, parseOk(&.{ "ziglings", "dev", "new" }));
    try testing.expectError(error.UnexpectedArgument, parseOk(&.{ "ziglings", "dev", "check", "extra" }));
}

test "cli: global flags with both syntaxes" {
    const sep = try parseOk(&.{ "ziglings", "--root", "/tmp/proj", "--color", "always", "--zig", "myzig", "--timeout-ms", "500", "--poll-ms", "50", "watch" });
    try testing.expectEqualStrings("/tmp/proj", sep.root.?);
    try testing.expectEqual(ColorMode.always, sep.color);
    try testing.expectEqualStrings("myzig", sep.zig_exe.?);
    try testing.expectEqual(@as(?u32, 500), sep.timeout_ms);
    try testing.expectEqual(@as(u32, 50), sep.poll_ms);

    const eq = try parseOk(&.{ "ziglings", "watch", "--root=/tmp/proj", "--color=never", "--zig=myzig", "--timeout-ms=500", "--poll-ms=50" });
    try testing.expectEqualStrings("/tmp/proj", eq.root.?);
    try testing.expectEqual(ColorMode.never, eq.color);
    try testing.expectEqualStrings("myzig", eq.zig_exe.?);
    try testing.expectEqual(@as(?u32, 500), eq.timeout_ms);
    try testing.expectEqual(@as(u32, 50), eq.poll_ms);
}

test "cli: color flags and precedence by scan order" {
    const no_color = try parseOk(&.{ "ziglings", "list", "--no-color" });
    try testing.expectEqual(ColorMode.never, no_color.color);

    const override = try parseOk(&.{ "ziglings", "--no-color", "--color", "always", "list" });
    try testing.expectEqual(ColorMode.always, override.color);

    const back = try parseOk(&.{ "ziglings", "--color", "always", "--no-color", "list" });
    try testing.expectEqual(ColorMode.never, back.color);

    const auto = try parseOk(&.{ "ziglings", "--color=auto", "list" });
    try testing.expectEqual(ColorMode.auto, auto.color);

    try testing.expectError(error.InvalidValue, parseOk(&.{ "ziglings", "--color", "purple", "list" }));
    try testing.expectError(error.InvalidValue, parseOk(&.{ "ziglings", "--color", "list" }));
    try testing.expectError(error.MissingValue, parseOk(&.{ "ziglings", "--color" }));
    try testing.expectError(error.MissingValue, parseOk(&.{ "ziglings", "--color=", "list" }));
}

test "cli: no-auto-advance only for watch" {
    const default_watch = try parseOk(&.{"ziglings"});
    try testing.expect(default_watch.auto_advance);
    const no_auto = try parseOk(&.{ "ziglings", "--no-auto-advance" });
    try testing.expect(!no_auto.auto_advance);
    const watch_no_auto = try parseOk(&.{ "ziglings", "watch", "foo", "--no-auto-advance" });
    try testing.expect(!watch_no_auto.auto_advance);
    try testing.expectEqualStrings("foo", watch_no_auto.command.watch.?);

    try testing.expectError(error.UnknownFlag, parseOk(&.{ "ziglings", "run", "--no-auto-advance" }));
    try testing.expectError(error.UnknownFlag, parseOk(&.{ "ziglings", "list", "--poll-ms", "10" }));
    try testing.expectError(error.UnknownFlag, parseOk(&.{ "ziglings", "run", "--poll-ms=10" }));
}

test "cli: double dash terminator allows names starting with dash" {
    const named = try parseOk(&.{ "ziglings", "run", "--", "--weird-name" });
    try testing.expectEqualStrings("--weird-name", named.command.run.?);

    const version_as_name = try parseOk(&.{ "ziglings", "run", "--", "--version" });
    try testing.expectEqualStrings("--version", version_as_name.command.run.?);

    try testing.expectError(error.UnknownCommand, parseOk(&.{ "ziglings", "--", "--version" }));
    try testing.expectError(error.UnexpectedArgument, parseOk(&.{ "ziglings", "run", "--", "--root", "x" }));
}

test "cli: help and version" {
    const help_none = try parseOk(&.{ "ziglings", "--help" });
    try testing.expectEqual(@as(?[]const u8, null), help_none.command.help);
    const help_short = try parseOk(&.{ "ziglings", "-h" });
    try testing.expectEqual(@as(?[]const u8, null), help_short.command.help);
    const help_cmd = try parseOk(&.{ "ziglings", "help" });
    try testing.expectEqual(@as(?[]const u8, null), help_cmd.command.help);
    const help_topic = try parseOk(&.{ "ziglings", "help", "run" });
    try testing.expectEqualStrings("run", help_topic.command.help.?);
    const help_flag_after = try parseOk(&.{ "ziglings", "run", "--help" });
    try testing.expectEqualStrings("run", help_flag_after.command.help.?);
    const help_flag_before = try parseOk(&.{ "ziglings", "--help", "list" });
    try testing.expectEqualStrings("list", help_flag_before.command.help.?);

    const ver = try parseOk(&.{ "ziglings", "--version" });
    try testing.expect(ver.command == .version);
    const ver_after = try parseOk(&.{ "ziglings", "list", "--version" });
    try testing.expect(ver_after.command == .version);

    try testing.expectError(error.UnexpectedArgument, parseOk(&.{ "ziglings", "help", "run", "extra" }));
}

test "cli: usage texts are present" {
    try testing.expect(std.mem.indexOf(u8, usage(null), "用法") != null);
    try testing.expect(std.mem.indexOf(u8, usage(.run), "run") != null);
    try testing.expect(std.mem.indexOf(u8, usage(.dev_check), "dev check") != null);
    try testing.expectEqualStrings(usage(.check_all), usageFor("verify"));
    try testing.expectEqualStrings(usage(.list), usageFor("list"));
    try testing.expectEqualStrings(usage(null), usageFor("does-not-exist"));
    try testing.expectEqualStrings(usage(.version), usageFor("version"));
    try testing.expect(std.mem.startsWith(u8, usage(null), "ziglings 0.1.0"));
}

test "cli: error cases" {
    try testing.expectError(error.UnknownCommand, parseOk(&.{ "ziglings", "bogus" }));
    try testing.expectError(error.UnknownCommand, parseOk(&.{ "ziglings", "01_hello" }));
    try testing.expectError(error.UnknownFlag, parseOk(&.{ "ziglings", "--bogus" }));
    try testing.expectError(error.UnknownFlag, parseOk(&.{ "ziglings", "-x" }));
    try testing.expectError(error.UnexpectedArgument, parseOk(&.{ "ziglings", "list", "extra" }));
    try testing.expectError(error.UnexpectedArgument, parseOk(&.{ "ziglings", "run", "a", "b" }));
    try testing.expectError(error.UnexpectedArgument, parseOk(&.{ "ziglings", "watch", "a", "b" }));
    try testing.expectError(error.UnexpectedArgument, parseOk(&.{ "ziglings", "init", "extra" }));
    try testing.expectError(error.UnexpectedArgument, parseOk(&.{ "ziglings", "check-all", "extra" }));

    try testing.expectError(error.UnknownFlag, parseOk(&.{ "ziglings", "run", "--unsolved" }));
    try testing.expectError(error.UnknownFlag, parseOk(&.{ "ziglings", "list", "--force" }));
    try testing.expectError(error.UnknownFlag, parseOk(&.{ "ziglings", "list", "--path-only" }));
    try testing.expectError(error.UnknownFlag, parseOk(&.{ "ziglings", "init", "--path-only" }));
    try testing.expectError(error.UnknownFlag, parseOk(&.{ "ziglings", "solution", "--force" }));
    try testing.expectError(error.UnknownFlag, parseOk(&.{ "ziglings", "dev", "check", "--unsolved" }));
    try testing.expectError(error.UnknownFlag, parseOk(&.{ "ziglings", "hint", "--require-solutions" }));
    try testing.expectError(error.UnknownFlag, parseOk(&.{ "ziglings", "--force" }));
    try testing.expectError(error.UnknownFlag, parseOk(&.{ "ziglings", "--unsolved" }));

    try testing.expectError(error.MissingValue, parseOk(&.{ "ziglings", "--root" }));
    try testing.expectError(error.MissingValue, parseOk(&.{ "ziglings", "list", "--root" }));
    try testing.expectError(error.MissingValue, parseOk(&.{ "ziglings", "--root=", "list" }));
    try testing.expectError(error.MissingValue, parseOk(&.{ "ziglings", "--root", "--", "list" }));
    try testing.expectError(error.MissingValue, parseOk(&.{ "ziglings", "--zig" }));
    try testing.expectError(error.MissingValue, parseOk(&.{ "ziglings", "--timeout-ms" }));
    try testing.expectError(error.MissingValue, parseOk(&.{ "ziglings", "--poll-ms" }));

    try testing.expectError(error.InvalidValue, parseOk(&.{ "ziglings", "--timeout-ms", "abc", "run" }));
    try testing.expectError(error.InvalidValue, parseOk(&.{ "ziglings", "--timeout-ms=-1", "run" }));
    try testing.expectError(error.InvalidValue, parseOk(&.{ "ziglings", "--poll-ms=abc" }));
    try testing.expectError(error.InvalidValue, parseOk(&.{ "ziglings", "--poll-ms=999999999999999999999" }));
    try testing.expectError(error.InvalidValue, parseOk(&.{ "ziglings", "--force=true", "init" }));
    try testing.expectError(error.InvalidValue, parseOk(&.{ "ziglings", "--no-color=1", "list" }));

    try testing.expectError(error.UnexpectedArgument, parseOk(&.{ "ziglings", "list", "extra", "more" }));
    try testing.expectError(error.UnexpectedArgument, parseOk(&.{ "ziglings", "a", "b", "c", "d", "e", "f", "g", "h", "i" }));
}

test "cli: background option" {
    const sep = try parseOk(&.{ "ziglings", "--background", "rust", "watch" });
    try testing.expectEqual(@as(?profile.Background, .rust), sep.background);

    const eq = try parseOk(&.{ "ziglings", "hint", "--background=cpp" });
    try testing.expectEqual(@as(?profile.Background, .c_cpp), eq.background);

    const begin = try parseOk(&.{ "ziglings", "init", "--background", "novice" });
    try testing.expectEqual(@as(?profile.Background, .beginner), begin.background);

    const other = try parseOk(&.{ "ziglings", "run", "--background", "other" });
    try testing.expectEqual(@as(?profile.Background, .other), other.background);

    try testing.expectError(error.InvalidValue, parseOk(&.{ "ziglings", "--background", "python", "run" }));
    try testing.expectError(error.MissingValue, parseOk(&.{ "ziglings", "--background" }));
}

test "cli: errorText is non-empty" {
    inline for (.{
        error.UnknownCommand,
        error.UnknownFlag,
        error.MissingValue,
        error.InvalidValue,
        error.UnexpectedArgument,
    }) |err| {
        try testing.expect(errorText(err).len > 0);
    }
}
