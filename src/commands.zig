const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;
const cli = @import("cli.zig");
const manifest = @import("manifest.zig");
const project_mod = @import("project.zig");
const Project = project_mod.Project;
const state_mod = @import("state.zig");
const State = state_mod.State;
const profile = @import("profile.zig");
const achievements = @import("achievements.zig");
const fireworks = @import("fireworks.zig");
const verify = @import("verify.zig");
const term = @import("term.zig");
const Output = term.Output;

fn trimmed(s: []const u8) []const u8 {
    return std.mem.trim(u8, s, " \t\r\n");
}

fn printError(out: *Output, comptime fmt: []const u8, args: anytype) !void {
    try out.setColor(.red);
    try out.write("error: ");
    try out.print(fmt, args);
    try out.write("\n");
    try out.setColor(.reset);
}

fn pathExists(io: Io, project: *const Project, rel: []const u8) bool {
    _ = project.root_dir.statFile(io, rel, .{}) catch return false;
    return true;
}

pub fn run(
    io: Io,
    arena: Allocator,
    gpa: Allocator,
    project: *Project,
    state: *State,
    out: *Output,
    name: ?[]const u8,
    vopts: verify.VerifyOptions,
) !u8 {
    var idx: usize = undefined;
    if (name) |n| {
        idx = project.findExercise(n) orelse {
            try printError(out, "No exercise found for '{s}'!", .{n});
            return 1;
        };
        state.current = project.manifest.exercises[idx].name;
        try state_mod.save(io, arena, project, state);
    } else {
        idx = state_mod.selectionIndex(project, state) orelse {
            try term.renderFinalMessage(out, project.manifest.final_message);
            return 0;
        };
    }

    const ex = &project.manifest.exercises[idx];
    const ex_path = manifest.trimTrailingSlashes(ex.path);

    var scratch_state = std.heap.ArenaAllocator.init(gpa);
    defer scratch_state.deinit();
    const scratch = scratch_state.allocator();
    var spinner = term.Spinner.init(out, "", term.modeCommand(ex.mode), ex_path);
    defer spinner.finish();
    var iter_opts = vopts;
    iter_opts.progress = spinner.progress();
    var result = try verify.verify(io, scratch, project, ex, iter_opts);
    spinner.finish();

    if (!result.passed) {
        const was_done = state.isDone(ex.name);
        if (was_done) {
            _ = try state.setDone(gpa, ex.name, false);
            try state_mod.save(io, arena, project, state);
        }
        try term.renderVerify(out, ex, &result);
        try out.write("\n");
        try term.renderKnowledge(out, ex, state.background);
        try out.write("\n");
        try term.renderHint(out, ex);
        return 1;
    }

    const changed = try state.setDone(gpa, ex.name, true);
    const next_idx = state_mod.nextPendingAfter(project, state, idx);
    if (next_idx) |ni| {
        state.current = project.manifest.exercises[ni].name;
    }
    if (changed or next_idx != null) {
        try state_mod.save(io, arena, project, state);
    }

    try term.renderVerify(out, ex, &result);
    const seed: u64 = @as(u64, state_mod.countDone(project, state)) * 37 + idx;
    try fireworks.animate(out, io, seed);
    try achievements.render(out, project, state);

    if (project.solutionPath(arena, ex)) |solution_rel| {
        if (pathExists(io, project, solution_rel)) {
            try out.write("Solution for comparison: ");
            try out.setColor(.cyan);
            try out.write(solution_rel);
            try out.setColor(.reset);
            try out.write("\n");
        }
    } else |_| {}

    try out.setColor(.green);
    try out.write("Exercise done ✓\n");
    try out.setColor(.reset);

    if (next_idx) |ni| {
        const next_ex = &project.manifest.exercises[ni];
        try out.write("Next exercise: ");
        try out.setColor(.cyan);
        try out.write(manifest.trimTrailingSlashes(next_ex.path));
        try out.setColor(.reset);
        try out.write("\n");
    } else {
        try out.write("\n");
        try term.renderFinalMessage(out, project.manifest.final_message);
    }
    return 0;
}

