# A fixed ring of unique owners

[PointerVector](pointer-container.md) offers insertion at arbitrary
positions. `PointerCircularBuffer[T]` bounds the number of resident
objects and returns any owner displaced by an end insertion. Use
[CircularBuffer](circular-buffer.md) for values stored directly.

## F245 · Store stable objects

[Example](../examples/pointer_ring.mojo) · [Tests](../tests/test_pointer_ring.mojo)

`PointerCircularBuffer[T](capacity)` reserves that many slots for
`OwnedPointer[T]` once, with no live objects. Negative capacity or
overflow in the slot byte count raises. The payload need only be
deinitializable. It may be constructed in place and never moved.
The container moves without copying or relocating its payloads.

- `len(ring)` counts resident owners. `capacity()` includes unused slots.
  `ring[i]` borrows the payload with the mutability of the ring and
  raises outside `0 <= i < len(ring)`. End all borrows before moving,
  modifying or destroying the owner. A stable address does not extend
  the lifetime of a reference.
- `append(owner^)` and `appendleft(owner^)` insert at the right and
  left respectively. They consume the incoming owner. Return None
  when there is room, the displaced owner of the opposite end when
  full, or the incoming owner itself at capacity zero.
- `pop()` and `popleft()` transfer the rightmost or leftmost owner
  back to the caller. An empty pop raises without mutation. Ignoring
  an owner releases the object. `clear()` releases all residents,
  retaining capacity. Dropping the ring also releases the slots.

The underlying circular buffer has exactly n consecutive live slots
modulo capacity. Each holds one distinct non-null owner. A full push
takes the old owner before filling its slot. No object is duplicated
or left without an owner. Storage is O(1+capacity) plus the separately
allocated objects. Operations above take O(1) except clear and drop,
which take O(1+n). Add allocation and user destructor costs. Moving
the ring transfers the slot allocation in constant time.

## F246 · Transfer with eviction

[Example](../examples/pointer_ring_transfer.mojo) · [Tests](../tests/test_pointer_ring_transfer.mojo)

`target.transfer(source, count)` appends the first count owners of
source to the right of target. `transferleft` prepends the last count
instead. Both preserve the moved run's relative order. Require
distinct mutable rings. Count outside `0...len(source)` raises
`PointerContainerError.invalid_range` before either changes. Zero
is valid. End all borrows into both rings before calling.

Receive a [PointerVector](pointer-container.md) of displaced owners
in eviction order, nearest the opposite end first. With transferleft
this is right to left. At capacity zero every moved owner ends up
in the result. A long transfer may evict owners that arrived earlier
in the same call. Discarding the result destroys those objects.

After k steps, the source has lost k objects and the destination has
received them through ordinary end insertion. This is equivalent to
concatenation followed by cropping at the far end. Exactly
`max(0, count − free slots)` owners are returned. Reserve their
slots once before changing either ring. The general case takes
O(1+count) time and constant scratch besides the output. Moving
the entire source into an empty ring of equal capacity takes O(1)
by swapping storage. Neither case moves payloads or changes capacity.

### Taking an optional owner on Mojo 1.3.0

Store the result of an end insertion in a variable. If selecting
between two insertions, assign that variable in explicit branches
before `take()`. On the pinned build, taking the result of a
conditional expression with a compile-time condition released the
payload prematurely under AddressSanitizer. The same issue reproduced
with just `Optional[OwnedPointer[Int]]` from the standard library.
The transfer implementation uses explicit compile-time branches.

## F247 · Rotate either ring

[Example](../examples/ring_rotation.mojo) · [Tests](../tests/test_ring_rotation.mojo)

`rotate(steps=1)` on either circular buffer rotates right for positive
steps and left for negative steps, like the pinned Deque. The argument
may be any Int, including its minimum. Empty rings, singletons and
whole turns are unchanged. Finish using previous borrows first.
Capacity, allocation and live count never change. In the pointer ring
all payload addresses are preserved.

Reduce the distance modulo the live length n without negating the
original argument. Let r be the resulting right displacement.
A full ring has no gap, so choosing the old index n−r as the new
head implements the whole permutation in O(1). A nonfull ring moves
the shorter run through the gap. Each step transfers an end element
into one unused adjacent slot on the other side. The live interval
is again contiguous modulo capacity, the source slot becomes free
and no element is destroyed. This uses exactly min(r,n−r) slot
transfers, O(1+min(r,n−r)) time and O(1) scratch with constant-cost
moves. This is optimal for the contiguous circular layout since the
two runs need different physical displacements modulo capacity when
n is below capacity.

## F248 · Clone live payloads

[Example](../examples/pointer_ring_clone.mojo) · [Tests](../tests/test_pointer_ring_clone.mojo)

`clone()` is available for copyable payloads. Each new allocation
contains one ordinary copy, following T's semantics for nested shared
state. Use `clone_with(duplicate)` for a custom rule, including for
immovable resources. The rule receives a read-only borrow of each
live payload in logical order and must return a fresh OwnedPointer
of the same type or raise. Neither operation consumes the ring.

The clone keeps capacity, length and order. Internal head placement
may differ. There are no callbacks on empty input. Reserve all slots
first. After k successful calls the result owns exactly k fresh
payloads. No insertion can evict since k never exceeds source length.
If a callback raises, destruction of the partial result releases all
completed clones and propagates the error. The source remains intact.
External effects of callback calls are visible.

Allow O(n+1) time plus allocation and policy costs and O(1+capacity)
output slots plus the new objects. Scratch is O(1) beyond the callback
and result. Cloning and ownership transfer are ordered scalar operations.
A vector load cannot substitute for arbitrary effectful constructors.
