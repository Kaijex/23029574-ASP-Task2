// Unit tests for the fiber library (Tasks 1 to 3), run with `zig build test`.
// Fibers can't easily hand back their output, so the test fibers write a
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

// Global fibers, so they (and their stacks) never move. Each test re-inits them.
var f1: Fiber = undefined;
var f2: Fiber = undefined;

// The log: each test fiber records a number here when it runs.
var log: [8]u8 = undefined;
var log_len: usize = 0;

fn record(x: u8) void {
    log[log_len] = x;
    log_len += 1;
}

// Test fiber functions (file scope, like in the task files).
fn writeOne() noreturn {
    record(1);
    sched.fiber_exit();
}

fn writeTwo() noreturn {
    record(2);
    sched.fiber_exit();
}

// Test 1: Context matches the layout the assembly expects
test "Context is 64 bytes with rip at offset 0 and rsp at offset 8" {
    try expectEqual(@as(usize, 64), @sizeOf(ctx.Context));
    try expectEqual(@as(usize, 0), @offsetOf(ctx.Context, "rip"));
    try expectEqual(@as(usize, 8), @offsetOf(ctx.Context, "rsp"));
}

// Test 2: makeContext sets up rsp and rip correctly
test "makeContext gives an aligned rsp and rip pointing at the function" {
    var stack: [4096]u8 = undefined;
    const c = fiber.makeContext(&stack, &writeOne);

    // rsp is 8 bytes off a multiple of 16, as if a call had pushed a return address
    try expectEqual(@as(usize, 0), (@intFromPtr(c.rsp.?) + 8) % 16);

    // rip is the address of the function
    try expectEqual(@intFromPtr(&writeOne), @intFromPtr(c.rip.?));
}

// Test 3: the queue is first in, first out
test "queue pops fibers in the order they were pushed" {
    var q = FiberQueue{};
    q.push(&f1);
    q.push(&f2);

    try expectEqual(@as(?*Fiber, &f1), q.pop());
    try expectEqual(@as(?*Fiber, &f2), q.pop());
}

// Test 4: popping an empty queue gives null
test "queue pop on an empty queue returns null" {
    var q = FiberQueue{};
    try expectEqual(@as(?*Fiber, null), q.pop());
}

// Test 5: the scheduler runs fibers in spawn order
test "scheduler runs fibers in spawn order" {
    log_len = 0;
    f1.init(&writeOne, null);
    f2.init(&writeTwo, null);

    sched.spawn(&f1);
    sched.spawn(&f2);
    sched.do_it();

    try expectEqualSlices(u8, &.{ 1, 2 }, log[0..log_len]);
}

// Test 6: get_data gives back the pointer the fiber was created with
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

// Test 7: yield lets the other fiber run, then resumes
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

// Test 8: producer/consumer passes 1 to 5 in order through shared data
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
        record(mb.value); // log each number received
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
