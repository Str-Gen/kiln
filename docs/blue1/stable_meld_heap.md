# D95 · Stable meldable heap

[Example](../../examples/stable_meld_heap.mojo) · [Native contracts](../../tests/test_stable_meld_heap.mojo)

`StableMeldHeap[T]` is a minimum queue of Int priorities with
movable payloads. `push(priority,value)` consumes the value.
`peek()` borrows the minimum entry read-only and `pop()` transfers
it out. Both raise on empty. Finish borrows before mutation,
moving or destruction. `receiver.meld(donor)` transfers a distinct
donor, leaving it empty and reusable. The surviving insertion
orders concatenate, receiver before donor. Equal priorities follow
that order, independent of the order in which the two owners were
originally populated. Later insertions follow both. The textbook
names `insert`, `minimum`, `extract_min` and `union` are available for
`push`, `peek`, `pop` and `meld`.

## Forest and serials

Use binomial trees with the heap order of CLRS fourth edition
chapter 6, comparing (priority, insertion serial). A tree of rank
r has 2^r nodes and children of ranks r−1 through zero in order.
The root table holds at most one tree per rank. Linking two equal
ranks makes the losing root the new first child of the winner.
Carry links at occupied ranks, just as in binary addition.
The table must extend even when the first donated tree has a
high rank. The minimum occurs among roots. To pop, detach the
chosen root, separate its children and carry each back by rank.

A root stores its absolute serial. Every other node stores its
serial **minus its parent's serial**. Converting between the two
on link and detach preserves every serial in the subtree. To shift
a whole donor tree just increase its root by the receiver's next
serial. All descendant differences are unchanged. Children are
owned by the first-child and next-sibling links. Detach siblings
before carrying individual children. No cycles or payload copies
are possible through these unique owners.

Serial zero starts an epoch. Deletion leaves holes until empty,
when the counter resets. Reject a push at Int.max and reject a
meld if the two next counters exceed Int.max together. Check
before changing either heap. A rejected owned argument is released.
Absolute serials are in [0,Int.max), so every signed difference
fits and conversion to an absolute serial stays representable.

## Cost and checks

Count unit-cost moves and require successful allocations. Empty
construction, length and peek cost O(1). The heap remembers the rank
of its best root. Push and pop take O(1+log(n+1)) worst case. Meld takes O(1+log(n+m+1)). Every
link reduces the number of trees by one, so even all the carry
chains together take at most the initial number of trees.
Geometric root table growth has the same total bound. There are
n nodes and O(1+log(peak length+1)) retained root slots. Child
and sibling links both decrease rank, bounding destruction depth
by O(1+log(n+1)) and total node destruction work by O(n+1).

Tests exercise 4,096 interleaved operations, independent sorted
tagged drains, serial exhaustion, empty transfers and equal-key
carries up to rank 15. A move-only probe detects payload moves
during meld and counts every destruction. The pinned stdlib supplies
OwnedPointer, List, Optional and sorting. See [comparison](horizon.md#d95).
