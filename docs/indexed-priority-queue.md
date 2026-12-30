# Indexed priority queue

`IndexedPriorityQueue[T](U)` owns unique dense IDs in `[0,U)` and copied
priorities. `PriorityEntry[T]` holds public `id` and `priority` fields. Both are
exported from `datastructures`. CLRS, *Introduction to Algorithms*, fourth
edition §6.5 supplies the priority-queue foundation, with the min orientation;
§6.3 supplies bottom-up heap construction. This implementation adds indexing,
arbitrary changes/removal, and deterministic ties.

## API and ordering

T is `Copyable & Deinitable & Comparable`. Only `<` is used. It must be a pure,
non-raising, stable strict weak ordering. Equivalent priorities (neither is
less) are ordered by ascending ID, regardless of insertion history; `==` need
not agree with equivalence. Exclude NaNs unless T defines a suitable ordering.
Copies must have independent value semantics; ordering must not depend on
mutable external state. These laws are caller obligations, not trait proofs.

| Operation | Behavior | Heap/lookup work |
|---|---|---|
| `IndexedPriorityQueue[T](U)` | Empty fixed universe; U nonnegative | O(U+1) initialization |
| `IndexedPriorityQueue[T](U, entries)` | Copy a List or immutable span of entries; reject duplicates; empty allowed | O(U+n+1) total; O(n) heapify |
| `insert(id, priority)` | Copy borrowed priority; require absent valid ID | O(log(n+1)) |
| `contains(id)` | Valid absent ID returns False | O(1) |
| `priority_of(id)` | Independent priority copy; require present ID | O(1) plus copy |
| `priority_of_ref(id)` | Read-only priority borrow; require present ID | O(1) |
| `peek_min()`, `minimum()` | Independent entry copy; require nonempty | O(1) plus copy |
| `peek_min_ref()` | Read-only entry borrow; require nonempty | O(1) |
| `pop_min()`, `extract_min()` | Transfer minimum entry out; require nonempty | O(log(n+1)) |
| `change_priority(id, priority)` | Copy replacement; increases/decreases/equivalent values allowed | O(log(n+1)) |
| `decrease_key(id, priority)` | Copy a priority no greater than the current one; a greater one raises | O(log(n+1)) |
| `remove(id)`, `delete(id)` | Transfer entry out; require present ID | O(log(n+1)) |
| `len(q)`, `universe_size()` | Live count n and fixed U | O(1) |
| `clear()` | Destroy all live priorities and free heap buffer; retain position table | O(n+1) |
| `copy()` | Independent queue via owning List copy constructors | O(U+n+1) |
| `validate()` | Check heap order and both ID/position directions | O(U+n+1) |

Every invalid ID, missing lookup/change/removal, duplicate insertion, or empty
peek/pop raises `Error`. Failed operations leave an existing queue unchanged.
Bulk construction raises on invalid/duplicate IDs and never changes its input.
U=0 is valid. Unrepresentable position/entry byte counts are rejected before
allocation. Otherwise allocation failure follows stdlib behavior. IDs become
available immediately after removal/pop/clear; the universe never grows.

Inputs are borrowed and stored priorities are copied. Owned results remain
independent across queue mutations and destruction. Finish using read-only
priority and entry borrows before mutating, moving or destroying the queue.
Moves transfer ownership in O(1). Destruction visits O(n) live
values and frees both buffers. There is no concurrency guarantee.

Bounds assume constant-size priorities and constant-cost comparison, copy,
move, destruction and allocator bookkeeping. User payload costs are additional:
lookup/peek copy, insertion/change copy, and replacement/clear destroy values.
Owned List/String priorities are tested, not claimed constant-cost.

## Allocation and space

The position table uses O(U) integers even when empty. Live heap storage uses
O(n) entries. Heap capacity is at most `max(1,4*n)` (in fact empty capacity is
zero), and is capped at U. Total allocated storage is O(U+n+1), plus priority
payloads. There is no U-sized array of priorities.

