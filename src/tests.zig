// unit tests for the fiber library (tasks 1 to 3), run with zig build test.
// fibers can't easily hand back their output, so the test fibers write a
// number into a log when they run, and each test checks the log afterwards.
const std = @import("std");
const expect = std.testing.expect;
const expectEqual = std.testing.expectEqual;
const expectEqualSlices = std.testing.expectEqualSlices;

const ctx = @import("context.zig");
const fiber = @import("fiber.zig");
const Fiber = fiber.Fiber;
const FiberQueue = @import("queue.zig").FiberQueue;
const sched = @import("scheduler.zig");

var f1: Fiber = undefined;
var f2: Fiber = undefined;

var log: [8]u8 = undefined;
var log_len: usize = 0;

fn record(x: u8) void {
    log[log_len] = x;
    log_len += 1;
}

fn writeOne() noreturn {
    record(1);
    sched.fiber_exit();
}

fn writeTwo() noreturn {
    record(2);
    sched.fiber_exit();
}

test "Context is 64 bytes with rip at offset 0 and rsp at offset 8" {
    try expectEqual(@as(usize, 64), @sizeOf(ctx.Context));
    try expectEqual(@as(usize, 0), @offsetOf(ctx.Context, "rip"));
    try expectEqual(@as(usize, 8), @offsetOf(ctx.Context, "rsp"));
}

test "makeContext gives an aligned rsp and rip pointing at the function" {
    var stack: [4096]u8 = undefined;
    const c = fiber.makeContext(&stack, &writeOne);

    try expectEqual(@as(usize, 0), (@intFromPtr(c.rsp.?) + 8) % 16);

    try expectEqual(@intFromPtr(&writeOne), @intFromPtr(c.rip.?));
}

test "queue pops fibers in the order they were pushed" {
    var q = FiberQueue{};
    q.push(&f1);
    q.push(&f2);

    try expectEqual(@as(?*Fiber, &f1), q.pop());
    try expectEqual(@as(?*Fiber, &f2), q.pop());
}

test "queue pop on an empty queue returns null" {
    var q = FiberQueue{};
    try expectEqual(@as(?*Fiber, null), q.pop());
}

test "scheduler runs fibers in spawn order" {
    log_len = 0;
    f1.init(&writeOne, null);
    f2.init(&writeTwo, null);

    sched.spawn(&f1);
    sched.spawn(&f2);
    sched.do_it();

    try expectEqualSlices(u8, &.{ 1, 2 }, log[0..log_len]);
}

var seen_data: ?*anyopaque = null;

fn saveData() noreturn {
    seen_data = sched.get_data();
    sched.fiber_exit();
}

test "get_data returns the pointer the fiber was given" {
    var value: i32 = 42;
    f1.init(&saveData, &value);

    sched.spawn(&f1);
    sched.do_it();

    try expectEqual(@as(?*anyopaque, &value), seen_data);
}

fn yieldOnce() noreturn {
    record(1); // before
    sched.yield();
    record(3); // after
    sched.fiber_exit();
}

test "yield gives before, other fiber, after" {
    log_len = 0;
    f1.init(&yieldOnce, null);
    f2.init(&writeTwo, null);

    sched.spawn(&f1);
    sched.spawn(&f2);
    sched.do_it();

    try expectEqualSlices(u8, &.{ 1, 2, 3 }, log[0..log_len]);
}

const Mailbox = struct {
    value: u8 = 0,
    full: bool = false,
    done: bool = false,
};

fn getMailbox() *Mailbox {
    return @ptrCast(@alignCast(sched.get_data().?));
}

fn produce() noreturn {
    const mb = getMailbox();
    for (1..6) |n| {
        while (mb.full) sched.yield();
        mb.value = @intCast(n);
        mb.full = true;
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
        record(mb.value);
        mb.full = false;
        sched.yield();
    }
}

test "producer/consumer passes 1 to 5 in order" {
    log_len = 0;
    var mailbox = Mailbox{};
    f1.init(&produce, &mailbox);
    f2.init(&consume, &mailbox);

    sched.spawn(&f1);
    sched.spawn(&f2);
    sched.do_it();

    try expectEqualSlices(u8, &.{ 1, 2, 3, 4, 5 }, log[0..log_len]);
}
