# Ordered map and multiset

`OrderedMap[K, V]` owns one key/value pair per comparator-equivalence class.
`OrderedMultiSet[T]` owns every inserted occurrence, including unequal payloads
that compare equivalent. Import them and the owning `MapEntry[K,V]` snapshot
from `datastructures`. Both are native, CPU scalar containers with O(n) node
storage. There are no foreign runtime dependencies. A multiset node stores one Int
beside its value, which makes counting logarithmic.

For linear-time construction from counted or expanded runs, see
[stable sorted input](blue1/sorted_multiset.md).
[Node transfer](blue1/node_transfer.md) moves an existing map entry into
another map with no payload operations.

## Ordering and ownership contract

K/T must be `Copyable & Deinitable & Comparable`; V must be
`Copyable & Deinitable`. Values need neither ordering, equality, hashing, nor a
default constructor. The comparator is the type's `<`, selected at compile time;
wrap a key type to supply a different order. No runtime comparator is stored.
Only `<` determines uniqueness/membership: a and b are equivalent exactly when
neither a<b nor b<a. Their `==` may still be false.

`<` must be a stable strict weak ordering: irreflexive and transitive, with
transitive equivalence (incomparability). These laws must hold for all stored
and queried keys. In particular, unhandled floating NaNs violate this contract.
Keys must not change order through external shared state while stored. Invalid
comparators are a precondition violation, not a checked error case.

Insertion consumes its arguments (move with `^`, explicitly copy to retain a
non-implicitly-copyable argument). Map replacement **preserves the original
stored key**, destroys the incoming equivalent key and previous value, and
moves in the new value. The multiset stores separate owning nodes, never just
one representative and a frequency. Equivalent occurrences appear in insertion
order. `remove_one` removes the **oldest remaining** equivalent occurrence;
removal and reinsertion put a new occurrence at the end of that equivalence class.

All lookups/bounds and sorted enumeration return owning copies. There is no
public borrowed access, mutable entry access, iterator, or node handle into a
container, so no container-borrow invalidation rule is needed. A reference
obtained from the returned List/Optional belongs to that snapshot and follows
stdlib origin/invalidation rules, not the container's mutations. Check an
Optional for presence before calling `.value()` (stdlib aborts on an empty one).
`MapEntry` has ordinary owning `key` and `value` fields; editing them edits only
the snapshot.

Copying either container allocates independent nodes and invokes key/value
`copy()`; for String/List this copies their owning storage. User-defined copies
can themselves share resources according to their own contracts, so the
container does not promise recursively unique ownership for arbitrary types.
Move construction transfers the root/count; assignment destroys the prior
destination. Clear and destruction release every owned node and element.
Allocation failure follows stdlib allocation behavior; comparisons are
non-raising through Comparable. Thread-safe concurrent mutation is not provided.

## Public operations and bounds

n is current total stored entry/occurrence count; k is matching occurrence count.
Bounds below are worst-case, not amortized or expected, assuming constant-cost
element operations and single fixed-size node allocation/free. Empty construction
is O(1), copy is O(n) time/storage with O(log(n+1)) recursive stack, and move
construction is O(1). Copy/move assignment additionally destroys the previous
contents. `MapEntry` construction/copy costs its key/value moves/copies.

| Map operation | Result / empty or missing case | Time |
|---|---|---|
| `insert_or_assign(key, value)` | True for new entry; False for replacement; original key retained | O(log(n+1)) |
| `get(key)` | Optional owning value copy; None if missing | O(log(n+1)) |
| `map[key]` | Owning value copy; raises Error if missing | O(log(n+1)) |
| `key in map` | Comparator-equivalent membership; False if missing | O(log(n+1)) |
| `remove(key)` | Destroy equivalent entry; False if absent, True otherwise | O(log(n+1)) |
| `lower_bound(key)` | Optional MapEntry copy for first key not less than query; None at end | O(log(n+1)) |
| `upper_bound(key)` | Optional MapEntry copy for first key strictly greater than query; None at end | O(log(n+1)) |
| `successor(key)`, `predecessor(key)` | Optional MapEntry copy for the nearest strictly greater or smaller key; key need not be present | O(log(n+1)) |
| `minimum()`, `maximum()` | MapEntry copy; raises Error when empty | O(log(n+1)) |
| `search(key)`, `delete(key)` | Textbook names for `get` and `remove` | Same as those |
| `entries()` | Sorted owning List[MapEntry]; empty list when empty | O(n) |
| `len(map)` | Number of comparator-unique entries | O(1) |
| `clear()` | Destroy all entries; no-op if empty | O(n) |