pub fn list(
    io: Io,
    arena: Allocator,
    project: *const Project,
    state: *const State,
    out: *Output,
    opts: cli.ListOptions,
) !u8 {
    const exercises = project.manifest.exercises;
    const total = exercises.len;
    const done = state_mod.countDone(project, state);
    const width = out.width(io);

    try out.setColor(.bold);
    try out.write("ziglings");
    try out.setColor(.reset);
    try out.write(" · progress: ");
    const bar_width: usize = if (width > 26) width - 24 else 0;
    try out.progressBar(done, total, bar_width);
    try out.write("\n\n");

    const Group = struct {
        topic: []const u8,
        items: std.ArrayList(usize) = .empty,
    };
    var groups: std.StringArrayHashMapUnmanaged(Group) = .empty;
    for (exercises, 0..) |ex, i| {
        const gop = try groups.getOrPut(arena, ex.topic);
        if (!gop.found_existing) {
            gop.value_ptr.* = .{ .topic = ex.topic };
        }
        try gop.value_ptr.items.append(arena, i);
    }

    var name_width: usize = 4;
    for (exercises) |ex| {
        if (ex.name.len > name_width) name_width = ex.name.len;
    }

    const selected = state_mod.selectionIndex(project, state);
    var iter = groups.iterator();
    while (iter.next()) |entry| {
        const group = entry.value_ptr.*;
        var group_total: usize = 0;
        var group_done: usize = 0;
        var visible: usize = 0;
        for (group.items.items) |idx| {
            group_total += 1;
            const ex = &exercises[idx];
            const is_done = state.isDone(ex.name);
            if (is_done) group_done += 1;
            if (!(opts.unsolved_only and is_done)) visible += 1;
        }
        if (opts.unsolved_only and visible == 0) continue;

        try out.setColor(.bold);
        try out.write(group.topic);
        try out.setColor(.reset);
        try out.print(" ({d}/{d})\n", .{ group_done, group_total });

        for (group.items.items) |idx| {
            const ex = &exercises[idx];
            const is_done = state.isDone(ex.name);
            if (opts.unsolved_only and is_done) continue;
            const is_selected = selected != null and selected.? == idx;

            if (is_selected) {
                try out.setColor(.cyan);
                try out.write("> ");
                try out.setColor(.reset);
            } else {
                try out.write("  ");
            }
            if (is_done) {
                try out.setColor(.green);
                try out.write("DONE");
                try out.setColor(.reset);
            } else {
                try out.setColor(.yellow);
                try out.write("TODO");
                try out.setColor(.reset);
            }
            try out.write("  ");
            try out.write(ex.name);
            const pad = if (name_width > ex.name.len) name_width - ex.name.len else 0;
            var p: usize = 0;
            while (p < pad + 2) : (p += 1) try out.write(" ");
            try out.setColor(.cyan);
            try out.write(manifest.trimTrailingSlashes(ex.path));
            try out.setColor(.reset);
            try out.write("\n");
        }
        try out.write("\n");
    }

    if (selected) |sel| {
        const ex = &exercises[sel];
        try out.setColor(.bold);
        try out.write("Next: ");
        try out.setColor(.reset);
        try out.print("{s} — ", .{ex.name});
        try out.setColor(.cyan);
        try out.write(manifest.trimTrailingSlashes(ex.path));
        try out.setColor(.reset);
        try out.write("\n");
    } else {
        try term.renderFinalMessage(out, project.manifest.final_message);
    }
    return 0;
}

