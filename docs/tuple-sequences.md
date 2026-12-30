# Heterogeneous tuple sequences

These helpers complement the [call adapters](tuple-calls.md). Positions
and type lists are compile-time values. Fields may be nested tuples
and support movement without supporting copies. The bounds below
exclude work performed by user-defined field operations.

## F353 · Contiguous subsequences

`TupleSlice[first, stop].apply(fields^)` consumes the owner and
returns an independent tuple containing exactly the fields with
indices in [first, stop), in their original order with their
original types. Require 0 ≤ first ≤ stop ≤ arity at compile time.
An empty slice, including the sole valid slice of an empty tuple,
returns `Tuple[]`. All borrows of the input expire at the transfer.

The selected indices are consecutive and distinct. Transfer each
field to an optional slot, take each selected slot once and drop
any unselected values when the slots go out of scope. Use O(1+n)
time and inline temporary slots for n fields. The adapter does
not allocate on the heap. Drop order is unspecified.

## F354 · Join two borrowed tuples

`tuple_join(left, right)` returns a read-only view over both owners.
For arities p and q, `len(view)` is p+q. Access `view[i]` with a
compile-time index in [0,p+q). A position below p names the same
field in left. A later position names field i−p in right. Both
empty and identical operands are allowed. Each reference keeps
the original field type, including nested tuples and move-only
payloads. Use the standard library's consuming `Tuple.concat`
when an independent owner is needed.

Both owners must outlive the view and all references read from it.
Finish using these borrows before moving or replacing either owner.
Joining, copying the view, reading its length and accessing a field
each take constant time and space. The view stores two pointers.
Compile-time type concatenation and index selection perform no
field copies, transfers, allocation or run-time branching.

## F355 · Traverse pairs of fields

`tuple_pairs(left, right, visit)` requires tuples of equal arity n.
For each index i in ascending order call `visit[i](left[i], right[i])`
with two borrows. Each pair can have different types. Use the
corresponding tuple's `Ts[i]` in the callback signature. The
compile-time index permits a separate operation at each position.
Empty inputs perform no calls. A thrown error escapes immediately.
Effects through the failing call remain visible. Neither tuple is
consumed or modified, and the same tuple may be passed twice.

The unrolled loop visits each pair exactly once on success. It
does O(1+n) work, stores no result array and uses O(1) runtime
scratch outside the visitor. Generated calls scale with arity.
Keep the inputs unchanged for the duration of the operation.

## F356 · Fold heterogeneous fields from the left

`tuple_fold(row, seed^, step)` consumes the initial state and
borrows the tuple. Starting at field zero, pass the current state
by transfer and one field by borrow to `step[i]`. Its return
becomes the new state. The accumulator has one fixed movable, deinitializable type and
may be move-only. For example, a string builder can append a
different representation for each field.

Use `TupleFold[S0, S1, …, Sn].apply(row, seed^, step)` for a
state whose type changes after each step. Supply one movable, deinitializable state type
per prefix including the empty prefix. For field i of an n-field
tuple the callback consumes Si and returns Si+1. The seed has
type S0 and the result has type Sn. Check the length and callback
types at compile time. The corresponding type list is available
as `States`.

Both variants return the seed unchanged on an empty row. A
failure stops immediately. The failing callback owns the last
state, any effects are retained and no later fields are visited.
Keep the tuple unchanged for the duration of the fold. Each
successful step extends the folded prefix by exactly one field.
No associativity, identity or commutativity is required.

Use O(1+n) time and transfers outside callbacks. The fixed-type
loop uses constant scratch measured in states. The changing-type
version specializes one call per prefix with O(1+n) frames and
at most the sum of the declared state sizes in temporary storage
before inlining. Neither adapter allocates a heap buffer.
