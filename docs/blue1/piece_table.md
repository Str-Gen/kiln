# D79 · Piece table

[Example](../../examples/piece_table.mojo) · [Native contracts](../../tests/test_piece_table.mojo)

`PieceTable()` starts empty. A List or immutable Span of UInt8
creates an independent snapshot of the original bytes. All
positions are byte offsets. Copies are independent. Sources
and individual pieces remain private, so no client holds
a pointer invalidated by an edit.

* `len(t)` counts current bytes. `original_size()` counts the
  initial bytes. `added_size()` includes every byte ever added,
  even subsequently erased ones. `piece_count()` counts live runs.
* `get(i)` reads a byte for 0 ≤ i < len(t). `to_list()` returns
  a detached copy, empty for an empty document.
* `replace(a,b,values)` substitutes a borrowed List or immutable
  Span for the current [a,b). Require 0 ≤ a ≤ b ≤ len(t).
  `insert(i,values)` replaces [i,i), allowing insertion at either
  end. `erase(a,b)` replaces with zero bytes. An empty insertion
  or erasure is a no-op.

Each edit validates positions, logical and append-buffer lengths
and space for the piece descriptors before changing any state.
Allocation must succeed. Deletion never wipes or reclaims bytes.
Rebuild from `to_list()` to discard the edit buffers.

## Representation and bounds

A descriptor stores the source, source offset, positive length
and exclusive document end. The source interval is always
within one unchanged prefix of an owned List. The first
descriptor starts at logical zero. Each following start equals
the previous end. Two consecutive runs from consecutive ranges
in one source are always joined. Logical and physical byte
orders need not coincide. Increasing ends partition the live
sequence, so a pinned Span binary search with comparison
negative before the selected interval, zero inside it and
positive after it finds exactly one descriptor. The position
at the document end uses a separate sentinel.

For [a,b), copy complete prefix descriptors, shorten the prefix
piece if necessary, emit the new run referencing the old end
of the addition stream and emit the surviving suffix starting
at b. In particular, a cut pair inside one piece can emit two
fragments of that piece. Drop zero lengths and coalesce every
new boundary with matching source and consecutive offsets.
The new ends are prefix sums of positive lengths. This proves
the partition and byte order by induction, including arbitrary
overlapping edits. The append operation can relocate the List
allocation. Source offsets stay valid. The descriptor list
is replaced only after appending. The analysis uses CLRS
fourth edition chapter 16 for geometric storage growth.

Let n count live bytes, p the pieces, O the original size,
A the total previous additions, k the new bytes and q the
new piece count. Length and all counts take constant time.
Lookup takes O(log(p+1)) time and constant space. Initial copy
and flattening take linear time and space in their respective
byte counts plus one. Retained space and independent copying
cost O(1+O+A+p). A new descriptor list reserves the number of
whole prefix and surviving suffix descriptors plus two. At
most two joins are possible at the new boundaries. This
reserves at most q+4 slots. Reject any such reservation above
floor(Int.max / descriptor size), even if later joins might
have reduced it.

Edits cost O(1+p+k) amortized and O(1+p+k+A) worst case on
addition-buffer growth. Extra storage is O(1+q+k) plus O(A)
if growth copies the earlier additions. Explicitly guard
doubling near Int.max. Erasure costs O(1+p) even in the worst
case. Repeated scattered edits can fragment to a piece per
byte and incur quadratic work. Repeated replacement can retain
arbitrarily more bytes than the current document.

## Checks

Five native cases include 3,150 two-edit histories on a
six-byte original and a 4,096-edit stream from seed 7901.
After each edit compare the document to independent List
splices, walk every physical range in both backing streams,
audit every cumulative end and compare all indexed reads.
Check 513 consecutive appends coalesce, then force 1,025 live
pieces and undo the interleaved insertions by deleting in
reverse order. The addition stream still contains all inserted
bytes, so a later append cannot coalesce across the gap.
Exercise invalid and empty ranges, full deletion, Span inputs,
detached outputs and snapshot independence.