pub fn hint(
    project: *const Project,
    state: *const State,
    out: *Output,
    name: ?[]const u8,
) !u8 {
    var idx: usize = undefined;
    var label: []const u8 = "Current exercise: ";
    if (name) |n| {
        idx = project.findExercise(n) orelse {
            try printError(out, "No exercise found for '{s}'!", .{n});
            return 1;
        };
        label = "Exercise: ";
    } else {
        idx = state_mod.selectionIndex(project, state) orelse {
            try term.renderFinalMessage(out, project.manifest.final_message);
            return 0;
        };
    }
    const ex = &project.manifest.exercises[idx];
    try out.write(label);
    try out.setColor(.cyan);
    try out.write(manifest.trimTrailingSlashes(ex.path));
    try out.setColor(.reset);
    try out.write("\n\n");

    try term.renderKnowledge(out, ex, state.background);
    try out.write("\n");
    try term.renderHint(out, ex);
    return 0;
}

pub fn reset(
    io: Io,
    arena: Allocator,
    gpa: Allocator,
    project: *const Project,
    state: *State,
    out: *Output,
    name: ?[]const u8,
    all: bool,
) !u8 {
    if (all) return resetAll(io, arena, gpa, project, state, out);

    var maybe_idx: ?usize = null;
    if (name) |n| {
        maybe_idx = project.findExercise(n) orelse {
            try printError(out, "No exercise found for '{s}'!", .{n});
            return 1;
        };
    }
    if (maybe_idx == null) {
        if (state.current) |cur| {
            if (project.findExercise(cur)) |ci| maybe_idx = ci;
        }
    }
    if (maybe_idx == null) maybe_idx = state_mod.selectionIndex(project, state);
    const idx = maybe_idx orelse {
        try printError(out, "No exercise to reset", .{});
        return 1;
    };

    const ex = &project.manifest.exercises[idx];
    const ex_rel = manifest.trimTrailingSlashes(ex.path);
    const template_rel = project.templatePath(arena, ex) catch |err| {
        try printError(out, "Invalid exercise path for '{s}': {s}", .{ ex.name, @errorName(err) });
        return 1;
    };
    const template_stat = project.root_dir.statFile(io, template_rel, .{}) catch |err| {
        try printError(out, "Template not found: {s}; cannot reset ({s})", .{ template_rel, @errorName(err) });
        return 1;
    };

    if (template_stat.kind == .directory) {
        if (!std.mem.startsWith(u8, ex_rel, manifest.EXERCISES_PREFIX) or std.mem.indexOf(u8, ex_rel, "..") != null) {
            try printError(out, "Refusing to reset unsafe path: {s}", .{ex_rel});
            return 1;
        }
        const existing = project.root_dir.statFile(io, ex_rel, .{}) catch |err| switch (err) {
            error.FileNotFound => null,
            else => return err,
        };
        if (existing) |stat| {
            if (stat.kind == .directory) {
                try project.root_dir.deleteTree(io, ex_rel);
            } else {
                project.root_dir.deleteFile(io, ex_rel) catch {};
            }
        }
        if (std.fs.path.dirname(ex_rel)) |parent| {
            project.root_dir.createDirPath(io, parent) catch {};
        }
        try project.root_dir.createDirPath(io, ex_rel);
        try copyDir(io, project.root_dir, template_rel, project.root_dir, ex_rel, arena);
    } else {
        const data = try project.root_dir.readFileAlloc(io, template_rel, arena, .limited(1 << 24));
        if (std.fs.path.dirname(ex_rel)) |parent| {
            project.root_dir.createDirPath(io, parent) catch {};
        }
        try project.root_dir.writeFile(io, .{ .sub_path = ex_rel, .data = data });
    }

    _ = try state.setDone(gpa, ex.name, false);
    state.current = ex.name;
    try state_mod.save(io, arena, project, state);

    try out.write("The exercise ");
    try out.setColor(.cyan);
    try out.write(ex_rel);
    try out.setColor(.reset);
    try out.write(" has been reset\n");
    return 0;
}

