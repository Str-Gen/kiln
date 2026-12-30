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
