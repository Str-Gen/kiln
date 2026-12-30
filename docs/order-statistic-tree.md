# Order-statistic tree

`OrderStatisticTree[T]` is a scalar owning ordered set augmented with subtree
sizes, integrated on `experiment/order-statistic-tree-integration` from current
`main` (`07e302c`). The ignored original-workspace candidate and prior promotion
were inspected as inputs; their reported results are historical evidence.
This branch has no dependency on another experimental branch.
Import it with `from datastructures import OrderStatisticTree`.

## Contract

The foundation is CLRS, *Introduction to Algorithms*, **fourth edition**,
**Chapter 17**, especially Sections 17.1 (dynamic order statistics) and 17.2
(augmentation), building on Chapter 13's red-black balancing. Unlike CLRS's
one-based selection and node-rank presentation, this API uses zero-based
selection and lower-bound rank of a possibly absent key.

`T: Copyable & Deinitable & Comparable`. `<` must be a stable strict weak
ordering throughout storage. Keys `a` and `b` are equivalent when neither
`a < b` nor `b < a`, regardless of `==`. Inserting an equivalent key leaves the original key intact.
NaNs and ordering changes through externally aliased mutable key state violate
the ordering precondition. Integer sizes assume representable live node counts.

| Public operation | Behavior, ownership, and empty/invalid cases | Worst-case cost |
|---|---|---|
| Constructor | Empty set | O(1) |
| `len(tree)` | Number of unique keys; zero when empty | O(1) |
| `key in tree` | Borrows key; ordering-equivalent membership; false when empty | O(log(n+1)) |
| `insert(key)` | Consumes key; true if added, false for duplicate; one allocation on success | O(log(n+1)) |
| `remove(key)` | Borrows key; true if removed, false if absent/empty; removes one logical key and reclaims one node | O(log(n+1)) |
| `select(k)` | Independent owned copy of kth-smallest key; Error for k < 0 or k >= n, including empty | O(log(n+1)) |
| `rank(key)` | Borrows key; number of stored keys strictly smaller; works for absent keys, zero when empty | O(log(n+1)) |
| `minimum()`, `maximum()` | Owned copy; Error when empty | O(log(n+1)) |
| `successor(key)`, `predecessor(key)` | Owned copy of the nearest strictly greater or smaller key, or None; key need not be stored | O(log(n+1)) |
| `search(key)`, `delete(key)` | Textbook names for `in` and `remove` | Same as those |
| `to_list()` | Independent ascending snapshot; empty list when empty | O(n) time and output storage; O(1) auxiliary space |
| `copy()` | Independently copies nodes, keys, topology, colors; recomputes sizes; empty copy supported | O(n) time/storage; O(log(n+1)) stack |
| `tree^` | Consumes source and transfers ownership, including empty trees | O(1) |
| `clear()` / destruction | Destroys all nodes and keys; clear is idempotent and permits reuse | O(n) time; O(1) auxiliary space |

Empty calls take O(1). Query and mutation bounds assume constant-time key
comparison, copy, move, destruction, and single-node allocation/free, exactly
as the base tree. Add actual key-operation costs otherwise. Allocator wall-clock
latency is not bounded by this analysis. Allocation failure follows stdlib
behavior; no recoverable allocation-failure guarantee is added.

No pointers or iterators escape. Returned copies survive subsequent mutation,
clear, move, or destruction of the tree, subject to the key type's own copy
semantics. Operations are not internally synchronized. `rank`/`select` allocate
no traversal containers; only `select`'s returned key copy may allocate.
Live tree storage is O(n), adding one `Int` field per node (actual layout can
include padding). No amortized directory growth or expected-time assumptions
are introduced.

## Invariants, updates, and proof of bounds

In addition to strict BST ordering, parent backlinks, a black root and null
leaves, no red/red edge, and equal black heights, every live node satisfies
`size(x) = 1 + size(x.left) + size(x.right)`, with null size zero.
The root's size equals the container count at public-operation boundaries.

Insertion initializes a new leaf to size one, recomputes ancestors to the root,
then runs the original color fixup. Duplicate insertion changes no sizes.
Deletion retains the base tree's successor-key copy strategy. After choosing
the physical victim (which has at most one child), it transplants that child
and recomputes ancestors from the physical victim's old parent **before** color
fixup. For a two-child deletion this path includes the node whose key was
replaced, including both immediate and deeper successors. This strategy copies
the successor key, destroys the old target key on assignment, and destroys the
successor key when reclaiming its node; no node or key reference escapes.
Root replacement with a sole child requires no ancestor update: the child's size is already
correct. Missing removals change nothing.

Each rotation recomputes the demoted node first and promoted node second.
The promoted subtree contains exactly the same keys as the former subtree,
so its ancestors need no additional update. Recoloring never changes sizes.
Cloning recomputes sizes bottom-up. Move transfers the root/count; clear uses
the original iterative destruction and resets both. Intermediate sizes during
clear are unused, and no node destructor queries the tree.

