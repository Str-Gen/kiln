# D65 · Find a segment's right endpoint

[Example](../../examples/segment_max_right.mojo) · [Native contracts](../../tests/test_segment_max_right.mojo)

`SegmentTree[M].max_right(start, accept)` returns the largest
end in [start,n] such that accept holds for the ordered
aggregate of [start,end). Borrow the [tree](../iterative-segment-tree.md)
and pass the predicate temporary read-only values. No mutation
or invalidation occurs. Reject invalid starts and predicates
false on the identity, even when start equals n or n is zero.
An empty suffix returns n. Failure on the first element gives
start. Identity runs may extend the answer past a threshold tie.

Require the existing monoid laws and a deterministic non-raising
predicate which stays false once false along this sequence
of increasing ends. This is a caller precondition. Sums with
negative terms generally cannot use a simple upper threshold.
All intermediate arithmetic and aggregate storage must remain
representable. The predicate must not retain borrowed arguments.

## Search invariant

Maintain the left-to-right aggregate of the accepted interval
ending at a block boundary. Starting at the first unread leaf,
climb through left-child positions to the widest aligned
subtree. Append this subtree to the **right** of the prefix
and try the predicate once. If accepted, advance to the next
sibling position. An index that is a power of two after the
advance marks the end of that entire level. Return n since
identity padding does not change any aggregate.

If the trial fails, monotonicity puts the first rejecting
leaf inside this block. Test its left half appended to the
accepted prefix. Descend left on rejection. Otherwise commit
that half and descend right. At a leaf the accepted end is
its index. Padding cannot be the first failure. At most one
successful block is used per level since advancing past an
odd position gives an even one. Climbs therefore total at
most the tree height and there is at most one final descent.
Construction bounds already cover the largest incremented
index 2·base. Time is O(1+log(n+1)) with O(1) temporary
aggregate slots under constant-time policy and predicate
operations. Variable-size results can add work and storage.

## Review

Compare every start and every relevant upper bound against
scans of nonnegative Lists before edits and after each of
two n-update passes at 15 sizes through 65. Use the seed
6501 recurrence, index from the high half modulo n, new
value from the full state modulo 6. Check ordered String
concatenation against pinned String.startswith with empty
tokens and Unicode, extrema, invalid bounds and identity
rejection. Bound predicate calls on both sides of every
power of two from 2 through 262,144. The pinned stdlib
has no equivalent tree search. See the [native replay](horizon.md#d65).
