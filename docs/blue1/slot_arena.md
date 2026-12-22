# D89 · Generational slot arena

[Example](../../examples/slot_arena.mojo) · [Native contracts](../../tests/test_slot_arena.mojo)

`SlotArena[T]` holds movable values, including move-only payloads.
`insert(value)` takes ownership and returns an opaque `SlotKey`.
Copy a key to refer to the same entry. `contains(key)` checks
liveness. Subscript borrows a value for reading or mutation and
`remove(key)` transfers it to the caller. Both reject stale and
foreign keys before any changes. An empty arena rejects all keys.
Moving an arena preserves keys. Finish value borrows before moving,
inserting, removing or destroying the arena. Never edit key internals.

## Identity and reuse

Each arena and all its keys share one ArcPointer identity. Comparing
allocation identity avoids collisions between equal slot numbers in
different owners, including after destruction. Keys retain this one
allocation independently of any payload. A key also contains a slot
index and generation. Equality compares these three fields in O(1)
and remains meaningful after removal. Only `contains` checks liveness.

Use the array free list of CLRS fourth edition chapter 10. Every
slot is in exactly one state.

* Live slots have an Optional payload and no next link.
* Vacant slots appear exactly once on the free chain. They have
  no payload and their generation is ready for the next key.
* Retired slots have no payload or chain link. They are never issued
  again.

Append at generation zero only when the free chain is empty.
Otherwise detach its first slot and install a payload. Removal takes
the payload and increments the generation before pushing the vacant
slot at the head. If already at the compile-time maximum (default
Int.max, minimum zero), permanently retire the slot instead. A pair
of slot and generation is therefore never reissued by the same arena.

Empty construction, length, slot and retirement counts, membership,
borrowing, removal and reuse cost O(1). Append costs amortized O(1)
and worst-case O(s) when growing at s allocated slots. Storage and
destruction are O(s+1), including vacant and retired slots. Count
element moves and destruction at unit cost and require representable
List storage and successful allocation. No payload copies or escaped
references into relocated arrays. A destroyed arena releases every
live value even while callers retain keys.

The pinned stdlib supplies List, Optional and ArcPointer. Tests use
a live-ID Dict and audit the chain after each change. They exercise
foreign owners, destruction with retained keys, generation limits
0, 2 and Int.max, moves and 1,024 observable payload lifetimes.
The [external comparison](horizon.md#d89) covers live allocation and
release only.
