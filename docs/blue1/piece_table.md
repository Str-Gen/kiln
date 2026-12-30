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

A descriptor stores the source, source offset and positive
length. The source interval is always within one unchanged
prefix of an owned List. Two consecutive runs from consecutive
ranges in one source are always joined. Logical and physical
byte orders need not coincide.

Descriptors are the nodes of an AVL tree in document order
(CLRS fourth edition, problem 13-3). Each node also stores the
byte length and piece count of its subtree, the augmentation of
chapter 17. Comparing a position with the left subtree length
selects a child at each step, so a lookup follows one path.
Nodes live in one List and refer to children by index.

For [a,b), split the tree at a and then at b. A split that falls
inside a piece cuts it into two fragments of that piece. Drop the
middle tree and join the outer ones around the new run, which
references the old end of the addition stream. A new run that
continues the last addition extends that piece instead. After an
erasure, the two pieces that meet join if their sources are
consecutive. These are the only new boundaries, so the partition,
byte order and maximal runs hold by induction for arbitrary
overlapping edits. Joining trees of heights g and h takes
O(1+|g-h|), and the joins in one split telescope to O(log(p+1)).

The dropped tree is not visited. When dead nodes outnumber live
ones by more than 64, copy the live nodes in order and relink them
by halving. Each edit creates at most three nodes, so this adds
amortized constant time and keeps storage linear in p. The append
operation can relocate the List allocation. Source offsets stay
valid. The analysis uses CLRS fourth edition chapter 16 for
geometric storage growth.

Let n count live bytes, p the pieces, O the original size,
A the total previous additions, k the new bytes and q the
new piece count. Length and all counts take constant time.
Lookup takes O(log(p+1)) time and constant space. Initial copy
and flattening take linear time and space in their respective
byte counts plus one. Retained space and independent copying
cost O(1+O+A+p).

Edits cost O(1+log(p+1)+k) amortized, independent of the number of
pieces replaced. The worst case is O(1+p+k+A), when the addition
buffer grows or dead nodes are dropped. Extra storage for that
call is O(1+k), plus O(A) or O(p) in those two cases. Recursion
depth is O(log(p+1)). Reject a node List that could exceed
floor(Int.max / node size) and explicitly guard doubling near
Int.max. Erasure costs O(1+log(p+1)) amortized and O(1+p) in the
worst case. Repeated scattered edits can fragment to a piece per
byte. Repeated replacement can retain
arbitrarily more bytes than the current document.

## Checks

Six native cases include 3,150 two-edit histories on a
six-byte original and a 4,096-edit stream from seed 7901.
After each edit compare the document to independent List
splices, walk every physical range in both backing streams,
audit every height, subtree length and count, and compare all
indexed reads. Erase wide random ranges from 6,000 pieces.
Check 513 consecutive appends coalesce, then force 1,025 live
pieces and undo the interleaved insertions by deleting in
reverse order. The addition stream still contains all inserted
bytes, so a later append cannot coalesce across the gap.
Exercise invalid and empty ranges, full deletion, Span inputs,
detached outputs and snapshot independence.