On insertion at capacity, reserve twice the old capacity, capped at U. This
costs O(n) relocation in the worst case; insertion therefore has O(n+1)
worst-case total work and O(log(n+1)) amortized work. Heap repair itself is
always O(log(n+1)). To preserve the space bound after deletions, shrink to
capacity 2*n when n <= capacity/4, and release the buffer at zero. Shrinking
moves entries without copying priorities, preserving heap order and positions.
Remove/pop likewise have O(n+1) worst-case total work on shrink, logarithmic
heap work, and O(log(n+1)) amortized work. Change never resizes the heap buffer.

Doubling and quarter-full shrinking leave a linear number of insertions or
deletions between linear relocations. Charging constant credit per mutation
pays for these moves, including a final growth capped at U. Bulk construction
allocates n entries directly. Allocation latency itself is allocator-dependent;
no worst-case constant-time allocator is claimed.

## Invariants and correctness

For every heap position p, `positions[heap[p].id] == p`; for each present ID i,
`heap[positions[i]].id == i`. Absent IDs have position -1. IDs are valid and
unique. No child precedes its parent under `(priority equivalence class, ID)`.
Every swap immediately updates both mapped positions.

Append creates at most an ancestor-path violation; sift-up repairs it. Changing
one priority, or replacing a removed slot with the last entry, can violate the
parent edge or child edges. If it precedes its parent, all its former children
remain after it and only upward repair is needed; otherwise downward repair
chooses the smaller child. Each iteration advances one level, proving
O(log(n+1)) heap work. The root is the global minimum by transitivity.

Bottom-up construction sifts internal nodes from the last parent to the root.
Their child subtrees are already heaps. Summing subtree heights over nodes is
O(n), not n logarithmic insertions; position initialization still costs O(U).
The diagnostic validator is intentionally explicit so logarithmic mutations
do not silently incur O(U) scans. Tests call it after every mutation.

## Stdlib overlap and validation

Inspected Mojo 1.1.0 (`8189361e`) source at Modular revision
`c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce` (tag `mojo/v1.1.0`):
[`binary_heap.mojo`](https://github.com/modular/modular/blob/c6fa49f712fe15c99d0461ad2baaf2a15cbc58ce/Mojo/stdlib/std/collections/binary_heap.mojo)
and `Mojo/stdlib/std/collections/list.mojo`. Sources retain Apache 2.0 with LLVM
Exceptions notices under ignored `sources/mojo-stdlib/`. No upstream code is
copied. BinaryHeap is a List-backed max-heap with push/pop/peek and capacity
construction; peek borrows and empty access aborts. It has no dense-ID index,
change-by-ID or remove-by-ID API. This queue supplies those operations for
rescheduling and future shortest-path algorithms, without claiming a speedup.
List supplies safe owning buffers, swap_elements, pop, reserve, and reverse.
The [metaprogramming manual](https://mojolang.org/docs/manual/metaprogramming/)
and [conceptual article](https://www.modular.com/blog/metaprogramming) inform
compile-time generic types; pinned compiler validation governs syntax.

`tests/test_indexed_priority_queue.mojo` uses an independent linear scan over
presence/priority arrays: 2,000 steps at each U in
`0,1,2,3,7,8,9,31,32,33,65`. Its UInt64 LCG uses seed 20260930, multiplier
6364136223846793005 and increment 1442695040888963407. Additional tests cover
bulk sizes through 129, every growth/shrink boundary, explicit root/interior/last
removal, invalid inputs, copies, nested owned payloads, reversed priority
ordering with unequal-but-equivalent priorities, and ID reuse.

```sh
pixi run fmt
pixi run test
pixi run build
pixi run example-indexed-priority-queue
pixi run mojo run -O0 -I src tests/test_indexed_priority_queue.mojo
```

The external semantic target and full reproduction protocol are in
[references](references.md#boostheap-indexed-priority-queue). No performance
measurements or speed claims are made.

Validation on 2026-09-30: formatting, the full native suite, package build,
public example, and the four queue groups at both default optimization and
`-O0` passed with Mojo 1.1.0. Compiler pin and lockfile remained unchanged.
