# Rollback disjoint-set union

`RollbackDisjointSet(n)` owns a partition of dense integer IDs `[0,n)`.
`make_set()` appends ID n.
It retains union by size and avoids path compression so queries leave the
forest unchanged. Temporary constraints and backtracking use snapshots.
The [offline connectivity scheduler](blue1/offline_connectivity.md) uses
these snapshots to process edge additions, removals and queries.

The algorithmic foundation is CLRS, *Introduction to Algorithms*, fourth
edition, §19.3 (disjoint-set forests). The reversible history is an extension,
not a claim that CLRS presents this API. No generic element or SIMD policy is
needed for fixed integer IDs.

| Operation | Contract | Worst-case time |
|---|---|---|
| Construction | Reject negative n; zero creates an empty partition | O(n+1) |
| `copy()` | Independent owned forest and history, including current snapshots | O(n+1) |
| `len(sets)` | Element count | O(1) |
| `make_set()` | Append a singleton and return its ID; not undone by rollback | O(1) amortized, O(n+1) worst |
| `component_count()` | Current component count, zero for empty input | O(1) |
| `leader(i)`, `find_set(i)` | Read representative; it may change on merge/rollback | O(log(n+1)) |
| `same(a,b)` | Read whether two IDs share a component | O(log(n+1)) |
| `size(i)` | Read component cardinality | O(log(n+1)) |
| `merge(a,b)`, `union(a,b)` | Join components and return leader; equal sizes keep left root | O(log(n+1)) |
| `snapshot()` | Return an integer history depth | O(1) |
| `rollback(token)` | Undo k successful merges to restore a valid prefix | O(k+1) |

All ID operations raise for IDs outside `[0,n)`, including all IDs on an empty
partition. Merge validates both IDs before mutation. Self-merges and redundant
merges do not change history, representatives, sizes or counts. Queries do not
invalidate tokens. No operation returns borrowed storage.

Snapshots are lightweight prefix markers, **not persistent versions**. Zero
always denotes the initial singleton partition. Rolling back to the current
depth is a no-op. A token must refer to the current history or a shared prefix
in an independent copy. Rolling back below a token invalidates it permanently;
regrowing to its numerical depth does not revive the old snapshot. Do not use
foreign or discarded-branch tokens: integer tokens cannot detect this misuse.
Negative and greater-than-current tokens raise before any mutation.

```mojo
var sets = RollbackDisjointSet(4)
_ = sets.merge(0, 1)
var checkpoint = sets.snapshot()
_ = sets.merge(1, 2)
sets.rollback(checkpoint)  # Restores {0,1}, {2}, {3}.
```

A root stores negative component size; every other entry stores a parent ID.
Attaching the smaller root under the larger preserves a forest and increases
an element's depth only when its component at least doubles. Thus depth is at
most floor(log2(n)). The history records the two affected roots and the child's
old negative size. LIFO restoration first undoes all subsequent attachments,
so the parent is again a root; subtracting the child's old negative size restores
the parent's size, and restoring the child entry splits the components exactly.
The component counter decreases/increases once per logged merge/undo.

At most n-1 successful merges can be live. The implementation initializes n
history slots, adds one per `make_set`, and uses a logical depth, with no buffer
growth or shrinking in merge or rollback. Even copies retain initialized slots, so there is no hidden
amortized allocation term in subsequent merges. Total owned storage is O(n+1),
including unused history slots, and each undo is worst-case O(1). Rollback does
not reclaim capacity. Destruction is O(n+1).

Mojo 1.1.0 collection exports contain no DSU; stdlib `List` supplies safe owning
storage. Inspected sources are the existing pinned Modular revision in
[references](references.md#rollback-disjoint-set-union). The existing Boost
DSU lacks a rollback API; no suitable Boost rollback counterpart is identified,
so external comparison is deferred. No performance advantage is claimed.

Run `pixi run test-rollback-dsu` and `pixi run example-rollback-dsu`.
Tests cover empty/singleton and invalid inputs, nested snapshots, copies,
redundant/self merges, branch replacement, equal-size balanced trees, exact
restoration and nonmutating queries. A deterministic 600-operation trace uses
an independent label-replacement model with full partition snapshots, checking
all pairwise connectivity, sizes, representative membership and counts after
each operation. Tests are included in `pixi run test` and need no ignored files.
