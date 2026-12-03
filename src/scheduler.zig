// Task 2b: the Scheduler. It holds a queue of fibers and runs them in order.
// do_it saves a bookmark with get_context, then jumps into the next fiber.
// When a fiber finishes it calls fiber_exit, which jumps back to the bookmark,
// so do_it pops the next fiber. When the queue is empty, do_it returns.
const ctx = @import("context.zig");
const Fiber = @import("fiber.zig").Fiber;
const FiberQueue = @import("queue.zig").FiberQueue;

pub const Scheduler = struct {
    fibers: FiberQueue = .{},
    context: ctx.Context = .{}, // the scheduler's bookmark
    current: ?*Fiber = null, // the fiber running right now (null if none)

    // Adds a fiber to the run queue.
    pub fn spawn(self: *Scheduler, f: *Fiber) void {
        self.fibers.push(f);
    }

    // Runs every queued fiber, one after another.
    pub fn do_it(self: *Scheduler) void {
        // bookmark: each fiber_exit comes back to this point
        _ = ctx.get_context(&self.context);

        // run the next fiber; if the queue is empty, fall through and return
        if (self.fibers.pop()) |f| {
            self.current = f;
            ctx.set_context(f.getContext());
        }

        // queue empty: no fiber is running any more
        self.current = null;
    }

    // Returns the running fiber's data, or null if there is no running fiber.
    pub fn get_data(self: *Scheduler) ?*anyopaque {
        if (self.current) |f| return f.data;
        return null;
    }

    // Called by a fiber when it is finished: go back to the scheduler.
    pub fn fiber_exit(self: *Scheduler) noreturn {
        ctx.set_context(&self.context);
        unreachable;
    }
};

// the one global scheduler
var s = Scheduler{};

// the API from the spec: these just call into s
pub fn spawn(f: *Fiber) void {
    s.spawn(f);
}

pub fn do_it() void {
    s.do_it();
}

pub fn fiber_exit() noreturn {
    s.fiber_exit();
}

pub fn get_data() ?*anyopaque {
    return s.get_data();
}