fn resetAll(
    io: Io,
    arena: Allocator,
    gpa: Allocator,
    project: *const Project,
    state: *State,
    out: *Output,
) !u8 {
    const templates_stat = project.root_dir.statFile(io, "templates", .{}) catch |err| {
        try printError(out, "Cannot reset all exercises: templates/ is missing ({s})", .{@errorName(err)});
        return 1;
    };
    if (templates_stat.kind != .directory) {
        try printError(out, "Cannot reset all exercises: templates is not a directory", .{});
        return 1;
    }

    if (project.root_dir.statFile(io, "exercises", .{})) |stat| {
        if (stat.kind == .directory) {
            project.root_dir.deleteTree(io, "exercises") catch |err| {
                try printError(out, "Failed to remove exercises/ ({s})", .{@errorName(err)});
                return 1;
            };
        } else {
            project.root_dir.deleteFile(io, "exercises") catch |err| {
                try printError(out, "Failed to remove exercises ({s})", .{@errorName(err)});
                return 1;
            };
        }
    } else |err| switch (err) {
        error.FileNotFound => {},
        else => {
            try printError(out, "Failed to inspect exercises/ ({s})", .{@errorName(err)});
            return 1;
        },
    }

    project.root_dir.createDirPath(io, "exercises") catch |err| {
        try printError(out, "Failed to create exercises/ ({s})", .{@errorName(err)});
        return 1;
    };
    copyDir(io, project.root_dir, "templates", project.root_dir, "exercises", arena) catch |err| {
        try printError(out, "Failed to restore exercises from templates/ ({s})", .{@errorName(err)});
        return 1;
    };

    state.clearDone(gpa);
    state.current = if (project.manifest.exercises.len > 0) project.manifest.exercises[0].name else null;
    state_mod.save(io, arena, project, state) catch |err| {
        try printError(out, "Failed to save cleared state ({s})", .{@errorName(err)});
        return 1;
    };

    try out.setColor(.green);
    try out.print("Reset all {d} exercises from templates; progress cleared", .{project.manifest.exercises.len});
    try out.setColor(.reset);
    try out.write("\n");
    return 0;
}

fn copyDir(
    io: Io,
    src_root: Io.Dir,
    src_rel: []const u8,
    dst_root: Io.Dir,
    dst_rel: []const u8,
    arena: Allocator,
) !void {
    var src_dir = try src_root.openDir(io, src_rel, .{ .iterate = true });
    defer src_dir.close(io);
    try dst_root.createDirPath(io, dst_rel);
    var dst_dir = try dst_root.openDir(io, dst_rel, .{});
    defer dst_dir.close(io);

    var it = src_dir.iterate();
    while (try it.next(io)) |entry| {
        switch (entry.kind) {
            .directory => {
                const src_child = try std.fs.path.join(arena, &.{ src_rel, entry.name });
                const dst_child = try std.fs.path.join(arena, &.{ dst_rel, entry.name });
                try copyDir(io, src_root, src_child, dst_root, dst_child, arena);
            },
            .file, .sym_link => {
                const data = try src_dir.readFileAlloc(io, entry.name, arena, .limited(1 << 24));
                try dst_dir.writeFile(io, .{ .sub_path = entry.name, .data = data });
            },
            else => {},
        }
    }
}

const SortEntry = struct { name: []const u8, kind: Io.File.Kind };

fn sortEntryLess(_: void, a: SortEntry, b: SortEntry) bool {
    return std.mem.lessThan(u8, a.name, b.name);
}

fn renderSolutionDir(
    io: Io,
    project: *const Project,
    rel: []const u8,
    arena: Allocator,
    out: *Output,
) !void {
    var dir = try project.root_dir.openDir(io, rel, .{ .iterate = true });
    defer dir.close(io);
    var entries: std.ArrayList(SortEntry) = .empty;
    var it = dir.iterate();
    while (try it.next(io)) |entry| {
        const name = try arena.dupe(u8, entry.name);
        try entries.append(arena, .{ .name = name, .kind = entry.kind });
    }
    std.mem.sort(SortEntry, entries.items, {}, sortEntryLess);
    for (entries.items) |entry| {
        const child = try std.fs.path.join(arena, &.{ rel, entry.name });
        switch (entry.kind) {
            .directory => try renderSolutionDir(io, project, child, arena, out),
            .file => {
                const data = project.root_dir.readFileAlloc(io, child, arena, .limited(1 << 24)) catch continue;
                try out.setColor(.bold);
                try out.print("--- {s} ---\n", .{child});
                try out.setColor(.reset);
                try out.write(data);
                if (data.len == 0 or data[data.len - 1] != '\n') try out.write("\n");
                try out.write("\n");
            },
            else => {},
        }
    }
}

