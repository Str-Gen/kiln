# F033–F036 · Graph layout and access

The [graph layout API](../graph-layout.md) adds property overlays,
two measurements of an arbitrary ordering and automatic component
starts. It uses the simple graph and explicit Cuthill–McKee ordering
from D, the permutation and SIMD hash work from F, and the original
ordered prefix sum. The graph retains its encounter order. All four
algorithms work on borrowed input.

## Comparison

The [Boost protocol](../references.md#graph-layout-panels) fixes
the headers and revisions for PropertyMap, Unordered and Graph.
On Intel, compare every field with both Boost and an independent
implementation of the generator and model. The latter uses a dictionary
of last assignments, direct absolute distances, ordered BFS with
per-search distances and explicit sets of active future vertices.
All 96,473 rows matched. The first three pairs are byte-identical.
For F036 the decimal spellings differ, with zero difference after
binary64 parsing for all means and RMS values.

| ID | Records | SHA-256 of `profiling/F0NN/intel/mojo.raw` |
|---|---:|---|
| F033 | 67,077 | `f7d74383f03e9dc76b1b25bbca0c5602f26d636f1524f572d843fbeb06733752` |
| F034 | 9,800 | `812b6915f2f32e818e42fd859227f3a16df9c698973637ea3e6314da6024fef3` |
| F035 | 9,800 | `60d1adac2085a43002e45165e4d127fbb4b225128fd205931907eb74c551db92` |
| F036 | 9,796 | `dd0aaee29eef5cf966a9ebeaa070d0a1f55dd063d3fa85089eb1c235bc817150` |

The F036 `boost.raw` hash is
`dd9abc1ea2367f7f39202cabcd8a9f83edcf09b8d81d1592eebe65eddd75ba7c`.
Replay both previous hash traces and the blocked Bloom trace after
sharing lookup and mixing. F001 and F002 each matched their 42,245
original rows. F028 matched all 134,499 rows, including the block
words, occupied positions and query answers.

## Timing protocol

Use the Intel Core Ultra 7 255H with AVX2, powersave, one process at
a time on P core 3. Use Mojo 1.3.0 (421b1046), G++ 16.2.1 and the
[recorded flags](../references.md#array-and-matrix-panels). First run
each native driver once as warmup. Then run three rounds, native
first in the first and third rounds. Discard two samples and keep
seven per process. Rotate the first width on each sample. Use
[the common timer](../../benchmarks/value_timing.mojo) and equivalent
C++ timing with max(2,⌊16384/n⌋) repetitions per sample. Keep the
returned data live at a compiler barrier and sum an integer checksum
over calls. Check every checksum with an independent model of the
entire result, and require complete unique keys and positive finite
times. Save `final-{mojo,boost}-{1,2,3}.csv` in each Intel directory.

Use the same [workloads](../../benchmarks/layout_inputs.mojo) as in
the comparison except where described below. Exclude compilation,
input construction, warmups, file I/O and checksum verification.
Include result allocation, input checks and destruction. The graph
algorithms have O(V) live auxiliary and result storage on the native
side. The sequential Boost F036 adapter creates and discards an
additional O(V) bit array at every position. No peak RSS comparison
is implied.

- [F033](../../benchmarks/vertex_property.mojo) takes n = 7, 257,
  4099, 65539. Before timing assign every vertex v its formula value
  at i = v. Reserve n assignments in each sparse map. Gather n+3 IDs
  with repetition into a fresh array, including range checks. Use
  a const associative adaptor in C++ for the populated sparse map.
  Mode 0 varies dense request width. Mode 1 reads one ID at a time,
  varying sparse probe width through 1, 8, 16, 32, 64. Modes 2 and
  3 vary request width with probe width fixed at 1 and 16. Repeat
  the same sparse Boost measurement for these three modes. Consume
  10000 plus the first, middle and last returned values with weights
  1, 3 and 11. Middle means index ⌊length/2⌋ here and below.
- [F034](../../benchmarks/graph_bandwidth.mojo) takes n = 7, 67, 257,
  4099. Modes 0–3 are path, star, clustered and banded. Validate the
  permutation and gather all spans. Sum and maximize them in the same
  loop with a signed 64-bit overflow check. Consume bandwidth plus
  three times profile plus eleven times the middle span.
- [F035](../../benchmarks/pseudo_peripheral.mojo) uses the same n.
  Modes 0–3 time automatic selection alone. Count components, use
  ordinary degrees and consume the start count plus three times the
  first and eleven times the middle start. Modes 4–7 repeat those
  inputs including reverse ordering, inverse construction and both
  bandwidths. Consume the original and new bandwidths and the middle
  entries of order and inverse with weights 1, 3, 11 and 17.
  The Boost adapter identifies components up front. Kiln discovers
  each component in the first sweep from its smallest vertex.
- [F036](../../benchmarks/graph_wavefront.mojo) uses n = 7, 31, 67,
  257 and modes 0–3. Validate the permutation, return every count and
  calculate all summaries. In Boost call `ith_wavefront` once per
  position and accumulate peak, sum and squared sum in the same pass.
  Native code computes all counts by interval endpoints and a scan.
  Consume peak, middle count, ⌊1024 mean⌋ and ⌊1024 RMS⌋ with weights
  1, 3, 11 and 17.

## Intel measurements

Use nanoseconds per call, taking the median of each process's seven
samples and then the median of those three medians. The last column
gives the range of paired width 1 / width 8 ratios. In F033 mode 1
the last two width columns are 32 and 64 and the widths refer to
probes. Other rows use request or graph width. Show the largest n
for each operation. All 10,080 timed checksums passed.

| ID | Mode | Boost | 1 | 2 | 4 | 8 | 16 | 32 | 64 | 1 / 8 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| F033 | 0 | 51,601.5 | 30,588.5 | 27,599.0 | 25,920.0 | 25,886.5 | 25,703.0 | — | — | 1.18–1.18 |
| F033 | 1 | 132,012.0 | 300,995.5 | — | — | 325,781.0 | 395,990.0 | 316,875.0 | 384,581.0 | 0.91–0.93 |
| F033 | 2 | 131,929.0 | 308,703.5 | 332,107.0 | 327,292.0 | 335,502.5 | 326,431.5 | — | — | 0.92–0.94 |
| F033 | 3 | 131,906.5 | 400,778.0 | 333,197.5 | 318,513.0 | 295,765.5 | 288,013.5 | — | — | 1.35–1.36 |
| F034 | 0 | 9,095.7 | 8,673.3 | 10,690.0 | 9,431.0 | 9,491.3 | 9,455.0 | — | — | 0.90–0.93 |
| F034 | 1 | 8,983.3 | 8,754.3 | 10,220.7 | 9,030.7 | 8,626.3 | 8,687.3 | — | — | 1.01–1.05 |
| F034 | 2 | 26,448.7 | 24,226.3 | 24,629.0 | 21,851.0 | 22,860.0 | 24,620.3 | — | — | 1.05–1.06 |
| F034 | 3 | 139,818.7 | 74,931.3 | 83,737.7 | 55,411.3 | 51,882.3 | 58,710.0 | — | — | 1.40–1.45 |
| F035 | 0 | 521,689.3 | 48,845.3 | 117,965.3 | 48,980.3 | 48,797.3 | 48,322.7 | — | — | 0.99–1.01 |
| F035 | 1 | 115,706.0 | 45,258.7 | 43,085.3 | 42,703.0 | 42,633.0 | 41,423.7 | — | — | 1.05–1.06 |
| F035 | 2 | 832,891.0 | 87,052.7 | 86,907.3 | 78,057.3 | 74,419.7 | 92,253.3 | — | — | 1.11–1.19 |
| F035 | 3 | 1,129,362.3 | 234,665.7 | 287,358.3 | 180,657.3 | 175,923.3 | 189,111.3 | — | — | 1.33–1.34 |
| F035 | 4 | 404,772.0 | 111,670.3 | 181,256.0 | 111,794.3 | 112,496.7 | 111,647.3 | — | — | 0.99–1.01 |
| F035 | 5 | 289,436.0 | 255,544.3 | 248,625.3 | 249,716.7 | 246,263.0 | 244,817.3 | — | — | 1.03–1.04 |
| F035 | 6 | 1,209,271.3 | 215,154.7 | 218,674.3 | 208,622.0 | 206,195.0 | 218,925.0 | — | — | 1.04–1.05 |
| F035 | 7 | 2,256,635.7 | 580,681.7 | 639,910.0 | 523,755.7 | 516,578.0 | 531,250.7 | — | — | 1.12–1.12 |
| F036 | 0 | 122,882.2 | 1,535.0 | 1,588.0 | 1,277.9 | 1,214.1 | 1,197.8 | — | — | 1.26–1.27 |
| F036 | 1 | 107,828.6 | 1,606.0 | 1,634.7 | 1,299.4 | 1,157.9 | 1,124.0 | — | — | 1.38–1.39 |
| F036 | 2 | 688,802.2 | 2,917.5 | 3,040.4 | 2,443.5 | 2,599.2 | 2,738.7 | — | — | 1.12–1.13 |
| F036 | 3 | 2,911,941.1 | 7,526.3 | 8,390.2 | 5,212.2 | 5,065.3 | 5,749.9 | — | — | 1.48–1.49 |

Width eight improved median bandwidth, seed selection and wavefront
time on the banded graph. Path rows usually cannot fill even two
lanes. On the path the width-two discovery loop was particularly
expensive. The default width remains one. For F036 the larger
difference across languages reflects the cost of recomputing the
active rows for every position. It cannot be attributed to SIMD.
Power management also affected timings across different processes.
Use within-process pairs when choosing a specialization.

## Paired experiments

Compile the alternatives together, rotate the first version on each
sample, and use the same flags, core, inputs, checksum model, repetitions
and process counts. Keep the warmup and discard the first two samples
of each process as above. All 18,816 `variants-final-{1,2,3}.csv`
samples and 4,032 additional F033 `batch-final-{1,2,3}.csv` samples
passed. Each ratio range below compares the original time with the
candidate time for each of the three process medians.

- **Dense F033.** Test widths 1, 4, 8, 16. The original implementation
  used scalar `get` at width one and a zero-filled result with a bounds
  branch per vector otherwise. Compare masking bad IDs in a single pass
  with a separate validation pass followed by vector gathers or unrolled
  individual reads. At n = 65,539 and width 8 the ratios were
  1.361–1.392, 1.144–1.172 and 1.097–1.124 respectively. At n = 7
  the first was 0.822–0.829. Adopt the masked pass for vector requests
  while retaining ordinary `get` for width one.
- **Sparse F033.** Use probe widths 1, 8, 16, 32 and ID strides
  1, 8192, 2⁴¹+1. Multiply both stored IDs and requests by the stride,
  using domain size n times that stride. Keep values indexed by the
  original i for the same checksums. Compare the default hash,
  the scalar [Bloom mixer](../../src/datastructures/bloom_filter.mojo),
  an XOR with the ID shifted right by 30 followed by multiplication
  by `0x9E3779B97F4A7C15` and an XOR with the product shifted right
  by 32, and the folded full product of the original ID by that same
  multiplier. At n = 65,539 and probe width 1 the folded product gave
  1.578–1.587, 2.074–2.312 and 1.747–1.830 for those strides. Use the
  shared [scalar and vector fold](../../src/datastructures/_fold_hash.mojo)
  before probing.
- **Batched sparse F033.** Using the folded product, compare individual
  requests with groups of 4 and 8. Test unrolling probe calls, adding
  home-slot prefetches, and a runtime loop over lanes. Use probe widths
  1 and 16 and the same three strides. At n = 65,539 for probe width
  16, groups of eight with prefetch gave 1.296–1.348, 1.348–1.377
  and 1.340–1.344. At n = 7 and stride 1 they gave 0.953–0.971.
  For single-slot probes with stride 1, unrolling without prefetch
  gave 1.198–1.261 at n = 4099 and 0.941–1.017 at n = 65,539.
  Keep both scalar and batched reads. Unroll batched probes and
  prefetch only for grouped control bytes.
- **F034 and F036.** Test widths 4, 8, 16. The baseline uses full
  vectors and scalar tails. Try an overlapping final full vector
  for long rows, using groups of four on shorter rows that can hold
  them, and both changes. Overlap preserves min and max. At width
  8 the overlap gave 0.809–0.818 for F034 on clustered input at
  n = 4099. Switching short rows to width 4 gave 1.181–1.189
  for F036 on clustered input at n = 257 and width 16 but only
  0.967–0.983 at width 8. Keep the simpler scalar tails.
- **F035.** Time selection alone at widths 1, 4, 8 and 16. Start with
  a growing FIFO and run until eccentricity stops increasing. Add
  the diameter bound, preallocate a fixed queue indexed by the
  number discovered, then test both together. At n = 4099 and width
  8, the bound alone gave 1.717–1.723 on the path and 1.440–1.471
  on the star. The fixed queue alone gave 1.363–1.395 on the banded
  graph. With both, path, star, clustered and banded gave 1.789–1.828,
  1.585–1.671, 1.189–1.196 and 1.392–1.417 respectively. Use both.
  Scalar clustered input gave 0.977–0.988, a small cost on components
  where the upper bound seldom saves a pass.

## Integration

The Intel focused run passed 22 new and 56 related cases. The
documentation example ran from the compiled package. Eighteen
examples gave identical output from source and package. Twelve
invalid map, width or borrow probes failed compilation. Generic
x86-64 passed 52 cases. Cross-compilation covered generic AArch64,
Cortex-A78 and Zen 5. Execution on blue0 remains pending.

GNU `size` reports 103,543, 45,909, 62,032 and 49,154 text bytes for
the four Intel drivers in ID order. The package grew by 41,065 bytes
from wave 8. F033 accounts for the most driver specializations
because its probe width and request width are independent. Avoid a
cross product of the two settings in application code unless a
workload needs it.

The clean Intel run matched the complete input manifest before and
after verification. Formatting left 1,121 files unchanged and the
package built to 4,374,218 bytes. All 332 test tasks passed. The
329 runner summaries accounted for 1,669 cases with no skipped
tests. The other three tasks were standalone assertion programs.
All 330 examples ran. The existing unused loop variable warning
in the linked deque test remains.
