# Red-black tree

`RedBlackTree[T]` is an owning ordered set implementing red-black insertion and
deletion, including mirrored fixup cases. It follows CLRS, fourth edition,
Chapter 13 (properties, rotations, insertion, deletion). It keeps the BST's
public API while bounding height under arbitrary insertion order.

The external target is Boost.Intrusive `rbtree`, using the same pinned Boost
modules as the BST comparison; see [references](references.md). Stdlib overlap
is allowed by project policy and does not limit this implementation.

## API and costs

`T` conforms to `Copyable & Deinitable & Comparable`. `<` must remain a strict
weak ordering while keys are stored. Keys comparing neither less nor greater
are equivalent, regardless of `==`; inserting an equivalent key preserves the
original. Unordered floating-point NaNs violate this precondition.

| Operation | Contract | Complexity |
|---|---|---|
| `RedBlackTree[T]()` | Empty tree | O(1) |
| `len(tree)` | Unique key count | O(1) |
| `key in tree` | Membership by ordering equivalence | O(log(n+1)) |
| `tree.insert(key)` | Consumes key; True if added, False if duplicate | O(log(n+1)); one allocation for a new key |
| `tree.remove(key)` | Borrows key; True if removed, False if absent | O(log(n+1)); one node freed when successful |
| `minimum()`, `maximum()` | Owned copy; Error when empty | O(log(n+1)) |
| `successor(key)`, `predecessor(key)` | Owned copy of the nearest strictly greater or smaller key, or None; key need not be stored | O(log(n+1)) |
| `search(key)`, `delete(key)` | Textbook names for `in` and `remove` | Same as those |
| `to_list()` | Independent ascending snapshot | O(n) time/output space; O(1) auxiliary space |
| `copy()` | Independent nodes, keys, topology, and colors | O(n) time/storage; O(log(n+1)) recursive stack |
| Ownership transfer `tree^` | Transfer nodes without copying | O(1) |
| `clear()` / destruction | Destroy all keys and release nodes | O(n) time; O(1) auxiliary space |

Empty operations cost O(1). Bounds assume constant-time key operations and
allocation/free of a single fixed-size node. General-purpose allocators do not
promise bounded wall-clock latency; these are algorithmic bounds, not real-time
guarantees. Add actual key-comparison, copy, move, and destruction costs for
expensive types. Memory is O(n) live nodes, with no retained node buffer.

Unlike the BST's growing List, insertion never relocates all previous nodes.
Returned keys and snapshots are owned copies, with no public pointer/iterator
invalidation rules to manage. Use `key.copy()` or `key^` to insert keys requiring
explicit ownership. Mutation is not internally synchronized.

## Invariants and balancing

1. Keys satisfy the strict BST ordering invariant.
2. The root and missing children are black.
3. Red nodes have black children.
4. Every path from a node to a missing leaf has the same black height.
5. Every child points back to its parent; the root has no parent.

A subtree with black height b contains at least 2^b - 1 nodes. Red nodes cannot
be consecutive, so height is at most 2 log2(n+1). Rotations preserve in-order
sequence and take O(1); recoloring restores the color invariants.

Insertion attaches a red leaf and fixes red/red conflicts by recoloring or
rotating. Only a recoloring case propagates upward, so it takes O(log n).
Deletion uses the in-order successor when necessary and physically unlinks a
node with at most one child. Removing a black node triggers black-height repair;
the fixup either advances toward the root or terminates after local rotations.
Missing-child parents are passed separately, without a mutable global sentinel.

## Ownership and implementation safety

Mojo 1.1.0 rejected the recursive owned-node type tested during storage design.
This implementation instead uses private opaque nullable links, cast to typed
nodes only inside `_node`. The tree owns every reachable node exclusively.

`_allocate` constructs one initialized node through stdlib `OwnedPointer`, then
transfers that allocation into the tree graph. `_destroy` reconstructs its
`OwnedPointer` exactly once after unlinking, so normal destruction releases both
the key and the correctly laid-out allocation. Raw links own nothing themselves.
The implementation never frees a pointer with a mismatched allocator/layout.

Rotations only change links. Deletion fixes links and colors before reclaiming
the detached node. Clear/destruction uses an iterative leaf-first traversal,
unlinking a leaf before releasing it. Copy allocates independent nodes and
copies keys/colors; move transfers the root/count without destroying the nodes.
No raw pointer escapes the public API. Private mutation helpers require exclusive
tree access; query paths do not mutate nodes despite the internal untracked links.

Allocation failure follows the stdlib allocator's behavior; there is no custom
recoverable allocation-failure API. Key comparison is non-raising through the
Comparable contract.

## Validation

Nine native tests cover:

- Empty and duplicate operations, clear/reuse, extrema, and missing removals.
- All 576 insertion/deletion permutation pairs for four keys.
- 3,000 fixed-seed mixed operations against an independent membership model.
- Ascending and descending insertion of 4,096 keys, followed by removal.
- Triangle/line insertion rotations and mirrors, alternating extreme deletion.
- Strings, custom ordering-equivalent records, deep copies, move/assignment,
  and independent destruction of source/copy/snapshot values.

An independent structural checker verifies parent links, root color, red-child
constraints, equal black heights, total node count, ascending order, and a
logarithmic height bound. It runs after every mixed operation and every small
permutation mutation, plus rotation cases and periodic large monotone checks.
These checks supplement the algorithmic argument; timing is not a proof of bounds.

Run `pixi run test-rbtree` (also included in `pixi run test`) and
`pixi run example-rbtree`.

The nine tests also passed with address sanitization and leak detection enabled,
without reported memory errors. Reproduce locally:

```sh
mkdir -p profiling/rb-memory
pixi run mojo build --sanitize address -I src tests/test_red_black_tree.mojo \
  -o profiling/rb-memory/tests-asan
ASAN_OPTIONS=detect_leaks=1 profiling/rb-memory/tests-asan \
  > profiling/rb-memory/asan.log 2>&1
```

## Boost comparison

The [BST trace protocol](binary-search-tree.md#validation) was repeated unchanged
with Mojo `RedBlackTree[Int]` and Boost `rbtree<Node>` / `set_base_hook<>`.
All 3,335 operations matched in return value, size, extrema, and sorted contents.
Temporary drivers live in `experiments/rbtree-reference/tests/trace.mojo` and
`sources/rbtree-comparison/trace.cpp`; outputs are under
`experiments/rbtree-reference/`. They are deliberately gitignored. To reconstruct
them, follow the tracked BST protocol with the type/hook substitutions above.

```sh
g++ -std=c++17 -O2 -Wall -Wextra -pedantic \
  -I sources/boost-intrusive/include -I sources/boost-config/include \
  -I sources/boost-move/include -I sources/boost-assert/include \
  sources/rbtree-comparison/trace.cpp -o sources/rbtree-comparison/trace
sources/rbtree-comparison/trace > experiments/rbtree-reference/boost.txt
pixi run mojo run -I src experiments/rbtree-reference/tests/trace.mojo \
  > experiments/rbtree-reference/mojo.txt
cmp experiments/rbtree-reference/boost.txt experiments/rbtree-reference/mojo.txt
```

Verified with Mojo 1.1.0 (`8189361e`) and GCC 16.2.1 (20260810). Both output hashes:
`1a4beb02b47cf5fc1b03a5752ce9a3f68d43ea96f1c5bfff6f69d12e170e7b9d`.
This is correctness evidence only. Boost's externally owned intrusive nodes and
Mojo's individually allocated owning nodes need an explicit allocation contract
before any fair performance comparison.
