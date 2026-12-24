# E049–E052 · Shape control

Choose a [slope rule or higher-order curve](../shape-interpolation.md)
according to the derivatives available. The cubic factories share the
existing checked Hermite query API. The higher-degree curves use a
common order parameter, generate basis polynomials at compile time
and expose both sorted and arbitrary-order batches.

## Correctness

The [panels](../references.md#shape-interpolation-panels) specify the
inputs, pinned headers, rounding model and error budgets. All 100,096
Intel query rows passed. The table rounds maximum absolute differences up.
Each row count includes exact knots. Widths 1, 2, 4 and 8 agreed with
the corresponding scalar outputs.

| Curve and order | Rows | Against Boost | Against rational fit |
|---|---:|---:|---:|
| PCHIP value | 37,536 | 4.45e−16 | 4.45e−16 |
| PCHIP slope | 37,536 | 8.89e−15 | 1.78e−15 |
| Modified Akima value | 37,536 | 7.11e−15 | 4.45e−16 |
| Modified Akima slope | 37,536 | 3.02e−14 | 1.78e−15 |
| Quintic value | 12,512 | 3.34e−16 | 2.23e−16 |
| Quintic slope | 12,512 | 1.78e−15 | 8.89e−16 |
| Quintic second | 12,512 | 1.43e−14 | 1.43e−14 |
| Septic value | 12,512 | 2.23e−16 | 2.23e−16 |
| Septic slope | 12,512 | 1.78e−15 | 1.78e−15 |
| Septic second | 12,512 | unavailable | 2.85e−14 |
| Septic third | 12,512 | unavailable | 9.10e−13 |

The nonuniform Boost septic second derivative returned NaN on each
query, as expected from the pinned implementation. Only its first two
columns enter the comparison. Default PCHIP passed the per-segment
range and direction checks. A separate native test shows an Akima
undershoot on a step with repeated values.

The initial mixed-scale Akima stencil could erase a valid 2e−300
tangent next to a 1e300 secant. Scaling the two pairs independently
and combining exponents fixed that case. The first higher-order
prototype also lost the contribution of a 1e300 endpoint when its
weight underflowed. With endpoints 0 and 1, zero derivatives and
values 0 and 1e300, the corrected quintic gives approximately 1e−29
at 1e−110 and the septic gives 3.5e−39 at 1e−85. Separate tests
scale whole polynomial data sets by 1e−230 and check all derivatives
after undoing that factor. These stress cases exercise the native
range extensions outside the shared comparison panel.

## Measurement method

The [PCHIP](../../benchmarks/pchip.mojo),
[modified Akima](../../benchmarks/makima.mojo),
[quintic](../../benchmarks/quintic_hermite.mojo) and
[septic](../../benchmarks/septic_hermite.mojo) drivers use a
[common workload](../../benchmarks/hermite_timing.mojo). Run on
Intel Core Ultra 7 255H with AVX2, powersave governor and affinity
to logical P core 3. Use pinned Mojo 1.3.0 (421b1046), host defaults,
`-O3 --fp-mode contract=off -I build` and G++ 16.2.1 with
`-std=c++17 -O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`.
Use the same Boost.Math headers as the correctness panels.
Keep raw CSV in `profiling/E049/intel/` through `profiling/E052/intel/`.
Warm the native driver in a separate process. Rotate implementation
order over three measured processes each. Discard two warmup samples
per configuration per process and retain seven. Report the median
and median absolute deviation across 21 samples.

For n = 7, 257 and 4,099 use the same irregular axis and deterministic
J(i,j) data as in the panels. The Q = 4(n−1)+1 sorted points are the
odd eighths of each interval and the final right endpoint. The mixed
order takes index 32i modulo Q, a permutation because Q is odd.

- Construction copies from fixed inputs and includes validation in
  Kiln, disposal, a barrier on the constructed object and two queries
  at the first knot. Boost takes fresh vectors by move. Consume n plus
  the first value and slope. Take max(2, floor(8192/n)) constructions
  per sample.
- Scalar lookups sum the values or slopes in mixed order on a reused
  curve. Batch modes build and consume a fresh list for every call.
  The Boost adapter reserves Q elements and appends the corresponding
  scalar results in the same order. Include allocation, summation and
  disposal in both drivers. Repeat max(2, floor(8192/Q)) times per
  sample. Divide elapsed time by total queries.
- Check every workload count and per-operation checksum against the
  rational model within 3e−10 × (1 + |reference|). Include the earlier
  modified Akima stencil and the earlier higher-order kernel with
  scalar interval search as experimental baselines on this ordinary
  data range. Both predate the range fixes above.

## Integration and reuse

All 27 new tests passed on host and generic x86-64. The existing
19 interpolation tests passed. The five affected examples produced
identical output from source and package. Ten expected compilation
failures cover invalid widths, rule traits, derivative orders and
constructor arities. Each test, example and driver compiled for generic
AArch64. Tests and drivers also compiled for Zen 5. Cortex-A78 driver objects contain packed
double-precision arithmetic. Intel code for arbitrary-order queries
contains vector gathers. These checks cover code generation. Native
AMD and ARM measurements remain open.

PCHIP and modified Akima share secants, endpoint handling and
`CubicSlopeRule`. The higher orders reuse interval validation, the
bounded exponent restoration and scaled accumulation originally
used in rational interpolation. They store the input arrays directly,
without eager per-cell coefficients. The package grew from 4,171,383
to 4,229,894 bytes.

## Intel observations

All 7,812 retained checksum and work records passed. Times are ns per
construction or per query, reported as median ± MAD. Earlier variants
use the indicated width. Scalar lookup and higher-order construction
are independent of width. Avoid extrapolating from a single size or
from these deterministic orderings to other query distributions.

### Cubic construction

| Case | Width 1 | Width 4 | Width 8 | Boost |
|---|---:|---:|---:|---:|
| PCHIP, 7 | 87.19 ± 1.48 | 80.02 ± 0.59 | 87.70 ± 1.47 | 40.18 ± 0.44 |
| PCHIP, 257 | 1,265 ± 10 | 727.4 ± 2.6 | 720.0 ± 4.8 | 819.9 ± 1.9 |
| PCHIP, 4,099 | 19,694 ± 209 | 10,798 ± 58 | 10,376 ± 51 | 13,252 ± 94 |
| Akima, 7 | 119.8 ± 1.2 | 120.3 ± 1.0 | 121.8 ± 1.0 | 44.31 ± 0.17 |
| Akima, 257 | 1,338 ± 8 | 768.8 ± 4.1 | 787.6 ± 5.5 | 404.4 ± 1.8 |
| Akima, 4,099 | 20,308 ± 210 | 10,711 ± 34 | 11,180 ± 75 | 6,796 ± 64 |

### Higher-order construction

| Case | Kiln | Boost |
|---|---:|---:|
| Quintic, 7 | 71.67 ± 1.66 | 88.52 ± 1.01 |
| Quintic, 257 | 603.9 ± 6.0 | 461.3 ± 9.4 |
| Quintic, 4,099 | 9,518 ± 1,186 | 6,318 ± 110 |
| Septic, 7 | 201.6 ± 7.3 | 84.80 ± 3.19 |
| Septic, 257 | 1,624 ± 14 | 468.8 ± 68.5 |
| Septic, 4,099 | 24,934 ± 1,144 | 36,550 ± 4,522 |

### Point queries with 4,099 knots

| Case | Kiln | Boost |
|---|---:|---:|
| PCHIP value | 56.08 ± 0.22 | 35.77 ± 0.29 |
| PCHIP slope | 40.76 ± 0.13 | 35.15 ± 0.25 |
| Akima value | 51.65 ± 0.24 | 35.60 ± 0.22 |
| Akima slope | 40.35 ± 0.09 | 35.14 ± 0.18 |
| Quintic value | 42.63 ± 0.20 | 47.94 ± 0.28 |
| Quintic slope | 45.73 ± 0.29 | 44.19 ± 0.53 |
| Septic value | 97.43 ± 0.37 | 85.41 ± 1.63 |
| Septic slope | 102.2 ± 0.3 | 83.18 ± 1.35 |

### Sorted cubic batches with 4,099 knots

| Case | Width 1 | Boost |
|---|---:|---:|
| PCHIP value | 7.602 ± 0.127 | 19.85 ± 0.07 |
| PCHIP slope | 6.053 ± 0.198 | 19.16 ± 0.15 |
| Akima value | 7.491 ± 0.100 | 19.88 ± 0.05 |
| Akima slope | 5.745 ± 0.027 | 19.26 ± 0.11 |

### Higher-order batches

| Case | Width 1 | Width 4 | Width 8 | Earlier 4 | Boost |
|---|---:|---:|---:|---:|---:|
| Quintic sorted value, 7 | 5.921 ± 0.114 | 4.736 ± 0.044 | 4.403 ± 0.044 | 9.742 ± 0.080 | 17.70 ± 0.02 |
| Quintic sorted slope, 7 | 5.675 ± 0.112 | 4.357 ± 0.048 | 4.102 ± 0.028 | 8.526 ± 0.116 | 14.21 ± 0.02 |
| Quintic mixed value, 7 | 8.628 ± 0.342 | 9.662 ± 0.083 | 7.271 ± 0.094 | 12.92 ± 0.09 | 17.69 ± 0.02 |
| Quintic mixed slope, 7 | 7.931 ± 0.085 | 8.825 ± 0.083 | 7.034 ± 0.086 | 11.84 ± 0.04 | 14.17 ± 0.02 |
| Quintic sorted value, 4,099 | 6.641 ± 0.203 | 5.189 ± 0.315 | 4.782 ± 0.066 | 10.15 ± 1.09 | 50.56 ± 0.48 |
| Quintic sorted slope, 4,099 | 6.257 ± 0.421 | 4.740 ± 0.447 | 4.250 ± 0.133 | 8.219 ± 0.425 | 48.63 ± 0.45 |
| Quintic mixed value, 4,099 | 43.48 ± 0.19 | 30.80 ± 0.36 | 18.80 ± 0.44 | 88.81 ± 0.30 | 52.69 ± 0.35 |
| Quintic mixed slope, 4,099 | 37.89 ± 0.46 | 29.99 ± 0.31 | 18.29 ± 0.04 | 88.30 ± 0.43 | 50.69 ± 0.75 |
| Septic sorted value, 7 | 16.47 ± 0.16 | 13.00 ± 2.72 | 11.40 ± 0.11 | 5.475 ± 0.086 | 23.04 ± 0.27 |
| Septic sorted slope, 7 | 16.35 ± 0.12 | 12.13 ± 1.57 | 10.94 ± 0.04 | 5.132 ± 0.063 | 19.43 ± 0.34 |
| Septic mixed value, 7 | 20.82 ± 0.63 | 24.93 ± 0.80 | 17.56 ± 0.16 | 6.464 ± 0.071 | 23.19 ± 0.05 |
| Septic mixed slope, 7 | 20.49 ± 0.10 | 24.05 ± 0.10 | 17.42 ± 0.10 | 6.411 ± 0.073 | 18.68 ± 0.02 |
| Septic sorted value, 4,099 | 18.29 ± 0.63 | 14.17 ± 0.36 | 12.53 ± 0.63 | 5.909 ± 0.235 | 54.94 ± 0.82 |
| Septic sorted slope, 4,099 | 16.80 ± 0.07 | 11.85 ± 0.02 | 10.44 ± 0.02 | 5.414 ± 0.401 | 51.72 ± 1.86 |
| Septic mixed value, 4,099 | 97.24 ± 0.35 | 72.11 ± 0.06 | 42.92 ± 0.05 | 41.80 ± 1.03 | 57.75 ± 1.70 |
| Septic mixed slope, 4,099 | 86.67 ± 0.62 | 73.67 ± 0.64 | 42.85 ± 0.05 | 46.87 ± 4.36 | 54.59 ± 1.23 |

### Process variation

Within each of the three native processes, dividing the width-one
median by the width-four median for 4,099 knots gave 1.82–1.85
for PCHIP construction and 1.89–1.91 for Akima. The seven-knot
builds have few full groups and show little benefit. The width-eight
to scalar comparison is strongest for mixed queries. At 4,099 knots
scalar value lookup took 2.31–2.35 times as long as width eight
for quintic batches and 2.26–2.27 for septic. For sorted values
the ratios were 1.36–1.40 and 1.41–1.49 respectively. Sorted
batches already share the interval search across all the queries.

Process medians sometimes moved together by a factor of two across
all widths. For example, the three scalar quintic mixed-value runs at
4,099 knots measured 43.37, 95.72 and 43.41 ns, while width eight
measured 18.79, 40.76 and 18.62 ns. A pooled MAD can hide this spread.
The within-process ratios are more informative here. The earlier kernel
and Boost ran in separate processes, so the table alone cannot establish
a consistent advantage across executables.

## Clean snapshot

Rechecked the source manifest after an isolated Intel run. Formatting
left all 1,042 files unchanged and the package built successfully.
All 316 test tasks passed. The 313 suite summaries cover 1,595 cases
with no failures or skips. Three additional tasks use assertions. All
314 example tasks passed. The linked-deque runner retains its earlier
unused variable warning. Native blue1 and Apple execution remain open.
