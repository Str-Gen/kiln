# MultiIndex

[Run the job example](../examples/multi_index.mojo) with
`pixi run example-multi-index`. A `MultiIndex[Job]` owns each job once.
Choose two pure projections through `IndexedRecord`. Only the primary key
needs hashing and equality. Only the secondary key needs ordering.
Use `MultiIndex[Job, hash_id]` to select a different hash at compile time.

## Contract and invariant

For every live row at position i with ticket t and keys p and s, the primary
hash map contains exactly p → i and the ordered tree contains exactly
(s, t) → i. Conversely every entry names a live row with those keys and, in
the tree, that ticket. Tickets increase on successful insertion. They survive
replacement, including a change of both keys. Erase retires a ticket and
reinsertion gets a new one. Thus equal priorities follow original insertion
order regardless of rotations and storage reuse. No physical ID escapes.

- `len(jobs)` costs O(1). `id in jobs` and `jobs[id]` take expected O(1)
  under well-distributed hashing. The latter raises if absent and borrows
  the record read-only.
- `jobs.range(lo, hi)` yields immutable borrows for lo ≤ s < hi in
  (secondary, ticket) order. Empty, equal or reversed bounds yield nothing.
  This costs O(log(n+1) + k + 1) time for k results and O(1) scratch.
- `insert(record)`, `replace(id, record)` and `erase(id)` report success as
  a Bool. A duplicate primary, missing target or replacement conflict
  returns False without changing either index or any live record. Even on
  rejection the collection consumes the proposed record. Representational
  limits raise before any logical mutation. Allocation follows the stdlib.
  Updates take logarithmic tree work plus amortized expected constant
  hashing and dense storage work. Space is O(n+1).
- [Composite lookups](index-edits.md) support all rows, an exact
  secondary key and any leading fields of a Tuple secondary key.
- [Bulk replacement](blue1/bulk_replace.md) applies a batch of key changes
  simultaneously, including cycles, while keeping each original ticket.
- Finish using references and range cursors before any mutable call, move
  or destruction. Never mutate a projected key through an external alias.
  Use the checked edits above or [modify](index-edits.md) for a
  single record. The store is move-only.

## Why the views agree

CLRS fourth edition, chapters 11–13 and §16.4 cover probing, successor
walks, red-black balancing and dynamic tables. Here a dense List owns the
records and their UInt64 tickets. The hash map owns a copy of each primary
key. The tree owns a copy of each secondary key and the ticket. Both store
row offsets. Hash equality must be an equivalence with equal stable hashes.
Secondary equivalence means neither key is less under a stable strict weak
ordering. Key copies must preserve these relations. Equivalent keys may
keep their existing index representatives. Projections, comparisons,
hashing, moves, copies and destruction must be non-raising and preserve
the keys of live records. Add their actual costs to the constant-cost
bounds. Destruction does linear work, moving a store takes constant time.

Insert checks row and ticket limits, then uses HashMap's internal
reject-on-hit variant. The public HashMap still assigns on a hit.
A conflict has no side effects. Hash capacity errors precede the first
write. From there, assigning a fresh ticket makes the tree insert unique
and appending at the recorded position restores both directions. Tickets
0 through 2⁶⁴−2 are available over the store's lifetime. After exhaustion
new inserts raise, including after erasure. As for List, an unrecoverable
allocator failure is outside the rollback contract.

Replacement first finds the target. For a changed primary it inserts the
new mapping before removing the old, allowing checked growth to fail
without rollback code. It may temporarily need space for one extra hash
entry. The remaining operations cannot report a recoverable failure.
When the order class changes, remove (old secondary, ticket), insert
(new secondary, same ticket) and replace the payload in place.
Erasure removes both entries, pops the last row and moves it into the
hole if one remains. Repair just that row's two offsets, neither of which
participates in key comparison. Find the tree node **after** deletion
because red-black deletion can move a successor's key. No link survives
a mutation. A missing key causes no writes.

