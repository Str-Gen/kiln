# E045–E048 · Differentiation

[Forward jets and reverse tapes](../automatic-differentiation.md) cover
derivatives of expressions. [Adaptive differences and Lanczos
filters](../numerical-differentiation.md) support callbacks and sampled
signals. All four use Float64, with a default width of one. No tape
state is shared between evaluations.

## Correctness

The [panels](../references.md#derivative-panels) specify the pinned Boost
and stdlib files, numerical budgets and generators. The following
maximum absolute differences were measured on Intel.

| Component | Comparisons per width | Versus Boost | Versus analytic model |
|---|---:|---:|---:|
| Taylor jet, orders 0 through 6 | 35,840 values | 4.27e−14 | 4.27e−14 |
| Reverse tape, primal and two adjoints | 61,440 values | 1.78e−15 | 1.78e−15 |
| Centered order 2, one level | 5,120 slopes | 2.55e−11 | 1.17e−10 |
| Centered order 4, one level | 5,120 slopes | 2.78e−13 | 8.25e−12 |
| Centered order 6, one level | 5,120 slopes | 1.43e−13 | 2.31e−13 |
| Centered order 8, one level | 5,120 slopes | 1.07e−14 | 2.00e−9 |
| Lanczos first derivative | 18,180 samples | 8.22e−15 | 3.78e−15 on polynomials |
| Lanczos second derivative | 18,180 samples | 1.57e−13 | 9.99e−14 on polynomials |

Widths 1, 2, 4 and 8 agreed exactly on the jet, tape and single-center
panels. Indexed and bulk filter results agreed exactly within each
policy. The largest filter differences from Boost were at the ends.
The first centered level of order 8 had a larger error than order 6
on this grid in both implementations. Order and initial step both
affect the result. The estimate is a stopping heuristic.

All 7,680 additional adaptive cases stopped within the specified
tolerance, with maximum measured absolute error 1.27e−8 against
analytic derivatives. The minimum, median and maximum sample counts
were 4, 10 and 44. Grouping independent centers agreed on step, stop
reason and evaluation count across 28,160 cases for each tested SIMD
width. One regression halves a three-ulp step and checks the actual
outer sample after rounding. An earlier loop rounded only the initial
step and produced a different point. The current loop rounds each
step and stops when the displacement cannot decrease.

## Measurement method

The [Intel procedure](review-wave11.md) applies with an Intel Core
Ultra 7 255H, AVX2, powersave governor and affinity to logical P core
3. Use Mojo 1.3.0 (421b1046), host defaults, `-O3 --fp-mode contract=off -I build`.
Use G++ 16.2.1, `-std=c++17 -O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`
and the same Boost.Math revision as the correctness panels. Run a
preliminary warm process, then three runs per implementation rotating
process order. Each run discards two samples per configuration and
retains seven. Report median ± median absolute deviation across 21
samples. Workload generation precedes measurement. Verify all aggregate
results and operation counts against the models below. Keep raw CSV
under `profiling/E045/intel/` through `profiling/E048/intel/`.

- [Forward](../../benchmarks/taylor_jet.mojo) evaluates exp(x)sin(x)
  and (x²+x)/(x+3) for orders 1, 3, 6 and 10. For n = 7, 257 and 4,099
  take x = ((i modulo 127) − 63)/64 at offset one. Each repetition
  allocates and consumes an n-value derivative vector. Sum every result
  and check against the analytic derivative, using x−2+6/(x+3) for
  the rational case. Use max(2, floor(8192/n)) repetitions and divide
  elapsed time by total points.
- [Reverse](../../benchmarks/gradient_tape.mojo) starts with x = 1/8 +
  i/64, y = 1/4 + i/128 for i = 0 through 7. Start z at x. Execute 1,
  8 or 32 rounds of u = zy and z = u² + u + y. Prepare the graph and
  capacity before timing. Either rewind and record it, consuming z,
  or repeatedly differentiate the same graph and consume both input
  adjoints. Compare with the direct chain rule. Each point uses
  max(64, floor(2048/rounds)) repetitions. Report time per point.
  The native sweep allocates all node adjoints. Boost retains its
  active tape and returns a vector of the two requested adjoints.
- [Finite differences](../../benchmarks/adaptive_difference.mojo)
  evaluate 4,096 centers x = ((i modulo 128) − 64)/64. Use each order
  at one centered level on sine and the reciprocal of 2+x. Include a
  multilevel sine case at step 1/16, absolute tolerance 1e−8, zero
  relative tolerance and budget 160. Compare SIMD within a stencil
  and across centers. The latter creates a list at offset-one input.
  Sum slopes, verify their mean against analytic values and check
  sample counts against the correctness runs. Boost checks only the
  one-level calls, with its own local error model. Consume the estimate
  including the error. Report time per derivative.
- [Smoothing](../../benchmarks/lanczos_derivative.mojo) uses the noisy
  input and spacing from the correctness panel. Use derivatives 1 and
  2, radii 3, 9, 18 and 40 and degrees 3 and 5. Time construction
  separately over max(8, floor(512/r)) repetitions and consume window
  length. Apply the saved plan to 2r+1 and 4,099 samples for
  max(2, floor(8192/n)) repetitions. Include an owned output and the
  sum of all squared samples. The native span starts at offset three.
  The reference accepts an ordinary vector. Verify the mean square
  against an independent rational solution of the normal equations
  with the same offsets at the edges. Report time per output sample.

## Integration and reuse

The 26 new tests passed on host and generic Linux x86-64. The
27 tests for numerical stability, series summation and signals also
passed. Seven affected examples produced identical output from
source and the package. Thirteen expected compilation failures cover
invalid orders, widths, stencil sides and trait arguments. Generic
AArch64 code generation succeeded for each new test, example and
benchmark. Each driver also compiled for Cortex-A78. AMD and native
ARM runs remain open.

Across waves 9–12, the polynomial coefficient policies remain separate
from the real-valued derivative algorithms. Jets retain all coefficients,
including trailing zeros needed to preserve order. The gradient tape
owns indices independently of the expression language. The numerical
stencils share one refinement loop and the filter reuses the series
policies. No solver depends on external differentiation code. The
package grew from 4,085,493 bytes at wave 11 to 4,171,383 bytes here.
The higher-order recurrences specialize by order and width, while
the smoothing degree and radius remain runtime choices. Keep separate
scalar entry points for single-point callers and exercise every lane
shape in the test and package checks.

## Intel observations

All 13,062 retained checksum and work records passed, including a
repeat of the earlier single-stencil driver. Times are ns per point
or construction, median ± MAD. Dashes denote an unmatched mode or a
constructor independent of SIMD width. The clock varied across
processes. Interpret comparisons across languages in that context.

### Forward and reverse

| Case | Width 1 | Width 4 | Width 8 | Boost |
|---|---:|---:|---:|---:|
| exp·sin, order 1, n = 7 | 25.51 ± 0.11 | 21.48 ± 0.07 | 25.92 ± 0.09 | 16.02 ± 0.08 |
| exp·sin, order 1, n = 4,099 | 19.86 ± 0.01 | 14.72 ± 0.01 | 13.211 ± 0.005 | 14.82 ± 0.01 |
| exp·sin, order 10, n = 7 | 329.7 ± 0.5 | 196.6 ± 0.6 | 329.5 ± 0.5 | 839.0 ± 0.5 |
| exp·sin, order 10, n = 4,099 | 321.5 ± 0.3 | 90.74 ± 0.41 | 81.30 ± 0.64 | 833.4 ± 0.4 |
| Rational, order 6, n = 4,099 | 101.2 ± 0.6 | 20.73 ± 0.10 | 16.69 ± 0.20 | 131.9 ± 0.3 |
| Record 1 round | 9.443 ± 0.002 | 2.713 ± 0.002 | 1.517 ± 0.003 | 33.14 ± 0.25 |
| Sweep 1 round | 19.43 ± 0.15 | 6.449 ± 0.039 | 3.489 ± 0.026 | 28.69 ± 0.05 |
| Record 32 rounds | 247.6 ± 1.7 | 71.94 ± 0.21 | 38.99 ± 0.14 | 778.0 ± 1.9 |
| Sweep 32 rounds | 402.1 ± 1.8 | 115.3 ± 0.8 | 61.24 ± 0.59 | 522.5 ± 1.6 |

Seven points leave no full group at width eight in the forward
driver. Longer inputs amortize the group work, especially for the
higher derivatives. The reverse driver always fills all lanes.
The per-node indices and traversal are shared across points. For a
single evaluation this sharing is unavailable.

### Finite differences

| Case | Width 1 | Width 4 | Width 8 | Boost |
|---|---:|---:|---:|---:|
| Sine, order 2, one stencil | 33.71 ± 0.08 | 23.63 ± 0.03 | 34.14 ± 0.45 | 29.58 ± 0.08 |
| Sine, order 2, grouped | 37.42 ± 0.52 | 16.12 ± 0.18 | 16.21 ± 0.10 | — |
| Adaptive sine, order 2, single | 282.2 ± 0.7 | 184.4 ± 0.2 | 281.6 ± 0.1 | — |
| Adaptive sine, order 2, grouped | 284.9 ± 0.8 | 129.1 ± 0.3 | 128.3 ± 0.3 | — |
| Sine, order 8, one stencil | 115.7 ± 0.3 | 140.4 ± 0.1 | 117.1 ± 0.5 | 70.24 ± 0.18 |
| Sine, order 8, grouped | 123.3 ± 0.1 | 76.60 ± 0.45 | 76.86 ± 0.04 | — |
| Reciprocal, order 8, one stencil | 74.17 ± 1.27 | 76.30 ± 10.69 | 65.50 ± 0.10 | 21.29 ± 0.08 |
| Reciprocal, order 8, grouped | 78.77 ± 0.07 | 15.92 ± 0.06 | 17.73 ± 0.08 | — |
| Adaptive sine, order 8, single | 116.8 ± 0.3 | 140.6 ± 0.4 | 117.6 ± 0.2 | — |
| Adaptive sine, order 8, grouped | 124.2 ± 0.5 | 76.34 ± 0.20 | 77.15 ± 0.09 | — |

The grouped loop reduced median time per point on these adjacent
centers at width four. A single stencil cannot generally fill a
wide vector. The grouped version trades an output allocation and
inactive lanes after convergence for more independent work. The
one-level comparison with Boost uses the same sample sites and
checks the slope. The algorithms estimate error differently.

### Lanczos smoothing

| Case | Width 1 | Width 4 | Width 8 | Boost |
|---|---:|---:|---:|---:|
| Build, d = 1, p = 3, r = 3 | 222.5 ± 2.1 | — | — | 30,016 ± 515 |
| Build, d = 1, p = 5, r = 40 | 990.6 ± 6.3 | — | — | 4,807,271 ± 1,414,065 |
| Apply, d = 1, p = 3, r = 3, n = 7 | 7.824 ± 0.521 | 7.415 ± 0.211 | 11.75 ± 0.28 | 5.645 ± 1.554 |
| Apply, d = 1, p = 3, r = 3, n = 4,099 | 1.777 ± 0.071 | 0.913 ± 0.014 | 0.883 ± 0.009 | 2.909 ± 0.730 |
| Apply, d = 1, p = 5, r = 40, n = 81 | 7.176 ± 0.061 | 6.966 ± 0.143 | 10.69 ± 0.11 | 25.64 ± 9.56 |
| Apply, d = 1, p = 5, r = 40, n = 4,099 | 17.74 ± 5.04 | 4.281 ± 0.516 | 3.393 ± 0.011 | 14.98 ± 5.30 |
| Apply, d = 2, p = 5, r = 9, n = 4,099 | 4.414 ± 0.018 | 1.726 ± 0.018 | 1.659 ± 0.124 | 3.965 ± 1.474 |
| Compensated, same input | 9.893 ± 0.025 | 2.935 ± 0.042 | 2.855 ± 0.036 | — |

Construction has different precision and storage costs. Boost
computes filters in `long double` for `double` inputs and retains
boundary filter rows. Kiln uses binary64 and a shared basis for the
edges. Setup times do not imply equal rounding quality. Reusing the
plan on a long series exposes independent interiors. At the minimum
size only one interior point exists and the boundary projections
dominate. Compensation adds operations to each sum.

## Clean snapshot

The isolated Intel build left all 1,026 files unchanged during
formatting and built the package. All 312 test tasks passed. The
309 suite summaries cover 1,568 tests with zero failures or skips,
and three more tasks use assertions without a suite summary. All
310 examples passed. The existing unused loop variable warning in
the linked-deque test remains. No new runner emitted warnings.
