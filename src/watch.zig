const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const builtin = @import("builtin");
const manifest = @import("manifest.zig");
const project_mod = @import("project.zig");
const Project = project_mod.Project;
const state_mod = @import("state.zig");
const State = state_mod.State;
const achievements = @import("achievements.zig");
const fireworks = @import("fireworks.zig");
const verify = @import("verify.zig");
const term = @import("term.zig");
const Output = term.Output;
const ExerciseInfo = manifest.ExerciseInfo;

pub const WatchOptions = struct {
    name: ?[]const u8 = null,
    poll_ms: u32 = 300,
    debounce_ms: u32 = 120,
    dwell_ms: u32 = 600,
    auto_advance: bool = true,
    verbose: verify.VerifyOptions = .{},
};

pub const Fingerprint = struct {
    hash: u64 = 0,
    count: usize = 0,
    valid: bool = false,

    pub fn eql(self: Fingerprint, other: Fingerprint) bool {
        return self.valid and other.valid and self.hash == other.hash and self.count == other.count;
    }
};

const fnv_offset_basis: u64 = 14695981039346656037;
const fnv_prime: u64 = 1099511628211;

fn fnvMix(hash: *u64, bytes: []const u8) void {
    for (bytes) |byte| {
        hash.* ^= byte;
        hash.* = hash.* *% fnv_prime;
    }
}

fn mixMeta(hash: *u64, mtime_ns: i96, size: u64) void {
    var buf: [64]u8 = undefined;
    const text = std.fmt.bufPrint(&buf, "{d}:{d};", .{ mtime_ns, size }) catch return;
    fnvMix(hash, text);
}

fn fingerprintFile(io: Io, root_dir: Io.Dir, rel: []const u8, hash: *u64, count: *usize) bool {
    const stat = root_dir.statFile(io, rel, .{}) catch return false;
    fnvMix(hash, "F");
    fnvMix(hash, rel);
    mixMeta(hash, stat.mtime.nanoseconds, stat.size);
    count.* += 1;
    return true;
}

fn skippedDirName(name: []const u8) bool {
    return std.mem.eql(u8, name, ".zig-cache") or
        std.mem.eql(u8, name, "zig-out") or
        std.mem.eql(u8, name, ".ziglings-cache") or
        std.mem.eql(u8, name, ".git");
}

const DirEntryInfo = struct { name: []const u8, kind: Io.File.Kind };

fn dirEntryLess(_: void, a: DirEntryInfo, b: DirEntryInfo) bool {
    return std.mem.lessThan(u8, a.name, b.name);
}

fn fingerprintDir(
    io: Io,
    root_dir: Io.Dir,
    rel: []const u8,
    hash: *u64,
    count: *usize,
    arena: Allocator,
) bool {
    var dir = root_dir.openDir(io, rel, .{ .iterate = true }) catch return false;
    defer dir.close(io);
    var entries: std.ArrayList(DirEntryInfo) = .empty;
    var iterator = dir.iterate();
    while (true) {
        const maybe_entry = iterator.next(io) catch return false;
        const entry = maybe_entry orelse break;
        if (entry.kind == .directory and skippedDirName(entry.name)) continue;
        const name = arena.dupe(u8, entry.name) catch return false;
        entries.append(arena, .{ .name = name, .kind = entry.kind }) catch return false;
    }
    std.mem.sort(DirEntryInfo, entries.items, {}, dirEntryLess);
    fnvMix(hash, "D");
    fnvMix(hash, rel);
    for (entries.items) |entry| {
        const child = std.fs.path.join(arena, &.{ rel, entry.name }) catch return false;
        switch (entry.kind) {
            .directory => {
                if (!fingerprintDir(io, root_dir, child, hash, count, arena)) return false;
            },
            .file, .sym_link => {
                const stat = root_dir.statFile(io, child, .{}) catch return false;
                fnvMix(hash, "F");
                fnvMix(hash, child);
                mixMeta(hash, stat.mtime.nanoseconds, stat.size);
                count.* += 1;
            },
            else => {},
        }
    }
    return true;
}

