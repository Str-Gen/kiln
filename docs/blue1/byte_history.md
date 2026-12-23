# D80 · Bounded byte history

[Example](../../examples/byte_history.mojo) · [Native contracts](../../tests/test_byte_history.mojo)

`ByteHistory(initial,limit)` starts at the given D78 byte rope,
possibly empty. The nonnegative limit counts **all noncurrent
snapshots combined**. Zero keeps only the current value.
`len(h)` returns its byte length. `snapshot()` returns an
independent handle that survives all subsequent changes.
Copying a history produces separate controls over shared
immutable snapshots.

* `apply(next)` commits the supplied ByteRope. `replace(a,b,next)`
  commits the result of substituting next at [a,b) in the current
  rope. Require 0 ≤ a ≤ b ≤ len(h) and a representable result.
  Every successful commit counts, even a byte-identical value
  or empty edit. A commit discards the entire redo branch.
* `undo()` and `redo()` return whether navigation succeeded.
  Missing versions give false without changes. `undo_count()`,
  `redo_count()` and `limit()` inspect the retained history.
* `set_limit(k)` changes the bound. If necessary remove the
  oldest past first, then the furthest future. Raising the
  bound never restores pruned versions. `clear_history()`
  forgets all alternatives while preserving current and limit.

Invalid inputs leave the current value and both branches intact.
The bound counts snapshots, not bytes. External handles and
independent copies can keep discarded nodes alive.

## History invariant

Write P, x, reverse(F) for the retained timeline. P and F are
pinned stdlib Deques of immutable ByteRope handles. In each the
newest accessible neighbor is at the back. The right end of P
moves to current on undo, and x goes to the right end of F.
Redo performs the inverse. The timeline and |P|+|F| remain
unchanged. An edit constructs a valid rope *before* committing,
clears F, evicts the front of P if full, keeps x when the
limit permits and adopts the new root. This leaves exactly the
nearest eligible predecessors. A limit change removes only
extremes of the timeline, so it never creates jumps.

The retention bound must be at most
`Int.max // size_of[ByteRope]() // 2`. The Deques start with
four slots each, double when filled and shrink at quarter
occupancy. Accounting for growth and the spare slot, a Deque
needs at most twice its peak count or four slots, whichever is
larger. The numeric check ensures representable byte counts
without allocating the requested limit. Storage must still be
available. This uses dynamic table amortization from CLRS
fourth edition chapter 16.

With H = |P|+|F|, controls occupy O(H+1) including retained
slots. Construct, snapshot and inspect counts or length in O(1).
Copy a history in O(H+1) by copying root handles. Navigation
takes O(1) amortized time, O(H+1) worst time and temporary
space for resizing. Apply with R future versions, or change
the limit removing R versions, in O(R+1) amortized handle work
and O(H+1) worst time and space. Clear or destroy in O(H+1).
Replacement additionally pays [rope](byte_rope.md) editing
costs. Add O(number of newly unreferenced nodes) to operations
discarding versions, including destruction. A single eviction
can release a whole unshared document. Live node storage equals
the union of reachable immutable nodes, with at most 128 bytes
of payload per leaf. Edits share untouched subtrees.

## Checks

Six native cases check a flat List timeline for every past,
current and future value over 9,216 decisions from seed 8001.
Exercise wrapped Deques, deep copies of the controls, pruning on
both sides of current, re-expansion, zero retention, rejected
limits and edits, and overflow with two shared 2⁶²-byte values.
Observe strong owners through WeakPointer for all 127 nodes of
a document held externally and then partially shared. Check
that the root is released once only the edited version remains
and that every remaining node is released on clearing. A
separate test branches after four undos, checking release of
all 36 nodes of four abandoned documents. These probes track
payload lifetimes. A weak observer can retain a control block
until the observer itself is destroyed.