The public OrderedMap and OrderedMultiSet return copied bounds or snapshots.
The internal RedBlackTree gives us parent links and a successor walk. Two
lower-bound searches compare borrowed secondary keys directly and descend
left on equivalence. Each finds the first row at or above its boundary.
Until the second link, take successors and dereference positions directly.
Each edge in the visited portion is crossed at most twice, plus two
boundary paths of logarithmic height. A single step can climb O(log(n+1))
levels. This yields the stated output-sensitive bound even with a
constant hash. No output list, key copy, root search or hash probe is needed
per result. Iteration borrows both tree and rows.

The [hash table](scalar-hash-containers.md) bounds live load by 1/2 and
occupied load by 3/4. Probe cost is at worst O(n+d+1) with d tombstones.
A rehash of capacity C costs expected O(C+n) and worst O(C+n²) under
collisions. List growth can move O(n) rows. On erasure halve the List
at 1/4 occupancy and the hash table at 1/8, down to small fixed floors.
Resizing leaves both well away from another resize, so linear work follows
Ω(C) updates. The same applies to tombstone cleanup, which needs Ω(C)
new occupied slots since the previous rehash. Thus capacities and even
peak temporary storage are O(n+1), including after extensive deletion.
There are n tree allocations. Ordinary operations are serial. The scalar
probe has interleaved owned entries and occupancy flags. Tree walks depend
on the preceding link. Neither supplies dense independent SIMD lanes.

## Validation