pub fn watchedFingerprint(
    io: Io,
    project: *const Project,
    ex: *const ExerciseInfo,
    arena: Allocator,
) Fingerprint {
    var hash: u64 = fnv_offset_basis;
    var count: usize = 0;
    var ok = true;
    const path_rel = manifest.trimTrailingSlashes(ex.path);
    switch (ex.mode) {
        .@"test", .run => {
            if (manifest.isDirectoryPath(path_rel)) {
                ok = fingerprintDir(io, project.root_dir, path_rel, &hash, &count, arena);
            } else {
                ok = fingerprintFile(io, project.root_dir, path_rel, &hash, &count);
            }
        },
        .@"build-test" => {
            const build_rel = manifest.buildDirRel(arena, ex) catch return .{ .valid = false };
            ok = fingerprintDir(io, project.root_dir, build_rel, &hash, &count, arena);
            if (ok and !manifest.isDirectoryPath(path_rel)) {
                const inside = pathWithin(path_rel, build_rel);
                if (!inside) {
                    ok = fingerprintFile(io, project.root_dir, path_rel, &hash, &count);
                }
            }
        },
    }
    return .{ .hash = hash, .count = count, .valid = ok };
}

fn pathWithin(rel: []const u8, dir: []const u8) bool {
    if (rel.len <= dir.len) return false;
    if (!std.mem.startsWith(u8, rel, dir)) return false;
    return rel[dir.len] == '/';
}

fn saveState(io: Io, gpa: Allocator, project: *const Project, state: *const State) !void {
    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    try state_mod.save(io, arena_state.allocator(), project, state);
}

fn sleepMs(io: Io, ms: u32) bool {
    if (ms == 0) return true;
    io.sleep(Io.Duration.fromMilliseconds(@intCast(ms)), .awake) catch return false;
    return true;
}

var resume_requested = std.atomic.Value(bool).init(false);

const SigT = switch (builtin.os.tag) {
    .windows => c_int,
    else => std.posix.SIG,
};

fn handleSigCont(_: SigT) callconv(.c) void {
    resume_requested.store(true, .seq_cst);
}

fn takeResumeRequest() bool {
    return resume_requested.swap(false, .seq_cst);
}

const SigContGuard = struct {
    active: bool = false,
    old: if (builtin.os.tag == .windows) void else std.posix.Sigaction = undefined,

    fn install(self: *SigContGuard) void {
        if (comptime builtin.os.tag == .windows) return;
        const act: std.posix.Sigaction = .{
            .handler = .{ .handler = handleSigCont },
            .mask = std.posix.sigemptyset(),
            .flags = 0,
        };
        var old: std.posix.Sigaction = undefined;
        std.posix.sigaction(.CONT, &act, &old);
        self.old = old;
        self.active = true;
    }

    fn restore(self: *SigContGuard) void {
        if (comptime builtin.os.tag == .windows) return;
        if (!self.active) return;
        std.posix.sigaction(.CONT, &self.old, null);
        self.active = false;
    }
};

const WatchRender = struct {
    show_hint: bool = false,
    show_knowledge: bool = false,
    show_achievements: bool = false,
    keys_enabled: bool = false,
    advancing_to: ?[]const u8 = null,
    finished: bool = false,
};

