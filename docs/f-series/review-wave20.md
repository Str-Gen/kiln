# F077–F080 · Mutable storage

[API, ownership and costs](../addressable-storage.md) · [Reference procedure](../references.md#mutable-storage-panels) · [Driver](../../benchmarks/addressable_storage.mojo)

## Checks and invariants

The pinned standard library supplies `List`, `Deque` and `BinaryHeap`.
They serve as direct oracles for end operations and priority extraction.
The new contracts add checked key identity, range movement, a reservation
policy and addressable priorities. These operations follow mutable
links in program order. A batch that followed the next link before
updating the previous one could observe a different forest. The
implementation is scalar.

- Every endpoint and anchor on self-splices up to eight elements was
  checked in both traversal directions. Transfers from chains up to
  seven elements exercised slot reuse, invalid owners, stale keys and
  unreachable stops. A move-only probe records moves and destruction.
  Self-splicing moved no payloads. Boost agreed on all 660 legal
  cross-owner orderings in the separate comparison.
- A stdlib deque tracked 69,300 operations over capacities 0 through
  20 and every floor. Growth, wraparound, contraction and release use
  the existing ring. Boost agreed on 98,190 rows of length,
  reservation and endpoint values.
- The heap tests include both orderings, ties, stale keys, moving an
  owner, move-only replacements and a 4,096-step dictionary model.
  The cascade test consolidates 256 nodes and marks three successive
  non-root ancestors. A second loss cuts all three. Corruption probes
  cover marks, parent and sibling links, child counts and order.
- On 4,096 three-vertex graphs at all three sources, every shortest
  simple path has at most one intermediate vertex. Enumerating those
  paths checks distances independently. An external scan queue and
  both built-in queues agreed on the choices of parent edges. Separate
  cases cover ties, repeated improvements, parallel edges, loops,
  isolated vertices, exact Int64 maxima and overflow.

### Why cascading cuts bound the degrees

Equal-degree trees link under the better root. Each new child joins
the front of the sibling list. A child with i older siblings still
present had at least degree i at linking. It can have lost at most
one child since, because a second loss cuts it. Thus the minimum
subtree size at degree d is at least F(d+2), hence at least 2^(d/2).
Twice the bit width of an arena index suffices for the degree table.

Use the number of roots plus twice the number of marked nodes as
potential. Each additional cascading cut adds a root and clears a
mark. Only the last parent can acquire a new mark. This pays for all
but constant work per improvement. Removing an arbitrary child cuts
it first, accounting for the loss as above. Removal promotes at most
logarithmically many children and consolidates to at most one root
per degree. The decrease in root count pays for the linking steps.
Arena relocation is separately amortized by geometric growth. The
arguments follow CLRS fourth edition, chapters 16 and 22, and the
Fibonacci heap recurrence. The validation walk uses an explicit stack.

## AMD timing

Use Mojo 1.3.0 (`421b1046`), a single pinned logical CPU of the
Threadripper PRO 9955WX and g++ 13.3 C++20 with
`-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`. Use lengths 31,
257 and 2,053, three processes, two warmups and seven measurements
per process, with `max(2,16384//n)` runs per measurement. Width in
the driver distinguishes queues. All 1,071 checksums for the final
Mojo, Boost and previous Dijkstra comparison agreed. The table gives
median ± MAD in µs for 2,053 items.

| Workload | Kiln | Kiln with Fibonacci queue | Boost | Previous Kiln |
|---|---:|---:|---:|---:|
| Build, transfer and drain lists | 69.86 ± 0.12 | — | 17.95 ± 0.06 | — |
| Fill, evict at alternate ends and drain | 12.50 ± 0.07 | — | 13.10 ± 0.02 | — |
| Addressable heap with improvements | 195.37 ± 1.22 | — | 113.41 ± 5.30 | — |
| Queue only | 130.84 ± 0.37 | 201.91 ± 0.55 | 89.63 ± 0.34 | — |
| Short paths with two shortcuts | 84.04 ± 0.33 | 116.30 ± 0.25 | 169.43 ± 0.38 | 89.78 ± 0.58 |
| Short paths with 32 shortcuts | 622.51 ± 1.42 | 751.05 ± 3.98 | 1,543.64 ± 9.55 | 809.91 ± 12.01 |

Cross-owner Kiln transfers issue fresh keys. Boost can splice the nodes
in place. Graph runs include adjacency construction and consumed
distances. Boost uses its default mutable graph queue and records
predecessor vertices. Kiln additionally validates all edges and records
parent edge indices. The Boost queue-only row uses its Fibonacci heap.
These timings compare end-to-end workloads with different storage
contracts. They do not measure an isolated traversal kernel.

An initial indexed adapter increased the repeated-update median to
1,014.42 ± 10.32 µs. A strict improvement can violate order only
with its parent. Using a single upward repair and retaining heap
capacity across extractions removed that regression. The Fibonacci
adapter owns every node and keeps a private slot index for each live
vertex. Extraction clears the index before reuse. This avoids
revalidating an external key on each update. The indexed queue was
faster on these fixtures and stays the default.

### Four-group review

F065–F080 reuse the segment primitives, existing text readers and
codecs, slot arena, ring, indexed queue and weighted graph layout.
The public additions use those ownership conventions. There are now
two distinct Fibonacci contracts. The copyable value heap retains
its merge API. The addressable version needs parent and sibling
links, marks and owner-specific keys. Combining their storage would
impose those fields on every value heap. Keep them separate.

Compilation rejected two mutable borrows of one deque, writing
through a heap borrow, copying a move-only ring and an invalid queue
policy. The package measured 4,889,960 bytes and the benchmark text
94,713 bytes. The locked formatter left 1,290 files unchanged.
The first 14 focused clients compiled and ran in 6.6 seconds from
source and 7.0 seconds against the package. Another two runners and
one example passed against the package. All 376 runner and 374 example
tasks passed, with 1,859 test cases in 373 summaries and three
assertion programs. Generic x86-64 ran the 48 focused cases. All
17 clients and the driver compiled for generic Linux AArch64. Intel
and ARM execution are pending.
