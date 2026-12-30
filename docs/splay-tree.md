# Splay tree

`SplayTree[T]` is an owning, scalar, self-adjusting ordered set. CLRS,
*Introduction to Algorithms*, fourth edition, Chapter 12 supplies the BST
foundation; §13.2 supplies rotations and §16.3 the potential-method framework.
The splay algorithm is an extension of that curriculum, not a claim that CLRS
presents it. Boost.Intrusive's splay tree is the external implementation target;
see [pinned sources and comparison](references.md#boostintrusive-splay-tree).

## Contract

`T: Copyable & Deinitable & Comparable` must supply a stable strict weak ordering
through `<`. Neither-less equivalence determines uniqueness, independently of
`==`. NaNs and changes to ordering-relevant external state violate this contract.
Duplicate insertion preserves the stored key, including its non-ordering fields.
Costs below assume constant-time key comparison, copy, move and destruction;
account separately for expensive keys such as strings.

| Operation | Behavior | Time |
|---|---|---|
| `SplayTree[T]()` | Empty tree | O(1) |
| `len(tree)` | Unique key count, no mutation | O(1) |
| `tree.contains(key)` | Borrow key; splay hit or last visited node; False when absent/empty | O(log(n+1)) amortized, O(n+1) worst case |
| `tree.insert(key)` | Consume key; splay new or equivalent node; True iff newly inserted | O(log(n+1)) amortized, O(n+1) worst case including allocation |
| `tree.remove(key)` | Borrow key; splay hit or last visit; True iff removed; False on empty | O(log(n+1)) amortized, O(n+1) worst case |
| `tree.minimum()`, `maximum()` | Splay extremum and return an owned copy; Error if empty | O(log(n+1)) amortized, O(n+1) worst case |
| `successor(key)`, `predecessor(key)` | Splay the last visited node; owned copy of the nearest strictly greater or smaller key, or None; key need not be stored | O(log(n+1)) amortized, O(n+1) worst case |
| `search(key)`, `delete(key)` | Textbook names for `contains` and `remove` | Same as those |
| `tree.to_list()` | Independent ascending snapshot without splaying; empty list if empty | O(n) time/output, O(1) extra space |
| `tree.copy()` | Independent keys and identical topology | O(n) time/storage |
| `tree^` | Transfer ownership | O(1) |
| `tree.clear()` | Destroy keys and release capacity; empty remains empty | O(n+1) |

Membership uses explicit **mutating `contains()`**, rather than `key in tree`.
All accesses listed as splaying require mutable access, including misses and
extrema. No non-splaying lookup with a misleading amortized guarantee is exposed.
There is no height bound: one operation may traverse a chain of n nodes.
Repeated successful access to the root takes constant work.

Queries borrow their key; insertion accepts ownership (use `.copy()` or `^`
for non-implicitly-copyable values). Results and snapshots are copies, so
mutations invalidate no public handles or views. Snapshot edits cannot change
the tree. There is no internal synchronization for concurrent mutation.

## Representation, correctness and bounds

As in BinarySearchTree, a stdlib `List` owns dense nodes with integer parent,
left and right links; -1 denotes absence. Root has no parent. Every live node
is reachable exactly once, child/parent links agree, and every left subtree
strictly precedes its root while every right subtree strictly follows it.
Live storage is O(n); retained capacity can reflect the historical peak until
`clear`. All operations, copying and destruction are iterative. Splaying and
updates use O(1) traversal state; buffer growth can temporarily allocate O(n)
additional storage. No raw pointer ownership is introduced.

A rotation promotes a child and reattaches its middle subtree, preserving the
in-order key sequence and repairing both directions of every changed link.
Bottom-up splaying uses a single zig when the parent is root, parent-then-child
rotations for zig-zig, and two child rotations for zig-zag. Each step reduces
the accessed node's depth until it is root. Search splays its final visited
node even on a miss; insertion links a new leaf and splays it, or splays the
existing equivalent key without replacing it.

Deletion first splays the victim to root and detaches both children. If the
left subtree exists, its maximum is splayed to become the new root; its empty
right link then accepts the entire right subtree. All left keys precede all
right keys, preserving order. Without a left subtree the right becomes root.
The final arena node fills the deleted slot, repairing its incoming link and
its children's parents in O(1); relocation changes no topology.

For the amortized argument, assign each node rank log2(subtree size) and sum
ranks into potential Φ. The splay access lemma bounds rotations plus potential
change by 3(log2(n) - log2(size of accessed subtree)) + 1. It follows by bounding
each double rotation by three times the accessed node's rank increase; the
single terminal zig adds at most one. Summing telescopes along the splay path.
Search costs are proportional to that same path, including unsuccessful searches.
Insertion's new-leaf splay and deletion's root removal plus left-maximum splay
and join have O(log(n+1)) amortized cost under the same potential accounting.
This is an amortized bound, not an expected bound or a worst-case height bound.

For a sequence from empty with maximum size N, total splaying work for m such
operations is O(m log(N+1)). Starting from an arbitrary existing or copied
shape adds its initial potential, at most O(n log(n+1)); copying itself costs
O(n) and does not balance the tree. Traversals and copies are charged separately.
List append doubles capacity, adding amortized O(1) insertion work and occasional
O(n) growth. Popping the final slot neither shifts live nodes nor shrinks capacity.
Thus deletion compaction adds constant work. Iterative successor traversal
crosses each edge a bounded number of times, establishing the snapshot's O(n)
bound without relying on tree height.

## Standard-library overlap and validation

Inspected Mojo 1.1.0 collection exports and List source at Modular revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce` (`mojo/v1.1.0`), files
`Mojo/stdlib/std/collections/__init__.mojo` and `list.mojo`. The exports include
hash Set/Dict and owning List but no splay set. The specialized interval tree
is a different contract. This is a bounded inventory inspection, not proof of
absence from every module. The installed compiler is 1.1.0 (`8189361e`).
The [metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/)
and [conceptual article](https://www.modular.com/blog/metaprogramming) informed
the generic type design; compiler validation governs syntax.

Native tests cover all 576 pairs of four-key insertion/deletion orders, 3,000
mixed operations against an independent Boolean membership model, hits/misses
across all four-key insertion permutations, mirrored zig-zig shapes, duplicate
root movement, extrema, strings, owned record keys with ordering equivalence
that differs from equality, snapshots, independent copies, move, clear/reuse,
Int limits, hot keys, and ascending/descending 10,000-key chains. Structural
audits check reachability, uniqueness, parent links and globally sorted contents
without changing topology. The deterministic model test also preserves the
operation stream's topology between steps.

Run `pixi run test-splay-tree` and `pixi run example-splay-tree`; both are
integrated into the aggregate tasks. Boost comparison evidence is documented
in [references](references.md#boostintrusive-splay-tree). No timing, speedup,
working-set performance, or memory-efficiency comparison is claimed.