pub fn solution(
    io: Io,
    arena: Allocator,
    project: *const Project,
    state: *const State,
    out: *Output,
    name: ?[]const u8,
    path_only: bool,
) !u8 {
    var idx: usize = undefined;
    if (name) |n| {
        idx = project.findExercise(n) orelse {
            try printError(out, "No exercise found for '{s}'!", .{n});
            return 1;
        };
    } else {
        idx = state_mod.selectionIndex(project, state) orelse {
            try term.renderFinalMessage(out, project.manifest.final_message);
            return 0;
        };
    }
    const ex = &project.manifest.exercises[idx];
    const solution_rel = project.solutionPath(arena, ex) catch {
        try printError(out, "No solution found for '{s}'", .{ex.name});
        return 1;
    };
    const stat = project.root_dir.statFile(io, solution_rel, .{}) catch {
        try printError(out, "No solution found for '{s}'", .{ex.name});
        return 1;
    };
    if (path_only) {
        try out.write(solution_rel);
        try out.write("\n");
        return 0;
    }
    try out.setColor(.bold);
    try out.write("Solution: ");
    try out.setColor(.reset);
    try out.setColor(.cyan);
    try out.write(solution_rel);
    try out.setColor(.reset);
    try out.write("\n\n");
    if (stat.kind == .directory) {
        try renderSolutionDir(io, project, solution_rel, arena, out);
    } else {
        const data = try project.root_dir.readFileAlloc(io, solution_rel, arena, .limited(1 << 24));
        try out.write(data);
        if (data.len == 0 or data[data.len - 1] != '\n') try out.write("\n");
    }
    return 0;
}

pub fn checkAll(
    io: Io,
    arena: Allocator,
    gpa: Allocator,
    project: *const Project,
    state: *State,
    out: *Output,
    vopts: verify.VerifyOptions,
) !u8 {
    const exercises = project.manifest.exercises;
    const total = exercises.len;
    try out.print("Checking all {d} exercises...\n", .{total});

    for (exercises, 0..) |_, i| {
        const ex = &exercises[i];
        const ex_path = manifest.trimTrailingSlashes(ex.path);
        const cmd = term.modeCommand(ex.mode);
        var prefix_buf: [32]u8 = undefined;
        const prefix = std.fmt.bufPrint(&prefix_buf, "[{d}/{d}] ", .{ i + 1, total }) catch "";
        if (!out.tty) {
            try out.print("{s}正在验证 {s}（{s}）...\n", .{ prefix, ex_path, cmd });
            try out.flush();
        }
        var spinner = term.Spinner.init(out, prefix, cmd, ex_path);
        defer spinner.finish();
        var iter_opts = vopts;
        iter_opts.progress = spinner.progress();
        var scratch_state = std.heap.ArenaAllocator.init(gpa);
        defer scratch_state.deinit();
        const scratch = scratch_state.allocator();
        const result = try verify.verify(io, scratch, project, ex, iter_opts);
        spinner.finish();
        _ = try state.setDone(gpa, ex.name, result.passed);
        if (result.passed) {
            try out.setColor(.green);
            try out.write("DONE     ");
            try out.setColor(.reset);
        } else {
            try out.setColor(.red);
            try out.write("PENDING  ");
            try out.setColor(.reset);
        }
        try out.write(ex.name);
        try term.writeTiming(out, result.elapsed_ms);
        try out.write("\n");
        try out.flush();
    }

    var first_pending: ?usize = null;
    for (exercises, 0..) |ex, i| {
        if (!state.isDone(ex.name)) {
            first_pending = i;
            break;
        }
    }
    if (first_pending) |pending_idx| {
        const current_done = if (state.current) |cur| blk: {
            const ci = project.findExercise(cur) orelse break :blk true;
            break :blk state.isDone(exercises[ci].name);
        } else true;
        if (current_done) state.current = exercises[pending_idx].name;
    }

    try state_mod.save(io, arena, project, state);

    const done = state_mod.countDone(project, state);
    const pending = total - done;
    try out.write("\n");
    try out.print("{d}/{d} done · {d} pending\n", .{ done, total, pending });

    if (first_pending) |pending_idx| {
        try out.print("{d}/{d} exercises pending. The first: ", .{ pending, total });
        try out.setColor(.cyan);
        try out.write(manifest.trimTrailingSlashes(exercises[pending_idx].path));
        try out.setColor(.reset);
        try out.write("\n");
        return 1;
    }
    try term.renderFinalMessage(out, project.manifest.final_message);
    return 0;
}

