# Interval-overlap tree

## Stdlib inspection and API choice

Before selecting this API, inspected Mojo 1.1.0 source
[`Mojo/stdlib/std/collections/interval.mojo`](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/interval.mojo)
at Modular revision `c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce` (tag
`mojo/v1.1.0`). Its `Interval` is half-open `[start,end)`, so touching endpoints
do not overlap. `IntervalElement` additionally requires subtraction, integer
conversion and writing. `IntervalTree[T,U]` supplies insert and search returning
a list of associated data, red-black insertion/rotation machinery, and subtree
maxima. Inspection of all method declarations finds no public record removal,
clear, length, or independent copy operation. This is direct stdlib overlap,
not a claim that Mojo lacks interval trees.

The selected `IntervalOverlapTree[T]` instead owns **closed** intervals,
requires only copyable, comparable endpoints, retains every duplicate record,
and returns monotonically allocated integer IDs for unambiguous deletion.
A second balanced tree maps live IDs to copied lower endpoints. This avoids a
historically sized ID array or expected-time hash lookup, at the cost of another
O(n) nodes. It uses `OrderStatisticTree` already integrated into current main
(`3daa681`), without depending on any experimental branch. The interval tree
itself maintains red-black balance and max_high metadata, following CLRS,
*Introduction to Algorithms*, fourth edition §17.3 (and Chapter 13 balancing).

## Public contract

`IntervalOverlapTree[T]` and `IntervalRecord[T]` are exported by `datastructures`.
A result record has owning `low`, `high` and integer `id` fields. T conforms to
`Copyable & Deinitable & Comparable`; endpoint `<` must define a stable total
order, with equality consistent with that order. Comparison is pure and
non-raising. Copies must have independent value semantics. Floating NaNs are
outside this contract unless a wrapper defines a total ordering. No subtraction,
integer conversion, default endpoint, or numeric minimum/maximum is needed.

| Operation | Result and boundary behavior | Worst-case work |
|---|---|---|
| `IntervalOverlapTree[T]()` | Empty tree | O(1) |
| `insert(low, high)` | Borrow/copy endpoints; fresh integer ID; require low <= high | O(log(n+1)) |
| `remove(id)` | True exactly when that record was removed; all absent/invalid IDs return False | O(log(n+1)) |
| `find_any_overlap(low, high)` | Independent `Optional[IntervalRecord[T]]`; None if no witness | O(log(n+1)) |
| `delete(id)`, `search_overlap(low, high)` | Textbook names for `remove` and `find_any_overlap` | Same as those |
| `all_overlaps(low, high)` | Independent `List[IntervalRecord[T]]`, ascending (low,ID) order | O(min(n, (k+1) log(n+1))), O(k) output |
| `len(tree)` | Live record count | O(1) |
| `clear()` | Release all nodes in both trees; preserve ID counter | O(n+1) |
| `copy()` | Independent nodes, endpoint values, metadata, ID index and counter | O(n+1) |
| Move `tree^` | Transfer both owning graphs; consume source | O(1) |
| Destruction | Free both trees and destroy their values | O(n+1) |

Both query methods reject low > high with `Error`, including on an empty tree.
Insertion rejects invalid intervals before assigning an ID or modifying either
tree. A valid empty-tree query returns None/an empty list. `[x,x]` is a point,
not an empty interval. Overlap means `a.low <= b.high && b.low <= a.high`;
`[1,3]` and `[3,5]` therefore overlap. No records are coalesced or split.
`find_any_overlap` makes no promise about which witness it chooses.

ID allocation starts at zero and increases by one per successful insertion.
IDs remain stable across rotations, successor replacement, and other updates.
They are **never reused**, including after clear/removal. Valid allocated IDs
range from 0 through `Int.MAX-1`; when the next counter equals `Int.MAX`, further
insertion raises before mutation instead of wrapping. This lifetime insertion
limit is distinct from live size. Failed insertion does not consume an ID.
Negative, never-issued, removed and cleared IDs all make remove return False.

IDs are local to a tree, not globally authenticated handles. Copies preserve
all existing IDs and the next-ID counter; subsequent independent insertions
may allocate the same integer in both copies for different records. An integer
from an unrelated tree cannot be distinguished from a locally issued integer
with the same value. Callers must retain the association with its tree.

There are no public internal references or iterators. Mutating inputs after
insertion or returned records after queries does not alter stored values.
Returned copies survive mutation, clear, move and destruction. Mutating a result
record's ID does not rename a stored record. New intervals require insertion;
there is no in-place endpoint-change API. Methods are not synchronized.

## Invariants, augmentation and search proof

The primary tree is ordered strictly by `(low,id)`; high is not a search key.
Fresh IDs distinguish even identical intervals. Every child has the correct
parent link, the root and missing leaves are black, no red node has a red child,
and every path from a node to a missing leaf has equal black height.
These red-black invariants bound height by `2*log2(n+1)`.

Each live node stores
`max_high = max(own.high, left.max_high if left exists, right.max_high if right exists)`.
Absent children are optional links; recomputation starts from the **live
node's own high**, never from a numeric sentinel. A missing subtree has no
endpoint metadata. The index contains exactly one `(id, copied low)` per live
record, ordered by ID; its own red-black and subtree-size invariants hold.

Insertion first adds a leaf, repairs the ancestor chain, then performs standard
red-black fixup. A rotation recomputes the demoted node then the promoted node.
The rotated subtree contains the same intervals, so its correct maximum is
unchanged as seen by ancestors. Rotations thus require only constant local
metadata work, not a new full path repair each time.

