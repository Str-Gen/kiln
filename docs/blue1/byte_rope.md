# D78 · Persistent byte rope

[Example](../../examples/byte_rope.mojo) · [Native contracts](../../tests/test_byte_rope.mojo)

`ByteRope()` is empty. Construct from a List or immutable Span
of UInt8 to copy bytes, including zeros and invalid UTF-8. Each
snapshot owns a shared, immutable root. Copying, passing a
snapshot as both arguments or dropping an older snapshot cannot
change the value of another. Byte offsets start at zero.

* `len(t)` reads the length. `get(i)` copies a single byte at
  0 ≤ i < len(t). `to_list()` flattens into a fresh stdlib List,
  including an empty List for an empty root.
* `split(i)` at 0 ≤ i ≤ len(t) returns the prefix of i bytes
  and the remainder. Either may be empty. `concat(other)`
  returns a new snapshot in that order. Empty is the identity.
* `replace(a,b,other)` substitutes other for [a,b), allowing
  insertion at a = b and deletion by an empty replacement.
  Require 0 ≤ a ≤ b ≤ len(t).

Invalid positions or a resulting length greater than Int.max
raise without changing any input. Flatten only when the full
logical length fits in available storage.

## Storage and proof

Each nonempty root describes a full binary tree. Every leaf
holds 1–128 bytes. Interior nodes contain two children, their
combined length and one plus the larger height. A leaf has
height one. The children's heights differ by at most one.
Read-only links use pinned stdlib ArcPointer. Edges point to
previously constructed nodes so sharing cannot form a cycle.
Concatenating a snapshot to itself can make the logical size
far exceed the number of allocated nodes.

The constructor divides the chunk count as evenly as possible
recursively. Even the shortest last chunk is nonempty. For L
logical leaves, minimum leaf counts by height obey the Fibonacci
recurrence. Thus height is O(log(L+1)). This uses the augmented
tree and rotation ideas from CLRS fourth edition chapters 13–14
with an AVL balance condition and lengths in place of keys.
For an index or cut, the left length m partitions the sequence
exactly. Search to the right subtracts m. Flattening traverses
both children in order, even when they share storage.

To join, descend the taller tree's inner spine until heights
are within one. Connect in order, combining two leaves directly
if their bytes fit. The joined height is the greater original
height or one larger. Inductively each returning frame has one
child at most one level higher than before. With a difference
of two, rotate toward the short side. Rotate the tall child
first if its inner subtree is higher than its outer one.
The three or four ordered parts retain their sequence. Their
heights after rotation differ by at most one at each new
branch, and the frame's height increases by at most one.
Recompute lengths from children on every new branch. No sum
can exceed the prechecked result length.

For a split, return whole children at an exact boundary or
divide a leaf at the cut. Rejoin untouched siblings on the
path back to the root, never reversing their order. Each
fragment has height at most the original subtree height.
When a sibling is taller, the height difference paid for a
join is at most the height gained by that result fragment.
Otherwise the fragment can exceed the sibling height by at
most one before joining. Sum both fragments' gains and the
constant work per visited level to obtain logarithmic time.
Replacement is two splits and two joins. A no-op needs no new
nodes. Chunk coalescing is opportunistic, so repeated edits can
leave many single-byte chunks.

| Operation | Time | Extra space |
|---|---|---|
| Length or snapshot copy | O(1) | O(1) |
| Snapshot from n bytes or flatten | O(n+1) | O(n+1) including output |
| Lookup or split | O(log(n+2)) | O(log(n+2)) including stack |
| Concatenate heights h,k | O(1 + abs(h−k)) | O(1 + abs(h−k)) |
| Replace with m bytes already in a rope | O(log(max(n,m)+2)) | O(log(max(n,m)+2)) |

Bounds include a constant 128-byte cap for each copied leaf.
A version individually reaches at most 2L−1 distinct nodes for
L > 0. Dropping a snapshot costs O(1 + newly unreferenced
nodes), with stack bounded by height. Keeping all intermediate
roots increases retained storage.

## Checks

Six native cases use pinned List, Span and WeakPointer. Audit
arity, chunk bounds, sizes and balance recursively. Exercise all
cuts at eleven lengths through 1,025, 4,097 one-sided insertions
and removals, 1,024 seeded edits and rotations from 8,193 bytes
(seed 7801), and 100 uneven joins with cuts on both sides of the
junction. Hold old roots while editing and verify independent
flattened data. Self-doubling and a one-byte split form a
logical Int.max sequence without materializing it. Check its
endpoints, length-preserving substitution and overflow errors.
