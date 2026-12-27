# E181–E184 · Explicit ODE methods

[API](../explicit-steps.md) · [Comparison](../references.md#boostodeint-explicit-steps) · [Driver](../../benchmarks/explicit_stepper.mojo)

## Stage arithmetic

Represent each Runge–Kutta row by its sum c and all coefficients
after the first contributing slope k. Compute c k plus the weighted
differences from k. For example, the last RK4 row starts at k₁
and adds (k₂−k₁)/3, (k₃−k₁)/3 and (k₄−k₁)/6.
The Cash–Karp difference row sums to zero. This formulation keeps
constant slopes unchanged at the final sum and gives an exact zero
estimate for a constant field. It also avoids forming 2.5 × 10³⁰⁸
in an intermediate stage on a representable constant-rate example.
Scaling by the actual step comes after combining derivatives.

For modified midpoint, take one Euler substep, then rotate the two
previous iterates using centered differences. Average the last pair
and add half the final substep times the last derivative. Halve the
two iterates separately on overflow. When the substep is subnormal,
halve its derivative instead to keep a nonzero increment.

Stage checks reuse the ordinary Dopri5 evaluator. Reset derivatives
to NaN before each call. Check the returned length before vector
loads. A previously resized scratch buffer is restored before reuse.
Only completed finite candidates replace the accepted vector.

## Checks

The independent tests check stage order, polynomial exactness, step
halving, analytic decay, a coupled oscillator, negative time,
1,000-point advances, observer failure and recovery after a malformed
derivative. Construct the smallest subnormal from its bits. The
pinned compiler's `ldexp(1,−1074)` probe produced a large negative
value on the measured host. Four negative builds reject width three,
a raising derivative and borrows of state or error across a mutation.

All 180,164 discrete and clock fields matched exactly. For single
steps use 128 times binary64 epsilon times max(1,|reference|).
Use 64 times epsilon times max(1,|initial component|) for the
embedded difference and 2,048 times epsilon times max(1,|reference|)
for the grid. Of 901,922 bounded values, 587,133 differed after
rounding. The largest difference consumed 1.57% of its budget.
All rows passed the predeclared limits.

## Measurements

Use the [wave 42 compiler and CPU settings](review-wave42.md#measurements).
For dimensions 3, 17, 65, 257 and 1,027 initialize coordinate i with
(((37i+9) mod 113)−52)/8 and solve y′ = t/2 − y/4 starting at
time zero. Include construction and eight steps of 1/16. Consume
the last coordinate and, where applicable, the last estimate or
the sum of observed last coordinates. Three processes each ran
two warmup and seven measured batches of max(2,⌊8192/n⌋) repetitions.
All 5,775 checksums agreed at the driver's resolution.

Median ± median absolute deviation in ns at 1,027 components follows.
The initial scalar used direct weighted sums and scalar validation.

| Workload | Initial scalar | Final scalar | 16 lanes | Boost |
|---|---:|---:|---:|---:|
| RK4 | 39,846 ± 163 | 36,192 ± 220 | 12,758 ± 57 | 5,281 ± 16 |
| Midpoint, 2 substeps | 29,961 ± 413 | 30,427 ± 129 | 9,662 ± 73 | 4,321 ± 10 |
| Midpoint, 8 substeps | 77,038 ± 474 | 75,588 ± 235 | 24,486 ± 130 | 12,377 ± 57 |
| Cash–Karp | 84,930 ± 238 | 71,949 ± 235 | 25,088 ± 156 | 14,322 ± 44 |
| Observed RK4 grid | 39,923 ± 389 | 36,249 ± 308 | 12,523 ± 76 | 5,138 ± 13 |

Boost was faster here. Kiln checks every stage and initializes its
derivative memory before every callback. At dimension three RK4 took
488 ns scalar and 480 ns with width 16, where all three components
use the scalar remainder. The combined driver grew from 57,955
to 132,407 bytes of text across all widths.

## Integration

Eight focused tasks took 4.9 seconds on four workers. Eight package
clients took 4.6 seconds on five. Formatting left 1,503 files
unchanged. The package measured 5,675,988 bytes. The lock stayed
unchanged. All 894 tasks passed in 347.6 seconds on seven workers.
The 448 runners covered 2,122 reported cases and three standalone
checks, alongside 446 examples. Generic x86-64 passed the 15
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 679 relative links.