`pixi run test-multi-index` checks 2,600 updates per hash policy against
Mojo 1.3 Dict for membership, values and length, and a fresh List sorted
by priority and original insertion step for full and bounded ranges.
The suite checks the native tie rule separately from the normalized
[Boost trace](references.md#boostmultiindex-two-views). It checks
move-only lifetimes, owned keys, compaction, ticket exhaustion and
4,088 results among 4,096 entries with at most 51 comparisons and zero
secondary copies during the query. Compile each
`tests/compile_fail/multi_index_*.mojo` separately with
`pixi run mojo build -I src`. Two assignments through borrowed records
must fail for immutability. A stale record and stale cursor must each fail
for invalidation of the List interior.

## Measurements

Use the [single-thread protocol](references.md#single-thread-measurements).
Sizes are 12, 12,288 and 196,608. For each timed batch first insert signed
64-bit triples (i, i div 4, i) in increasing order for i in [0,n).
Initial is the scalar implementation with a separate membership test
before new primary insertion and ordinary tree bounds on copied
(secondary,0,0) keys. Kiln combines that test with insertion and uses
borrowed lower bounds. Dict is a point-only reference storing the same
triples. Boost uses the two indexes in the trace and a counting allocator.

For j from zero to max(65,536,n) exclusive, q = (40507j) mod n, w = j div n.
Hit reads the stamp at q. Replace changes id q + (w mod 2)n to
q + ((w+1) mod 2)n, priority to (q div 4 + w + 1) mod (n div 4), stamp
to j. Four traverses [k,k+1) for k = q mod (n div 4). All traverses
[0,n div 4) for max(4,524288 div n) repetitions. Sum stamps or successful
replacements during timing, then add all final fields outside the timer.
Checksums agreed. Values are median ns per operation (min–max), with
All normalized by records visited.

| CPU | n | Operation | Initial | Kiln | Boost | Dict |
|---|---:|---|---:|---:|---:|---:|
| Intel | 12 | Hit | 18.4 (17.8–19.4) | 18.6 (18.1–19.3) | 5.0 (4.9–5.9) | 10.5 (10.5–11.1) |
| Intel | 12 | Replace | 152.2 (150.1–181.6) | 113.1 (112.4–114.5) | 36.1 (35.1–36.7) | — |
| Intel | 12 | Four | 28.9 (28.5–29.5) | 28.8 (28.7–29.6) | 13.0 (13.0–13.1) | — |
| Intel | 12 | All, per row | 3.5 (3.4–3.5) | 3.5 (3.4–3.6) | 2.3 (2.3–2.3) | — |
| Intel | 12288 | Hit | 20.8 (20.6–20.8) | 20.6 (20.5–20.8) | 5.3 (5.2–5.6) | 12.1 (12.1–12.2) |
| Intel | 12288 | Replace | 542.6 (540.5–543.4) | 487.7 (485.0–489.6) | 222.0 (221.4–223.5) | — |
| Intel | 12288 | Four | 115.1 (114.7–115.4) | 113.1 (112.7–113.7) | 123.5 (122.3–268.4) | — |
| Intel | 12288 | All, per row | 8.2 (8.2–8.3) | 8.2 (8.2–8.3) | 2.5 (2.5–2.6) | — |
| Intel | 196608 | Hit | 23.1 (18.8–39.8) | 36.0 (19.3–39.6) | 8.8 (6.0–10.9) | 15.0 (14.3–17.8) |
| Intel | 196608 | Replace | 893.4 (868.9–924.0) | 832.4 (809.8–880.8) | 392.8 (372.3–398.8) | — |
| Intel | 196608 | Four | 355.9 (342.3–378.3) | 187.8 (182.6–373.3) | 559.1 (539.3–586.5) | — |
| Intel | 196608 | All, per row | 8.9 (7.9–9.7) | 8.5 (7.9–10.0) | 7.3 (6.9–7.8) | — |
| AMD | 12 | Hit | 3.9 (3.8–7.5) | 3.9 (3.8–3.9) | 1.5 (1.4–1.5) | 3.4 (3.4–3.4) |
| AMD | 12 | Replace | 47.3 (47.3–47.4) | 43.7 (43.7–43.7) | 14.3 (14.2–14.5) | — |
| AMD | 12 | Four | 14.2 (14.2–14.3) | 14.2 (14.2–14.2) | 4.0 (4.0–4.0) | — |
| AMD | 12 | All, per row | 1.5 (1.5–1.5) | 1.5 (1.5–1.5) | 1.0 (1.0–1.0) | — |
| AMD | 12288 | Hit | 8.2 (8.2–8.3) | 8.1 (8.1–8.2) | 1.9 (1.8–1.9) | 4.0 (4.0–4.1) |
| AMD | 12288 | Replace | 237.9 (236.9–241.0) | 222.5 (221.9–223.8) | 91.2 (90.7–91.9) | — |
| AMD | 12288 | Four | 66.5 (66.2–66.8) | 66.6 (66.4–66.7) | 105.6 (104.1–109.1) | — |
| AMD | 12288 | All, per row | 3.0 (3.0–3.0) | 3.1 (3.0–3.1) | 2.5 (2.5–2.5) | — |
| AMD | 196608 | Hit | 19.4 (19.1–19.8) | 19.1 (18.6–19.3) | 2.6 (2.5–2.7) | 6.1 (6.0–6.1) |
| AMD | 196608 | Replace | 378.6 (376.4–379.5) | 373.9 (372.2–374.3) | 141.0 (140.2–141.9) | — |
| AMD | 196608 | Four | 180.9 (179.1–183.8) | 183.2 (181.5–185.4) | 225.8 (213.7–235.1) | — |
| AMD | 196608 | All, per row | 2.6 (2.6–2.7) | 2.6 (2.6–2.7) | 2.6 (2.5–2.7) | — |

Fewer probes helped replacement on both hosts at all three sizes.
The short range change avoids copying even long keys. Integer traversal
times were mixed. There is no change to the point lookup algorithm.
The large Intel hit series split into two clusters. A separate check
alternated initial and current versions on two prebuilt stores, reversing
allocation order for a second trial. Eight passes per sample yielded
21.3 (10.1–24.2) and 22.1 (10.7–24.8) ns on Intel, 10.8 (10.2–14.5)
and 14.3 (10.3–15.2) on AMD across 18 samples. Disassembly showed
matching instructions in the timed loops. The variation between runs
precludes a point lookup speed claim.

At 12 rows, owner plus requested storage per live record was 191.3 bytes
for both native versions and 112 for Boost. At both larger sizes it was
about 184 and 72 respectively. These values held after replacement.
Native counts use `size_of` on the owner, n red-black nodes and the two
allocated array capacities. Boost uses owner size plus live bytes requested
from a rebinding allocator. Figures exclude allocator overhead, fragmentation
and transient growth. The two index entries and spare capacity are a
substantial cost for a 24-byte job.
