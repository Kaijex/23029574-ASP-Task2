// bindings for the provided assembly lib (/opt/asp/libcontext.a)
// saved CPU state: rip, rsp + callee-saved regs
// extern = same field order as the assembly expects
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

// save current point into C
pub extern fn get_context(c: *Context) c_int;

/// load c then jump there
pub extern fn set_context(c: *Context) void;

/// saves current into out, jump to in
pub extern fn swap_context(out: *Context, in: *Context) void;
