// Task 2c
const std = @import("std");
const Fiber = @import("fiber.zig").Fiber;
const sched = @import("scheduler.zig");

var d: i32 = 10;
var f1: Fiber = undefined;
var f2: Fiber = undefined;

fn func1() noreturn {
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
