# F065–F068 · Polyline geometry

[API and proofs](../polyline-geometry.md) · [Boost procedure](../references.md#polyline-panels) · [Workloads](../../benchmarks/polyline_inputs.mojo)

## Checks

The optimal substructure of the Fréchet table follows the dynamic
programming approach in CLRS, fourth edition, chapter 14. The pinned
standard library supplies `sqrt` and ordering for the nearest-point
model. Kiln supplies the traversal, subdivision and simplification.
Native tests use recursive splitting with the existing exact projection,
a 1,025-point unbalanced input, all 900 pairs of nonempty paths up to
four vertices with two heights per position and full dynamic programming
on longer paths. They also sort all target distances per source and
check ties, shifted slices, custom scores, budget failures, duplicates
and nearest neighbors indistinguishable after binary64 conversion.

Across 132 paired inputs the integer model agreed on all 3,204 retained
indices, 1,320 Fréchet results and 1,980 Hausdorff witnesses. All
51,635 densified points agreed with an independent interpolation and
Boost.Geometry within the [declared bounds](../references.md#polyline-panels).
Both directions of each distance agreed with Boost.

Simplification coordinates matched Boost directly on 105 inputs.
All 27 differences were reproduced by recomputing the projection
in binary64 and collapsing equal endpoints as in Boost.

* Fourteen examples reduced to one vertex in Boost. Kiln preserves
  two source indices when there were at least two input vertices.
* On ten paths the floating projection changed a tied split. For
  (805,514), (1195,681), (1647,848), (2161,1015) at tolerance 13.125,
  both interior scores are 964847844. Kiln retains the first.
  Binary64 gives squared distances 461.707786195103 and
  461.7077861951064 and selects the second.
* Three exactly collinear inputs with tolerance zero retained extra
  points in Boost. The 32-point 3–4–5 walk had a computed squared
  deviation of about 5.05 × 10⁻²⁹ at index 17.

## Timings

[Run the driver](../../benchmarks/polyline.mojo) with `mojo build -I src`
at default O3. Measurements use Mojo 1.3.0 (421b1046) on Linux AMD
Threadripper PRO 9955WX, AVX2 and AVX-512F, logical CPU 3. GCC 13.3
used C++20 with `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`.
ISA choices, validation and output representations differ. Boost returns
points for simplification and no Hausdorff witnesses. For a symmetric
distance take the maximum of its two directed calls.

Use groups 0–3, 10 and 11. Pair lengths n = 13, 67, 257, 1,027 with
n+3, offset both Mojo slices by one. Prepare inputs outside timing.
Allocate and free results inside each call. Keep outputs live. Consume
17 times the count plus the middle x coordinate for simplification,
or its rounded multiple by 16 for densification. Round distances after
multiplication by 8,192. Take max(2, floor(32768/n)) repetitions for
transforms, replacing n by n² for distances. Rotate widths, discard
two warmups and retain seven samples per process for three processes.
All 19,656 checksums across baseline, final and Boost agreed at this
sampling precision. Check full results separately as above.

Medians ± median absolute deviations in nanoseconds per call at n = 1,027.
The Hausdorff rows predate the k-d tree and describe the direct scans.

| Group and operation | Initial scalar | Final scalar | Width 4 | Width 16 | Boost |
|---|---:|---:|---:|---:|---:|
| 0 simplify | 54,283 ± 15 | 42,568 ± 35 | — | — | 55,645 ± 25 |
| 0 densify | 6,342 ± 18 | 6,287 ± 12 | — | — | 4,842 ± 6 |
| 0 Fréchet | 595,503 ± 306 | 806,742 ± 335 | 911,745 ± 176 | 545,217 ± 320 | 2,695,400 ± 4,016 |
| 0 directed | 591,582 ± 176 | 3,210 ± 5 | 2,929 ± 4 | 3,204 ± 5 | 1,465,090 ± 441 |
| 0 symmetric | 1,182,728 ± 340 | 4,898 ± 14 | 4,532 ± 6 | 5,043 ± 10 | 3,344,880 ± 68,708 |
| 1 Fréchet | 574,752 ± 376 | 1,958 ± 5 | 1,963 ± 0 | 2,314 ± 0 | 2,698,990 ± 6,650 |
| 2 simplify | 848,693 ± 182 | 649,571 ± 130 | — | — | 900,382 ± 225 |
| 2 densify | 11,233 ± 16 | 11,258 ± 16 | — | — | 15,584 ± 20 |
| 10 symmetric | 1,182,434 ± 240 | 696,781 ± 2,044 | 554,656 ± 215 | 746,256 ± 1,843 | 3,262,786 ± 82,720 |
| 11 Fréchet | 2,568,969 ± 14,387 | 2,627,663 ± 6,110 | 921,054 ± 220 | 553,104 ± 175 | 2,705,756 ± 10,020 |
| 11 symmetric | 1,181,822 ± 236 | 197,724 ± 170 | 159,851 ± 1,057 | 181,214 ± 846 | 3,330,778 ± 83,957 |

The initial version repeated point checks per candidate and traversed
every distance row. Hoisting validation improves simplification.
Endpoint and nearest-neighbor bounds explain the large reductions
on aligned paths. Reversing the second path in group 10 removes most
of the Hausdorff benefit. With scattered vertices in group 11,
the old width-16 Fréchet loop took 3,440,774 ± 1,989 ns. The prefix
scan removes a long data dependency. It also adds overhead at small
widths. The scalar Fréchet loop regressed on group 0. Keep scalar as
default and select wider groups by workload.

## Verification

Staged source `a4cffb5a143a8acb9eb3ed3a7fac70b5ba0d46e3` used the
unchanged lock. The package measured 4,740,020 bytes and benchmark
text 107,547 bytes. Formatting left 1,251 files unchanged.
The eight focused test and example programs ran from source in 2.7 s
and as package clients in 4.3 s including compilation. The AMD run
passed 364 test runners, 362 examples, 1,813 cases in 361 summaries
and three additional assertion programs. Widths 0, 3 and 32 failed
compilation in separate probes. Generic x86-64 repeated the 15 cases.
All eight clients and the driver compiled for generic Linux AArch64.
No Intel or ARM execution was part of this wave.
