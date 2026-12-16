const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const builtin = @import("builtin");
const manifest = @import("manifest.zig");
const project_mod = @import("project.zig");
const Project = project_mod.Project;
const ExerciseInfo = manifest.ExerciseInfo;

pub const default_timeout_ms: u32 = 30_000;
pub const default_cache_dir_rel = ".ziglings-cache";
pub const output_limit_bytes: usize = 1 << 20;

/// Fallback version passed positionally to the anyzig shim when it complains
/// that there is no `build.zig.zon` in the working directory. Real `zig`
/// installations accept the normal argv and never trigger this retry.
pub const fallback_zig_version = "0.17.1";

pub const Progress = struct {
    ctx: ?*anyopaque = null,
    tick: ?*const fn (ctx: ?*anyopaque, elapsed_ms: u64) void = null,

    pub fn report(self: Progress, elapsed_ms: u64) void {
        if (self.tick) |f| f(self.ctx, elapsed_ms);
    }
};

pub const VerifyOptions = struct {
    zig_exe: []const u8 = "zig",
    timeout_ms: u32 = default_timeout_ms,
    cache_dir_rel: []const u8 = default_cache_dir_rel,
    progress: Progress = .{},
};

pub const Failure = enum {
    test_failed,
    compile_or_run_error,
    nonzero_exit,
    output_mismatch,
    timeout,
    spawn_failed,
};

pub const VerifyResult = struct {
    passed: bool,
    stdout: []u8,
    stderr: []u8,
    term: ?std.process.Child.Term = null,
    failure: ?Failure = null,
    exit_code: ?u8 = null,
    timeout_ms: u32 = default_timeout_ms,
    elapsed_ms: u64 = 0,
};

pub const ProcOutcome = struct {
    stdout: []u8,
    stderr: []u8,
    term: ?std.process.Child.Term = null,
    spawn_failed: bool = false,
    timed_out: bool = false,
    stream_too_long: bool = false,
};

pub fn normalizeOutput(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r\n");
}

pub fn freeResult(allocator: Allocator, result: *VerifyResult) void {
    allocator.free(result.stdout);
    allocator.free(result.stderr);
}

fn hasAnyzigVersionIssue(stderr: []const u8) bool {
    if (std.mem.indexOf(u8, stderr, "no build.zig to pull a zig version from") != null) return true;
    if (std.mem.indexOf(u8, stderr, "no build.zig.zon file") != null) return true;
    if (std.mem.indexOf(u8, stderr, "is missing minimum_zig_version") != null) return true;
    return false;
}

fn elapsedMsSince(io: Io, start_ns: i96) u64 {
    const diff = Io.Clock.awake.now(io).nanoseconds - start_ns;
    if (diff <= 0) return 0;
    return @intCast(@divTrunc(diff, std.time.ns_per_ms));
}

