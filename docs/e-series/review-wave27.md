# E105–E108 · Bounded distributions

[API and cost](../bounded-distributions.md) · [Reference procedure](../references.md#bounded-distribution-panels) · [Driver](../../benchmarks/bounded_distributions.mojo)

## Checks and stability

The standard library supplies `asin`, trigonometric functions, square
roots, fused operations and adjacent representable numbers. Kiln adds
the checked law interface and direct tail inverses. Tests use an
independent two-point Gauss rule for the polynomial densities and the
cosine substitution for arcsine. They check one-sided limits, both
endpoint modes, symmetry, shifted slices, invalid final lanes, empty
batches, monotone tails and quantiles, adjacent endpoints and intervals
whose width overflows. Beta tests include the polynomial (2,3) case,
half shapes, powers and equal shapes from 1e−100 to 1e200.

For a triangle from 0 to 1e300 with mode 1e−20, normalizing the short
side prematurely gave 2.2227463766670925e−22 at p=2⁻¹⁰⁷⁴. Scaling
the roots first gives 2.2227587494850776e−22. The reflected inverse
and a zero-mode limit have dedicated regressions.

All 164,480 comparisons on 8,224 rows met the preset tolerance after
reference checks. For finite v the bound is 2e−11 |v| plus eight
minimum subnormals. For interval quantiles with opposite-sign endpoints
use the larger absolute endpoint as the scale. Infinities must agree.
The worst result used 1.52% of the budget. Widths agreed exactly.
These are empirical checks. Endpoints on the panel use unit support.

At width one the default double comparison disagreed on 2,042 of
41,120 results. The 113-bit pass still differed on 1,227. Of these,
772 were triangular and 333 arcsine. For example, on [−1e−120,0] the
arcsine survivor near −3.035e−155 rounded to zero after forming a
near-unit ratio. Higher precision confirmed the positive result near
3.507e−18. All remaining 122 differences involved lower beta inverses
at shapes 3.125 and 0.125. The 150-decimal-digit adapter reported
69 failures. Bisection of the forward Boost CDF independently verified
all 257 lower inverses in that group.

## AMD timing

Use Mojo 1.3.0 (`421b1046`) with `--fp-mode contract=off`, g++ 13.3
C++20 `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG` and a pinned
logical CPU on a Threadripper PRO 9955WX. The
[shared timer](../../benchmarks/law_timing.mojo) includes output
allocation on checked laws and rotates widths. Use groups 0, 1, 3 and
7, lengths 13, 67 and 1,027, two warmups and seven measurements per
process, `max(2,512//n)` batches each and three processes. All 16,128
Kiln and 4,032 Boost checksums passed for the final run. The table
gives median ± MAD in microseconds per group 0 batch of 1,027.

| Query | Width 1 | Width 8 | Boost double |
|---|---:|---:|---:|
| Uniform density | 1.08 ± 0.01 | 0.47 ± 0.01 | 1.33 ± 0.00 |
| Uniform tails | 1.10 ± 0.01 | 1.02 ± 0.01 | 1.55 ± 0.00 |
| Triangular lower inverse | 6.03 ± 0.01 | 1.37 ± 0.00 | 2.82 ± 0.04 |
| Arcsine tails | 22.95 ± 0.02 | 3.05 ± 0.01 | 11.35 ± 0.09 |
| Arcsine upper inverse | 7.82 ± 0.01 | 6.46 ± 0.01 | 7.49 ± 0.04 |
| Beta density | 43.73 ± 0.04 | 6.07 ± 0.01 | 47.46 ± 0.04 |
| Beta tails | 87.45 ± 0.03 | 16.43 ± 0.03 | 242.21 ± 0.24 |
| Beta lower inverse | 729.64 ± 0.28 | 135.75 ± 0.11 | 682.06 ± 0.71 |

Caching the scaled side roots reduced the scalar triangular lower
inverse median from 7.61 ± 0.01 µs at this length. Some scalar calls
remain slower than Boost. Choose width by workload and CPU.

## Verification

Staged source `27e00713b388fc221db0a990d391ad889c817291` used the
unchanged lock. Formatting left 1,288 files unchanged. The package measured 5,097,022 bytes and the benchmark
text 352,524 bytes. The eight focused programs ran in 5.5 seconds
from source and 5.5 seconds as package clients, including compilation.
The full AMD run passed 372 test runners, 370 examples, 1,886 cases
in 369 summaries and three assertion programs. Separate probes
rejected widths 0 (stdlib constraint), 16 and 32. Generic x86-64 ran
the 12 focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and ARM execution are pending.