const KeyReader = if (builtin.os.tag == .windows) struct {
    active: bool = false,

    fn init(_: Io) @This() {
        return .{};
    }

    fn deinit(_: *@This()) void {}

    fn pollKey(_: *@This()) ?u8 {
        return null;
    }
} else struct {
    original: std.posix.termios = undefined,
    old_sigint: std.posix.Sigaction = undefined,
    installed_sigint: bool = false,
    active: bool = false,

    var signal_original: std.posix.termios = undefined;
    var signal_active: bool = false;

    fn handleInterrupt(_: SigT) callconv(.c) void {
        if (signal_active) {
            std.posix.tcsetattr(std.posix.STDIN_FILENO, .FLUSH, signal_original) catch {};
            signal_active = false;
        }
        std.process.exit(130);
    }

    fn init(io: Io) @This() {
        const stdin = Io.File.stdin();
        const stdin_is_tty = stdin.isTty(io) catch false;
        if (!stdin_is_tty) return .{};

        const original = std.posix.tcgetattr(std.posix.STDIN_FILENO) catch return .{};
        var raw = original;
        raw.lflag.ICANON = false;
        raw.lflag.ECHO = false;
        raw.cc[@backingInt(std.posix.V.MIN)] = 0;
        raw.cc[@backingInt(std.posix.V.TIME)] = 0;
        std.posix.tcsetattr(std.posix.STDIN_FILENO, .FLUSH, raw) catch return .{};

        const act: std.posix.Sigaction = .{
            .handler = .{ .handler = handleInterrupt },
            .mask = std.posix.sigemptyset(),
            .flags = 0,
        };
        var old: std.posix.Sigaction = undefined;
        std.posix.sigaction(.INT, &act, &old);

        signal_original = original;
        signal_active = true;
        return .{
            .original = original,
            .old_sigint = old,
            .installed_sigint = true,
            .active = true,
        };
    }

    fn deinit(self: *@This()) void {
        if (self.installed_sigint) {
            std.posix.sigaction(.INT, &self.old_sigint, null);
            self.installed_sigint = false;
        }
        if (self.active) {
            signal_active = false;
            std.posix.tcsetattr(std.posix.STDIN_FILENO, .FLUSH, self.original) catch {};
            self.active = false;
        }
    }

    fn pollKey(self: *@This()) ?u8 {
        if (!self.active) return null;
        var fds = [_]std.posix.pollfd{.{
            .fd = std.posix.STDIN_FILENO,
            .events = std.posix.POLL.IN,
            .revents = 0,
        }};
        const ready = std.posix.poll(&fds, 0) catch return null;
        if (ready == 0) return null;
        if ((fds[0].revents & std.posix.POLL.IN) == 0) return null;
        var buf: [1]u8 = undefined;
        const n = std.posix.read(std.posix.STDIN_FILENO, &buf) catch return null;
        if (n == 0) return null;
        return buf[0];
    }
};

const ScreenCache = struct {
    valid: bool = false,
    ex: *const ExerciseInfo = undefined,
    result: verify.VerifyResult = undefined,
    mode: WatchRender = .{},
};

const RedrawCtx = struct {
    io: Io,
    out: *Output,
    project: *const Project,
    state: *const State,
    cache: *ScreenCache,
    keys: *KeyReader,
    gpa: Allocator,
    refresh_requested: bool = false,

    fn redraw(self: *const RedrawCtx) void {
        if (self.cache.valid) {
            var tmp_state = std.heap.ArenaAllocator.init(self.gpa);
            defer tmp_state.deinit();
            renderWatchScreen(
                self.io,
                self.out,
                self.project,
                self.state,
                self.cache.ex,
                &self.cache.result,
                self.cache.mode,
                tmp_state.allocator(),
            ) catch return;
        } else {
            self.out.clearScreen() catch {};
        }
        self.out.flush() catch {};
    }

    fn handleKeys(self: *RedrawCtx) void {
        while (self.keys.pollKey()) |key| {
            if (!self.cache.valid) continue;
            if (self.cache.result.passed or self.cache.mode.finished) continue;
            switch (key) {
                'h', 'H' => {
                    self.cache.mode.show_hint = !self.cache.mode.show_hint;
                    self.redraw();
                },
                'x', 'X' => {
                    self.cache.mode.show_knowledge = !self.cache.mode.show_knowledge;
                    self.redraw();
                },
                'a', 'A' => {
                    self.cache.mode.show_achievements = !self.cache.mode.show_achievements;
                    self.redraw();
                },
                'r', 'R' => {
                    self.refresh_requested = true;
                    break;
                },
                else => {},
            }
        }
    }
};

