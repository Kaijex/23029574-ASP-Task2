// Task 2b: a FIFO queue of fiber pointers, stored in a fixed-size ring buffer
// (no allocator). Indices wrap round with %, so slots are reused as fibers
// are pushed and popped.
const std = @import("std");
const Fiber = @import("fiber.zig").Fiber;

pub const FiberQueue = struct {
    items: [64]*Fiber = undefined,
    head: usize = 0, // index of the front item
    count: usize = 0, // how many are queued

    // Adds f to the back of the queue.
    pub fn push(self: *FiberQueue, f: *Fiber) void {
        std.debug.assert(self.count < self.items.len); // queue full
        const tail = (self.head + self.count) % self.items.len;
        self.items[tail] = f;
        self.count += 1;
    }

    // Removes and returns the front fiber, or null if the queue is empty.
    pub fn pop(self: *FiberQueue) ?*Fiber {
        if (self.count == 0) return null;
        const f = self.items[self.head];
        self.head = (self.head + 1) % self.items.len;
        self.count -= 1;
        return f;
    }
};
