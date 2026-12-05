// Task 3b
const std = @import("std");
const Fiber = @import("fiber.zig").Fiber;
const sched = @import("scheduler.zig");

const Mailbox = struct {
    value: i32 = 0,
    full: bool = false,
    done: bool = false,
};

var mailbox = Mailbox{};
var producer: Fiber = undefined;
var consumer: Fiber = undefined;

fn getMailbox() *Mailbox {
    return @ptrCast(@alignCast(sched.get_data().?));
}

fn produce() noreturn {
    const mb = getMailbox();

    for (1..6) |n| {
        while (mb.full) sched.yield();

        mb.value = @intCast(n);
        mb.full = true;
        std.debug.print("produced {d}\n", .{mb.value});

        sched.yield();
    }

    mb.done = true;
    sched.fiber_exit();
}

fn consume() noreturn {
    const mb = getMailbox();

    while (true) {
        while (!mb.full) {
            if (mb.done) sched.fiber_exit();
            sched.yield();
        }

        std.debug.print("consumed {d}\n", .{mb.value});
        mb.full = false;

        sched.yield();
    }
}

pub fn main() void {
    producer.init(&produce, &mailbox);
    consumer.init(&consume, &mailbox);

    sched.spawn(&producer);
    sched.spawn(&consumer);

    sched.do_it();
}