Deletion resolves ID through the balanced index, then finds `(low,id)` in the
primary tree. If there are two children, it copies the in-order successor's
whole record to the victim slot and physically removes the successor. The
successor retains its original ID and low in the index; only the requested ID
is removed. After unlinking, repair maxima from the physical removal's parent
up to the root. That chain includes the replaced record, even when its high
changed; it also handles deletion of a unique subtree maximum. Fixup rotations
then recompute only their two affected nodes. A replacement child at the root
already has valid metadata. Empty root means no metadata to recompute.

For query `[q.low,q.high]`, return the current record if the closed predicates
hold. Otherwise descend left exactly when a left subtree exists and its maximum
is at least q.low. If left.max_high < q.low, every left interval ends strictly
before q.low, so discarding the left subtree is safe. If left.max_high >= q.low
but the left subtree contains no overlap, take an interval there attaining its
maximum: its high reaches q.low, so its low must exceed q.high. All right-subtree
lows are at least that interval's low (the tree is ordered by low, then ID).
Thus the right subtree cannot overlap either. This proves that choosing only
the left branch does not miss a witness in the right branch. The algorithm
visits one root-to-leaf path, proving the logarithmic bound. Equality is kept
in the left-selection and overlap tests, preserving closed-endpoint contact.

All-overlaps walks the tree in order via parent links, but skips every subtree
whose maximum is below q.low and stops at the first record with low above
q.high. Each subtree it enters holds an interval reaching q.low. That interval
is either reported or lies past q.high, where the walk ends. So every
root-to-record path walked is paid for by one of the k results or by the final
stop. The cost is O((k+1) log(n+1)), and never more than O(n+1) because each
edge is used at most twice. Traversal space is O(1).

## Costs and ownership boundary

Both trees contain exactly n individually allocated nodes. The main node stores
one record, one copied maximum, three links and color; the index node stores an
ID, an optional copied low, three links, color and subtree size. The index uses
Optional only to form lookup keys without fabricating an endpoint; every stored
index value has a low. Total persistent storage is O(n), including the auxiliary
index, with O(1) empty-tree state. It does not grow with the number of historical
IDs. Endpoint payload bytes are additional.

ID lookup performs a constant number of O(log(n+1)) operations (`rank`, `select`,
and removal) on the index. These are sequential traversals, not one traversal
per level of another, so their sum remains O(log(n+1)). Primary search, ancestor
repair and balancing have the same bound. Insertion uses exactly two fixed-size
node allocations; deletion releases exactly two. There is no resizing directory
or hash-table expected-time qualification. Worst-case time assumes O(1) endpoint
compare/copy/move/destruction and fixed-size allocator bookkeeping; allocator
latency and payload allocation are separate. For expensive endpoint values,
charge their costs for O(log(n+1)) comparisons/metadata copies per mutation.

Primary node allocation begins with `OwnedPointer`. Ownership is transferred
into the tree graph through opaque optional links and reclaimed exactly once
by rebuilding an `OwnedPointer` after unlinking. Links are never returned.
This follows the existing native red-black tree's ownership boundary. Copies
clone topology/colors and recompute maxima bottom-up; the ID index is independently
copied. Clone uses O(log(n+1)) recursive stack space. Clear/destruction walk and
unlink leaves iteratively in O(n+1) time and O(1) auxiliary space. Balancing
mirrors `RedBlackTree`; fixes to shared balancing logic must be kept in sync.
Allocation failure follows stdlib allocation behavior and is not a recoverable
transaction guarantee. User-visible validation errors precede mutations.

## Validation and reproduction

Durable tests are native Mojo and part of `pixi run test`. They audit black
root/leaves, red-parent rules, equal black heights, parent links, strict global
(low,ID) order, live count, logarithmic height, independently recomputed maxima,
and a bijection to the separately audited ID tree after mutations.

The independent model is a List of interval records scanned linearly, without
heap/tree pruning. For any-overlap, tests verify existence and that the returned
ID and endpoints form a live valid witness, not a particular witness choice.
All-overlaps is checked for complete, unique results and specified ordering.

Coverage includes empty/singleton, closed endpoint contact, point intervals,
nesting, disjoint ranges, identical records/lows, signed integer extremes,
invalid intervals and IDs, ID exhaustion, clear without reuse, successor/root/
interior removal, deleting maxima, all four rotation shapes, monotone inputs,
and every pair of four-record insertion/deletion permutations. The mixed test
uses 2,500 updates for each seed 1, 42 and 20260930 with UInt64 wrapping LCG
multiplier 6364136223846793005 and increment 1442695040888963407. It checks three
queries after each step. Generic cases include String endpoints and custom
non-implicitly-copyable endpoints owning nested List/String payloads, copied
and moved trees, assignment over a populated tree, and surviving query results.

```sh
pixi run fmt
pixi run test
pixi run build
pixi run example
mkdir -p profiling/interval-overlap-tree
pixi run mojo build --sanitize address -I src tests/test_interval_overlap_tree.mojo \
  -o profiling/interval-overlap-tree/tests-asan
ASAN_OPTIONS=detect_leaks=1:halt_on_error=1 profiling/interval-overlap-tree/tests-asan
```

The [reference protocol](references.md#boostgeometry-record-preserving-interval-overlap)
pins a record-preserving Boost.Geometry adapter and explains why Boost.ICL is not
used. No comparative performance or memory-efficiency claim is made.

Validation on 2026-09-30: formatting, the full native suite, package build and
all repository examples passed with Mojo 1.1.0 (`8189361e`). All five interval
test groups also passed AddressSanitizer with leak detection and halt-on-error;
no memory errors were reported. The exact compiler pin and Pixi lockfile are
unchanged. A clean checkout needs none of the ignored comparison directories.