fn runProcessProgress(
    io: Io,
    allocator: Allocator,
    argv: []const []const u8,
    cwd_abs: []const u8,
    timeout_ms: u32,
    progress: Progress,
    start_ns: i96,
) !ProcOutcome {
    var child = std.process.spawn(io, .{
        .argv = argv,
        .cwd = .{ .path = cwd_abs },
        .stdin = .ignore,
        .stdout = .pipe,
        .stderr = .pipe,
    }) catch |err| {
        if (err == error.OutOfMemory) return error.OutOfMemory;
        const message = try std.fmt.allocPrint(allocator, "failed to run \"{s}\": {s}\n", .{ argv[0], @errorName(err) });
        errdefer allocator.free(message);
        return .{
            .stdout = try allocator.alloc(u8, 0),
            .stderr = message,
            .spawn_failed = true,
        };
    };
    defer child.kill(io);

    var multi_reader_buffer: Io.File.MultiReader.Buffer(2) = undefined;
    var multi_reader: Io.File.MultiReader = undefined;
    multi_reader.init(allocator, io, multi_reader_buffer.toStreams(), &.{ child.stdout.?, child.stderr.? });
    defer multi_reader.deinit();

    const timeout_ns: i96 = @as(i96, timeout_ms) * std.time.ns_per_ms;
    const tick_ns_max: i96 = 100 * std.time.ns_per_ms;
    var timed_out = false;
    var stream_too_long = false;
    var read_failed = false;
    var read_err_name: []const u8 = "";

    while (true) {
        const elapsed_ms = elapsedMsSince(io, start_ns);
        if (elapsed_ms >= @as(u64, timeout_ms)) {
            timed_out = true;
            break;
        }
        progress.report(elapsed_ms);

        const elapsed_ns = Io.Clock.awake.now(io).nanoseconds - start_ns;
        const remaining_ns = timeout_ns - elapsed_ns;
        const tick_ns: i96 = @min(tick_ns_max, @max(@as(i96, 1), remaining_ns));
        const wait_timeout: Io.Timeout = .{ .duration = .{
            .raw = Io.Duration.fromNanoseconds(tick_ns),
            .clock = .awake,
        } };

        multi_reader.fill(64, wait_timeout) catch |err| switch (err) {
            error.EndOfStream => break,
            error.Timeout => continue,
            else => {
                read_failed = true;
                read_err_name = @errorName(err);
                break;
            },
        };

        const stdout_reader = multi_reader.reader(0);
        const stderr_reader = multi_reader.reader(1);
        if (stdout_reader.buffered().len > output_limit_bytes or stderr_reader.buffered().len > output_limit_bytes) {
            stream_too_long = true;
            break;
        }
    }

    if (timed_out) {
        const message = try std.fmt.allocPrint(allocator, "timed out after {d} ms\n", .{timeout_ms});
        errdefer allocator.free(message);
        return .{
            .stdout = try allocator.alloc(u8, 0),
            .stderr = message,
            .timed_out = true,
        };
    }
    if (stream_too_long) {
        const message = try allocator.dupe(u8, "output limit exceeded\n");
        errdefer allocator.free(message);
        return .{
            .stdout = try allocator.alloc(u8, 0),
            .stderr = message,
            .stream_too_long = true,
        };
    }
    if (read_failed) {
        const message = try std.fmt.allocPrint(allocator, "failed while reading output of \"{s}\": {s}\n", .{ argv[0], read_err_name });
        errdefer allocator.free(message);
        return .{
            .stdout = try allocator.alloc(u8, 0),
            .stderr = message,
            .spawn_failed = true,
        };
    }
    multi_reader.checkAnyError() catch |err| {
        if (err == error.OutOfMemory) return error.OutOfMemory;
        const message = try std.fmt.allocPrint(allocator, "failed while reading output of \"{s}\": {s}\n", .{ argv[0], @errorName(err) });
        errdefer allocator.free(message);
        return .{
            .stdout = try allocator.alloc(u8, 0),
            .stderr = message,
            .spawn_failed = true,
        };
    };

    const child_term = child.wait(io) catch |err| {
        if (err == error.OutOfMemory) return error.OutOfMemory;
        const message = try std.fmt.allocPrint(allocator, "failed waiting for \"{s}\": {s}\n", .{ argv[0], @errorName(err) });
        errdefer allocator.free(message);
        return .{
            .stdout = try allocator.alloc(u8, 0),
            .stderr = message,
            .spawn_failed = true,
        };
    };
    progress.report(elapsedMsSince(io, start_ns));

    const stdout_slice = try multi_reader.toOwnedSlice(0);
    errdefer allocator.free(stdout_slice);
    const stderr_slice = try multi_reader.toOwnedSlice(1);
    errdefer allocator.free(stderr_slice);
    return .{
        .stdout = stdout_slice,
        .stderr = stderr_slice,
        .term = child_term,
    };
}

/// Runs a command and classifies spawn failures/timeouts without failing.
/// Always returns owned buffers allocated with `allocator`.
pub fn runProcess(
    io: Io,
    allocator: Allocator,
    argv: []const []const u8,
    cwd_abs: []const u8,
    timeout_ms: u32,
) !ProcOutcome {
    const start_ns = Io.Clock.awake.now(io).nanoseconds;
    return runProcessProgress(io, allocator, argv, cwd_abs, timeout_ms, .{}, start_ns);
}

