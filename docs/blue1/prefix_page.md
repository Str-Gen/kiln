# D84 · Radix prefix pagination

[Example](../../examples/prefix_page.mojo) · [Native contracts](../../tests/test_prefix_page.mojo)

`prefix_page(t,prefix,after,limit)` borrows a D81 map, a List
or immutable Span prefix and an Optional List cursor. Return
at most limit matching full keys in unsigned lexicographic
order, strictly greater than the cursor if present. Compare
shorter prefixes before their extensions. None starts before
all keys. A present empty cursor excludes the empty key.
Zero limit or no remaining matches gives an empty List.
Negative limit raises. Large limits allocate only as keys are
found. Results are detached.

For the next page pass the last returned key, even if it is
no longer in the map. A cursor need not share the prefix or
ever have existed. Each call observes the current map. Between
calls, new keys at or before the cursor stay behind it. Later
insertions can appear and later deletions disappear. The
cursor carries no reference or invalidation state. For a fixed
snapshot, page over an independent copy. Finish each call
before mutating the map.

## Argument and cost

Locate the D81 prefix subtree, retaining the number of unconsumed
bytes on the incoming edge. All its keys form a contiguous
interval. A first difference in the prefix either admits every
key or rejects the whole subtree. A proper prefix of the requested
prefix lies before it. Otherwise compare the unconsumed edge
suffix with the remaining cursor and follow the first child
whose next byte is at least the required byte.

When the cursor ends inside an edge or the edge is larger at
the first difference, the entire current subtree qualifies.
When the edge is smaller, skip the subtree and climb to the
next sibling within the prefix region. At an exact boundary
skip the current node itself and start at its preorder successor.
All previous keys then compare at most equal to the cursor.
Visit in D81 preorder until reaching the limit or exhausting
the region. This is a lower-bound search with strict comparison
using the ordered tree representation of CLRS fourth edition
chapter 10. The search never materializes a rejected subtree.

For prefix length P, cursor length C (zero if absent), K results
and B output bytes, time is O(1+P+C+K+B). The seek examines a
single path with bounded sibling scans over a fixed alphabet.
Earlier skipped nodes on the return path can be charged to
the seek. Fully visited branches are linear in their terminal
counts by the compression invariant. A final partially visited
path is bounded by the last key's length. Reconstruct only
returned keys. Traversal state is constant plus O(1+K+B)
detached output. Check output slot arithmetic before doubling.
Allocations must succeed. Pages in a sequence pay for their
own seeks and output.

Four native cases include 4,960 combinations of binary prefix,
present or absent cursor and limit over a sparse dictionary,
then 1,536 seeded edits (8401) followed by seven complete
page-size sweeps. Compare with filtered and stably sorted
pinned Dict keys. Exercise branch collapse, cursor deletion,
reinsertion and edits on either side of the cursor. A
65,537-byte shared label tests cases where both prefix and
cursor end between vertices. No corresponding Boost operation
was identified.
