# AVL ordered set

`AVLTree[T]` is a CPU scalar owning ordered set with worst-case logarithmic
search, insertion, and removal. It follows the existing BinarySearchTree and
RedBlackTree API and adds public `lower_bound` and `upper_bound` snapshots.
Run `pixi run example-avl-tree` or `pixi run test-avl-tree`.

CLRS, *Introduction to Algorithms*, **fourth edition**, Chapters 12 and 13,
provides the foundation for ordered search, successor deletion, and rotations.
The specific AVL design reference is Boost.Intrusive `avl_set` and
`avltree_algorithms`, pinned in [references](references.md#avl-tree).
This implementation caches exact heights; Boost stores balance factors.
Neither matching topology nor a speed advantage is claimed.

## Contract

T must implement `Copyable & Deinitable & Comparable`. `<` must be a stable
strict weak ordering. Equivalence is `not (a < b) and not (b < a)`, independent
of `==`. NaN-containing floating keys do not generally meet this requirement.
Ordering must remain stable while keys are stored, including when T copies
share mutable state. Independent snapshots depend on T's own copy semantics.

| Operation | Behavior and cost |
|---|---|
| `AVLTree[T]()` | Empty tree, O(1) |
| `len(tree)` | Number of ordering-distinct keys, O(1); empty returns 0 |
| `key in tree` | Borrowed, nonmutating equivalence lookup; O(log(n+1)); empty returns False |
| `insert(key)` | Consumes key; True for new key, False for duplicate; preserves original equivalent payload; O(log(n+1)) plus one node allocation when new |
| `remove(key)` | Borrows key; erases its equivalent, returning True, or returns False unchanged; O(log(n+1)); may copy one successor key |
| `minimum()`, `maximum()` | Nonmutating owned key copy in O(log(n+1)); raise Error on empty |
| `successor(key)`, `predecessor(key)` | Owned copy of the nearest strictly greater or smaller key, or None; key need not be stored; O(log(n+1)) |
| `search(key)`, `delete(key)` | Textbook names for `in` and `remove`, same costs |
| `lower_bound(key)` | Owned copy of first key not less than query, or None; O(log(n+1)) |
| `upper_bound(key)` | Owned copy of first key strictly greater than query, or None; O(log(n+1)) |
| `to_list()` | Owned ascending snapshot, O(n) time/output space and O(1) traversal scratch; empty returns [] |
| `copy()` | Independent node graph with copied keys, identical shape/heights; O(n) time/storage and O(log(n+1)) recursive stack |
| Move construction | Transfers ownership in O(1); source is consumed |
| `clear()`, destruction | Release all keys/nodes, O(n) time and O(1) traversal scratch; repeated clear is valid |

All comparison-based operations assume constant-time comparisons, moves,
copies, destruction, and fixed-size node allocation/free. Add actual key costs:
queries and insertion perform O(log(n+1)) comparisons; snapshots/copy copy n
keys; extrema/bounds copy at most one; two-child removal copies one successor.
Assignment also destroys the old destination. Storage is O(n) nodes plus key
storage, with no retained node directory or tombstones. Empty storage is O(1).

Returned values never borrow nodes. Subsequent tree mutation does not invalidate
snapshots, and modifying a copied key does not modify the tree when T copies
independently. The API exposes no iterator, node handle, or mutable stored key.
Duplicate insertion consumes and destroys the supplied duplicate. Removal,
clear, and destruction destroy stored keys. Bounds use the supplied ordering,
so with a reversed comparator the first key is the numerically greatest.

## Invariants and implementation

Every reachable node has one owned key, parent/left/right links and a cached
height. Null height is zero, leaf height one. Each nonnull height is exactly
`1 + max(left_height, right_height)` and the child heights differ by at most
one. All left keys precede the node; all right keys follow it. The root has no
parent, every other node has one parent, and reachable count equals size.

Insertion links a leaf in search order and repairs its ancestors. A balance
of +2 rotates right, first rotating the left child left if it leans right;
the -2 case is mirrored. A rotation preserves in-order keys and reconnects
parents, then refreshes the demoted node before the promoted node.

Removal of a node with two children copies its successor into that node and
unlinks the successor, which has at most one child. Other removals unlink the
found node directly. Repair starts at the physically removed node's parent
and continues to the root, because deletion can reduce height repeatedly.
A heavy child with balance zero uses a single rotation; this deletion case is
tested in both directions. No ancestor outside this path changes height.

The minimum node count at height h satisfies N(0)=0, N(1)=1 and
N(h)=1+N(h-1)+N(h-2). In particular N(h) >= 2^(h/2)-1, giving logarithmic
height. Search follows one path; each repair step uses constant work and at
most two rotations. Thus updates are worst-case O(log(n+1)), not merely
amortized. Snapshot traversal and iterative leaf-first destruction traverse
each edge a bounded number of times. Copy visits each node exactly once.

### Ownership boundary

The node-allocation pattern follows this repository's RedBlackTree. Mojo 1.1.0
recursive node types are represented by private type-erased optional links.
`OwnedPointer` initializes an allocation; ownership is then held by the tree
graph. `_destroy` reconstructs the owner exactly once after unlinking a node.
Rotations never allocate or free nodes. Copy allocates a separate graph;
move transfers the graph and consumes the source. Clear detaches a leaf before
reclaiming it, keeping its parent live for the next step.

Private untracked pointers are internal implementation details and must never
outlive a tree borrow. Public methods return only owned values. Structural
tests hold tree borrows while inspecting private nodes. There is no manual
raw allocator, shared mutable sentinel, or global mutable state.

## Stdlib overlap and validation

The inspected Mojo 1.1.0 collection exports provide List/Dict/Set and other
containers, but no generic AVL ordered set. Its interval tree handles interval
overlap with additional endpoint constraints; that is a different contract.
Existing project RedBlackTree already provides logarithmic ordered-set
operations. AVL adds a distinct balance discipline for Boost-oriented breadth,
without a performance or capability-gap claim. The stdlib source and compiler
pins are recorded in references; compiler **1.1.0 (8189361e)** validates syntax.

Native tests independently recompute heights and verify balance, parent links,
in-order uniqueness, size, and a logarithmic height bound. They cover all
24×24 insertion/deletion permutations of four keys; deterministic mutation
models; all four insertion rotations; balanced-heavy-child deletion; ascending
and descending 4,096-key inputs; alternating extreme deletions; bounds against
linear scans; integer limits; reverse ordering; duplicate payload preservation;
long owned strings; snapshots, copying, moves, assignment, and empty errors.

The pinned Boost comparison matches **8,000 operations**, both bounds after
every operation, and complete key/payload contents: **659,981 identical lines**.
Boost nodes are externally owned with safe hooks, while native nodes are owned
by the tree. This is a semantic comparison, not an allocation or speed result.
All native tests/builds/examples work without ignored reference directories.

Valgrind of the compiled native AVL suite reported **zero detected errors and
zero definitely/indirectly/possibly lost bytes**; 78,534 bytes in seven blocks
remained reachable at exit. This checks the exercised binary, not a proof of
all possible ownership behavior. Raw reports live under `profiling/avl-tree/`.