fn invokeProcessProgress(
    io: Io,
    allocator: Allocator,
    argv: []const []const u8,
    fallback_argv: ?[]const []const u8,
    cwd_abs: []const u8,
    timeout_ms: u32,
    progress: Progress,
) !ProcOutcome {
    const start_ns = Io.Clock.awake.now(io).nanoseconds;
    const first = try runProcessProgress(io, allocator, argv, cwd_abs, timeout_ms, progress, start_ns);
    if (fallback_argv) |fallback| {
        if (!first.timed_out and !first.spawn_failed and !first.stream_too_long and hasAnyzigVersionIssue(first.stderr)) {
            allocator.free(first.stdout);
            allocator.free(first.stderr);
            return try runProcessProgress(io, allocator, fallback, cwd_abs, timeout_ms, progress, start_ns);
        }
    }
    return first;
}

/// Runs `argv`; if it fails with the anyzig "no build.zig.zon" diagnostic and
/// a fallback argv is supplied, frees the first capture and retries with the
/// version-qualified argv.
pub fn invokeProcess(
    io: Io,
    allocator: Allocator,
    argv: []const []const u8,
    fallback_argv: ?[]const []const u8,
    cwd_abs: []const u8,
    timeout_ms: u32,
) !ProcOutcome {
    return invokeProcessProgress(io, allocator, argv, fallback_argv, cwd_abs, timeout_ms, .{});
}

pub fn verify(
    io: Io,
    allocator: Allocator,
    project: *const Project,
    ex: *const ExerciseInfo,
    opts: VerifyOptions,
) !VerifyResult {
    const start_ns = Io.Clock.awake.now(io).nanoseconds;
    project.root_dir.createDirPath(io, opts.cache_dir_rel) catch {};
    const cache_abs = try project.absPath(allocator, opts.cache_dir_rel);

    var outcome: ProcOutcome = undefined;
    switch (ex.mode) {
        .@"test" => {
            const entry_rel = try project.entryPath(allocator, ex);
            const argv = [_][]const u8{ opts.zig_exe, "test", entry_rel, "--cache-dir", cache_abs };
            const fallback = [_][]const u8{ opts.zig_exe, fallback_zig_version, "test", entry_rel, "--cache-dir", cache_abs };
            outcome = try invokeProcessProgress(io, allocator, argv[0..], fallback[0..], project.root_path, opts.timeout_ms, opts.progress);
        },
        .run => {
            const entry_rel = try project.entryPath(allocator, ex);
            const argv = [_][]const u8{ opts.zig_exe, "run", entry_rel, "--cache-dir", cache_abs };
            const fallback = [_][]const u8{ opts.zig_exe, fallback_zig_version, "run", entry_rel, "--cache-dir", cache_abs };
            outcome = try invokeProcessProgress(io, allocator, argv[0..], fallback[0..], project.root_path, opts.timeout_ms, opts.progress);
        },
        .@"build-test" => {
            const build_abs = try project.buildDirAbs(allocator, ex);
            const argv = [_][]const u8{ opts.zig_exe, "build", "test", "--cache-dir", cache_abs };
            const fallback = [_][]const u8{ opts.zig_exe, fallback_zig_version, "build", "test", "--cache-dir", cache_abs };
            outcome = try invokeProcessProgress(io, allocator, argv[0..], fallback[0..], build_abs, opts.timeout_ms, opts.progress);
        },
    }
    const elapsed_ms = elapsedMsSince(io, start_ns);

    var result: VerifyResult = .{
        .passed = false,
        .stdout = outcome.stdout,
        .stderr = outcome.stderr,
        .term = outcome.term,
        .timeout_ms = opts.timeout_ms,
        .elapsed_ms = elapsed_ms,
    };

    if (outcome.timed_out) {
        result.failure = .timeout;
        return result;
    }
    if (outcome.spawn_failed) {
        result.failure = .spawn_failed;
        return result;
    }
    if (outcome.stream_too_long) {
        result.failure = .compile_or_run_error;
        return result;
    }
    const term = outcome.term orelse {
        result.failure = .spawn_failed;
        return result;
    };
    result.exit_code = switch (term) {
        .exited => |code| code,
        else => null,
    };

    if (!term.success()) {
        result.failure = switch (ex.mode) {
            .@"test", .@"build-test" => .test_failed,
            .run => .nonzero_exit,
        };
        return result;
    }

    if (ex.mode == .run) {
        if (ex.expected_output) |expected| {
            if (!std.mem.eql(u8, normalizeOutput(result.stdout), normalizeOutput(expected))) {
                result.failure = .output_mismatch;
                return result;
            }
        }
    }

    result.passed = true;
    result.failure = null;
    return result;
}

