# E281–E284 · Histogram matching and adaptive equalization

[API and bounds](../intensity.md) · [GIL comparison procedures](../references.md#boostgil-intensity-maps) · [Driver](../../benchmarks/intensity.mojo)

## Evidence

Matching uses exact distances between cumulative counts. Equalization
clips integer bins and interpolates between actual tile centers.
All inputs are borrowed, including reversed or padded rows. Results
are owned. The public operations declare read-only access to the
view origins so a source can also serve as its own reference.

The AMD wave at `3e265e2` passed 3,308 tests, three standalone
checks, 750 examples and eight package consumers. At `308d333`
all 19 cases and four examples passed from source on both hosts
and from both packages. The optimized AMD wave passed 3,309
tests, three standalone checks, 750 examples and eight package
consumers. Generic x86-64 and AddressSanitizer runs passed on AMD. All eight AArch64 Linux objects compiled.
Arm execution remains unverified. Separate compile probes rejected
invalid widths 3 for map application and 32 for tiled blending.

The [reference panels](../references.md#boostgil-intensity-maps)
used guarded local adaptations for matching and interpolation.
Gray and color matching agreed on 52,176 and 87,584 bytes. The
unmodified GIL clipping helper agreed on 131,072 pairs of counts
and mapped levels for whole rounds with matching thresholds.
A diagnostic case found a different threshold. The tiled GIL
adapter was one unit below exact integer interpolation at 302
of 50,304 pixels. Kiln agreed with the independent exact model
at every pixel. Native tests also cover the broader contract.

For the [fixed-point scaling proof](../intensity.md#exact-scaling-within-a-tile)
compare with direct integer division. Test divisors 1…65,536
and 2²⁴−65,535…2²⁴. For each k = 0…255 take kd and floor(kd/255)
as inputs for weights one and 255 respectively. Include immediate
neighbors clamped to the legal interval. Then for each divisor
d = 1…2²⁴ advance the [tail recurrence](../references.md#boostaccumulators-weighted-tails)
from seed 20261230 and use the new word modulo 255d+1 and d+1
respectively. All 234,881,024 checks passed on AMD.

## Reproduction

Use the [wave 59 hosts and flags](review-wave59.md#reproduction)
with `benchmarks/intensity.mojo` at `308d333`. Use three processes
per driver pinned to CPU 3, reversing order for the middle pair.
Each process runs two warmup and seven measured batches. For each
side n = 31, 93, 217 and 465 prepare square images from the
recurrence above. Use seeds 20261230 through 20261233 for source
gray, reference gray, source BGRA and reference RGB respectively.
Take the low byte of the high 32 bits and skip the first sample.
For skewed input set every source gray byte at one-based indices
indivisible by seven to 77.

- Build a map or apply a prebuilt one. Also measure gray and color
  matching end to end. In the GIL adapter count sparse keys,
  use the guarded matching routine and materialize an indexed
  256-byte array for occupied source keys. Copy alpha directly.
  The apply control is an ordinary C++ loop over that table.
- Measure count redistribution separately on a prebuilt 256-bin
  histogram with 64 bins of 53, 128 of four and 64 of three. Use
  factor two and 1,024 iterations. This is a shared whole-round
  case. For skewed gray images use factor three globally or over
  32×24 partial tiles. Those two use the native model only.
- On uniform random bytes use 31×31 full tiles with factor 256.
  The external adapter computes dense GIL histogram equalization
  tables, retains the complete tile grid and applies the same
  integer weights and single floor as Kiln. This measures a GIL
  building block plus an independent exact blend. The floating
  interpolator was evaluated separately for correctness.

Use max(2, floor(16384/n²)) iterations per image workload, except
for repeated map application with max(8, floor(262144/n²)). Include
output allocation and destruction. Retain the result and consume
the length and first, middle and last bytes with weights 1, 3 and
11. For map construction consume mapped first and last intensities
with weights 1 and 3. For redistribution use bins 0, 128 and 255.
All shared checksums agreed across 6,132 measurements per revision.

## Results

Median ns per call ± median absolute deviation. Unless specified
otherwise, images have side 465. External results describe the
adapters above.

| Setup or count operation | AMD Kiln | AMD GIL | Intel Kiln | Intel GIL |
|---|---:|---:|---:|---:|
| Build map | 100627 ± 396 | 3835085 ± 4948 | 92422 ± 785 | 9225736 ± 23398 |
| Clip counts | 366 ± 1 | 6183 ± 25 | 345 ± 15 | 13301 ± 486 |

| Operation | AMD 1 | AMD 8 | AMD external | Intel 1 | Intel 8 | Intel external |
|---|---:|---:|---:|---:|---:|---:|
| Apply at 31 | 235 ± 2 | 333 ± 2 | 325 ± 0 | 240 ± 11 | 264 ± 5 | 742 ± 1 |
| Apply | 49157 ± 78 | 50286 ± 68 | 71463 ± 164 | 40950 ± 552 | 36627 ± 664 | 173219 ± 337 |
| Match gray | 152446 ± 996 | 151163 ± 596 | 3905101 ± 4022 | 133600 ± 666 | 130849 ± 1036 | 9416957 ± 12307 |
| Match color | 480972 ± 436 | 384666 ± 586 | 11659133 ± 16981 | 2329001 ± 5398 | 397782 ± 3742 | 28184144 ± 71993 |
| Clip skewed | 290628 ± 360 | 291790 ± 370 | — | 276798 ± 670 | 272538 ± 2984 | — |
| Full tiles | 343028 ± 936 | 330769 ± 2378 | 10289840 ± 21578 | 343956 ± 2428 | 348397 ± 11478 | 23080436 ± 120707 |
| Partial tiles | 694644 ± 1468 | 661604 ± 1102 | — | 648750 ± 2218 | 601907 ± 2967 | — |

Compared with `3e265e2`, exact scaling and bypassing redistribution
at factor 256 reduced scalar full-tile medians from 458,032 ± 711
to 343,028 ± 936 ns on AMD and from 510,662 ± 11,318 to
343,956 ± 2,428 ns on Intel. Eight lanes helped color matching
on both hosts. Reapplying a gray table at side 31 favored scalar
on both. Eight lanes were slightly slower on the large AMD gray
lookup and showed higher dispersion on Intel full tiles. The
default remains scalar.

## Storage and builds

Trace `KGEN_CompilerRT_AlignedAlloc` through non-inlined wrappers
at optimization level 3 on both hosts, n = 465, width eight. Map
construction allocated nothing. Gray matching and global clipping
each requested 216,225 bytes once. Color matching requested 864,900
bytes once. Both tiled workloads requested one gray output and
two map rows of 15,360 bytes each. The two traces agreed before
and after scaling. Intel heaptrack recorded 9,149,350 allocations
for the entire external driver including setup and warmup. Build
figures cover five native widths and one external implementation
for the shared operations.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 2.23 | 425912 | 131981 | 15616 |
| AMD Boost | 0.90 | 239940 | 33998 | 11776 |
| Intel Kiln | 4.20 | 420884 | 133337 | 23996 |
| Intel Boost | 1.61 | 297612 | 32637 | 13620 |
