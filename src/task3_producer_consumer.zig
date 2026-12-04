// Task 3b: yield combined with get_data and shared data (producer/consumer).
// Both fibers get a pointer to the same one-item Mailbox as their data.
// The producer puts the numbers 1 to 5 in the mailbox and the consumer takes
// them out, the two taking turns with yield.
const std = @import("std");
const Fiber = @import("fiber.zig").Fiber;
const sched = @import("scheduler.zig");

// A one-item mailbox shared by the two fibers.
const Mailbox = struct {
    value: i32 = 0,
    full: bool = false, // is there a number waiting?
    done: bool = false, // has the producer finished?
};

// Globals, so the mailbox and fibers never move.
var mailbox = Mailbox{};
var producer: Fiber = undefined;
var consumer: Fiber = undefined;

// Gets the running fiber's data back as a *Mailbox.
fn getMailbox() *Mailbox {
    return @ptrCast(@alignCast(sched.get_data().?));
}

fn produce() noreturn {
    const mb = getMailbox();

    for (1..6) |n| {
        // the consumer hasn't taken the last number yet: give it a turn
        while (mb.full) sched.yield();

        mb.value = @intCast(n);
        mb.full = true;
        std.debug.print("produced {d}\n", .{mb.value});

        sched.yield(); // let the consumer take it
    }

    mb.done = true;
    sched.fiber_exit();
}

fn consume() noreturn {
    const mb = getMailbox();

    while (true) {
        // nothing waiting: stop if the producer is finished, otherwise wait
        while (!mb.full) {
            if (mb.done) sched.fiber_exit();
            sched.yield();
        }

        std.debug.print("consumed {d}\n", .{mb.value});
        mb.full = false;

        sched.yield(); // let the producer make the next one
    }
}

pub fn main() void {
    producer.init(&produce, &mailbox);
    consumer.init(&consume, &mailbox);

    sched.spawn(&producer);
    sched.spawn(&consumer);

    sched.do_it();
}
