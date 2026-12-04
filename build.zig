// Build script for the fiber scheduler assignment.
// Each task is built as its own program, linked against the provided
// context library (/opt/asp/libcontext.a), and run with `zig build <name>`.
// Unit tests in src/tests.zig run with `zig build test`.
const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // One step per task program
    addTask(b, target, optimize, "task1a", "src/task1_message.zig");
    addTask(b, target, optimize, "task1b", "src/task1_stack.zig");
    addTask(b, target, optimize, "task1c", "src/task1_goo.zig");
    addTask(b, target, optimize, "task2a", "src/task2_fiber.zig");
    addTask(b, target, optimize, "task2b", "src/task2_scheduler.zig");
    addTask(b, target, optimize, "task2c", "src/task2_data.zig");
    addTask(b, target, optimize, "task3a", "src/task3_yield.zig");
    addTask(b, target, optimize, "task3b", "src/task3_producer_consumer.zig");

    // Unit tests, linked against libcontext like the task programs
    const tests = b.addTest(.{
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/tests.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    tests.root_module.addObjectFile(.{ .cwd_relative = "/opt/asp/libcontext.a" });

    const run_tests = b.addRunArtifact(tests);
    const test_step = b.step("test", "Run the unit tests");
    test_step.dependOn(&run_tests.step);
}

// Builds one task as its own program, links the provided context
// library, and adds a step so it can be run with `zig build <name>`.
fn addTask(
    b: *std.Build,
    target: std.Build.ResolvedTarget,
    optimize: std.builtin.OptimizeMode,
    name: []const u8,
    path: []const u8,
) void {
    const task = b.addExecutable(.{
        .name = name,
        .root_module = b.createModule(.{
            .root_source_file = b.path(path),
            .target = target,
            .optimize = optimize,
        }),
    });

    // Link the assembly library that provides get_context,
    // set_context and swap_context
    task.root_module.addObjectFile(.{ .cwd_relative = "/opt/asp/libcontext.a" });

    b.installArtifact(task);

    const run = b.addRunArtifact(task);
    const step = b.step(name, b.fmt("Run {s}", .{name}));
    step.dependOn(&run.step);
}