| Multiset operation | Result / empty or missing case | Time |
|---|---|---|
| `insert(value)` | Consume/store another occurrence; returns None | O(log(n+1)) |
| `remove_one(key)` | Destroy oldest equivalent; True if removed, False if absent | O(log(n+1)) |
| `remove_all(key)` | Destroy all equivalents; return k, zero if missing | O(log(n+1) + k) |
| `count(key)` | Total equivalent occurrences, zero if missing | O(log(n+1)) |
| `key in bag` | Comparator-equivalent membership; False if missing | O(log(n+1)) |
| `lower_bound(key)` | Optional copy of first value not less than query; oldest if equivalent | O(log(n+1)) |
| `upper_bound(key)` | Optional copy of first value strictly greater than query | O(log(n+1)) |
| `successor(key)`, `predecessor(key)` | Optional copy of the oldest next greater value or the newest next smaller value; key need not be present | O(log(n+1)) |
| `minimum()`, `maximum()` | Copy of the oldest least or newest greatest value; raises Error when empty | O(log(n+1)) |
| `search(key)`, `delete(key)` | Textbook names for `in` and `remove_one` | Same as those |
| `values()` | Sorted owning List[T], insertion order within equivalence classes | O(n) |
| `len(bag)` | Total occurrence count, not distinct-key count | O(1) |
| `clear()` | Destroy all occurrences; no-op if empty | O(n) |

Both multiset bounds return None at end/empty; values returns an empty list.
There are no indices/capacities to validate. Missing map subscripting is the
only checked input error; tests verify it leaves the container unchanged.
Enumeration uses O(n) output storage and O(1) additional traversal space.
Count, bounds, single updates, repeated removal and clear use O(1) auxiliary
space (excluding returned copies and element-internal allocation).

Expensive operations are **additional** to these structural bounds: each search
performs O(log(n+1)) key comparisons, and so does count.
Insertion moves its key/value and allocates one node. Replacement destroys one
incoming key and the old value. Two-child deletion copies the successor's
complete element (key AND value for a map), destroys the old target element and
the successor node's element. Thus even single removal can copy an expensive
value; no logarithmic byte-processing bound is promised. Enumeration/copy adds
the sum of element-copy costs; clear/removal adds actual destruction costs.
`remove_all` deletes up to four occurrences one by one. It cuts a longer run out
of the tree in one piece and copies at most the few elements of short runs.

## Foundation, invariants, and reuse

CLRS, *Introduction to Algorithms*, **fourth edition, Chapters 12–13**, supplies
the binary-search-tree and red-black-tree foundation. The implementation reuses
`RedBlackTree` ownership, rotations, color fixup, cloning and leaf-first clear.
Its public unique-set contract is unchanged. Focused private helpers allow
upper-bound insertion of duplicates, bound search, successor traversal,
removal of a known live node, and cutting and joining whole trees. There is no general tree policy framework.
The map stores private key/value records ordered only by key and searches using
borrowed query keys directly; queries need no temporary default value/key copy.

The root is black; null children are black; red nodes have black children; every
root-to-null path has equal black height. Parent links and size match reachable
nodes. In-order keys are strictly increasing in the unique containers and
nondecreasing in the multiset. Inserting at upper_bound puts a duplicate after
all existing equivalents. Rotations preserve the in-order sequence, so stable
equivalent order survives balancing. Deletion removes exactly one sequence
position: copying a two-child target's successor into it then removing the
successor preserves all remaining payloads and their relative order.

A red-black tree of n nodes has height at most 2 log2(n+1), including duplicates:
its height proof depends on colors, not strict key inequality. Search, insertion
and removal follow a bounded number of paths/fixup steps, hence logarithmic
structural cost without backing-buffer growth. Enumeration traverses each edge
O(1) times.

