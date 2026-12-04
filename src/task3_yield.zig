// Task 3a: yield. f1 prints, then yields so f2 can run, then resumes where it
// left off and prints again. Expected order: fiber 1 before, fiber 2,
// fiber 1 after.
const std = @import("std");
const Fiber = @import("fiber.zig").Fiber;
const sched = @import("scheduler.zig");

// Global, so the fibers (and their stacks) never move.
var f1: Fiber = undefined;
var f2: Fiber = undefined;

fn func1() noreturn {
    std.debug.print("fiber 1 before\n", .{});
    sched.yield(); // pause here and let the other fibers run
    std.debug.print("fiber 1 after\n", .{});
    sched.fiber_exit();
}

fn func2() noreturn {
    std.debug.print("fiber 2\n", .{});
    sched.fiber_exit();
}

pub fn main() void {
    f1.init(&func1, null);
    f2.init(&func2, null);

    sched.spawn(&f1);
    sched.spawn(&f2);

    sched.do_it();
}
