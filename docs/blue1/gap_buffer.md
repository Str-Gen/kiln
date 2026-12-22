# D77 · Byte gap buffer

[Example](../../examples/gap_buffer.mojo) · [Native contracts](../../tests/test_gap_buffer.mojo)

`GapBuffer()` starts empty. A List or immutable Span of UInt8
creates an independent snapshot with the cursor at the end and
an empty gap. All offsets are byte positions, including within
arbitrary binary and non-UTF-8 data.

* `len(t)`, `cursor()` and `gap_size()` read the live length,
  insertion position and available gap. `get(i)` copies a byte
  at 0 ≤ i < len(t).
* `left_view()` and `right_view()` borrow the byte runs before
  and after the cursor, respectively. End those borrows before
  editing, moving or destroying the owner. `to_list()` returns
  a detached copy, including an empty List when empty.
* `move_to(i)` sets the insertion position to i in [0,len(t)].
  `reserve_gap(count)` ensures at least count free bytes at the
  cursor. It never shrinks the allocation.
* `insert(byte)` and `insert_all(bytes)` write at the cursor
  and advance past the new bytes. The latter copies a borrowed
  List or immutable Span. To reinsert a view from this buffer,
  copy its bytes first.
* `delete_before(count=1)` removes the preceding count bytes
  and shifts the cursor left by count. `delete_after(count=1)`
  removes the following count bytes without moving the cursor.
  Neither deletion releases backing storage.

Require nonnegative counts, enough bytes for each deletion and
a representable buffer length. Errors precede mutation. Empty
inserts and zero-count operations have no effect. Moves,
reservations and insertions return the number of **existing
live bytes relocated**. This counts cursor shifts or growth
copies, excluding inserted bytes and initialization of spare
capacity. A zero-width gap can move without copying bytes.

## Invariant and cost

Let C be the initialized array length and [a,b) its gap. The
logical sequence is the concatenation of [0,a) and [b,C), so
indices at or above a translate by b−a. Moving right consumes
the first suffix byte and appends it to the prefix. Moving left
consumes the last prefix byte and prepends it to the suffix.
Each assignment reads a byte before it could be overwritten,
even with a one-byte gap. Repeating one step preserves order
inductively. A full buffer can reposition both endpoints in O(1).

Length, cursor, gap size, views, reads and both deletions take
O(1). A move costs O(1 + distance) with constant extra space.
Constructing or flattening n bytes takes O(n+1) time and space.
The buffer retains O(C+1), also the cost of an independent
buffer copy. Erased bytes may remain in free space.

Insertion of k bytes costs O(1+k) if the gap suffices.
Growth places the old prefix and suffix against opposite ends
of an initialized array, preserving the cursor. A reservation for
k free bytes then costs O(1+n+k) time and additional space since
the old gap was smaller than k. Explicitly requesting an already
available gap costs O(1). The new size is at least eight and at
least twice C up to saturation at Int.max. The sum of allocated
sizes is geometric through the penultimate size. The final size
is at most a constant times one plus the initial length plus
total inserted bytes for an edit history without explicit
reservations. Charging the initial length once, local insertion
is amortized O(1+k). Large reservations must be charged separately.
As for stdlib List, allocation must succeed.

The direct model uses pinned List inserts, pops and Span slices.
Five cases cover movement in both directions, a seed-7701
stream of 8,192 edits with full reads, rejected operations,
detached copies, local versus distant shift counts and crossing
a one-byte gap before a middle growth. This applies the dynamic
table analysis of CLRS fourth edition chapter 16 to two runs
with a movable boundary.
