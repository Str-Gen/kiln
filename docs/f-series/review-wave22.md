# F085–F088 · Closed real intervals

[API and limits](../real-intervals.md) · [Comparison](../references.md#boostinterval-enclosures) · [Driver](../../benchmarks/real_intervals.mojo)

## Rounding and dependencies

The pinned standard library supplies `sqrt`, explicit fused
multiply-add and `nextafter` on binary64 lanes. Use the same
compensated addition as the statistical kernels. FastTwoSum orders
the terms by magnitude and recovers the rounding error. The sign
of that error determines whether the rounded sum must move one
step toward an outer bound. Handle overflow on finite operands
separately so the inward bound stays finite.

For a product rounded to z, the residual is fma(a,b,−z). For division
by positive b, reverse the sign of fma(z,b,−a). For the square root
of x, reverse the sign of fma(z,z,−x). A nonzero residual gives the
direction even if rounded. When the residual rounds to zero near
underflow, compare integer significands and binary exponents using
the [exact product](../../src/datastructures/_exact_products.mojo)
decomposition. The product has at most 106 significand bits. At
magnitude at least 1e−289 the product's least significant position
already exceeds the minimum subnormal step, so an inexact residual
there cannot disappear.

Compute the four corners in each vectorized Horner step. Test all
ties for a rounded extremum because their residuals can have different
signs. Scalar retries cover exceptional groups. Native checks exercise
all endpoint orderings on a small grid, both signs of zero, infinite
limits, tiny nonzero results, overflow, split components, argument
dependence and shifted inputs with incomplete vector groups.

## Independent checks

Combine 15 individual values including both zeros, both signs of
the least subnormal and the largest finite magnitude with 13 intervals
including one-sided unbounded rays. Check all 784 pairs. For 15,000
more, start a 64-bit state at 20261226. Multiply by 6364136223846793005
and add 1442695040888963407 modulo 2⁶⁴. Reinterpret successive words
as binary64, clearing the low exponent bit when all exponent bits
are set. Use four values a,b,c,d per row, rotating among point pairs
(a,b), hulls of (a,b) and (c,d), then the hull of (a,c) against b.

All 15,784 rows agreed exactly with the rational model for twelve
interval results and twelve Boolean relations. Against Boost the
only differences occurred on 15 rows, in the quotient and its
first component. With [−2,0] over [0,4], the pinned
[division helper](https://github.com/boostorg/interval/blob/45c33f547d458f3177131010203db93724faedfb/include/boost/numeric/interval/detail/division.hpp)
returns the whole line when the numerator starts negative and ends
at zero. Every defined ratio is nonpositive. Kiln returns (−∞,0].
The analogous negative divisor gives [0,+∞). Keep both as fixtures.

## AMD timing

Use Mojo 1.3.0 (`421b1046`) with `--fp-mode contract=off` and
g++ 13.3 C++20 with `-O3 -march=x86-64-v3 -DNDEBUG` and the
[rounding flags](../references.md#boostinterval-enclosures).
Pin one logical CPU on a Threadripper PRO 9955WX. Use lengths 19,
257 and 2,053, two warmups and seven measurements in three processes,
max(2,16384//n) repetitions per measurement. Consume endpoint bits
or comparison results. Horner includes output allocation. All 1,638
checksums agreed including the initial scalar implementation. Below
are medians ± MAD in ns per batch of 2,053.

| Work | Kiln width 1 | Boost, state per operation | Boost, one guard per batch |
|---|---:|---:|---:|
| Hull and intersection | 1,703 ± 1 | 2,477 ± 9 | 2,451 ± 9 |
| Product, sum and quotient | 55,425 ± 56 | 169,516 ± 123 | 9,569 ± 7 |
| Split quotient and root of square | 35,881 ± 10 | 606,121 ± 6,126 | 35,326 ± 17 |
| Certain and possible order | 1,465 ± 11 | 418 ± 1 | 403 ± 1 |
| Degree-seven Horner | 264,047 ± 90 | 2,122,514 ± 44,230 | 91,581 ± 104 |

Changing Boost's rounding policy and saving state once for the
whole batch greatly reduced arithmetic costs. Scalar Kiln arithmetic
still costs more than that version. Horner at widths 2, 4 and 8 took
97,324 ± 40, 52,710 ± 74 and 31,502 ± 20 ns. All three also improved
on scalar at the two shorter sizes. The default uses the target
`Float64` lane count up to eight. Benchmark text was 58,000 bytes.

## Integration checks

Eight source programs ran in 4.0 seconds with four workers and ten
package clients including the existing distributions example and
tests ran in 5.6 seconds with five workers. The package measured
4,961,727 bytes. Formatting left 1,311 files unchanged. The lock stayed
unchanged. Compile probes rejected zero and sixteen lanes.
On AMD, 384 test runners and 382 examples passed, with 1,877 cases
in 381 summaries and three assertion programs. After removing an
unused loop index warning, the focused test and example passed
again. Generic x86-64 ran all 29 focused cases. The ten clients and
benchmark compiled for generic Linux AArch64. Intel and ARM
execution are pending.