Each occurrence stores an ordinal, one more than the previous equivalent one.
Only the oldest occurrence or the whole class can be removed, so live ordinals in
a class stay consecutive. The count is the last ordinal minus the first plus one,
found by two searches. Removing a class cuts the tree before and after it and
joins the outer parts (CLRS Problem 13-2). The joins along one search path
telescope to O(log(n+1)), and freeing the k cut nodes costs O(k).

The same exclusive-node ownership argument as [RedBlackTree](red-black-tree.md)
applies. Links are internal, untracked, non-owning addresses. Only the owning
tree releases allocations, reconstructing OwnedPointer exactly once. Internal
links must not survive mutation: deletion can move a successor payload and
reclaim that successor node. Public copies avoid exposing this hazard.

## Stdlib inspection and metaprogramming

Compiler: Mojo **1.1.0 (8189361e)**, unchanged Pixi lockfile. Matching stdlib
source: https://github.com/modular/modular at
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce` (`mojo/v1.1.0`), Apache-2.0 with LLVM
exceptions (retain its notices in any inspection checkout).
Inspected files under `Mojo/stdlib/std/`:

- `collections/__init__.mojo`: exported collection inventory, including Dict,
  Set, List and Optional; no generic ordered map/multiset export was identified.
- `collections/dict.mojo`: hashing/equality-based dictionary; `get` copies into
  Optional, while subscripting can borrow. It does not supply these comparator
  uniqueness, ordered bounds, or stable equivalent-occurrence semantics.
- `collections/list.mojo`: owning output/model storage, copy, insert/pop and
  origin-bound element access.
- `collections/optional.mojo`: owning optional results and checked-presence
  requirement for `.value()`.
- `memory/owned_pointer.mojo`: ownership transfer via `unsafe_take_allocation`
  and destruction through reconstruction from the original raw pointer.

The [current metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/)
and [conceptual article](https://www.modular.com/blog/metaprogramming) informed
type specialization. The installed mojo-syntax skill was consulted; actual
syntax and each tested type specialization were compiled with 1.1.0.

## Validation and reproduction

`tests/test_ordered_collections.mojo` is included in `pixi run test`; the existing
RedBlackTree tests remain included and unchanged. Six new test groups cover:
empty/missing/error paths, integer extrema, nested optional values, descending
ordering, repeated map replacement with unequal equivalent keys, String payloads
and List[String] values, independently owned snapshots/copies/moves/assignment,
256 equivalent occurrences with surrounding keys, deletion shapes, both
monotone insertion directions with alternating extreme deletion, and 3,000
fixed-seed operations against independent stable sorted-list models. Structural
checks verify black root, parent links, red-child rules, black heights, node
count, sortedness and logarithmic depth. Native tests require no ignored files.

```sh
pixi install --locked
pixi run fmt
pixi run test
pixi run build
pixi run example-ordered-collections
pixi run example-rbtree
mkdir -p profiling/ordered-collections
pixi run mojo build -O3 --sanitize address -I src tests/test_ordered_collections.mojo \
  -o profiling/ordered-collections/tests-asan
ASAN_OPTIONS=detect_leaks=1 profiling/ordered-collections/tests-asan
pixi run mojo build -O3 --sanitize address -I src tests/test_red_black_tree.mojo \
  -o profiling/ordered-collections/rbtree-asan
ASAN_OPTIONS=detect_leaks=1 profiling/ordered-collections/rbtree-asan
```

The [Boost.Container comparison protocol](references.md#boostcontainer-ordered-map-and-multiset)
uses pinned map/multiset with matching comparator and occurrence semantics.
All 6,000 operations (597,956 output lines) matched byte-for-byte. This is
semantic evidence only; no timing, memory-efficiency or comparative performance
claim is made. C++ adapters, trace producers, source copies and raw outputs stay
in ignored `sources/`, `experiments/` and `profiling/`.

Validation passed on 2026-09-30: formatting, the full native test task, package
build, both affected examples above, and address sanitization with leak detection
for all six ordered-collection and all nine existing RedBlackTree tests. No
memory errors or leaks were reported. Work began from main commit `07e302c` in
an isolated worktree on `experiment/ordered-map-multiset`; no order-statistic-tree
branch changes were incorporated. Mojo 1.1.0 and `pixi.lock` remain unchanged.
