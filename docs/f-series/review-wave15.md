# F057–F060 · Multidimensional histograms

[Contracts and examples](../multidimensional-histograms.md) ·
[Boost procedure](../references.md#fixed-rank-histogram-panels) ·
[Workloads](../../benchmarks/histogram_nd.mojo)

## Correctness

The construction uses the counting invariant from CLRS, fourth edition,
§8.2. After each accepted column the affected cell includes exactly that
prefix. Projection and reduction extend the invariant to whole rows.
The tests compare against a Mojo 1.3.0 `Counter` keyed by triples and
explicit loops over coordinates. The standard library provides the counter,
arrays and spans. Kiln supplies axis classification, grouping and the
compensated weight policy.

The 15 tests cover all 64 choices of three flow pairs, rank four, a custom
Boolean accumulator, a generated coordinate source, negative strides,
repeated lane destinations, tails and cancellation. Projection checks
every ordered pair of three axes. Reduction checks every source cell
in a 9 by 6 table under four exclusion policies. A second reduction
exercises classification after successive groupings. Separate compilation
probes reject rank zero, widths 3 and 32, and an integer as an accumulator.

All 347,310 Boost records matched at each of five widths, including all
signed weighted sums, squares and discarded totals. The matched panel
uses enabled flows. An intentional difference is a regular axis with
overflow turned off. Boost accepts the exact upper endpoint in the last
bin. Kiln drops it, keeping the same [half-open bounds](../histogram.md)
under every storage policy.

## CPU measurements

Linux x86-64 on an AMD Ryzen Threadripper PRO 9955WX with AVX2 and
AVX-512F, one process at a time pinned to logical CPU 3. Mojo 1.3.0
(421b1046) used `mojo build -I src benchmarks/histogram_nd.mojo`
at the default O3. GCC 13.3 used C++20 with `-O3 -march=x86-64-v3
-ffp-contract=off -DNDEBUG`. The binaries can use different instruction
sets. No claim of identical code generation is intended.

The three uniform dyadic rows include outliers. The hot workload sets
all but every seventeenth point to (1, 1, 1). Fills include allocation,
zeroing, updates and release. Transforms start with a filled 6,120-cell
source and allocate their result. All use the same dimensions, with no
cost for generating inputs. Preserve the result and read cell (1, 1, 1),
or (1, 1) for projection, using squared weight for weighted fills.
Use `max(2, 16384 // n)` invocations per sample, two warmups and seven
samples in each of three processes, rotating Mojo widths. The 3,276
retained checksums agree. Entries show median ± median absolute deviation
in nanoseconds per invocation. The weighted reference sums directly
and Kiln carries two corrections per cell.

| Operation | Points | Width 1 | Width 4 | Width 8 | Width 16 | Boost |
|---|---:|---:|---:|---:|---:|---:|
| Point counts | 257 | 3,077 ± 7 | — | — | — | 845 ± 9 |
| Column counts | 257 | 2,998 ± 4 | 1,021 ± 8 | 772 ± 9 | 819 ± 7 | 1,010 ± 8 |
| Signed weights | 257 | 5,098 ± 24 | 3,055 ± 12 | 2,665 ± 12 | 2,530 ± 20 | 1,197 ± 7 |
| Point counts | 65,521 | 822,470 ± 836 | — | — | — | 415,221 ± 300 |
| Column counts | 65,521 | 1,057,384 ± 1,648 | 192,516 ± 200 | 129,946 ± 300 | 140,572 ± 220 | 436,999 ± 996 |
| Hot column counts | 65,521 | 730,346 ± 560 | 194,188 ± 326 | 148,750 ± 270 | 177,067 ± 240 | 249,156 ± 330 |
| Signed weights | 65,521 | 1,404,348 ± 1,352 | 537,620 ± 612 | 432,257 ± 782 | 391,806 ± 280 | 455,612 ± 631 |
| Hot signed weights | 65,521 | 1,045,466 ± 466 | 520,260 ± 466 | 412,382 ± 1,312 | 369,792 ± 286 | 306,122 ± 225 |
| Project | 65,521 | 6,234 ± 6 | 6,009 ± 16 | 6,520 ± 35 | 6,284 ± 15 | 7,512 ± 10 |
| Reduce | 65,521 | 10,390 ± 25 | 12,704 ± 40 | 12,770 ± 14 | 12,809 ± 20 | 20,822 ± 76 |

The first transform calculated every destination coordinate by division
for each input cell. Width-one medians were 60,917 ns for projection
and 114,112 ns for reduction at 65,521 points. Computing one base per
row removed most divisions. Wider groups help classification but can
slow short reductions. The public default stays at width one.

## Build and verification

The checked source tree `4617313655e5a69bceb28861598bd70056413e85`
used the existing Pixi lock. Formatting left 1,225 files unchanged.
The 4,664,821-byte package passed five tests and five examples as
separate clients, including the sparse product sharing the row adapter.
All 356 test tasks and 354 examples passed on AMD. The 353 summaries
reported 1,785 cases and the other three runners use assertions.
The four new test files also passed in generic x86-64 binaries.
Nine generic Linux AArch64 objects compiled for the tests, examples and
benchmark. ARM execution and Intel testing were outside this run.
