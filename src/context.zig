// snapshot of the CPU - extern so the order matches the assembly
pub const Context = extern struct {
    rip: ?*anyopaque = null,
    rsp: ?*anyopaque = null,
    rbx: ?*anyopaque = null,
    rbp: ?*anyopaque = null,
    r12: ?*anyopaque = null,
    r13: ?*anyopaque = null,
    r14: ?*anyopaque = null,
    r15: ?*anyopaque = null,
};

// save where we are right now
pub extern fn get_context(c: *Context) c_int;

/// Jumps to the state saved in `c`. Never returns normally.
pub extern fn set_context(c: *Context) void;

/// Saves the current state into `out`, then jumps to `in`.
pub extern fn swap_context(out: *Context, in: *Context) void;
