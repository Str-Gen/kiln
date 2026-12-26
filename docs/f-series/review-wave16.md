# F061–F064 · Graph metrics and layouts

[API and proofs](../graph-metrics.md) · [Boost procedure](../references.md#graph-metric-panels) · [Workloads](../../benchmarks/graph_metrics.mojo)

## Checks

CLRS fourth edition sections 20.1–20.2 and chapter 22 provide the adjacency,
BFS and relaxation invariants. The pinned standard library supplies
`Counter`, `Set`, sorted containers and integer arithmetic. The tests
use counts and distinct label sets directly. Kiln supplies graph
storage, indexed priorities and the graph-specific algorithms.

- All 4,096 masked directed graphs agreed with Boost on both degree
  vectors. Native tests also use dense multiplicities and a custom
  graph with invalid sizes and destinations.
- All 772 connected simple graphs through five vertices gave valid
  Sloan choices under a direct priority scan for both implementations.
  The orders coincided 398 times and peak fronts coincided 766 times.
  The Kiln peak was higher six times. Boost retains list order on
  equal priorities. Kiln chooses the least ID. Native tests cover
  disconnected pairs, automatic seeds, all widths and direct front
  counts after every selection.
- All 33,868 labeled simple graphs through six vertices, including
  the empty graph, passed the incidence and palette checks. Compare
  the 33,867 nonempty vertex sets with Boost. Both certificates passed
  every time. Palette sizes agreed in 18,862 cases. Kiln used fewer
  labels in 12,012 cases and more in 2,993. Larger cases include
  complete odd graphs, reversed duplicates and a 1,024-edge star.
- Enumerating simple directed cycles independently verified both exact
  extrema on 4,789 graphs. The original Boost run agreed on 8,424
  finite means and 1,144 acyclic queries. Ten self-loop cases reached
  its internal bound and were classified as acyclic. One vertex with
  one loop of weight −6 suffices for the maximum. Its only cycle
  plainly has mean −6. Adding one disconnected arc of weight 17
  between two fresh vertices changes the bound without creating any
  cycle. All 9,578 reference queries then agreed by exact cross products.
  The original discrepancies remain in the record. Separate tests use
  both signed extrema, periodic rows, offset spans and parallel copies
  differing by one beyond binary64 integer precision.

## Measurements

Linux x86-64 on AMD Ryzen Threadripper PRO 9955WX with AVX2 and
AVX-512F, logical CPU 3. Mojo 1.3.0 (421b1046) used
`mojo build -I src benchmarks/graph_metrics.mojo` at default O3.
GCC 13.3 used C++20 with `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`.
Graphs are prepared before timing. Each call includes result and
scratch allocation, selected output reads and cleanup. Consume all
buffers through compiler barriers. Sizes, weights and edge order are
deterministic in the driver. Use two warmups and seven samples in each
of three processes. Each sample has `max(2,8192//V)` calls, replacing
V with V² for mean cycles. Rotate the Sloan widths across samples.

The 3,402 original, final and comparison checksums were stable for
each implementation. All native widths agreed. Exact checksums also
agreed with Boost on degrees, paths and stars for Sloan, and both
cycle families. The 509-vertex band order and edge labels differed.
The table omits cross-library times where these consumed results differ.
Entries show median ± median absolute deviation in ns per invocation.

| Operation | V | Initial scalar | Final scalar | Final width 8 | Boost |
|---|---:|---:|---:|---:|---:|
| Directed degrees | 127 | 497 ± 3 | 218 ± 1 | — | 89 ± 1 |
| Directed degrees | 8,191 | 94,177 ± 2,880 | 13,776 ± 140 | — | 6,119 ± 20 |
| Sloan, path | 509 | 17,100 ± 79 | 17,099 ± 94 | 17,357 ± 129 | 24,961 ± 306 |
| Sloan, star | 509 | 46,524 ± 881 | 45,593 ± 108 | 48,141 ± 60 | 1,966,986 ± 3,701 |
| Sloan, band | 509 | 90,093 ± 287 | 91,113 ± 203 | 94,135 ± 348 | — |
| Color, path | 509 | 17,249 ± 94 | 17,012 ± 111 | — | — |
| Color, star | 509 | 242,833 ± 10,764 | 10,168 ± 101 | — | — |
| Color, band | 509 | 145,593 ± 1,466 | 99,727 ± 1,165 | — | — |
| Minimum, two loops | 257 | 1,292,870 ± 296 | 3,065 ± 10 | — | 28,969 ± 66 |
| Maximum, two loops | 257 | 1,218,362 ± 586 | 103,411 ± 80 | — | 10,330 ± 76 |
| Minimum, parallel ring | 257 | 883,652 ± 426 | 4,872 ± 5 | — | 8,042 ± 76 |

The CSR traversal now visits the flat destination list. Boost's
bidirectional graph has already stored incoming rows. Caching available
colors avoids repeated scans of a star center. Stable walk differences
alone reduced the 257-vertex minimum to 94,613 ns but left the periodic
ring at 861,670 ns. The checked potential from the first predecessor
choices handles the latter in one pass. The maximum example still
takes longer than Boost. Scalar remains the default. Simultaneous
incoming increments or relaxations can collide, and alternating path
steps depend on the previous recoloring. Only the simple-row BFS uses
explicit SIMD.

## Verification

The source snapshot `16ec0a053f7b8981d0fffebd8662e956bcc8db16` kept
the locked environment. Formatting left 1,238 files unchanged.
The 4,711,617-byte package passed the four new tests and examples as
separate clients. All 360 test runners and 358 examples passed on AMD.
The 357 summaries reported 1,798 passing cases and three programs use
assertions. Generic x86-64 binaries repeated all 13 new cases. Linux
AArch64 compilation produced nine objects covering these files and
the benchmark. Widths 3 and 32 and a nongraph argument failed separate
compilation probes. Intel and ARM execution were outside this run.