const WaitResult = enum { completed, refresh, quit };

fn sleepWithRedraw(io: Io, ms: u32, redraw: *RedrawCtx) WaitResult {
    var remaining = ms;
    while (remaining > 0) {
        const slice: u32 = @min(remaining, 50);
        if (!sleepMs(io, slice)) return .quit;
        remaining -= slice;
        redraw.handleKeys();
        if (redraw.refresh_requested) {
            redraw.refresh_requested = false;
            return .refresh;
        }
        if (takeResumeRequest()) redraw.redraw();
    }
    return .completed;
}

const WatchProgress = struct {
    spinner: *term.Spinner,
    redraw: *const RedrawCtx,

    fn tick(ctx: ?*anyopaque, elapsed_ms: u64) void {
        const self: *WatchProgress = @ptrCast(@alignCast(ctx orelse return));
        if (takeResumeRequest()) {
            self.spinner.finish();
            self.redraw.redraw();
        }
        self.spinner.tick(elapsed_ms) catch {};
    }
};

fn renderWatchScreen(
    io: Io,
    out: *Output,
    project: *const Project,
    state: *const State,
    ex: *const ExerciseInfo,
    result: *const verify.VerifyResult,
    mode: WatchRender,
    arena: Allocator,
) !void {
    try out.clearScreen();
    try term.renderVerify(out, ex, result);
    if (result.passed) {
        if (project.solutionPath(arena, ex)) |solution_rel| {
            if (project.root_dir.statFile(io, solution_rel, .{})) |_| {
                try out.write("Solution for comparison: ");
                try out.setColor(.cyan);
                try out.write(solution_rel);
                try out.setColor(.reset);
                try out.write("\n");
            } else |_| {}
        } else |_| {}
        try out.setColor(.green);
        try out.write("Exercise done ✓\n");
        try out.setColor(.reset);
        try achievements.render(out, project, state);
        if (mode.advancing_to) |next_name| {
            try out.print("Advancing to next exercise: {s}\n", .{next_name});
        }
    } else {
        if (mode.show_knowledge) {
            try out.write("\n");
            try term.renderKnowledge(out, ex, state.background);
        }
        if (mode.show_hint) {
            try out.write("\n");
            try term.renderHint(out, ex);
        }
        if (mode.show_achievements) {
            try achievements.render(out, project, state);
        }
    }

    if (mode.finished) {
        try out.write("\n");
        try term.renderFinalMessage(out, project.manifest.final_message);
        return;
    }

    const done = state_mod.countDone(project, state);
    const total = project.manifest.exercises.len;
    const width = out.width(io);
    const bar_width: usize = if (width > 14) width - 10 else 0;
    try out.write("\n");
    try out.write("Progress: ");
    try out.progressBar(done, total, bar_width);
    try out.write("\n");
    try out.write("Current exercise: ");
    try out.setColor(.cyan);
    try out.write(manifest.trimTrailingSlashes(ex.path));
    try out.setColor(.reset);
    try out.write("\n");
    if (!result.passed and mode.keys_enabled) {
        try out.write("按 h ");
        try out.write(if (mode.show_hint) "隐藏提示" else "显示提示");
        try out.write(" · 按 x ");
        try out.write(if (mode.show_knowledge) "隐藏知识铺垫" else "显示知识铺垫");
        try out.write(" · 按 a ");
        try out.write(if (mode.show_achievements) "隐藏成就" else "显示成就");
        try out.write(" · 按 r 刷新 · ");
    }
    try out.write("Watching for changes... (Ctrl-C to quit)\n");
}

