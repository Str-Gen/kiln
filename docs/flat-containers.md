# Flat ordered containers

`FlatSet[T]` owns a sorted contiguous sequence of unique keys.
`FlatMap[K,V]` owns a sorted contiguous sequence of `MapEntry[K,V]` records.
These scalar containers serve workloads dominated by reads. See
[batch upsert](blue1/flat_map_upsert.md) for ordered changes. They complement the existing
red-black ordered collections with linear mutation bounds.

## Ordering, ownership and API

Keys implement `Copyable & Deinitable & Comparable`; values require only
`Copyable & Deinitable`, with no default constructor or comparison requirement.
Key `<` must be pure, non-raising, and a strict weak ordering. Equivalence means
`not (a < b) and not (b < a)`; equality is never consulted. NaNs under ordinary
floating-point `<` do not meet this contract. Ordering must remain stable while
keys are stored, including any state shared through user-defined key copies.

Insertion consumes its arguments. Set duplicates return `False` and retain the
original key. Map `insert_or_assign` returns `True` for a new entry and `False`
for replacement; replacement preserves the original equivalent key and destroys
the incoming key and previous value. Both accept insertion into an empty container.

All lookups borrow the query and leave the container unchanged. Returned keys,
values, entries, lists, and container copies use element copy semantics; they are
independent for deeply copying elements such as `String` and `List[String]`.
User-defined reference-sharing copies retain their own semantics. Mutations
preserve returned snapshots. Moves transfer ownership.

The sorted views borrow the backing list directly. Their immutable element
origins protect keys and entries, including references taken from a temporary
view. A map's `borrow_value` uses the selected value's origin and permits writes
only through a mutable receiver. Finish using any borrow before mutating,
moving, or destroying its container.

| Operation | Result and empty/missing behavior | Worst-case work |
|---|---|---|
| Construction, `len` | Empty container; live element count | O(1) |
| `key in container` | Comparator-equivalent membership; `False` if absent | O(log(n+1)) comparisons |
| Set `insert(key)` | Boolean described above | O(log(n+1)) comparisons + O(n+1) moves if new |
| `FlatSet(keys)`, set `insert_range(keys)` | Copy m keys in any order; count of new keys. A stored key wins, then the first incoming one | O(n + m log(m+1)) comparisons and moves, O(n+m) temporary space |
| Map `insert_or_assign(key,value)` | Boolean described above | O(log(n+1)) comparisons + O(n+1) moves if new; replacement adds one assignment |
| `remove(key)` | Destroy equivalent key/entry; `True` if removed, `False` if absent | O(log(n+1)) comparisons + O(n) shifts if present |
| Map `get(key)` | Owned optional value; `None` if absent | O(log(n+1)) comparisons + one value copy if found |
| Map `[key]` | Owned value; raise `Error` if absent, without mutation | O(log(n+1)) comparisons + one value copy |
| Map `borrow_value(key)` | Reference to existing mapped value; raise `Error` if absent | O(log(n+1)) comparisons |
| Set `values_view()`, map `entries_view()` | Read-only sorted span; empty span if empty | O(1) time and space |
| `lower_bound(key)` | Owned optional first key/entry not less than query; `None` at end, including empty | O(log(n+1)) comparisons + one result copy |
| `upper_bound(key)` | Owned optional first key/entry strictly greater than query; `None` at end, including empty | O(log(n+1)) comparisons + one result copy |
| `successor(key)`, `predecessor(key)` | Owned optional nearest strictly greater or smaller key/entry; the query may be absent | O(log(n+1)) comparisons + one result copy |
| `minimum()`, `maximum()` | Owned key/entry; raise `Error` if empty | O(1) + one result copy |
| Set `to_list()`, map `entries()` | Owned sorted snapshot; empty list if empty | O(n+1) time and output storage |
| `clear()` | Destroy all live elements, retain capacity; empty is a no-op | O(n+1) time, O(1) auxiliary space |
| Container copy | Copy live elements and retain source capacity | O(C+n+1), including allocation extent |
| Move / destruction | Transfer storage / destroy remaining live elements | O(1) / O(n+1) |

