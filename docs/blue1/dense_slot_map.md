# D90 · Dense slot map

[Example](../../examples/dense_slot_map.mojo) · [Native contracts](../../tests/test_dense_slot_map.mojo)

`DenseSlotMap[T]` adds contiguous traversal to the stable keys
of [SlotArena](slot_arena.md). It starts empty. Insert by move,
borrow by key with subscript, and move a value out with remove.
`contains` returns false for missing and foreign keys. Subscript,
`index` and removal reject them before any change. An arena or
a different map cannot supply a valid key. Keys remain usable
across growth, relocation of another row and moves of this owner.
Removing an entry invalidates every copy of its key.

`values()` lends a read-only Span of the live rows, including
an empty view. `index(key)` reports the current row. `key_at(i)`
returns its key and rejects i outside [0,len). Removing any row
can change the order. Recompute indices after removal and finish
borrows before structural changes, transfer or destruction.

## Inverse maps and cost

Each live arena slot holds a row number and each row stores the
corresponding slot number in a parallel array. Append to both
arrays and install the new row in the arena. On deletion, take
the victim's row from the arena and pop the last reverse slot.
If the victim was last, only the last value still needs removal.
Otherwise swap the victim with the last value and repair both
directions of the moved row. The former last slot must still be
live and distinct from the victim. All other rows are unchanged.
This restores the bijection without any gap in the value array.

For unit-cost moves, all operations above including length take
O(1) except insertion, amortized O(1) and worst-case O(s) when
growing at s slots. Scanning n live values takes O(n+1). Storage
and destruction take O(s+1), counting free and retired positions.
Require successful, representable List allocations. No payload
copies. The stdlib provides List and Span. Tests compare against
a live Dict and packed List after all 5,040 removal orders on
seven keys and 1,024 seeded edits. An explicit transfer in the
destruction probe keeps the value alive through the pre-drop
check. Otherwise Mojo may drop it immediately after its last use.
No equivalent Boost container was identified.
