# E185–E188 · Adaptive integration

[API](../adaptive-integration.md) · [Comparison](../references.md#boostodeint-adaptive-integration) · [Driver](../../benchmarks/adaptive_integration.mojo)

## Control and interpolation

The drivers and the existing controller use the same one-attempt
primitive. A rejected trial updates the proposal and leaves the time
and state unchanged. A successful trial swaps the candidate and
endpoint slope into place. Clipping directly supplies the target
to the final two stages. This matters when integrating from 10³⁰
to −1, where adding the rounded difference would give zero.

The grid cursor advances only when an observer returns successfully.
Each time is visited once, including duplicates. Construct an
independent dense snapshot only if a step contains a requested
interior time. Reuse a single output vector across calls. Interpolate
from the nearer endpoint, use a convex combination for lanes whose
endpoint difference overflows and combine equal slopes before
multiplication. The scalar component method and SIMD paths share
the same expressions. Endpoint observations use accepted values.

## Checks

All 1,024 endpoint clocks, 36,864 grid clocks and observer orders,
1,024 step-check masks and 1,024 observer error prefixes matched.
The native tests also check attempt accounting, no-progress and
rejection at adjacent clocks, invalid grids before any callback,
reverse time, exact equality with scalar dense samples, nested
observers and the state visible after an error.

Normalize each difference by max(1,|analytic value|). Require each
library to stay within 5 × 10⁻⁸ of the analytic solution and the pair
within 10⁻⁷. Across 379,139 values, including 10,247 endpoints,
304,858 differed after rounding. Both libraries stayed below
1.284 × 10⁻¹⁰ analytic error. The largest pairwise difference was
below 2.524 × 10⁻¹⁵. Step histories may differ. Four rejected builds
cover an unsupported width, a stale state borrow, a mutating observer
and a list of non-observers.

## Measurements

Use the [wave 42 compiler and CPU settings](review-wave42.md#measurements).
For dimensions 1, 3, 17, 65 and 257 set yᵢ = (((37i+9) mod 113)−52)/8.
Solve y′ = −y/4 from zero to one with initial step 0.5 and tolerances
10⁻¹⁰. Time adaptive endpoints and 257 dense observations. In the
list case accumulate time plus the matching initial component in
each of n observers over the same grid. For the counter take 1,024
claims resetting every n operations. Each of three processes uses
two warmup and seven measured batches, with max(2,⌊b/n⌋) repetitions
for b = 512, 256 and 1,024 respectively, or 64 for the counter.
All 1,680 checksums matched at the driver's resolution.

Median ± median absolute deviation in ns follows. The initial grid
allocated a new result for each interior sample. Final grids use
eight lanes.

| Workload | n | Initial | Final | Boost |
|---|---:|---:|---:|---:|
| Adaptive | 65 | 7,779 ± 14 | 7,812 ± 33 | 1,322 ± 11 |
| Dense grid | 65 | 37,984 ± 70 | 14,639 ± 27 | 7,678 ± 34 |
| Dense grid | 257 | 142,240 ± 1,953 | 50,897 ± 70 | 19,900 ± 45 |
| Step checks | 65 | 1,233 ± 1 | 1,231 ± 2 | 1,191 ± 1 |
| Observer list | 65 | 4,123 ± 6 | 4,299 ± 2 | 20,742 ± 25 |
| Observer list | 257 | 16,895 ± 23 | 26,350 ± 30 | 76,756 ± 33 |

At dimension 257 the final grid took 101,538, 77,032, 58,609 and
50,832 ns for widths 1, 2, 4 and 16 respectively. Boost's integrator
was faster on these cases. Its observer collection uses type-erased
callbacks while the native list specializes on one type. The list
itself was unchanged across the two Kiln builds. Treat the observed
timing variation as a limitation of whole-driver comparisons.

## Integration

Eight focused tasks took 4.9 seconds on four workers. Eight package
clients took 4.6 seconds on five. Formatting left 1,513 files
unchanged. The package measured 5,698,075 bytes. The lock stayed
unchanged. All 902 tasks passed in 349.2 seconds on seven workers.
The 452 runners covered 2,137 reported cases and three standalone
checks, alongside 450 examples. Generic x86-64 passed the 15
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 685 relative links.
