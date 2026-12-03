// Task 2a: the Fiber type. A fiber bundles its own stack with a context that
// starts running a function on that stack. A Fiber must be set up in place
// (init takes *Fiber) and never copied afterwards, because the context's rsp
// points into the fiber's own stack field.
const ctx = @import("context.zig");

// Builds a context that will start running `func` on `stack`.
pub fn makeContext(stack: []u8, func: *const fn () noreturn) ctx.Context {
    // sp points to the END of the stack (stacks grow downwards)
    var sp: [*]u8 = stack.ptr + stack.len;

    // align sp to 16 bytes (AND -16)
    sp = @ptrFromInt(@intFromPtr(sp) & ~@as(usize, 15));

    // move sp down 128 (red zone)
    sp -= 128;

    // move sp down 8 more: a normal call pushes an 8-byte return address,
    // so functions expect sp to be 8 bytes off a multiple of 16 on entry
    sp -= 8;

    var c = ctx.Context{};
    c.rip = @ptrFromInt(@intFromPtr(func));
    c.rsp = @ptrCast(sp);
    return c;
}

pub const Fiber = struct {
    stack: [64 * 1024]u8 = undefined, // 64 KiB
    context: ctx.Context = .{},
    data: ?*anyopaque = null, // optional pointer to the fiber's shared data

    // Sets up THIS fiber (through the pointer) to run func on its own stack,
    // with an optional pointer to data the fiber can fetch with get_data.
    pub fn init(self: *Fiber, func: *const fn () noreturn, data: ?*anyopaque) void {
        self.context = makeContext(&self.stack, func);
        self.data = data;
    }

    // Gives back a pointer to this fiber's real context, not a copy.
    pub fn getContext(self: *Fiber) *ctx.Context {
        return &self.context;
    }
};
