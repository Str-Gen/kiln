# B-tree ordered set

`BTree[T, t]` is a CPU-first, scalar, in-memory owning ordered set in native
Mojo 1.1.0. Import it with `from datastructures import BTree`.
The implementation was reviewed and validated in an isolated experiment before
production integration. It requires no experiment, profile or Boost files to
build or run its native tests.

```sh
pixi run test-btree
pixi run test-btree-owned
pixi run example-btree
pixi run build
```

## API and semantics

`<` must remain a stable strict weak ordering. Two keys are equivalent exactly
when neither compares less than the other; `==` is not used for set membership.
Ordering-related mutation through external shared state is unsupported, as are
concurrent access and reentrant mutation from key operations.

| Operation | Behavior and ownership |
|---|---|
| `BTree[T,t]()` | Empty set; invalid degree is a compile error. |
| `insert(var key) -> Bool` | Consumes the argument. True only for a new key. A duplicate is destroyed, preserving the original stored key and tree structure. |
| `key in tree` | Borrows the query; False on empty input. |
| `remove(key) -> Bool` | Borrows query; destroys one equivalent stored key; False with no mutation if absent. |
| `len(tree)` | Number of unique keys; zero when empty. |
| `minimum()` / `maximum()` | Return independent key copies; raise Error when empty, with the existing tree error messages. |
| `successor(key)` / `predecessor(key)` | Independent copy of the nearest strictly greater or smaller key, or None; key need not be stored. |
| `search(key)` / `delete(key)` | Textbook names for `in` and `remove`. |
| `to_list()` | Independent ascending key copies; empty list for an empty tree. |
| `tree.copy()` | Independent nodes, lists, and key copies, including empty trees. |
| `var moved = tree^` | Constant-time ownership transfer; Mojo consumes the source. Assignment also destroys the destination's old contents. |
| `clear()` | Destroys all stored keys/nodes; idempotent; the object can be reused. |

No reference, iterator or node handle escapes the public operations, so returned
values remain valid after updates and destruction. Independence of a key copy is
as strong as that key type's Copyable implementation. All operation bounds below
exclude arbitrary user key costs unless explicitly included.

## Representation, invariants and correctness

Foundation: CLRS, *Introduction to Algorithms*, **fourth edition, Chapter 18**.
This is a standard B-tree, with real set keys in both internal nodes and leaves;
internal keys are not duplicated separator copies as in some B+ trees.

Each heap node owns two stdlib Lists. Keys reserve `2t-1` slots and child links
reserve `2t` slots, including on leaves. Links are opaque nullable pointers to
avoid recursive Mojo type definitions, following the project's RedBlackTree
allocation pattern. Empty trees have a null root. Production nodes contain no
diagnostic counters.

For every reachable node:

1. Keys are strictly ascending under `<`; subtrees are strictly between their
   ancestor separators, so no equivalent keys appear in different nodes.
2. The root has 1 through `2t-1` keys; every other node has `t-1` through `2t-1`.
3. A leaf has zero children. An internal node with k keys has exactly k+1 children.
4. All leaves have equal depth. Every node has one owner/reachable path, with no
   cycles or shared children. `_size` equals the sum of all node key counts.

Insertion first rules out duplicates, preserving the original representative.
A full root is split before descent; full children are split before entering
them. Splitting promotes the median and leaves two `t-1`-key children, preserving
separator order, occupancy and equal leaf depth. Only a root split raises height.

Deletion first rules out absent keys. Before descending into a minimum-size
child, it borrows through a parent separator from a sibling with at least t keys,
or merges with a minimum-size sibling and the intervening separator. The child
entered therefore has at least t keys and can lose one without underflow.
Internal keys are replaced by a predecessor/successor if the corresponding child
has at least t keys; otherwise the two children merge and deletion continues
there. An empty internal root contracts to its only child; the last leaf root is
freed. There is no rebuild, global scan, or reinsertion during deletion.

Traversal recursively visits each child/key once in order; it never searches
again from the root. Cloning preserves topology. Destruction is postorder.
Splits and merges transfer keys with pops/reversal rather than repeated front
removal, so moving a full node's contents costs O(t), not O(t²).

