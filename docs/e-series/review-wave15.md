# E057–E060 · Integration

Choose a rule by [domain and weight](../integration.md). The four
implementations use the public `SIMDIntegrand` trait for lane-independent
sampling. Existing `DifferenceFunction` implementations already conform.
The whole-line rule reuses the bounded quadrature state. The embedded
rule uses a stdlib max-heap to refine the worst panel. The Fourier
plans own all levels and keep the same traversal on repeated calls.

## Correctness

The [Boost.Math comparisons](../references.md#integration-panels)
cover 5,376 inputs and 26,880 native results. Every row on Intel
passed the 5×10⁻¹² limit. The differences below are the largest
absolute errors divided by max(1, absolute reference). The analytic
column covers adaptive cases. The last columns count evaluation
points once per input using the callable and Boost respectively.

| Rule | Native rows | Boost | Analytic | Callable | Mojo points | Boost points |
|---|---:|---:|---:|---:|---:|---:|
| Kronrod | 11,520 | 5.84×10⁻¹⁵ | 5.78×10⁻¹⁶ | 0 | 382,458 | 490,836 |
| Hermite | 9,600 | 2.54×10⁻¹⁵ | — | 0 | 48,768 | 48,768 |
| Sinh–sinh | 1,920 | 5.66×10⁻¹⁶ | 3.29×10⁻¹⁶ | 2.20×10⁻¹⁶ | 632,256 | 173,198 |
| Ooura | 3,840 | 7.90×10⁻¹⁵ | 7.48×10⁻¹⁵ | 1.09×10⁻¹⁹ | 682,154 | 537,368 |

Each native width used the same number of evaluations, panels or
levels and the same status on these inputs. The 4,295 `exhausted`
Kronrod rows all had a deliberate one-panel budget. Every adaptive
case met its tolerance. Exact work comparisons across languages
apply to the fixed rules. Adaptive decisions differ by design.

- The three Kronrod tables pass the moment tests through degrees
  23, 31 and 47. Hermite passed 4,160 moment checks across all
  orders 1 through 64, in addition to the durable subset.
- The weighted reducer handles normal products in compensated SIMD
  lanes. A test with ±1.7×10³⁰⁸ at symmetric Hermite nodes exposed
  roundoff when the scaled fallback processed the two halves in
  separate blocks. Taking each reflected pair together restored
  exact cancellation at orders 2, 32 and 64.
- Whole-line and cosine tests include amplitudes from 10⁻³⁰⁰
  through 10³⁰⁰. The integrals of 1/√(1+x²) on the real line
  and cos(x)/x at the origin report unresolved tails.
- For both Ooura grids check all 13 levels for finite weights and
  strictly increasing positive nodes. Ask for the transform of
  exp(−x) at frequency one with absolute tolerance 10⁻³⁰ and
  zero relative tolerance. All 135,529 sine and 141,481 cosine
  points were visited. Each result was 0.5 with `resolution_limit`.

| Panel | Native CSV SHA-256 | Boost CSV SHA-256 |
|---|---|---|
| E057 | `46b4df9067c21a694e7000113c78876cba8fdc501bae06dc8cb295abb7af0787` | `719c9cf9ffe2d9b349f0c53033540677f43cd4e63e85508d9f2d1278e0150d60` |
| E058 | `12f16dc5536da921bdaf83b1afc19b342d278beced35f103c886951bb150bb0f` | `972fd459d38cb3f74809d85cd76c3cfab100f9ae0dccb258afd45acd32d0205f` |
| E059 | `0296c15ea43f6ff16e14d19f29dda99a5c0f57ee84a1bc0a6fd9ea866f03a69e` | `2b3663e0ca686d1ded9d8a07548d5f271b6e739505499ba92ec5e36eb50e6f12` |
| E060 | `27993b7c448ea07a6479ebfb1066dc7318c323acfe33a08f3fe00689f87c3682` | `68e90228d5c0074f994c65ecb3e6181111456a127f8efaeb584a1ed5d02edde9` |

## Measurement protocol

Use the Intel Core Ultra 7 255H P core, logical CPU 3, AVX2,
powersave, one driver at a time with `taskset -c 3`. Compile
Mojo 1.3.0 (421b1046) targeting the host with
`-O3 --fp-mode contract=off -I build`. Use G++ 16.2.1 with
`-std=c++17 -O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`
and the linked Boost revisions. Warm with one native process.
Rotate executable order in three rounds. In each process discard
two samples per case then record seven. Keep raw CSVs under
`profiling/E057/intel/` through `profiling/E060/intel/`.

Each sample uses the [panel integrands](../../benchmarks/integration_inputs.mojo)
at i = 17j mod 128, starting at j = 0. Hold every result v at a
compiler barrier and add |v|+v/8 to the checksum. Validate work,
finite durations and the checksum against a sum of the Boost
trace values at the same normalized error limit. Width zero
denotes the scalar callable. Include widths 1, 2, 4 and 8.

- [Kronrod](../../benchmarks/gauss_kronrod.mojo) uses all three orders
  and modes with 640 one-panel calls or 128 adaptive calls per sample.
  The latter may allocate a panel heap. The initial panel can be
  accepted without any heap entries.
- [Hermite](../../benchmarks/gauss_hermite.mojo) uses 1,024 calls
  at orders 7, 15, 32 and 63, all three integrands. Both fixed
  rules reuse coefficient tables and allocate bounded local arrays.
- [Sinh–sinh](../../benchmarks/sinh_sinh.mojo) uses 64 calls per
  sample across each of the three modes. Boost reuses its prepared
  object, can stop after one small change and trims quiet tails.
  Kiln takes two small changes and covers the entire bounded grid.
- [Ooura](../../benchmarks/ooura_fourier.mojo) uses 64 calls per
  sample for each matched mode and transform. Prepare eight levels
  once. Boost may learn a new starting level and add grids. Kiln
  keeps fixed tables, uses O(width) scratch and restarts at level
  zero. Separately time four new constructions with allocation,
  barriers and disposal, consuming the requested level count.
  The checksum in this case validates the level request only.

The earlier Mojo drivers for E058–E060 used the same callbacks
with a scaled scalar reduction for all terms. E059 also used a
193-pair cache through level five. The revised path stores 1,537
pairs through level eight. This comparison combines the two changes
for E059. Frequency changes limit cross-process conclusions.

## Intel results

All 7,245 timed quadrature checksums passed, including the earlier
Mojo builds. Selected medians ± median absolute deviation across
21 samples are in ns per integral. Adaptive columns include the
different stopping and sample policies above.

| Case | Callable | Width 1 | Width 4 | Width 8 | Boost |
|---|---:|---:|---:|---:|---:|
| Kronrod 15, one exponential panel | 147.8 ± 0.8 | 147.9 ± 0.9 | 121.1 ± 0.4 | 120.8 ± 0.6 | 78.5 ± 0.3 |
| Kronrod 21, adaptive peak | 11464.6 ± 44.2 | 11416.9 ± 23.1 | 9028.4 ± 19.8 | 9311.5 ± 32.3 | 1994.7 ± 8.1 |
| Kronrod 31, adaptive cosine | 3701.0 ± 16.7 | 3696.9 ± 23.5 | 3664.5 ± 28.6 | 3648.1 ± 36.2 | 2024.1 ± 61.3 |
| Hermite 7, rational | 58.7 ± 0.2 | 61.3 ± 0.2 | 53.5 ± 0.3 | 61.3 ± 0.2 | 5.9 ± 0.1 |
| Hermite 32, exponential | 193.2 ± 0.5 | 191.4 ± 0.5 | 115.0 ± 0.1 | 95.7 ± 0.2 | 218.2 ± 12.0 |
| Hermite 63, cosine | 516.7 ± 6.5 | 544.2 ± 5.1 | 558.9 ± 5.9 | 559.5 ± 13.6 | 714.9 ± 19.1 |
| Hermite 63, rational | 150.4 ± 1.5 | 151.6 ± 1.6 | 108.0 ± 2.5 | 109.3 ± 2.4 | 151.3 ± 0.1 |
| Sinh–sinh, Gaussian | 23333.0 ± 54.0 | 22978.5 ± 499.5 | 8269.0 ± 1142.9 | 33573.2 ± 911.3 | 1685.5 ± 36.7 |
| Sinh–sinh, Cauchy | 43219.5 ± 136.3 | 42580.4 ± 637.5 | 8207.5 ± 48.1 | 54813.6 ± 521.1 | 1059.4 ± 8.2 |
| Sinh–sinh, squared Cauchy | 49244.2 ± 30.5 | 48906.6 ± 371.5 | 10134.9 ± 116.8 | 60663.4 ± 911.2 | 952.4 ± 8.5 |
| Sine, exponential | 19059.2 ± 34.9 | 19144.5 ± 8.5 | 19504.6 ± 5.5 | 12401.1 ± 2.7 | 2012.4 ± 9.8 |
| Sine, reciprocal | 18376.7 ± 5.2 | 18290.0 ± 17.5 | 12081.2 ± 5.5 | 9005.3 ± 385.6 | 682.6 ± 2.4 |
| Cosine, inverse root | 23215.7 ± 44.3 | 23082.1 ± 33.8 | 14501.5 ± 57.1 | 9727.1 ± 600.2 | 6475.8 ± 410.5 |
| Cosine, Cauchy | 23122.4 ± 43.1 | 23086.2 ± 37.3 | 13683.5 ± 75.7 | 9503.4 ± 796.6 | 2933.8 ± 9.1 |

Ooura setup took 167.70 ± 0.17 µs for sine and 185.16 ± 1.44 µs
for cosine. Boost took 1,696.30 ± 9.57 µs and 1,735.76 ± 12.52 µs
respectively. Grid extent, adaptation and construction precision
differ. The Boost integrators were particularly efficient on
repeated sweeps after learning a starting level.

Ratios compare per-process medians. On the adaptive peak, four
lanes took 1/1.27 of callable time. For Hermite with 32 samples
and an exponential integrand, eight lanes halved elapsed time.
For Hermite with 63 samples and a cosine, both widths four and
eight took longer than the callable. The short seven-node rational
case was slower at width four than the earlier reducer by a factor
of 1.16–1.19. For the 32-node exponential, the earlier reducer
took 1.54–1.66 times as long at width four.

For whole-line Cauchy integration the callable took 5.20–5.27
times the width-four time. Width eight consistently lost to the
callable on all three inputs. Keep width selection explicit.
On the reciprocal sine transform width eight improved on callable
time by a factor of 1.97–2.13. Timing variation in the earlier
executables makes the size of some cross-build effects uncertain.

## Exact knots on paths

The [previous Catmull–Rom panel](review-wave14.md#catmullrom-tangents)
replayed all 70,600 components byte for byte. If an entire query
group lies on knots, use a single gather of coordinates or slopes
and skip cubic evaluation. The mixed-group path keeps its per-lane
knot selections. The new test includes the rightmost knot, repeated
arguments, mixed groups, odd lengths and both closure policies.

Compare against the previous source at `33a00b0` in one process,
alternating which call goes first. Use the same seed-7 3D paths,
n = 7, 67, 4,099, and 257 arguments indexed by j = 73i mod 257.
Use either j/256 times the last parameter or the parameter at index
floor(j(n−1)/256). Measure values and tangents separately on both sets.
Test individual calls and allocated batches of widths 1, 2, 4, 8.
Repeat 47 times, summing |v|+v/8 for every coordinate. Discard two
warmups and keep nine samples in each of three processes. All 3,240
checksums agreed exactly. Retain the CSVs under `profiling/E054/intel/`.

For n = 4,099 and width four, the median ± MAD time per knot fell
from 87.0 ± 2.0 to 54.3 ± 0.5 ns for positions, and from 87.0 ± 1.8
to 54.8 ± 0.3 ns for tangents. The general position workload changed
from 84.8 ± 2.2 to 82.5 ± 0.7 ns, with tangents changing from
82.8 ± 1.2 to 81.4 ± 0.9 ns. Retain the shortcut.

## Verification

The 23 focused cases and 34 regression cases passed on Intel.
Ten invalid order, width and trait probes failed as expected.
Generic x86-64 executed the 23 new cases, eight Catmull–Rom cases
and nine adaptive difference cases. Source and package examples
agreed. Cross builds targeted generic AArch64, Cortex-A78 and Zen 5.
Native AMD verification remains open.

The isolated Intel run rechecked its source manifest after completion.
Formatting left 1,080 files unchanged and the package built successfully.
All 324 test tasks passed. The 321 suite summaries covered 1,649 cases
with no failures or skips, alongside three assertion-based tasks. All 322
example tasks passed. The existing unused loop variable warning in the
linked-deque test remains. No new runner emitted warnings.
