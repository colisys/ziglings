const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const cli = @import("cli.zig");
const manifest = @import("manifest.zig");
const project_mod = @import("project.zig");
const Project = project_mod.Project;
const state_mod = @import("state.zig");
const profile = @import("profile.zig");
const verify = @import("verify.zig");
const term = @import("term.zig");
const commands = @import("commands.zig");
const watch_mod = @import("watch.zig");
const dev = @import("dev.zig");

pub const version = "0.1.0";

fn stderrPrint(io: Io, comptime fmt: []const u8, args: anytype) void {
    var buf: [4096]u8 = undefined;
    var writer = Io.File.stderr().writerStreaming(io, &buf);
    writer.interface.print(fmt, args) catch {};
    writer.interface.flush() catch {};
}

fn trimmed(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r\n");
}

fn errorMessage(err: anyerror) []const u8 {
    return switch (err) {
        error.OutOfMemory => "out of memory",
        error.AccessDenied => "permission denied",
        error.FileNotFound => "file not found",
        error.WriteFailed => "failed to write output",
        error.InvalidExercisePath => "invalid exercise path",
        else => @errorName(err),
    };
}

fn reportLoadError(out: *term.Output, err: project_mod.LoadError, root: []const u8) !void {
    try out.setColor(.red);
    switch (err) {
        error.RootNotFound => try out.write(
            "error: 未找到 ziglings 项目根目录（需要 info.json 与 exercises/）。请在 ziglings 仓库中运行，使用 --root <dir> 指定，或先运行 \"ziglings init\"。\n",
        ),
        error.NotAZiglingsRoot => try out.print("error: Not a ziglings root: {s}\n", .{root}),
        error.ManifestMissing => try out.write("error: info.json not found in the project root\n"),
        error.ManifestInvalid => try out.write("error: info.json is invalid or does not match the manifest schema\n"),
        error.NoExercises => try out.write("error: info.json contains no exercises\n"),
        error.UnsupportedFormatVersion => try out.write("error: info.json format_version is newer than supported\n"),
        error.OutOfMemory => try out.write("error: out of memory\n"),
    }
    try out.setColor(.reset);
}

fn flagTakesValue(name: []const u8) bool {
    return std.mem.eql(u8, name, "root") or
        std.mem.eql(u8, name, "color") or
        std.mem.eql(u8, name, "zig") or
        std.mem.eql(u8, name, "timeout-ms") or
        std.mem.eql(u8, name, "background") or
        std.mem.eql(u8, name, "poll-ms");
}

/// ParsedArgs collapses `no args` and `watch` into the same union value, so
/// scan argv for an explicit `watch` positional token to keep the no-args
/// non-TTY fallback-to-list behavior distinct.
fn isExplicitWatch(argv: []const [:0]const u8) bool {
    var i: usize = 1;
    var end_of_flags = false;
    while (i < argv.len) : (i += 1) {
        const arg: []const u8 = argv[i];
        if (!end_of_flags and std.mem.eql(u8, arg, "--")) {
            end_of_flags = true;
            continue;
        }
        if (!end_of_flags and arg.len > 2 and std.mem.startsWith(u8, arg, "--")) {
            var name = arg[2..];
            var inline_value = false;
            if (std.mem.indexOfScalar(u8, name, '=')) |eq| {
                name = name[0..eq];
                inline_value = true;
            }
            if (!inline_value and flagTakesValue(name)) i += 1;
            continue;
        }
        if (!end_of_flags and arg.len >= 2 and arg[0] == '-') continue;
        return std.mem.eql(u8, arg, "watch");
    }
    return false;
}

pub fn main(init: std.process.Init) !void {
    const io = init.io;
    const gpa = init.gpa;
    const arena = init.arena.allocator();

    const argv = init.minimal.args.toSlice(arena) catch |err| {
        stderrPrint(io, "error: failed to read arguments: {s}\n", .{@errorName(err)});
        std.process.exit(1);
    };

    const parsed = cli.parse(arena, argv) catch |err| {
        var buf: [4096]u8 = undefined;
        var writer = Io.File.stderr().writerStreaming(io, &buf);
        writer.interface.print("error: {s}\n\n{s}", .{ cli.errorText(err), cli.usage(null) }) catch {};
        writer.interface.flush() catch {};
        std.process.exit(2);
    };

    var out_buf: [8192]u8 = undefined;
    var out = term.Output.initStdout(io, &out_buf, parsed.color, init.environ_map) catch |err| {
        stderrPrint(io, "error: failed to initialize output: {s}\n", .{@errorName(err)});
        std.process.exit(1);
    };

    const code = dispatch(init, arena, gpa, argv, parsed, &out) catch |err| blk: {
        out.flush() catch {};
        stderrPrint(io, "error: {s}\n", .{errorMessage(err)});
        break :blk @as(u8, 1);
    };
    out.flush() catch {};
    if (code != 0) std.process.exit(code);
}