Red-black invariants bound height by 2 log2(n+1). Ancestor repair follows one
path and costs O(log(n+1)); each rotation adds O(1) metadata work. The original
fixups remain logarithmic, so insert/remove retain their worst-case bounds.
For select, compare k against the left subtree size; descend left, return the
node, or subtract left-size plus one and descend right. For rank, when the
node's key is smaller than the query, add its left subtree and itself and move
right; otherwise move left. Both discard one subtree at each level, with O(1)
work per level and no sorted materialization. Clear/copy retain O(n) work.

## Mojo 1.1.0 and stdlib overlap

Validated with the existing Pixi pin: `Mojo 1.1.0 (8189361e)`.
The installed environment ships `lib/mojo/std.mojoc`, not editable stdlib source.
Inspected corresponding `mojo/v1.1.0` source at Modular revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`:

- [collections exports](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/__init__.mojo):
  List, Dict, Set, BinaryHeap, etc.; exports do not supply this ordered-set API.
- [interval tree](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/interval.mojo):
  a red-black interval structure augmented with `max_end`; overlap in balancing
  and augmentation, but different payload, overlap queries, and ordering API.
- [OwnedPointer](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/memory/owned_pointer.mojo):
  confirms allocation transfer preserves an initialized pointee, and reclaiming
  the matching raw allocation through OwnedPointer destroys the key and frees
  its correctly laid-out storage. This preserves the base tree's private opaque
  links and ownership boundary.

These Modular sources use Apache License 2.0 with LLVM Exceptions.
Source inspection copies are raw artifacts under `profiling/order-statistic-tree/stdlib/`.
Also consulted the [current metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/)
and [conceptual article](https://www.modular.com/blog/metaprogramming/).
No new metaprogramming framework is needed: key-type specialization is inherited.
Compiled specializations include Int, String, and an owning Record with ordering
equivalence deliberately different from equality.

## Ownership and implementation review

The implementation retains the existing RedBlackTree balancing and private
opaque links, adding one size field and ancestor/rotation repairs. It is a
separate type so ordinary red-black users do not pay for metadata or extra
writes. Shared balancing machinery is deferred; balancing fixes must be checked
in both implementations.

Every non-null link refers to an initialized node allocated by OwnedPointer
for exactly the same key specialization. Allocation transfers the initialized
pointee into exclusive tree ownership; removal unlinks the victim before
reconstructing its owner exactly once. Clear walks postorder, disconnecting each
leaf before destruction. Clone allocates distinct nodes, and consuming move
transfers the root without destroying it. Links never escape public operations.
This preserves the base tree's unsafe ownership boundary; sanitizer evidence
covers tested executions, not arbitrary user-defined key behavior.

## Validation

From a clean checkout, no ignored experiment or Boost files are needed:

```sh
pixi install --locked
pixi run fmt
pixi run test
pixi run build
pixi run example
mkdir -p profiling/order-statistic-tree
pixi run mojo build --sanitize address -I src tests/test_order_statistic_tree.mojo \
  -o profiling/order-statistic-tree/production-tests-asan
ASAN_OPTIONS=detect_leaks=1:halt_on_error=1 profiling/order-statistic-tree/production-tests-asan
```

The durable native suite checks ordering, parent links, black root, no red/red
edges, equal black heights, logarithmic height, count, and every subtree-size
equation. It includes 576 four-key insertion/deletion permutation pairs, all
7,776 five-update insert/remove sequences on three keys (9,330 nonempty
prefixes), and structural-copy checks for distinct nodes with identical topology,
colors, and sizes. It also covers 3,000 operations against independent
membership flags, 2,000 against a sorted-list
model with negative keys and lifecycle operations, 4,096-key monotone workloads,
mirrored rotations, alternating extreme deletions, successor deletion, duplicate
and missing keys, invalid selection, integer extremes, empty copy/move, String,
and owned Record keys whose ordering equivalence differs from equality.
Returned-key copies are checked after mutation and destruction. Seeds are
`0x12345678` and `0xBAD5EED`; the unsigned 64-bit LCG uses multiplier
6364136223846793005 and increment 1442695040888963407 with wraparound.

See [the pinned Boost protocol](references.md#boostmultiindex-order-statistic-tree)
for the external semantic comparison. No performance comparison is claimed.

Fresh integration validation on 2026-09-30, Linux x86-64, Mojo 1.1.0 (`8189361e`):
`pixi run fmt`, the complete `pixi run test`, package build, and all examples
passed. All 13 order-statistic tests also passed AddressSanitizer with leak
detection and no memory diagnostics. The example prints median 30, rank of 35
as 3, and upper median 40 after removal. The production implementation matched
all 3,335 Boost operations byte-for-byte. Compiler pin and Pixi lockfile are
unchanged.
