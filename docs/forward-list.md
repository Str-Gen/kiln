# A singly linked list with checked cursors

[ForwardList](../src/datastructures/forward_list.mojo) owns a sequence
of movable records. Keep a cursor when you need to insert, remove or
move the next item repeatedly. Use a borrowed `for` loop for one traversal.
The [example](../examples/forward_list.mojo) moves a prerequisite to the
front of a task queue and changes its value through the head predecessor.

## Positions and operations

`ForwardList[T]()` starts empty. `before_begin()` gives its permanent
predecessor. `next(p)` gives an owned optional cursor, empty at the last
position and after the predecessor of an empty list. Use `contains(p)`
to recognize a valid position, including the predecessor. Use `q[p]`
to borrow or change an actual element. Use `value_after(p)` to borrow
the next element directly without acquiring another cursor. Pass
`before_begin()` to borrow the head. A `ForwardCursor` is an opaque,
copyable identity. Do not construct or modify its private representation.

| Operation | Effect on success | Time |
|---|---|---|
| Construction, length, cursor checks, next, value_after and indexing | No traversal | O(1) |
| `reserve_slots(count)` | Ensure capacity including vacant and retired slots | O(1) if sufficient, O(1+s) on growth |
| `push_front(value)` or `insert_after(p, value)` | Move value in and return its cursor | O(1) amortized, O(1+s) on growth |
| `pop_front()` or `erase_after(p)` | Move out the removed value | O(1) |
| `splice_after(dest, src)` | Relink one successor within this list | O(1) |
| `reverse()` | Reverse all links, preserving cursors | O(1+n) |
| `clear()` | Drop all n elements, retaining capacity and predecessor | O(1+n) |

Here s is the high-water slot capacity. The list needs O(1+s) space,
including its free slots, and at most O(1+s) work on destruction. Each
external cursor costs O(1). Exclude payload costs. With room for the
next slot or a free slot available, insertion takes worst-case O(1).
Reserving capacity cannot prevent retirement on generation exhaustion.

All cursor arguments must belong to this list and remain live.
`ForwardListError.invalid_cursor` reports foreign or stale positions
and indexing the predecessor. A missing element for `value_after`, removal or
transfer gives `no_successor`, including popping an empty list. Transfer checks
both positions first. A negative reservation or an unrepresentable
storage byte count gives `invalid_capacity`. Errors leave the list
unchanged. An insertion consumes its value even when rejected. Empty
reversal and clearing have no effect.

### Iterator lifetimes

Growth, reversal, splicing and owner moves preserve cursors. Erasure
invalidates exactly the removed position. A cursor retains only an
identity token, slot index and generation. It cannot extend the life of
a payload. Comparing cursors remains valid after erasure.

Finish borrowed references and iterators **before** a structural edit,
move or destruction. A borrowed loop follows links directly, avoiding
a cursor copy at each step. The iterator borrows the slot storage with
an interior origin invalidated by edits. Empty input stops immediately.
Borrowed loops work for move-only elements. The pinned `Iterable` trait
requires copyable elements when used through its generic `Iterator`
interface, which materializes each value. `iter(q^)` takes the whole
list and moves values out in order, even for move-only elements. This
supports [streaming selection](single-pass-selection.md). Ending a drain
early destroys the unconsumed values. Both forms take O(1) setup and
work per step with exact remaining bounds.

## Representation and correctness

Follow the singly linked representation of CLRS, *Introduction to
Algorithms*, fourth edition, Section 10.2. Indices replace node pointers.
Every live [arena slot](../src/datastructures/slot_arena.mojo) occurs
exactly once on the path from the head to the end sentinel. Vacant slots
form a separate free list and exhausted slots retire. The owner token,
occupancy and generation must all match before a cursor can reach a
record. Reuse advances the generation and never wraps.

Insertion links a new live slot to the old successor, then redirects the
incoming edge. Erasure bypasses one node and returns its payload.
`splice_after(dest, src)` validates the source successor even for a
no-op. If dest equals src or the node itself, leave the links alone.
Otherwise detach that node, read the destination's successor in the
remaining list, then reinsert the detached node there. All other nodes
retain their relative order. Reversal saves the next index before
redirecting each edge onto a growing reversed prefix. Neither operation
moves payloads. Each next address depends on the previous index, so
these traversals use scalar loads.

[Tests](../tests/test_forward_list.mojo) compare with the pinned
`LinkedList` and a flat order model. They exercise every pair of
transfer positions through ten nodes, move-only lifetimes, reuse,
owner moves and partial drains. The
[Boost.Container comparison](references.md#ordering-and-index-panels)
and [wave review](f-series/review-wave05.md) separate checked cursor
traversal, borrowed iteration, construction and relinking.
