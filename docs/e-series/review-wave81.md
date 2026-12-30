# E321–E324 · Spherical paths

[Contracts and derivations](../spherical-paths.md) · [Boost.Geometry panels](../references.md#boostgeometry-spherical-paths) · [Driver](../../benchmarks/spherical_path.mojo)

## Evidence

All 396,288 distance values, 132,096 headings, 330,240
interpolated positions and 198,144 finite-arc distances
passed the stated budgets. The checks include separate
long-double trigonometric overloads for the external
strategy. Compare the signed distance independently on
66,048 positions via the Cartesian plane normal. Native
tests include exact poles, dateline symmetry, projection
beyond the end of a route and distinct orientations with
separations rounding to π. Two negative compile probes
check that width 16 is rejected for both batch APIs.

At `b8be484` AMD passed the complete locked wave with
3,515 reported cases, three standalone runners, 790
examples and eight new package consumers. Intel passed
all four source runners, examples and builds across the
component commits and all eight final package clients.
These include 19 test cases. The optimized source checks
on Intel repeated the distance, interpolation and cross-track
suites. On AMD all eight clients passed generic x86-64
and AddressSanitizer and built as AArch64 Linux objects.
Arm execution remains unverified.

## Reproduction

Use the [wave 59 hosts and flags](review-wave59.md#reproduction),
the linked driver and the [pinned Geometry headers](../references.md#boostgeometry-spherical-paths).
For benchmarking use binary64 on both sides. Take three
pairs of runs on CPU 3, C++ first in pair two. Discard
two warmup batches and time seven more per process.
The table reports median ± median absolute deviation
in **ns per batch operation** across 21 samples.

Use n = 7, 257, 4099. Deterministic targets are P(i)
from the reference panel for i = 0,…,n−1. Use starting
longitude 121.5 and latitude −15.25, and end at
(−53.75,35) degrees. Use unit radius.

* For preparation cycle through the targets as endpoints.
  Prepare one route and consume its angle per iteration,
  8,192 iterations per batch. For Boost call `compute_angle`
  then `compute_axis` on `formula::interpolate_point_spherical`
  from `formulas/interpolate_point_spherical.hpp`.
* Otherwise use 1+floor(16384/n) iterations per batch.
  Each iteration visits n targets or fractions.
  Return a fresh list or reserved vector for haversine
  distances and interpolation. Reuse prepared arcs,
  calling Boost's `compute_point` at fractions
  ((i mod 256)+0.5)/256. Consume latitudes plus 0.25
  times longitudes in order, or distances in order.
* Sum the departure headings, signed distances or
  finite-arc distances directly. Normalize both heading
  implementations to [0,2π), including a rounded full
  turn at a north pole. Boost's `cross_track` strategy
  takes the endpoints each call. Kiln retains the prepared
  frame. There is no matched signed-distance strategy here.

Retain the results with compiler barriers. Truncate
64 times the absolute sum plus 0.4375 for the timing
checksum. All 2,142 timed samples matched within their
comparison groups. The separate correctness panels use
individual values before any such reduction.

## Measurements

| Workload | AMD scalar/1 | AMD 4 | AMD 8 | AMD Boost | Intel scalar/1 | Intel 4 | Intel 8 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Distance 7 | 277 ± 1 | 244 ± 2 | 308 ± 0 | 189 ± 1 | 214 ± 1 | 193 ± 0 | 254 ± 0 | 145 ± 1 |
| Distance 257 | 9490 ± 32 | 6828 ± 45 | 6543 ± 38 | 6916 ± 22 | 7341 ± 18 | 5364 ± 13 | 4372 ± 10 | 5486 ± 90 |
| Distance 4099 | 151572 ± 486 | 108769 ± 809 | 104067 ± 366 | 111699 ± 258 | 120275 ± 342 | 86068 ± 157 | 70882 ± 148 | 90106 ± 404 |
| Sample 7 | 264 ± 1 | 183 ± 1 | 266 ± 0 | 173 ± 2 | 261 ± 6 | 186 ± 0 | 256 ± 0 | 137 ± 1 |
| Sample 257 | 9693 ± 8 | 4285 ± 19 | 3202 ± 20 | 6756 ± 16 | 9157 ± 6 | 4686 ± 3 | 3736 ± 2 | 5207 ± 52 |
| Sample 4099 | 154476 ± 148 | 67975 ± 318 | 50534 ± 383 | 107672 ± 235 | 146244 ± 41 | 74540 ± 43 | 59182 ± 52 | 82760 ± 295 |
| Prepare one | 63.32 ± 0.11 | — | — | 36.90 ± 0.09 | 53.04 ± 0.03 | — | — | 32.34 ± 0.37 |
| Heading 4099 | 165147 ± 93 | — | — | 134007 ± 140 | 135235 ± 276 | — | — | 109804 ± 1892 |
| Signed distance 4099 | 177358 ± 300 | — | — | — | 141786 ± 400 | — | — | — |
| Finite arc 4099 | 284998 ± 230 | — | — | 731627 ± 644 | 253458 ± 762 | — | — | 540661 ± 1414 |

Relative to `10947b5`, using paired half-angle squares
for distance batches and direct bounded norms reduced
width-eight distance medians for 4,099 points from
131,243 to 104,067 ns on AMD and 94,220 to 70,882 ns
on Intel. Seven points are all scalar tail at width
eight and favored width four over eight on both CPUs.
Point construction stayed outside the timing loop.
Preparing an arc and computing headings were slower
than the corresponding Boost operations here.

For 257 targets and width four, allocator breakpoints
on both hosts showed one 2,056-byte allocation for the
distances and one 4,112-byte allocation for the positions.
Route preparation, scalar distance and bearing, one
interpolation, both distance queries and the nearest
point needed none. Intel heaptrack recorded 43,420
allocation calls and 340.02 kB peak heap for the whole
Boost driver including warmups. Builds below include
the timing code and widths 1, 2, 4 and 8 in Mojo.

| Build | Compile s | Compiler peak KiB | Text bytes | Max process KiB |
|---|---:|---:|---:|---:|
| AMD Kiln | 1.94 | 393484 | 102115 | 11776 |
| AMD Boost | 1.44 | 586028 | 23824 | 11776 |
| Intel Kiln | 3.36 | 411808 | 114562 | 19448 |
| Intel Boost | 2.58 | 718488 | 20706 | 13564 |