fn presentScreen(
    io: Io,
    out: *Output,
    project: *const Project,
    state: *const State,
    ex: *const ExerciseInfo,
    result: *const verify.VerifyResult,
    mode: WatchRender,
    cache: *ScreenCache,
    cache_arena_state: *std.heap.ArenaAllocator,
    gpa: Allocator,
) !void {
    _ = cache_arena_state.reset(.retain_capacity);
    const cache_arena = cache_arena_state.allocator();
    cache.valid = false;
    const cached: verify.VerifyResult = .{
        .passed = result.passed,
        .stdout = try cache_arena.dupe(u8, result.stdout),
        .stderr = try cache_arena.dupe(u8, result.stderr),
        .term = result.term,
        .failure = result.failure,
        .exit_code = result.exit_code,
        .timeout_ms = result.timeout_ms,
        .elapsed_ms = result.elapsed_ms,
    };
    cache.ex = ex;
    cache.result = cached;
    cache.mode = mode;
    cache.valid = true;
    var tmp_state = std.heap.ArenaAllocator.init(gpa);
    defer tmp_state.deinit();
    try renderWatchScreen(io, out, project, state, ex, &cache.result, mode, tmp_state.allocator());
    try out.flush();
    _ = takeResumeRequest();
}

fn celebrateSuccess(
    io: Io,
    out: *Output,
    project: *const Project,
    state: *const State,
    idx: usize,
) !void {
    try out.clearScreen();
    try out.flush();
    const seed: u64 = @as(u64, state_mod.countDone(project, state)) * 37 + idx;
    try fireworks.animate(out, io, seed);
    try achievements.render(out, project, state);
    try out.flush();
    io.sleep(Io.Duration.fromMilliseconds(450), .awake) catch {};
}