`search` and `delete` are the CLRS names for set membership or map `get` and
for `remove`. `successor` is `upper_bound`.

Here n is live size and C is retained backing capacity. Bounds assume constant
comparison, copy, move, assignment and destruction costs; charge actual user
costs separately. Allocator latency is not bounded by these algorithmic claims.
Backing storage is O(C+1), potentially reflecting historical size after removal
or clear. Search and mutation use O(1) auxiliary space apart from allocation;
growth can temporarily hold old and new buffers, O(n+1) extra storage. Geometric
growth contributes amortized O(1) relocation per successful insertion over an
insertion sequence; sorted shifts remain O(n) per insertion. Public mutation
is not amortized logarithmic. Allocation failure follows stdlib behavior.

## Algorithm and correctness

The foundation is CLRS, *Introduction to Algorithms*, fourth edition:
§2.1's sorted-prefix invariant and shifting insertion, §2.3's binary-search
exercise 2.3-6, §10.1's array representation, and §16.4's dynamic-table analysis.
We use the binary-search and shifting ideas, not a claim that CLRS specifies
these APIs or Boost flat containers.

The representation invariant is that keys are strictly increasing under `<`,
with one stored representative of each equivalence class. Both containers use
the [shared bound search](bounds.md). The comparison specializes on key or entry
storage and on lower or upper bound.
For lower bound, the prefix predicate is `stored_key < query`; for upper bound
it is `not (query < stored_key)`. Strict weak ordering makes each predicate true
on a prefix. The loop maintains `[0,lo)` inside that prefix and `[hi,n)` outside
it. Each comparison halves the unresolved interval, and `lo == hi` identifies
the boundary in O(log(n+1)) comparisons, including absent keys. The midpoint
`lo + (hi-lo)//2` avoids adding two potentially large indices.

At lower bound, the candidate is already not less than the query. Checking
`not (query < candidate)` therefore detects equivalence. Insertion either
retains that candidate (or replaces only its mapped value), or shifts a suffix
and inserts at the boundary. Deletion shifts the suffix left. Neither changes
relative order of remaining keys, so uniqueness and sortedness are preserved.
Shifts touch at most n elements. There are no native raw-pointer operations.

## Stdlib overlap and Boost comparison

Inspected Modular tag `mojo/v1.1.0`, revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce`:
`Mojo/stdlib/std/collections/__init__.mojo` and `collections/list.mojo`.
The collection exports include `Dict`, `Set`, and `List`, with no flat ordered
map/set export. `List.insert` provides growing, overlapping moves;
`List.pop(i)` moves out and shifts the suffix; `clear` retains capacity; copying
allocates source capacity and copies live elements. The library directly reuses
these safe ownership operations. Existing `OrderedMap` shares the `MapEntry`
snapshot type and replacement semantics, but uses red-black balancing.

Boost.Container 1.85.0 `flat_set` and `flat_map` with their default vector storage
are the external semantic targets. Their iterators and mutable references have
invalidation rules; our snapshot-only API does not expose those capabilities.
Allocator controls, sorted-input constructors, custom comparator parameters,
iterators and complete Boost API parity are outside this first implementation.
See [the pinned source and comparison protocol](references.md#boostcontainer-flat-ordered-containers).

## Validation

`tests/test_flat_containers.mojo` is part of `pixi run test`. It checks every
prefix of all 6^5 insert/remove sequences over three keys against a direct-address
model; a 2,500-step deterministic sequence over 65 keys additionally exercises
replacement, clearing, copies, and every lower/upper bound. Descending insertion
forces shifts across geometric growth boundaries. Separate cases cover empty
and singleton containers, absent operations, integer extremes, string keys,
comparator-equivalent but unequal record keys, nested owning values, copies,
moves, assignment, and snapshots surviving source mutation/destruction.

Run `pixi run test-flat-containers`, `pixi run example-flat-containers`,
`pixi run fmt`, `pixi run test`, and `pixi run build` using Mojo 1.1.0.
The 2,000-step Boost trace passed with 2,472,305 identical output lines; the
reference protocol records its required compiler flags. The external comparison
is optional and requires ignored sources/artifacts;
native tests and builds do not depend on them. No benchmark is included and no
performance claim is made.
