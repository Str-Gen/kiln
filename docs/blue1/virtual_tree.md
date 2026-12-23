# D100 · Compress a forest around marks

[Example](../../examples/virtual_tree.mojo) · [Native contracts](../../tests/test_virtual_tree.mojo)

Call `virtual_tree(index, marked)` with a [D97 EulerLCA](euler_lca.md)
and original vertex IDs. Borrow both inputs. Reject invalid IDs
and unrepresentable workspace. Return an independent `VirtualTree`
with three parallel Lists, empty if there are no marks.

* `vertices` gives original IDs in heavy-first preorder. Keep
  distinct marks and exactly the additional branching LCAs.
* `parents` indexes the output, with −1 at each represented
  component's virtual root. Unmarked unary prefixes disappear.
* `lengths` stores the number of original edges to the parent
  or zero at roots. Copy takes linear time and space in output
  size. Editing a List requires keeping the other two consistent.

Sort and deduplicate preorder positions using the pinned stable
sort. Each child subtree occupies a contiguous block. For any
unmarked branching LCA, two consecutive occupied child blocks
supply an adjacent pair whose LCA is that vertex. Conversely
every added LCA is necessary. Ignore adjacent pairs crossing a
component boundary. The augmented sequence has at most 2k−1
elements for k positive marks, even with repeated IDs.

Sort and deduplicate again. Maintain the open ancestors in a
stack and discard vertices whose right subtree endpoint has
passed. The top is now the closest retained ancestor, or the
stack is empty in a new component. Taking the depth difference
contracts exactly the omitted edges. Distances are preserved
because every branching point survives. Each vertex is pushed
and popped at most once. Two sorts dominate O(1+k log(k+1))
worst-case time with O(1+k) scratch, independent of forest size.

The independent model marks every original root path and counts
used children. Compare parents and all weighted distances on
every subset of increasing forests through five vertices and a
relabelled forest. Include invalid IDs, duplicates, a long path
and a wide star. No matching Boost operation was identified.
