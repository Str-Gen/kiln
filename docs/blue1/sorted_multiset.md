# D09 · Stable bulk construction for OrderedMultiSet

[Example](../../examples/sorted_multiset.mojo) · [Native contracts](../../tests/test_sorted_multiset.mojo)

`OrderedMultiSet[T].from_sorted_runs(runs)` borrows a List of
(value, positive Int multiplicity) tuples in nondecreasing value order.
Each tuple contributes that many copies, including repeated equivalent
runs. `from_sorted(left, right)` merges two borrowed nondecreasing
Lists. Omit right for a single expanded run. Earlier occurrences in a
run precede later ones, and ties from left precede ties from right.
Comparison uses the same stable strict weak order as the
[existing multiset](../ordered-map-multiset.md). Both factories return
independent owning multisets according to T's copy semantics. Empty
input produces an empty tree.

Reject descending neighbors, nonpositive counts and a total node-byte
request beyond Int.max before allocating any tree node. The inputs
stay untouched. Ordinary allocation failure follows the tree. Each
occurrence owns a node and needs one element copy.

## Construction invariant

Build a subtree of n nodes by recursively consuming floor(n/2)
occurrences into its left subtree, consuming one for its root and
consuming the remainder into the right subtree. Repair each child's
parent link. The in-order traversal equals the source stream by
induction. A run cursor advances after its last copy. The two-list
cursor emits the right head only when the left is exhausted or the
right head precedes the left.

For n positive let h=floor(log₂ n). Every level above h is full and
no node lies below h. This follows by the nearly equal recursive
splits, with the smaller child of size floor((n−1)/2). Color depth h
red unless h is zero. All earlier levels are black, so no red edge
joins red nodes, the root is black, and every null path has equal
black height. See CLRS 4th ed., chapters 2 and 13. Subsequent
inserts and removals use ordinary red-black repairs.

For n expanded elements, building takes O(n+1) time and O(log(n+2))
stack beyond the O(n) output. Valid compressed input of r runs
requires exactly max(0,r−1) order comparisons. Expanded input uses
fewer than 2n comparisons for n positive across validation and merging.
Add element, comparison and fixed-size allocation costs. There is no
temporary expansion array. This baseline is scalar because consuming
the next occurrence and linking parents depend on prior steps.

## Review and evidence

Audit parent links, sorted traversal, live count, red edges and black
heights for every length 0 through 513. Repeat the checks after
ordinary mutations. Drain all-equal trees of lengths 1023–1025 and
4095–4097 with periodic audits. At 1,024 counted runs the comparison
counter reads 1,023. A stable stdlib sort checks the exact order of
2,048 merged tagged occurrences. Descending neighbors in either List,
nonpositive counts and a final Int.max count all raise before ownership
changes. Modifying the borrowed String input afterwards cannot alter
the built tree. See the [ordered-range replay](horizon.md#d09).