Ownership boundary: `_allocate` transfers an initialized OwnedPointer allocation
into the exclusively owned tree graph. `_destroy` reconstructs the owner exactly
once after unlinking during updates, or during exclusive postorder teardown.
Child links themselves are non-owning; merges and
root contraction transfer their ownership before freeing the old node. Clearing
recursively releases children before their parent. List manages initialization,
moves and destruction of keys; unused capacity contains no initialized keys.
Pointers are never kept into a List's element buffer. Reserved capacities suffice
for every legal split, borrow, merge and insertion. No global node directory can
reallocate underneath traversal. Allocation failure follows the stdlib's abort
behavior; recoverable allocation failure/strong exception rollback is not offered.

## Complexity, including variable minimum degree

Let n be key count, N node count, h edge height, and H=h+1 for a nonempty tree
(use H=1 for empty-operation bounds). Occupancy implies
`n >= 2*t^h - 1`, hence `h <= log_t((n+1)/2)` and
`H = O(1 + log_t(n+1))`. Also `N = O(1+n/t)` and reserved slot storage is
`O(t*N) = O(n+t)`, **not O(n) uniformly when t is variable and n is small**.
Empty trees allocate no node or diagnostic storage. Key-owned heap payloads
are additional. t must be practical for the address space and representable
capacity arithmetic; arbitrary huge compile-time degrees are not supported.

Each node uses a binary key search, about log2(2t) comparisons. Over H levels
that is O(log(n+1)) comparisons for every t. Key shifts inside a node still cost
O(t). The following are worst-case operation counts,
not elapsed-time claims or averages:

| Operation | Node accesses | Comparisons / key and link work | Allocation/reclamation |
|---|---|---|---|
| Construct, len, move | O(1) | O(1) | None |
| Membership | O(H) | O(log(n+1)) comparisons, no shifts/copies | None |
| Insert | O(H), including duplicate precheck | O(log(n+1)) comparisons, O(t H) moves/shifts | At most H+1 new nodes; none for duplicates |
| Remove | O(H), including existence precheck and sibling/extreme accesses | O(log(n+1)) comparisons, O(t H) moves; O(H) key copies | No new nodes or List buffer growth; O(H) node frees; key copies may allocate |
| Minimum/maximum | O(H) | No key comparisons, one key copy | Key-copy allocation only |
| Successor/predecessor | O(H) | O(log(n+1)) comparisons, at most one key copy | Key-copy allocation only |
| to_list | O(N) | Exactly n key copies, O(n+N) traversal work | One output buffer of n slots, plus key-copy allocations |
| copy | O(N) | n key copies, O(n+N) traversal/link work | N nodes, their reserved buffers, and key-copy allocations |
| clear/destruction | O(N) | n key destructions, O(n+N) traversal work | N node/buffer releases |

Insert uses an iterative descent. Deletion, traversal, cloning and clearing use
O(H) stack space. Internal deletion's extra extreme descent happens at most once:
the selected predecessor/successor is a leaf key, so deleting it cannot trigger
another internal-key replacement. All structural deletion work stays on bounded
root-to-leaf paths and adjacent siblings.

For nonconstant key costs, multiply comparison counts by comparison cost C,
key moves by M, copies by K and destructions by D. For insertion add
`O(H*A(t))`, where A(t) is the cost of allocating one node plus its two buffers;
for cloning add `O(N*A(t))`. Similarly retain node-free costs for removal/clear.
A node allocation reserves Θ(t) slots via a constant number of allocator calls;
allocator latency is not assumed constant in an unconditional bound. Traversal
output allocation has its own n-slot cost. Under unit key costs and an allocator
whose node cost is O(t), updates are `O(t*(1+log_t(n+1)))`. Only for fixed t and
fixed key/allocation costs may this be simplified to O(log(n+1)). No amortized
whole-tree array growth is hidden in these bounds.

## Stdlib overlap and syntax references

