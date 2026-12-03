// Task 2b: the spec's scheduler example. Two fibers are spawned and do_it
// runs them in FIFO order; each fiber hands control back with fiber_exit.
const std = @import("std");
const Fiber = @import("fiber.zig").Fiber;
const sched = @import("scheduler.zig");

// Global, so the fibers (and their stacks) never move.
var f1: Fiber = undefined;
var f2: Fiber = undefined;

fn func1() noreturn {
    std.debug.print("fiber 1\n", .{});
    sched.fiber_exit();
}

fn func2() noreturn {
    std.debug.print("fiber 2\n", .{});
    sched.fiber_exit();
}

pub fn main() void {
    f2.init(&func2, null);
    f1.init(&func1, null);

    sched.spawn(&f1);
    sched.spawn(&f2);

    sched.do_it();
}
