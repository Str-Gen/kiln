# Horizon entry review of B01–B32

The review starts from expansion commit `6d989f0` on top of `a6b49e4`.
It covers the implementations, their shared helpers, the native test
domains and the two sets of archived drivers. The original 32 runners
had 39 TestSuite cases. The review adds 16 cases to the same runners.
The counts below refer to inputs or operations within cases.

## Findings and scope

| ID | Invariant or risk examined | Native evidence and decision |
|---|---|---|
| B01 | The first word mask must exclude earlier positions. The last word has zero padding. | All start offsets at eight sizes 0–257, shifts and resize. Keep scalar extraction proportional to words plus hits. |
| B02 | Suffix moves may overlap in either direction. A self-edit must read the old bytes. | Added all 4,917 pairs of half-open intervals at lengths 0–8 in capacity eight, checking rejected edits byte for byte. The byte array is initialized throughout. |
| B03 | Recenter before either end would wrap. Explicit reserve may pay for the next move. | 6,000 Deque edits, 1,024 owned values. Reallocation during fixed-size churn remains a cost. |
| B04 | Erasure must release only the cell. An outstanding token cannot retain or alias a new payload. | Added 64 live tokens surviving owner destruction, a rejected owned value and a replacement owner. Every destructor must run once. |
| B05 | Equivalent keys use the upper boundary. Each suffix swap moves one survivor into its final position. | 500 tagged stable insertions and repeated range erasures. Shifts remain linear. |
| B06 | Frequencies stay positive and sum to the live count. | 3,000 operations under a constant hash against Counter and an expanded List. Quadratic collision rebuilds remain possible. |
| B07 | Link endpoints and token identity must survive relocation and reuse. | 4,000 ordered Dict edits. Added identical-key reinsertion, owner move, stale relocation and deep snapshot mutation. |
| B08 | A replacement preserves the insertion ticket. The upper fence includes the last equivalent group. | 256 initial rows and 700 edits, conflicting changes and both Dict views. Boost compares sorted groups only. |
| B09 | Each live element moves out and back once when wrapped. No uninitialized slot may be read. | Two chunks against Deque at five capacities for 500 operations each, repeated linearization and counted destruction. Wrapped calls need linear scratch. |
| B10 | Repair follows one path. Swaps repair both handle locations. | 1,500 operations at each arity 2, 4 and 7, stale handles and BinaryHeap drains. Push can grow the List. |
| B11 | Dense rank is stable only because erasure is absent. IDs share pool identity, never string ownership. | 3,000 forced-collision interns, embedded NUL, moves and foreign IDs. |
| B12 | Repeated probes must not inflate occupancy. Positive queries may be false positives. | Five bit budgets including one bit, 300 double insertions and 10,000 probes each. No portable rate bound inferred. |
| B13 | Validate endpoints first. Mark before pushing, including isolates. | All 1,024 simple five-vertex graphs against queue scans and union-find. |
| B14 | A same-color BFS edge joins equal depths. Check every edge of the resulting closed odd cycle. | All 1,024 loop-inclusive four-vertex graphs against all colorings. |
| B15 | Topological processing rejects cycles even when unreachable. Narrow only final distances. | 729 ternary DAGs and four sources each, direct path enumeration, Bellman–Ford and wide detours. |
| B16 | Each queued vertex owns the lightest known entering edge. Total uses signed 128-bit intermediates. | 729 ternary graphs with an isolate, subset enumeration, Kruskal, loops, parallel edges and overflow cancellation. |
| B17–18 | Only live boundaries survive, including cancellation gaps. Overflow checks precede rebuilding. | 1,500 dense-model changes for each structure, both signed overflow directions and ordered segment snapshots. |
| B19–20 | Upper-bound ties and unknown slots are explicit. The final counter can invalidate a whole merge. | Neighbors of six floating edges including adjacent values, infinities and NaN. 1,001 categorical fills and last-slot rollback. |
| B21 | Correct bridge and cut flags alone do not certify edge blocks. | Added 729 four-vertex multigraphs, each nonloop pair appearing zero, one or twice, one loop per vertex. Seed 2101 permutes labels and edges. Fixed-point reachability after every vertex deletion checks all edge pairs. A 50,001-vertex path checks iterative depth. |
| B22–23 | A valid vertex count can still imply an unrepresentable reachability matrix. | Added a common byte bound before allocating or traversing. Check sizes through 2³² and reject 2³³ and Int.max without allocation. Retain the seven-size BFS checks and 1,024 DAG deletion models. |
| B24 | Ties can form zero-cost cycles in a poorly assembled next-hop table. Negative cycles must take precedence over narrowing. | Added 4,096 directed triangles on four labels with absent, −2, 0 or 3 arcs, occasional parallel arcs and seed 2401. Enumerate simple paths and cycles, follow every next edge, forbid repeated vertices and check the returned vertex path. |
| B25–26 | Opposite endpoint differences reach two billion. Both products fit signed Int, their difference is bounded by 8·10¹⁸. | Added extreme duplicated corners, collinear endpoints, a closed shell, an opposite-winding diamond hole and an invalid coordinate after a boundary hit. Ring topology remains a caller precondition. |
| B27 | The determinant of the two directions obeys the same bound. Numerators require wider storage. | In addition to 9⁴ grid tuples, verify all eight endpoint and segment permutations of a near-limit rational crossing and a translated hit with a numerator beyond Int64. |
| B28 | Equal-x event order must not create spurious area. | Added 101 adjacent full-height strips split in two with duplicates and zero-width inputs. Both before and after nesting, exact area is 4·10¹⁸. |
| B29 | A phase cost may exceed Int64 even when the optimum fits. | Added 1,200 graphs of 2–7 vertices, seed 2901, loops, parallel edges and Int64.max weights. Enumerate every nontrivial cut up to complement in signed 128 bits and verify the actual returned side. |
| B30 | Verify matched edges and symmetry, including nested blossom expansion. | Retain all 32,768 six-vertex simple graphs. Add 1,024 relabeled and shuffled graphs on 7–11 vertices, seed 3001, loops and repeated edges, against exhaustive pairing. |
| B31 | Parallel edges represent distinct shortest paths. Both endpoints are excluded. | Added 729 shuffled multigraphs with an isolate, seed 3101. Enumerate shortest edge sequences. Absolute tolerance 1e−12 covers the small sums. A doubled 63-edge path accepts 2⁶³ paths, while 64 doubled edges must fail. Large non-power-of-two counts may round in Float64. |
| B32 | Packing must preserve one record per ID, legal occupancy and exact level covers after edits. | Added 512 mixed insertions and removals at each capacity 4, 5 and 16 from duplicate-heavy packs, seed 3201. Audit free slots, covers and levels after each edit, and compare complete hits to flat scans. First-axis groups may overlap heavily. |

