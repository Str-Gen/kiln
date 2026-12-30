# Queue adapters that extend the standard library

These CPU-only types reuse Mojo 1.1.0 storage and heap machinery. They do not
replace `BinaryHeap` or `Deque`. Use those stdlib types directly when their
contracts suffice. Sources and comparison pins are in [references](references.md#queue-adapters-and-range-queries).

## Inspected stdlib implementation

The matching `mojo/v1.1.0` source shows `BinaryHeap[T]` is an ordinary
**List-backed binary max-heap**, specialized at compile time for T. Parent and
child indices are `(i-1)//2` and `2*i+1`, `2*i+2`. It has no d-ary, SIMD,
comparator, stability, or mutable-handle parameter. `push` sifts up; `pop`
moves the last element to the root, sinks it, then sifts up to repair.
Comparisons use `<=` on `T: Copyable & Comparable & Deinitable`. Public
operations are construction (optionally reserving capacity), len, push, pop,
peek and clear; there is no bulk heapify constructor. Empty peek/pop abort.

`Deque` already is a circular array with power-of-two allocation. It supports
`maxlen`, evicting the opposite end on a full append, and optional shrinking.
[CircularBuffer](circular-buffer.md) builds on the Mojo 1.3 ownership APIs
for callers that need to recover the displaced value, including at a zero
limit. The rejecting queue here keeps its original contract.

## PriorityQueue[T, before]

The gap is comparator configuration without imposing Comparable on the payload.
`before(a,b)` means a has higher priority and must leave first. A private wrapper
reverses this relation for stdlib's max-heap. All sifting/storage remains in
`std.collections.binary_heap.BinaryHeap`. Supply a pure, non-raising strict weak
ordering that remains unchanged while values are queued. Exclude NaNs unless
the comparator defines a suitable ordering. Equivalent items have unspecified
order; this is not a stable priority queue. For mutable dense IDs use the
existing [IndexedPriorityQueue](indexed-priority-queue.md).

| Operation | Contract | Bound |
|---|---|---|
| `PriorityQueue[T,before]()` | Empty queue | O(1) |
| `len(q)` | Live count | O(1) |
| `push(value)` | Consumes value | O(log(n+1)) amortized; O(n+1) on growth |
| `peek()` | Independent highest-priority copy; empty raises Error | O(1) plus copy |
| `peek_ref()` | Read-only borrow of the highest-priority value; empty raises Error | O(1) |
| `pop()` | Transfers highest-priority value; empty raises Error without mutation | O(log(n+1)) worst-case |
| `clear()` | Destroys live elements, retains capacity | O(n) |
| `copy()` | Independent values and backing allocation | O(C+n+1) including allocation |

C is retained stdlib List capacity; memory is O(C+1), which may exceed live n
after removals. Element/comparison/allocation costs are additional. Copy requires
independent T copies. Move is O(1); destruction visits n live values and releases
the allocation. Finish using a peek reference before mutating, moving or
destroying the queue. Returned copies survive these operations.
Allocation failure follows stdlib behavior. There is no concurrency guarantee.

Correctness follows the stdlib max-heap invariant with reversed comparator:
no child precedes its parent in the requested priority order. CLRS fourth
edition Chapter 6 supplies the heap foundation. This adapter adds policy and
checked empty behavior, not a new heap algorithm or linear-time bulk build.

## BoundedQueue[T]

A rejecting FIFO with runtime logical capacity C, including zero. Uses stdlib
Deque with physical capacity the smallest power of two strictly greater than C,
`shrink=False`, and no `maxlen` eviction. At most C elements are inserted, so
one deque slot is always spare: append never reaches its reallocation trigger.
Pop cannot shrink. Clear repeatedly pops instead of calling allocating
`Deque.clear`. Thus successful steady-state operations and clear never resize
or reallocate the container buffer. User element copies/destructors can allocate.

| Operation | Contract | Bound |
|---|---|---|
| `BoundedQueue[T](C)` | Empty, fixed capacity; rejects negative/unrepresentable C | O(C+1) allocation bound |
| `len(q)`, `capacity()`, `is_full()` | Count, logical limit, equality with limit | O(1) |
| `push(value)` | Copies borrowed value; full raises without consuming input or evicting data | O(1) plus copy |
| `peek()` | Independent oldest-value copy; empty raises | O(1) plus copy |
| `peek_ref()` | Read-only borrow of oldest value; empty raises | O(1) |
| `pop()` | Transfers oldest value; empty raises before mutation | O(1) |
| `clear()` | Destroys all live values, retains allocation and logical capacity | O(n) |
| `copy()` | Independent buffer and values | O(C+n+1) |

`enqueue(value)` and `dequeue()` are the textbook names for `push` and `pop`.

Zero-capacity queues are both empty and full; push always raises. Clear is
idempotent and declared raises because stdlib popleft raises; the nonempty loop
cannot underflow. Storage is O(C+1), move O(1), destruction O(n) element work plus
buffer release. Finish using a peek reference before mutating, moving or
destroying the queue. Copied and removed values remain valid.
T must be Copyable & Deinitable with independent copies. Not a concurrent queue.
CLRS fourth edition §10.1 supplies FIFO/circular-array invariants: advancing
head/tail preserves insertion order and the live count never exceeds C.

## Validation

`pixi run test-queue-adapters` compares min/max queues with independent linear
selection models and FIFO queues with shifting arrays over deterministic traces.
Tests cover duplicates, custom non-Comparable owned payloads, independent copies,
clear/reuse, zero and power-of-two boundaries, wraparound, empty/full failures,
and allocation-size rejection. `pixi run example-queue-adapters` demonstrates
both APIs. Pinned Boost semantic comparisons are recorded in references; no
speedup or allocation-efficiency comparison is claimed.