fn dispatch(
    init: std.process.Init,
    arena: Allocator,
    gpa: Allocator,
    argv: []const [:0]const u8,
    parsed: cli.ParsedArgs,
    out: *term.Output,
) !u8 {
    const io = init.io;

    switch (parsed.command) {
        .help => |topic| {
            try out.write(cli.usageFor(topic));
            return 0;
        },
        .version => {
            try out.print("ziglings {s}\n", .{version});
            return 0;
        },
        .init => |opts| {
            const root_arg: []const u8 = parsed.root orelse blk: {
                const cwd = std.process.currentPathAlloc(io, arena) catch |err| {
                    try out.print("error: unable to determine current directory: {s}\n", .{@errorName(err)});
                    return 1;
                };
                break :blk cwd;
            };
            var project = project_mod.discover(io, arena, root_arg) catch |err| {
                try reportLoadError(out, err, root_arg);
                return 1;
            };
            defer project.close(io);
            const zig_exe = parsed.zigExeOrDefault(init.environ_map);
            return commands.init(io, arena, &project, out, opts, zig_exe, parsed.background);
        },
        else => {},
    }

    var project = project_mod.discover(io, arena, parsed.root) catch |err| {
        try reportLoadError(out, err, parsed.root orelse ".");
        return 1;
    };
    defer project.close(io);

    switch (parsed.command) {
        .dev_check => |opts| {
            return dev.check(io, arena, &project, out, opts.require_solutions);
        },
        else => {},
    }

    var loaded = state_mod.load(io, gpa, &project) catch |err| switch (err) {
        error.UnsupportedFormatVersion => {
            stderrPrint(
                io,
                "error: state file {s} format_version is newer than supported ({d}); upgrade ziglings\n",
                .{ state_mod.STATE_FILE, state_mod.FORMAT_VERSION },
            );
            return 1;
        },
        error.OutOfMemory => return error.OutOfMemory,
    };
    defer loaded.state.deinit(gpa);
    if (loaded.status == .corrupt) {
        try out.flush();
        stderrPrint(
            io,
            "warning: ignoring unreadable state file {s} ({s}); starting fresh\n",
            .{ state_mod.STATE_FILE, loaded.reason orelse "unknown" },
        );
    }

    if (parsed.background) |bg| loaded.state.background = bg;

    const vopts: verify.VerifyOptions = .{
        .zig_exe = parsed.zigExeOrDefault(init.environ_map),
        .timeout_ms = parsed.effectiveTimeoutMs(),
    };
    const explicit_watch = isExplicitWatch(argv);

    switch (parsed.command) {
        .watch => |name| {
            if (!out.tty) {
                if (!explicit_watch) {
                    return commands.list(io, arena, &project, &loaded.state, out, .{ .unsolved_only = false });
                }
                try out.write("watch mode requires a terminal/TTY; use \"ziglings run\" or \"ziglings list\"\n");
                return 1;
            }
            if (loaded.state.background == null) {
                if (try profile.ask(io, out)) |bg| {
                    loaded.state.background = bg;
                    try state_mod.save(io, arena, &project, &loaded.state);
                }
            }
            if (loaded.status == .missing) {
                const welcome = trimmed(project.manifest.welcome_message);
                if (welcome.len > 0) {
                    try out.write(welcome);
                    try out.write("\n\n");
                }
            }
            const watch_opts: watch_mod.WatchOptions = .{
                .name = name,
                .poll_ms = parsed.poll_ms,
                .auto_advance = parsed.auto_advance,
                .verbose = vopts,
            };
            return watch_mod.watch(io, arena, gpa, &project, &loaded.state, out, watch_opts);
        },
        .run => |name| {
            if (loaded.state.background == null) {
                if (try profile.ask(io, out)) |bg| {
                    loaded.state.background = bg;
                    try state_mod.save(io, arena, &project, &loaded.state);
                }
            }
            return commands.run(io, arena, gpa, &project, &loaded.state, out, name, vopts);
        },
        .list => |list_opts| return commands.list(io, arena, &project, &loaded.state, out, list_opts),
        .hint => |name| return commands.hint(&project, &loaded.state, out, name),
        .reset => |opts| return commands.reset(io, arena, gpa, &project, &loaded.state, out, opts.name, opts.all),
        .check_all => return commands.checkAll(io, arena, gpa, &project, &loaded.state, out, vopts),
        .solution => |sol_opts| return commands.solution(io, arena, &project, &loaded.state, out, sol_opts.name, sol_opts.path_only),
        .help, .version, .init, .dev_check => unreachable,
    }
}