Validated with installed **Mojo 1.1.0 (8189361e)**, not a newer syntax example.
The installed distribution supplies `lib/mojo/std.mojoc`, not source files.
`mojo doc` on that archive fails resolving some internal aliases; source inspection
therefore used the matching `mojo/v1.1.0` tag at Modular revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`:

- Repository: https://github.com/modular/modular
- `Mojo/stdlib/std/collections/__init__.mojo`
- `Mojo/stdlib/std/collections/list.mojo`: capacity, insert, pop, reverse and moves.
- `Mojo/stdlib/std/memory/owned_pointer.mojo`: ownership transfer/reconstruction.
- Local inspection copies: `sources/mojo-stdlib/`; upstream license retained there.

The collection exports include List, Set, Dict, Array, BinaryHeap, Deque and
LinkedList, but no BTree ordered set. The roadmap also records an interval-tree
facility, which has different interval semantics. List and OwnedPointer are
building blocks here; Set/Dict provide different hashing-based collection APIs.
No performance advantage over the stdlib is asserted.

Metaprogramming references read before implementation:
https://mojolang.org/docs/manual/metaprogramming/ and
https://www.modular.com/blog/metaprogramming . The older article is conceptual;
all exercised type/degree specializations compile with the pinned compiler.

## Validation and integration

The production tests are `tests/test_b_tree.mojo` and
`tests/test_b_tree_owned.mojo`; both are part of `pixi run test`.
These verify lasting library contracts and contain no dependency on experiment
instrumentation. `examples/b_tree_keys.mojo` uses the public package import.

The structural validator independently checks key ordering, ancestor separator
bounds, occupancy, child counts, equal leaf depth, total count and repeated node
links. Integer workloads cover degrees 2, 3, 4, 8 and 32, each with 12,000 mixed
operations plus monotone inputs, duplicates, absent removal, complete draining,
reuse, copies and moves. It exhausts all 120 insertion permutations by 120
deletion permutations of five keys at degree 2. Integer limits and empty extrema
are also checked.

The owned-item suite adds 24,000 deterministic mixed operations across degrees
2, 5 and 17 and seeds 1, 42, 20260930 and 987654321. Each item owns nested
List[String] payloads. Descending rank buckets make distinct items ordering-
equivalent while equality differs. An independent finite-domain model verifies
every surviving representative and payload after each operation, as well as
copy/move/clear behavior and returned-value independence. Experiment-only counters
previously confirmed all 14 split/borrow/merge/internal-deletion/root-transition
cases, separately for each degree-2 owned-item seed. Counters are deliberately
absent from the production implementation.

Both production test runners are validated under AddressSanitizer with leak
detection at -O1 and -O3. Reproduce from the repository root:

```sh
mkdir -p profiling/b-tree
for level in 1 3; do
  for suite in test_b_tree test_b_tree_owned; do
    pixi run mojo build -O"$level" --sanitize address -g -I src "tests/$suite.mojo" -o "profiling/b-tree/${suite}_O${level}"
    ASAN_OPTIONS=detect_leaks=1:halt_on_error=1 LSAN_OPTIONS=exitcode=23 "profiling/b-tree/${suite}_O${level}"
  done
done
```

Mojo 1.1.0 (8189361e) on Linux x86-64 has a documented -O0 sanitizer limitation:
a zero-byte access report in stdlib Optional[String] construction inside
assert_raises reproduces without any B-tree code. The isolated reproducer remains
under ignored `profiling/b-tree/tests/`; no -O0 sanitizer success is claimed and
no suppression is used. A separate deliberate leak control confirmed leak
detection. The compiler pin and Pixi lockfile are unchanged.

The 12,000-row external comparison checks return values, sizes and full ordered
contents against pinned Boost.Container set. Its default structure is a red-black
tree; this is a semantic oracle, not a B-tree performance comparison. See
[reference revisions and protocol](references.md#boostcontainer-b-tree-ordered-set-semantics).
No benchmark or speedup claim is made.

## Limitations

The library requires a stable strict weak ordering and correct key lifecycle
implementations. It is single-threaded and scalar, with no iterators, custom
allocator policy, persistence or B+ behavior. Node lists reserve child capacity
even for leaves. Separator borrowing copies keys, which can be costly. Recursive
operations use height-bounded stack space. The opaque-pointer ownership boundary
was reviewed and tested, but sanitizers and deterministic tests are not proofs
of safety for arbitrary user-defined keys. Only Linux x86-64 has been validated.