pub fn watch(
    io: Io,
    arena: Allocator,
    gpa: Allocator,
    project: *Project,
    state: *State,
    out: *Output,
    opts: WatchOptions,
) !u8 {
    _ = arena;
    if (!out.tty) {
        try out.write("watch mode requires a terminal/TTY; use \"ziglings run\" or \"ziglings list\"\n");
        return 1;
    }

    var idx: usize = undefined;
    if (opts.name) |name| {
        idx = project.findExercise(name) orelse {
            try out.setColor(.red);
            try out.print("error: No exercise found for '{s}'!\n", .{name});
            try out.setColor(.reset);
            return 1;
        };
        state.current = project.manifest.exercises[idx].name;
        try saveState(io, gpa, project, state);
    } else {
        idx = state_mod.selectionIndex(project, state) orelse {
            try term.renderFinalMessage(out, project.manifest.final_message);
            try out.flush();
            return 0;
        };
        state.current = project.manifest.exercises[idx].name;
        try saveState(io, gpa, project, state);
    }

    var sig_guard: SigContGuard = .{};
    sig_guard.install();
    defer sig_guard.restore();
    _ = takeResumeRequest();

    var key_reader = KeyReader.init(io);
    defer key_reader.deinit();

    var screen_cache: ScreenCache = .{};
    var screen_arena_state = std.heap.ArenaAllocator.init(gpa);
    defer screen_arena_state.deinit();
    var redraw_ctx: RedrawCtx = .{
        .io = io,
        .out = out,
        .project = project,
        .state = state,
        .cache = &screen_cache,
        .keys = &key_reader,
        .gpa = gpa,
    };

    while (true) {
        const ex = &project.manifest.exercises[idx];
        if (takeResumeRequest()) redraw_ctx.redraw();

        var pre_fp: Fingerprint = .{};
        {
            var fp_arena_state = std.heap.ArenaAllocator.init(gpa);
            defer fp_arena_state.deinit();
            pre_fp = watchedFingerprint(io, project, ex, fp_arena_state.allocator());
        }

        var scratch_state = std.heap.ArenaAllocator.init(gpa);
        defer scratch_state.deinit();
        const scratch = scratch_state.allocator();
        var spinner = term.Spinner.init(out, "", term.modeCommand(ex.mode), manifest.trimTrailingSlashes(ex.path));
        defer spinner.finish();
        var watch_progress: WatchProgress = .{ .spinner = &spinner, .redraw = &redraw_ctx };
        var iter_opts = opts.verbose;
        iter_opts.progress = .{ .ctx = &watch_progress, .tick = WatchProgress.tick };
        const result = try verify.verify(io, scratch, project, ex, iter_opts);
        spinner.finish();
        const was_done = state.isDone(ex.name);

        if (result.passed) {
            const changed = try state.setDone(gpa, ex.name, true);
            if (changed) try saveState(io, gpa, project, state);
            try celebrateSuccess(io, out, project, state, idx);
            if (opts.auto_advance) {
                const next_idx = state_mod.nextPendingAfter(project, state, idx);
                if (next_idx) |ni| {
                    const next_ex = &project.manifest.exercises[ni];
                    const next_name = next_ex.name;
                    try presentScreen(io, out, project, state, ex, &result, .{ .advancing_to = next_name, .keys_enabled = key_reader.active }, &screen_cache, &screen_arena_state, gpa);
                    switch (sleepWithRedraw(io, opts.dwell_ms, &redraw_ctx)) {
                        .quit => return 0,
                        .completed, .refresh => {},
                    }
                    state.current = next_ex.name;
                    idx = ni;
                    try saveState(io, gpa, project, state);
                    continue;
                }
                try presentScreen(io, out, project, state, ex, &result, .{ .finished = true }, &screen_cache, &screen_arena_state, gpa);
                return 0;
            }
            try presentScreen(io, out, project, state, ex, &result, .{ .keys_enabled = key_reader.active }, &screen_cache, &screen_arena_state, gpa);
        } else {
            if (was_done) {
                const changed = try state.setDone(gpa, ex.name, false);
                if (changed) try saveState(io, gpa, project, state);
            }
            var fail_mode: WatchRender = .{ .keys_enabled = key_reader.active };
            if (screen_cache.valid and screen_cache.ex == ex and !screen_cache.result.passed) {
                fail_mode.show_hint = screen_cache.mode.show_hint;
                fail_mode.show_knowledge = screen_cache.mode.show_knowledge;
                fail_mode.show_achievements = screen_cache.mode.show_achievements;
            }
            try presentScreen(io, out, project, state, ex, &result, fail_mode, &screen_cache, &screen_arena_state, gpa);
        }

        var post_fp: Fingerprint = .{};
        {
            var fp_arena_state = std.heap.ArenaAllocator.init(gpa);
            defer fp_arena_state.deinit();
            post_fp = watchedFingerprint(io, project, ex, fp_arena_state.allocator());
        }
        if (pre_fp.valid and post_fp.valid and !post_fp.eql(pre_fp)) {
            // Edits happened while verifying; rerun immediately.
            continue;
        }
        var last_fp: Fingerprint = if (post_fp.valid) post_fp else if (pre_fp.valid) pre_fp else .{ .valid = false };

        wait_loop: while (true) {
            switch (sleepWithRedraw(io, opts.poll_ms, &redraw_ctx)) {
                .quit => return 0,
                .refresh => break :wait_loop,
                .completed => {},
            }
            var fp: Fingerprint = .{};
            {
                var fp_arena_state = std.heap.ArenaAllocator.init(gpa);
                defer fp_arena_state.deinit();
                fp = watchedFingerprint(io, project, ex, fp_arena_state.allocator());
            }
            if (!fp.valid) continue;
            if (!last_fp.valid) {
                last_fp = fp;
                break;
            }
            if (fp.eql(last_fp)) continue;

            var current_fp = fp;
            var tries: usize = 0;
            while (tries < 3) : (tries += 1) {
                switch (sleepWithRedraw(io, opts.debounce_ms, &redraw_ctx)) {
                    .quit => return 0,
                    .refresh => break :wait_loop,
                    .completed => {},
                }
                var next_fp: Fingerprint = .{};
                {
                    var fp_arena_state = std.heap.ArenaAllocator.init(gpa);
                    defer fp_arena_state.deinit();
                    next_fp = watchedFingerprint(io, project, ex, fp_arena_state.allocator());
                }
                if (!next_fp.valid) continue;
                if (next_fp.eql(current_fp)) break;
                current_fp = next_fp;
            }
            last_fp = current_fp;
            break;
        }
    }
}

