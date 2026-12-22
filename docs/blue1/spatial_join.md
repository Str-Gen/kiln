# D57 · R-tree intersection joins

[Example](../../examples/spatial_join.mojo) · [Native contracts](../../tests/test_spatial_join.mojo)

`intersection_join(left,right,visit)` borrows two [R-trees](../r-tree.md)
of the same dimension. Payloads and node capacities may differ.
Call `visit(left_id,right_id)` once per intersecting ordered
pair of live records, including closed face or point contact.
Even if the arguments refer to the same tree, this product
includes each diagonal record and both orders of each other hit.
`self_intersection_join(tree,visit)` gives each unordered pair
of distinct intersecting records once, with the smaller ID first.
Duplicates are distinct records. ID stability is local to each
tree. Neither interface promises a sorted traversal.

The nonraising visitor receives two independent Ints. Return
False to cancel, including after the last pair. The join then
returns False immediately. Otherwise it returns True, including
when either side is empty. Do not mutate a tree during the call.
No payload copies, retained borrows or result buffers. Store only
pairs you need. A complete all-overlap join has quadratic output.

## Traversal and review

Use the equal leaf depth and exact branch covers of the
[R-tree](../r-tree.md#invariants-and-correctness). Start at
the pair of roots. While their levels differ, descend just
the taller side. Skip its child when the child cover misses
every entry of the shorter root. Test existence only. Several
matching covers must still lead to just one descent.

At equal levels consider each pair of entries. A disjoint
pair cannot contain a hit. For intersecting pairs, descend
together or, at leaf level, emit the record IDs. In the full
product each leaf pair has one unique chain of ancestors.
For a self join use just the upper triangle on identical
nodes. The diagonal leads to every pair below a single child.
At the first divergence the strict triangle chooses one order.
The descendants are then disjoint as record sets, so all their
entry pairs must be tested. At an identical leaf skip the
diagonal. Order emitted IDs numerically, independent of slots.

Each stack frame stores two node indices and the next pair of
slots. Save the continuation before descending. Maximum level
decreases at every descent so the stack stores at most the
greater height in four-Int frames. The scalar loops branch on
pruning and callbacks. Payloads stay in the trees. At most one
comparison is made per pair of entries across the two arenas
of live nodes. This includes entries scanned while aligning
levels, because the shorter root stays fixed until alignment.
Occupancy bounds the total live entries on each side by a
constant times its record count. Worst case O(1+nmD) work plus
visitor cost and O(1+max height) scratch for n and m records
of dimension D. This bound is attained by full overlap. The
implementation never forms nm or counts output pairs.

The pinned stdlib supplies List and sorting, with no spatial
join. Tests compare sorted results with independent axis scans
in both operand orders on incremental and packed trees, through
315 removals on the larger side, complete drain and ID reuse
checks after clear. They distinguish both join modes on a shared
tree, exercise all 1,247 nonempty cancellation prefixes for
29 identical records and include boundary contacts at extreme
finite coordinates in 3D. A counted payload confirms zero
copies on early cancellation with a 4,097-record tree.

See [comparison](horizon.md#d57).
