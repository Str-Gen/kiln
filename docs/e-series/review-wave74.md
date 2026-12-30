# E293–E296 · Mixed histograms

[API, invariants and cost](../mixed-histogram.md) · [Boost.Histogram panels](../references.md#boosthistogram-mixed-axes) · [Driver](../../benchmarks/mixed_histogram.mojo)

## Evidence

All 1,977,722 fields agreed with Boost on AMD. The four panels
cover mixed coordinates, 3,500 physical cells with counts and
two weight sums, 194 reductions and 128 projections. The native
tests use tuple keys and stdlib Counter, independent window
totals and a noncommutative policy. They cover empty dimensions,
unaligned rows, individual disabled flows, and count overflow
both between and within lanes. Invalid axis types, selections
and widths have separate compiler probes.

At `d8f85ec` the full AMD check passed 3,372 cases, three
standalone checks and 762 examples. The four source runners
passed 25 cases on both hosts and the four examples passed.
The same eight clients passed against both packages. Generic
x86-64 and AddressSanitizer runs on
AMD passed. All eight AArch64 Linux objects compiled. Arm
execution remains unverified.

## Reproduction

Use the [wave 59 hosts and flags](review-wave59.md#reproduction)
with `benchmarks/mixed_histogram.mojo` and the matching Boost
headers. Time one optimized program at a time pinned to CPU 3.
Run three pairs of processes reversing order for the middle
pair. Use two warmups and seven timed batches per process.
Report median ± median absolute deviation in ns per call across
21 batches. All 2,562 recorded checksums agree by workload,
size, sample and iteration count.

Use integer [−2,22), integer labels [17,−2,31,9], variable edges
[−4,−2,0,0.25,3], then n regular bins on [−1,1). Use default
flows, 64-bit integers and double coordinates with UInt64 counts.
Use the [panel generator](../references.md#boosthistogram-mixed-axes)
from seed 20261230. For each point use four high words in sequence.
Use the first modulo 30 minus five. Use the second modulo six to
index [17,−2,31,9,10,−7]. Reduce the third modulo 41, subtract 20
and divide by four. Reduce the fourth modulo 641, subtract 320
and divide by 256. Prepare the input outside timing.

- For n = 129 classify 4,099 points, consuming the index sum with
  coefficients [1,3,7,11]. Separately fill them into a reused
  table, reading the first point's bin after each pass. Use
  16 passes per batch. Count changes persist across batches.
- Use n = 7, 129 and 1,023 for the other measurements. Prebuild
  axes. Time copying these and constructing empty storage.
  Separately fill 65,537 observations once for all reductions.
  Each reduction includes allocating and discarding its result.
  Keep the result alive through the timed work and read the
  indicated cells in the driver. Use max(1, floor(262144/s))
  calls per batch for s physical cells, four times this for
  construction.
- Collapse retains category and integer. Reorder retains regular
  and category with inner coverage. Project retains category and
  regular. Slice keeps integer bins [6,18) and moves excluded
  counts into flows. Use all coverage except for reorder.
  Boost uses the static projection and slice overloads from the
  panel with the same coordinates and selected dimensions.
  Boost stores the first axis contiguously, Kiln the last.
  This changes locality. Boost's fixed-width count storage uses
  ordinary addition. All counts here fit the checked native type.

## Results

| Work | AMD Kiln | AMD Boost | Intel Kiln | Intel Boost |
|---|---:|---:|---:|---:|
| Classify 4,099 | 21593 ± 23 | 11385 ± 211 | 58946 ± 3767 | 51321 ± 232 |
| Fill 4,099 | 32000 ± 162 | 13965 ± 183 | 80233 ± 4350 | 60753 ± 1144 |
| Construct 7 | 1406 ± 9 | 282 ± 3 | 1148 ± 16 | 565 ± 1 |
| Construct 129 | 19380 ± 43 | 3598 ± 106 | 17932 ± 574 | 9232 ± 21 |
| Construct 1,023 | 148722 ± 186 | 48664 ± 185 | 136643 ± 457 | 142020 ± 224 |
| Reorder 7 | 1444 ± 2 | 5365 ± 110 | 1292 ± 25 | 5187 ± 17 |
| Reorder 129 | 18338 ± 30 | 92895 ± 456 | 24004 ± 60 | 95646 ± 297 |
| Reorder 1023 | 146931 ± 1081 | 722882 ± 6529 | 166973 ± 932 | 775668 ± 18493 |

| AMD | Width 1 | Width 4 | Width 8 | Width 16 | Boost |
|---|---:|---:|---:|---:|---:|
| Collapse 7 | 2380 ± 12 | 2275 ± 18 | 3138 ± 17 | 2565 ± 8 | 9787 ± 48 |
| Collapse 129 | 24798 ± 170 | 9785 ± 56 | 7967 ± 100 | 8127 ± 106 | 141364 ± 570 |
| Collapse 1023 | 168945 ± 851 | 79080 ± 121 | 53711 ± 681 | 51949 ± 230 | 1139601 ± 16314 |
| Project 7 | 3345 ± 5 | 1540 ± 19 | 1700 ± 15 | 3177 ± 8 | 12829 ± 153 |
| Project 129 | 31042 ± 60 | 11722 ± 100 | 10541 ± 210 | 10521 ± 70 | 187273 ± 2153 |
| Project 1023 | 246542 ± 371 | 84898 ± 952 | 79620 ± 1683 | 72280 ± 1181 | 1442378 ± 6790 |
| Slice 7 | 2859 ± 8 | 1445 ± 10 | 1356 ± 9 | 1392 ± 7 | 60460 ± 38 |
| Slice 129 | 38388 ± 95 | 21928 ± 64 | 20446 ± 105 | 20180 ± 136 | 880830 ± 566 |
| Slice 1023 | 300414 ± 671 | 182035 ± 1082 | 176978 ± 640 | 174614 ± 360 | 6910524 ± 3084 |

| Intel | Width 1 | Width 4 | Width 8 | Width 16 | Boost |
|---|---:|---:|---:|---:|---:|
| Collapse 7 | 3217 ± 40 | 2204 ± 36 | 2957 ± 4 | 3556 ± 16 | 11797 ± 282 |
| Collapse 129 | 27282 ± 710 | 11411 ± 64 | 10969 ± 768 | 10629 ± 119 | 174652 ± 4426 |
| Collapse 1023 | 175123 ± 364 | 127054 ± 247 | 115852 ± 389 | 128136 ± 199 | 1340309 ± 22191 |
| Project 7 | 3155 ± 201 | 1808 ± 7 | 1847 ± 49 | 3935 ± 8 | 12821 ± 80 |
| Project 129 | 34734 ± 1182 | 14303 ± 138 | 13895 ± 146 | 13720 ± 242 | 189517 ± 1501 |
| Project 1023 | 221203 ± 396 | 126453 ± 642 | 126723 ± 445 | 121901 ± 302 | 1473930 ± 23193 |
| Slice 7 | 2628 ± 46 | 1467 ± 19 | 1409 ± 23 | 1439 ± 10 | 70629 ± 509 |
| Slice 129 | 38721 ± 354 | 22340 ± 404 | 22126 ± 346 | 23245 ± 1408 | 1027556 ± 2194 |
| Slice 1023 | 334437 ± 772 | 295195 ± 1439 | 294096 ± 563 | 292066 ± 383 | 8044893 ± 7603 |

At n = 129 the checked contiguous merge at width eight took
about a third of the scalar projection time on AMD and two
fifths on Intel. The nine-element rows at n = 7 penalized
width 16. The scalar default remains useful for small rows
and custom policies. Reordered reductions, construction and
classification are separate workloads. Boost classified and
filled these observations faster on both hosts.

At `935d442`, collapsing the 799,500-cell table updated the
destination on each cell and took 225,291 ± 522 ns on AMD and
1,030,208 ± 856 ns on Intel. Accumulating each contiguous row
locally reduced even the scalar cost. Nonnegative counts also
permit the checked lane reduction. Inlining classification,
skipping unused window shifts and specializing offset checks
reduced the fill time from 72,638 ± 8,696 ns and 148,195 ± 1,435 ns
respectively. This does not isolate the effect of each change.

## Memory and builds

Count calls to `KGEN_CompilerRT_AlignedAlloc` under GDB outside
timing, with each operation in an uninlined wrapper. At n = 129
both CPUs produced these per-call counts, excluding inputs.

| Operation | Calls | Requested bytes |
|---|---:|---:|
| Classify or fill | 0 | 0 |
| Construct | 3 | 817512 |
| Collapse at width 8 | 2 | 1072 |
| Project at width 8 or reorder | 2 | 5272 |
| Slice at width 8 | 3 | 440232 |

The category labels occupy 32 bytes and the variable edges 40.
Only retained axes are copied. The remaining allocation is
eight bytes per output cell. Intel heaptrack saw 7,586 allocations
in the entire external process including setup. The original
native driver text was 96,772 bytes on AMD and 99,517 on Intel.
The final driver adds three collapse widths. Single build times
and peak memory below include all instantiations.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.41 | 402264 | 103305 | 28928 |
| AMD Boost | 1.13 | 241364 | 69517 | 19772 |
| Intel Kiln | 3.94 | 423688 | 106690 | 39968 |
| Intel Boost | 2.32 | 284588 | 67407 | 20248 |