const testing = std.testing;

test "watch: SIGCONT resume request flag is set and consumed" {
    resume_requested.store(false, .seq_cst);
    const sig: SigT = switch (builtin.os.tag) {
        .windows => 0,
        else => .CONT,
    };
    handleSigCont(sig);
    try testing.expect(takeResumeRequest());
    try testing.expect(!takeResumeRequest());
}

test "watch: fingerprint detects file changes and directory recursive changes" {
    const io = testing.io;
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    try tmp.dir.createDirPath(io, "exercises/t");

    var exercises = [_]ExerciseInfo{
        .{ .name = "a", .topic = "t", .path = "exercises/t/a.zig", .hint = "h" },
        .{ .name = "multi", .topic = "t", .path = "exercises/t/multifile", .mode = .@"test", .entry = "main.zig", .hint = "h" },
    };
    const project: Project = .{
        .io = io,
        .root_dir = tmp.dir,
        .root_path = "/tmp/ziglings-watch-test",
        .manifest = .{ .format_version = 1, .exercises = &exercises },
        .parsed = null,
    };

    var arena_state = std.heap.ArenaAllocator.init(testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();

    const missing_fp = watchedFingerprint(io, &project, &exercises[0], arena);
    try testing.expect(!missing_fp.valid);

    try tmp.dir.writeFile(io, .{ .sub_path = "exercises/t/a.zig", .data = "one\n" });
    const fp1 = watchedFingerprint(io, &project, &exercises[0], arena);
    try testing.expect(fp1.valid);
    try tmp.dir.writeFile(io, .{ .sub_path = "exercises/t/a.zig", .data = "two longer\n" });
    const fp2 = watchedFingerprint(io, &project, &exercises[0], arena);
    try testing.expect(fp2.valid);
    try testing.expect(!fp1.eql(fp2));
    const fp2_again = watchedFingerprint(io, &project, &exercises[0], arena);
    try testing.expect(fp2.eql(fp2_again));

    // Directory (multifile) fingerprint includes sibling files and ignores cache dirs.
    try tmp.dir.createDirPath(io, "exercises/t/multifile");
    try tmp.dir.writeFile(io, .{ .sub_path = "exercises/t/multifile/main.zig", .data = "const h = @import(\"helper.zig\");\n" });
    try tmp.dir.writeFile(io, .{ .sub_path = "exercises/t/multifile/helper.zig", .data = "pub const x = 1;\n" });
    const dfp1 = watchedFingerprint(io, &project, &exercises[1], arena);
    try testing.expect(dfp1.valid);

    try tmp.dir.writeFile(io, .{ .sub_path = "exercises/t/multifile/helper.zig", .data = "pub const x = 2;\n" });
    const dfp2 = watchedFingerprint(io, &project, &exercises[1], arena);
    try testing.expect(dfp2.valid);
    try testing.expect(!dfp1.eql(dfp2));

    try tmp.dir.createDirPath(io, "exercises/t/multifile/.zig-cache");
    try tmp.dir.writeFile(io, .{ .sub_path = "exercises/t/multifile/.zig-cache/ignored.zig", .data = "ignored" });
    const dfp3 = watchedFingerprint(io, &project, &exercises[1], arena);
    try testing.expect(dfp2.eql(dfp3));
}