For B21, a pair of distinct nonloop edges is in one block exactly when
their surviving endpoints remain connected after deletion of any one
vertex. Within a block no single vertex separates them. Between blocks
an articulation on their block-cut path does, or the edges already lie
in different components. Parallel copies satisfy the test, and each
loop is a singleton by contract. No low-link code enters this model.

## Benchmark review

The old [expansion tables](references.md) mix construction, input generation,
operations and result consumption. Rechecking all 4,032 recorded rows per
engine and CPU establishes agreement of the three recorded summary fields.
The checksum can hide a changed partition, witness or query result. In B04
the native trace also checks invalidated handles. B16 resets Boost's
workspace per component. B17–18 make owning native snapshots while Boost
iterates its containers. B32 includes sorting and query materialization in
the query workloads. None of these totals establishes per-operation
latency. The former B27 constant disjoint loop is unsuitable even for a
whole-trace speed comparison.

Use the [audit replay](references.md#horizon-audit-replay) for additional
small-output comparisons and the replacement native B27 driver. The
panels cover only the stated input families. In particular, Boost's
integral segment output does not establish rational accuracy, and the
native tests remain responsible for overflow, rollback, invalidation and
the multigraph policies above.

## Native verification

On Intel Core Ultra 7 255H and AMD Ryzen Threadripper PRO 9955WX, each
clean export passed 95 tasks including 444 TestSuite cases across 92
summaries. The other three tasks use standalone checks. Each host rebuilt
the package and ran all 15 affected examples from source and again using
only the package. Dynamic dependency review found the Mojo compiler
runtime and standard system libraries. The clean inputs contain no
foreign adapters, generated bindings or external kernel calls.

Use a fresh export of the tracked tree on each host with a populated
Pixi cache, excluding all ignored directories and prior build products.
Use the shared CPU lock on Intel. Run `pixi install --locked --offline`,
then `pixi run --offline --locked` with `build`, `test` and the individual
`example-*` tasks. Compile each corresponding example separately with
`mojo build -O3 -I build` inside the same environment. Compare stdout
and inspect dependencies with `readelf -d`. The two drivers in
`benchmarks/` ran with `-O3 --fp-mode contract=off -I build`.
The compiler was Mojo 1.3.0 (421b1046). ARM64 Linux and Apple Silicon
remain unverified.

AddressSanitizer also passed 30 cases across 14 runners per host.
Compile each test with `mojo build --sanitize address -O1 -I src` and
run the resulting executable. The sample covers B02, B03, B04, B07,
B09, B10, B11, B21, B24, B27 and B29–32. This checks exercised paths
only. Invalid borrows outside the documented contracts remain excluded.
