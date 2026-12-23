# D71 · Persistent segment tree

[Example](../../examples/persistent_segment_tree.mojo) · [Native contracts](../../tests/test_persistent_segment_tree.mojo)

`PersistentSegmentTree[M](values)` borrows a List or immutable
Span and builds a fixed-length snapshot. The zero-argument
constructor and empty input give the empty tree. Use the same
[Monoid](../iterative-segment-tree.md) laws and independent
value semantics as SegmentTree. All intermediate reductions
must be representable, associative and pure with a two-sided
identity. Operations preserve the order of the inputs.

* `len(t)` and `t.aggregate_all()` give the size and total aggregate.
* `t.query(start,end)` returns the ordered aggregate of
  [start,end). Require 0 ≤ start ≤ end ≤ n. Empty queries and
  the empty total give the identity.
* `t.get(i)` returns a copy of the value at position i.
* `t.updated(i,value)` borrows a replacement and returns a
  **new** version. Both indexed operations require 0 ≤ i < n.

Invalid bounds raise before any change. Every version can fork
again. Dropping the input, ancestor or sibling versions cannot
invalidate a surviving snapshot. All results are owned. No
mutable references to shared state escape.

## Invariant and sharing

An empty root is absent. A leaf [a,a+1) stores the copied
input. Split every longer interval at a+⌊(b−a)/2⌋. Each node
stores the left aggregate combined with the right. Induction
and associativity give the left-to-right fold at every node.
A query returns an exact node match immediately. Otherwise
it descends into one child or combines the two adjacent
pieces in order. Only subtrees on the two endpoint paths
can be partially covered, so work is bounded by the height
plus a constant number of full nodes per level.

Use the persistent tree principle in CLRS fourth edition,
problem 13-1, with a fixed balanced partition. Replace one
leaf and reconstruct each ancestor with a newly computed
aggregate and a retained link to the untouched sibling. No
old node changes. Even equal replacements take the same
path. An owned ArcPointer holds each root or child, read via
its immutable pointer. Every link leads to a shorter interval.
This acyclic graph needs no history registry, parent links or
tracing garbage collector. The pinned standard library releases
a node's value and its child links when the last owner goes
away. The longest destruction chain is bounded by tree height.

## Cost

Assume constant-size values and constant-cost monoid, copy,
destruction and allocation operations. Account for actual value
costs separately, especially when combining Strings. Build in
O(n+1) time with 2n−1 nodes for n > 0 and none for n = 0.
Size, total and version copy take O(1). A query takes
O(1+log(n+1)) worst-case time. A valid indexed read or edit
takes O(log(n+1)) time. Each edit allocates at most
1+⌈log₂ n⌉ nodes. Reads allocate no tree nodes. Stack for
building, descending and releasing is O(1+log(n+1)).
Dropping a version takes O(1+k) work for k newly unreferenced
nodes. That may be the entire tree. With u point updates and
all versions retained, space is O(1+n+u log(n+1)) plus version
handles. Allocation failure follows stdlib behavior.

## Review

Check all intervals of all 2,651 flat snapshots over eleven
sizes, using 240 branching updates per size (seed 7101).
Check order with tagged Strings, copied results, edited
sources, empty and out-of-range operations, zero-size elements
and 4,096 successive edits at size 65,537 against SegmentTree.
For lifetime checks, give each stored aggregate one strong
reference to a common tag. Read the strong count through a
WeakPointer with one known external owner. An alias of the
seven-element base retains 13 nodes in total. Forking the two
ends adds 3 and 4 nodes. Dropping both base aliases leaves
19 nodes, then one surviving version keeps 13 and dropping
it leaves none. Check every update path at nine sizes through
513 while keeping all branches, then prune the branches.
No pinned stdlib persistent tree was identified. See
[measurements](horizon.md#d71).
