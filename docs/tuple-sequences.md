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
