// Task 3a
const std = @import("std");
const Fiber = @import("fiber.zig").Fiber;
const sched = @import("scheduler.zig");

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
