# B09 · ring views

CircularBuffer.chunks() already lends two read-only spans in logical
order. End all borrows before mutation, movement or destruction.
linearize() preserves capacity, length and order. The following chunks
call has an empty second span. An empty, zero-capacity or contiguous
buffer is already linear and returns immediately.

The first span length is min(n, capacity−head), the second
covers the remainder from zero, O(1) time and space. For wrapped
storage drain the last live element repeatedly into a reserved List,
reset head to zero and restore from the List's end. Two reversals
preserve order with 2n ownership transfers, O(n) scratch and no
eviction or copied payloads. Allocation follows List. SIMD would
bypass generic moves. Tests concatenate both runs against
collections/deque.mojo and check exactly-once destruction.

[Boost replay and timings](references.md#b09)
