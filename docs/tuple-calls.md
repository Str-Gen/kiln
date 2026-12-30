# Calling functions with heterogeneous tuples

The [earlier adapters](function-adapters.md) work with individual
arguments. Here the argument list is a value whose fields can have
different types. See the [Boost procedures](references.md#boosthof-and-fusion-tuple-calls).

## F293 · Unpack borrowed fields

`unpack(f, args)` calls f exactly once with the fields of args in
order. For `Tuple[]()` it calls f with no arguments. The callback
takes each field by immutable borrow and may capture local state,
return a movable result or raise. Propagate its result or failure.
The caller keeps the tuple and can reuse it in either case. A
callback cannot retain a field reference beyond the borrow. No
element copy, move, allocation or destruction is required by unpack.

On this pin `Tuple.consume_elements` visits fields individually by
transfer and the splat operator accepts a VariadicPack. Build that
pack one reference at a time. At depth i the pack has precisely
the final i fields in order, with the original types and origins.
Prepending the preceding field maintains the invariant. The last specialization checks
each type and forwards the complete pack. There is no library
arity limit. Compiler resources bound practical arities.

For k fields there are k+1 specializations. Before inlining, forming
all intermediate packs can take O(1+k²) reference slots and work.
The final call uses k arguments. With a fixed tuple type the adapter
overhead is constant, independent of the sizes of referenced data.
These bounds exclude the callback.

## F294 · Permute owned arguments

`TuplePermutation[2, 0, 1].apply(args^)` forms a new tuple from
the third, first and second fields respectively. The zero-based
indices must be a permutation of all input positions. Reject
wrong arity, duplicates and out-of-range indices at compile time.
The empty permutation accepts the empty tuple. Pass the result
to unpack to call a function in a different argument order.

Like the pinned Tuple.reverse, apply consumes its input. Earlier
borrows cannot outlive this transfer. Field types follow the
chosen indices. Each input is moved into one optional slot and
each slot is taken exactly once during construction of the
result, so no user copy operation is required. Work and scratch
are O(1+k) for k fields with constant-time moves and bounded
field sizes. More generally the slots need the combined field
storage plus tags and padding. No dynamic index or heap table
is required. Pairwise uniqueness checks run at compile time.

## F295 · Bind a tuple prefix

`bind_front(f, prefix^)` takes an ordinary function or callable
with a known signature and owns it and the tuple. Each type in
prefix must exactly match the corresponding borrowed parameter
of f. The prefix can be empty or cover the entire signature.
Construction performs no calls. Pass the remaining fields as
individual borrowed arguments to the result. Calling the adapter
with no arguments runs a fully bound function.

On each call the adapter lends its fields, adds the supplied
suffix, invokes f once and forwards its result or failure. Reuse
is valid after a failure. The owned prefix moves with the adapter
and is released when it dies. Existing borrows of a moved tuple
end at binding. Each invocation has the same bounds as unpack
on the full signature. Binding takes O(1+p) field moves and
stores the p fields and the callback inline. The adapter adds
no heap allocations. This generalizes binding one leading field
with partial and lets callers reuse move-only trailing arguments.

On the pinned compiler the private standard-library tuple trait
supplies the type list used to determine p. An exact Tuple type
check precedes binding. The remaining types are tabulated from
parameter p onward at compile time. No run-time count is needed.

## F296 · Fuse the call signature

`fused(f)` owns f and returns a callable that borrows a single
tuple with exactly the parameter types of f. Construction takes
one move and stores f inline. It performs no call. Move the
adapter into another algorithm to transfer f along with it. An
adapter holding a closure remains subject to its capture lifetimes.

Each invocation calls unpack once, with the same result, errors,
ownership and bounds. A nullary function still takes a single
empty tuple through this adapter. To bind a prefix and later
supply a tuple of trailing arguments, use
`fused(bind_front(f, prefix^))`. The tail remains reusable.