pub fn init(
    io: Io,
    arena: Allocator,
    project: *const Project,
    out: *Output,
    opts: cli.InitOptions,
    zig_exe: []const u8,
    background: ?profile.Background,
) !u8 {
    inline for (.{ "exercises", "templates", "solutions" }) |dir_name| {
        const stat = project.root_dir.statFile(io, dir_name, .{}) catch |err| {
            if (std.mem.eql(u8, dir_name, "exercises")) {
                try printError(out, "Not a ziglings workspace: missing exercises/ directory. Run \"ziglings reset --all\" to restore it from templates/ and clear all progress.", .{});
            } else {
                try printError(out, "Not a ziglings workspace: missing {s}/ directory ({s}).", .{ dir_name, @errorName(err) });
            }
            return 1;
        };
        if (stat.kind != .directory) {
            try printError(out, "Not a ziglings workspace: {s} is not a directory.", .{dir_name});
            return 1;
        }
    }

    const version_argv = [_][]const u8{ zig_exe, "version" };
    const version_fallback = [_][]const u8{ zig_exe, verify.fallback_zig_version, "version" };
    const outcome = verify.invokeProcess(io, arena, version_argv[0..], version_fallback[0..], project.root_path, 10_000) catch |err| {
        try printError(out, "Failed to run \"zig version\". Is Zig installed? Set ZIGLINGS_ZIG or pass --zig <exe>. ({s})", .{@errorName(err)});
        return 1;
    };
    const version_ok = if (outcome.term) |t| t.success() else false;
    if (!version_ok) {
        try printError(out, "Failed to run \"zig version\". Is Zig installed? Set ZIGLINGS_ZIG or pass --zig <exe>.", .{});
        return 1;
    }

    const existing = project.root_dir.statFile(io, state_mod.STATE_FILE, .{}) catch |err| switch (err) {
        error.FileNotFound => null,
        else => return err,
    };
    if (existing != null) {
        if (!opts.force) {
            try out.write("It looks like ziglings is already initialized in this directory. Run \"ziglings\" or \"ziglings list\" to start.\n");
            return 1;
        }
        project.root_dir.rename(state_mod.STATE_FILE, project.root_dir, state_mod.STATE_BAK, io) catch {};
    }

    var fresh: State = .{};
    if (project.manifest.exercises.len > 0) {
        fresh.current = project.manifest.exercises[0].name;
    }
    fresh.background = background orelse (try profile.ask(io, out));
    try state_mod.save(io, arena, project, &fresh);

    const welcome = trimmed(project.manifest.welcome_message);
    if (welcome.len > 0) {
        try out.write(welcome);
        try out.write("\n\n");
    }
    try out.setColor(.green);
    try out.write("Initialization done ✓");
    try out.setColor(.reset);
    try out.write("\n");
    try out.write("Run `ziglings` to get started.\n");
    return 0;
}
