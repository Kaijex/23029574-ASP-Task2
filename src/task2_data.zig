// Task 2c: passing data to fibers. Both fibers get a pointer to the same
// global d. func1 prints d and adds 1; func2 then prints the updated value,
// showing the fibers share data through get_data.
const std = @import("std");
const Fiber = @import("fiber.zig").Fiber;
const sched = @import("scheduler.zig");

// Globals, so the fibers and d never move.
var d: i32 = 10;
var f1: Fiber = undefined;
var f2: Fiber = undefined;

fn func1() noreturn {
    // turn the ?*anyopaque back into a usable *i32
    const dp: *i32 = @ptrCast(@alignCast(sched.get_data().?));
    std.debug.print("fiber 1: {d}\n", .{dp.*});
    dp.* += 1;
    sched.fiber_exit();
}

fn func2() noreturn {
    const dp: *i32 = @ptrCast(@alignCast(sched.get_data().?));
    std.debug.print("fiber 2: {d}\n", .{dp.*});
    sched.fiber_exit();
}

pub fn main() void {
    f2.init(&func2, &d);
    f1.init(&func1, &d);

    sched.spawn(&f1);
    sched.spawn(&f2);

    sched.do_it();
}
