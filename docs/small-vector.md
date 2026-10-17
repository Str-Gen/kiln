# SmallVector with inline capacity

`SmallVector[T, N]` is a CPU-first, pure Mojo 1.1.0 owning contiguous
sequence. `T` must be `Movable & Deinitable`; copying is available only when
`T` is `Copyable`. `N` is a nonnegative compile-time capacity, including zero.
No default constructor for `T` is required. Import from `datastructures`.

```mojo
var candidates = SmallVector[String, 2]()
candidates.append("north")
candidates.append("east")  # Still inline, no container allocation.
candidates.append("south") # Spill, preserving order.
candidates[0] = "west"
var last = candidates.pop()
```

## Representation and correctness

A `MaybeUninit[Array[T,N]]` supplies correctly aligned, contiguous inline
storage without constructing unused elements. The inline pointer is derived
on access, never stored inside the vector. In inline mode, exactly the prefix
`[0, _inline_len)` contains initialized values, with `0 <= _inline_len <= N`;
the heap List is empty and unallocated. In spilled mode the inline prefix is
empty and the List owns every live value. This separation prevents destroying
unused slots or destroying values twice after a transfer.

Append initializes precisely the next slot before increasing the live count.
Pop decreases the count and transfers that slot's ownership out. Clear destroys
only the initialized prefix. Spill first reserves heap storage, then transfers
all inline values in order and resets the inline count. Element moves cannot
raise under the `Movable` contract. The stdlib List owns allocation and
reallocation after spill. Container moves transfer inline elements into the
new object's own storage, or transfer the heap allocation without moving any
elements. Source inline storage is explicitly forgotten after transfer.
Deinitialization destroys remaining inline values, forgets the uninitialized
wrapper, and lets List destroy/release its owned values and allocation.

Only the private implementation uses unsafe pointer operations. Checked
indexing ties references to the entire owning vector's origin; its internal
origin casts widen field borrows to their enclosing owner. No raw pointer API
is exported. Element references must not outlive the owner or overlap mutation
that invalidates them; Mojo's origin checking enforces safe borrow use.

## Public contract

All bounds assume constant-cost element moves, copies, and destruction;
include those element-specific costs when they are nonconstant. Allocation
costs depend on the allocator. Let n be size and C retained heap capacity.
Storage is O(N+C+1), with no heap allocation before spill. An element itself
may allocate. During reallocation the old and new buffers can coexist.

| Operation | Bound | Behavior |
|---|---|---|
| `SmallVector[T,N]()` | O(1) | Empty, inline, capacity exactly N; no element construction |
| `len`, `capacity`, `is_inline` | O(1) | Inspect live count, allocation threshold, or storage mode |
| `v[i]`, including mutable access | O(1) | Require 0 <= i < n; negative/out-of-range raises even on empty vectors |
| `append(var value)` | Amortized O(1), worst-case O(n) | Consumes value; doubles full capacity, starting at 1 for N=0 |
| `pop()` | O(1) | Transfers last value out; empty raises before mutation |
| `reserve(k)` | O(1) if sufficient, otherwise O(n) moves | Ensures capacity >= k; never shrinks; may spill an empty vector |
| `clear()` | O(n) | Destroys all values; empty is valid; retains mode/capacity |
| `copy()` / copy constructor | O(n) element copies | Preserves capacity and storage mode; independence follows T.copy() |
| Move constructor / `^` | O(n) inline, O(1) spilled | Consumes source; source cannot be reused |
| Destruction | O(n) | Destroys each remaining value once and releases heap allocation |

Reserve rejects negative sizes and sizes above `Int.MAX // max(1,sizeof(T))`
before mutation. Append guards growth arithmetic and saturates at that limit;
size-limit errors leave the vector unchanged but consume the passed argument.
Allocation failure follows stdlib behavior, not a recoverable Error guarantee.
No automatic shrink or return to inline storage is provided. N=0 starts inline
and spills on the first append. Zero-sized and over-aligned elements are valid.

Growth invalidates every element reference. Append without growth and reserve
without growth preserve references to existing values. Pop invalidates only
the removed element; clear and destruction invalidate all. Element assignment
preserves the slot address but replaces/destroys its old value. Moving the owner
invalidates source borrows even when a heap allocation keeps its address.

CLRS, *Introduction to Algorithms*, **fourth edition §16.4 (dynamic tables)**,
is the amortized-analysis foundation. Geometric capacities imply total moved
elements over m appends are bounded by a geometric sum O(m), including the
initial inline prefix. Individual growing appends remain linear. Arbitrary
explicit reserve calls are charged separately and can force quadratic work.
Constant-time indexing follows fixed-stride addressing, not timing results.

## Scope, references, and validation

Mojo 1.1.0 List provides heap-backed dynamic storage, Array fixed-length inline
storage, and MaybeUninit uninitialized aligned storage. This container combines
them into variable-length inline storage with a user-selected allocation
threshold. No performance advantage is claimed.

The counterpart is pinned Boost.Container `small_vector`; see
[reference provenance and comparison procedure](references.md#boostcontainer-smallvector).
This first scope omits insert/erase in the middle, resize, iterators, spans,
shrink-to-fit, custom allocators, and capacity-independent base types. Boost can
have an effective inline capacity exceeding N because of layout padding; native
initial capacity is exactly N. Capacity/growth and borrow rules are not asserted
to match Boost. Both retain dynamic storage after clear/pop in this scope.

Run `pixi run test-small-vector` and `pixi run example-small-vector`.
Durable tests cover deterministic List models for N=0,1,4,13; inline boundaries
and repeated geometric growth; checked errors; nested owning values; custom
move/destruction counters and move-only elements; zero-sized and aligned SIMD
elements; and slot stability when capacity does not change. SIMD elements here
exercise alignment, not a vectorized container algorithm. Native tests/builds
require no ignored upstream source or comparison harnesses.
