# D91 · Index-linked deque

[Example](../../examples/linked_deque.mojo) · [Native contracts](../../tests/test_linked_deque.mojo)

`LinkedDeque[T]` uses the doubly linked list of CLRS fourth
edition chapter 10 with indices into a [generational arena](slot_arena.md).
`appendleft` and `append` move in a value and return a stable
SlotKey. `popleft` and `pop` transfer a value out and raise on
empty. `enqueue` and `dequeue` are the textbook queue names for
`append` and `popleft`. `remove(key)` unlinks any live entry by key. Only that
entry's keys become stale. `contains` checks liveness. Subscript
borrows a value. End borrows before structural edits, moves or
destruction. Moving the owner preserves the keys.

`front_key()` and `back_key()` return optional owned keys, absent
on empty. `next_key` and `previous_key` return None at the end of
their respective traversals. Recompute neighbors after mutations.
`move_before(key, anchor)` and `move_after(key, anchor)` relink
without moving a payload. Both keys must be valid even on self
moves, which do nothing. All operations requiring a live key
reject foreign and stale keys before changing anything.

## Invariants

Every live slot appears exactly once between head and tail.
Exterior links are −1, also the empty head and tail. Connecting
two indices sets reciprocal links or replaces the corresponding
endpoint at the exterior. Unlink by connecting predecessor to
successor. For relocation read the anchor's neighbor **after**
unlinking. This handles adjacent links and moves across either
endpoint. Connect the isolated link to each new neighbor.
Indices survive arena growth. Unlinking removes every incoming
link before the vacant slot can be reused.

With unit-cost moves all operations above including length cost
O(1) except insertion, amortized O(1) with O(s) growth at s
allocated slots. Traversal takes O(n+1) for n live values and O(1)
scratch. Storage and destruction are O(s+1). The arena's storage
and allocation preconditions apply. No payload copies.

Tests replay both directions after every pairwise move through
ten elements and 2,048 seeded edits. Compare both ends directly
against pinned Deque. Check stale and foreign anchors and count
moves and destruction for move-only payloads. See the [external
comparison](horizon.md#d91) for the subset shared with a list.