const testing = std.testing;

test "verify: normalizeOutput trims whitespace" {
    try testing.expectEqualStrings("", normalizeOutput(" \t\r\n"));
    try testing.expectEqualStrings("hello", normalizeOutput("\t hello \r\n"));
    try testing.expectEqualStrings("a\nb", normalizeOutput("a\nb\n"));
    try testing.expectEqualStrings("x", normalizeOutput("x"));
}

test "verify: anyzig version issue detection" {
    try testing.expect(hasAnyzigVersionIssue("anyzig: error: TODO: no build.zig.zon file, maybe try determining zig version from build.zig?\n"));
    try testing.expect(hasAnyzigVersionIssue("no build.zig to pull a zig version from, you can:\n"));
    try testing.expect(hasAnyzigVersionIssue("anyzig: error: build.zig.zon is missing minimum_zig_version, either add it or run ' VERSION' to specify a version\n"));
    try testing.expect(!hasAnyzigVersionIssue("error: use of undeclared identifier 'x'\n"));
    try testing.expect(!hasAnyzigVersionIssue(""));
}

const ProgressTestCtx = struct {
    calls: usize = 0,
    last_ms: u64 = 0,

    fn tick(ctx: ?*anyopaque, elapsed_ms: u64) void {
        const self: *ProgressTestCtx = @ptrCast(@alignCast(ctx.?));
        self.calls += 1;
        self.last_ms = elapsed_ms;
    }
};

test "verify: runProcessProgress ticks while waiting and captures streams" {
    if (comptime builtin.os.tag == .windows) return error.SkipZigTest;
    const io = testing.io;
    var ctx: ProgressTestCtx = .{};
    const progress: Progress = .{ .ctx = &ctx, .tick = ProgressTestCtx.tick };
    const start_ns = Io.Clock.awake.now(io).nanoseconds;
    var outcome = try runProcessProgress(
        io,
        testing.allocator,
        &.{ "/bin/sh", "-c", "sleep 0.25; echo out; echo err >&2" },
        ".",
        5000,
        progress,
        start_ns,
    );
    defer testing.allocator.free(outcome.stdout);
    defer testing.allocator.free(outcome.stderr);
    try testing.expect(outcome.term != null);
    try testing.expect(outcome.term.?.success());
    try testing.expectEqualStrings("out\n", outcome.stdout);
    try testing.expectEqualStrings("err\n", outcome.stderr);
    try testing.expect(ctx.calls >= 2);
    try testing.expect(ctx.last_ms >= 200);
}

test "verify: runProcessProgress enforces timeout while waiting" {
    if (comptime builtin.os.tag == .windows) return error.SkipZigTest;
    const io = testing.io;
    var ctx: ProgressTestCtx = .{};
    const progress: Progress = .{ .ctx = &ctx, .tick = ProgressTestCtx.tick };
    const start_ns = Io.Clock.awake.now(io).nanoseconds;
    const outcome = try runProcessProgress(
        io,
        testing.allocator,
        &.{ "/bin/sh", "-c", "sleep 2" },
        ".",
        150,
        progress,
        start_ns,
    );
    defer testing.allocator.free(outcome.stdout);
    defer testing.allocator.free(outcome.stderr);
    try testing.expect(outcome.timed_out);
    try testing.expect(outcome.term == null);
    try testing.expect(ctx.calls >= 1);
}
