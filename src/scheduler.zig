// Task 2b: the Scheduler
const ctx = @import("context.zig");
const Fiber = @import("fiber.zig").Fiber;
const FiberQueue = @import("queue.zig").FiberQueue;

pub const Scheduler = struct {
    fibers: FiberQueue = .{},
    context: ctx.Context = .{}, // the schedulers bookmark
    current: ?*Fiber = null, // the fiber running right now

    // adds a fiber to the run queue
    pub fn spawn(self: *Scheduler, f: *Fiber) void {
        self.fibers.push(f);
    }

    // runs every queued fiber one after another
    pub fn do_it(self: *Scheduler) void {
        // each fiberexit comes back to this point
        _ = ctx.get_context(&self.context);

        // run the next fiber, if the queue is empty retur
        if (self.fibers.pop()) |f| {
            self.current = f;
            ctx.set_context(f.getContext());
        }

        // queue empty = no fiber is running any more
        self.current = null;
    }

    // Returns the running fibers data, or null if there is no running fiber
    pub fn get_data(self: *Scheduler) ?*anyopaque {
        if (self.current) |f| return f.data;
        return null;
    }

    pub fn yield(self: *Scheduler) void {
        const f = self.current.?;
        self.fibers.push(f);
        ctx.swap_context(f.getContext(), &self.context);
    }

    // called by a fiber when it is finished and goes back to schheduler
    pub fn fiber_exit(self: *Scheduler) noreturn {
        ctx.set_context(&self.context);
        unreachable;
    }
};

// the one global scheduler
var s = Scheduler{};

// the api from the spec, these call into f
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

pub fn yield() void {
    s.yield();
}
