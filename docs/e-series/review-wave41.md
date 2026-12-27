# E161–E164 · Compile-time ratios

[API](../static-ratio.md) · [Comparison](../references.md#boostratio) · [Compile driver](../../benchmarks/static_ratio.mojo)

## Bounds and reduction

Compute both terms in signed 128-bit arithmetic. A normalized
numerator has magnitude at most 2⁶³ and its denominator is at most
2⁶³−1. Even the sum of two cross-products is bounded in magnitude
by 2¹²⁷−2⁶⁴. All magnitudes and both signs of their divisors are
representable. Divide by the signed greatest common divisor before
checking narrow bounds. This admits large cancelling factors and
avoids negating a signed minimum in its own type.

For the common tick use the gcd of the numerators over the lcm
of the positive denominators. Each denominator divides the lcm
and each numerator is a multiple of the gcd. At any prime,
the exponent in this tick is the smaller exponent in the
two fractions because the inputs were reduced. Thus no
larger tick divides both. Handle zero by the same formula
with canonical denominator one.

In Mojo 1.3.0 an early helper that mutated two `var` parameters
during constant evaluation returned zero for equal nonzero
operands. Copying immutable operands into separate local variables
gave the expected divisor. Check the divisor before use. Validate
the terms during construction to reject even an unused bad value.

## Checks

Use `std.math.gcd` and `lcm` on the shared machine-integer domain.
For arithmetic and ordering compare independently with runtime
`BigRational`. Include mixed signs, zeros, signed minima, large
cancellation, nested expressions and nearly equal neighbors.
Check that counts on the common grid are integral and coprime.
Ten separate negative programs reject invalid terms, a zero
divisor, overflow in all four operators and the common tick,
and an assignment between unequal constants.

The paired Boost.Ratio driver matched 256 generated pairs plus
two boundary cases repeated in each of four translation units.
Each row checked both constants, five operations and six predicates.
Keep `Int.min` in native tests because the C++ standard ratio
implementation constrains input magnitudes.

## Compile cost

The [driver](../../benchmarks/static_ratio.mojo) reduces 1, 16 or
64 pairs and prints a compile-time checksum. On a Threadripper
PRO 9955WX pin each build to a single logical CPU with Mojo 1.3.0
(`421b1046`) and g++ 13.3 in C++20 mode at `-O3 -march=x86-64-v3
-ffp-contract=off -DNDEBUG`. Measure wall time and maximum resident
set size with GNU time. The Mojo timings include Pixi startup.
The first invocation for each new source includes compilation.
A second and third invocation benefit from the Mojo compiler
cache. Keep these costs separate.

| Pairs | First Mojo build | Peak KiB | Repeat Mojo builds | First C++ build |
|---:|---:|---:|---:|---:|
| 1 | 1.84 s | 282,268 | 0.47 s | 0.16 s |
| 16 | 1.86 s | 295,200 | 0.47 s | 0.20 s |
| 64 | 1.99 s | 328,556 | 0.46–0.47 s | 0.30 s |

All nine checksums agreed. Executable text remained at 3,927
bytes for Mojo and 2,094 bytes for C++. The 64-pair Mojo LLVM
output had no 128-bit division or remainder. A runtime loop
would time handling of a constant result. There is no SIMD
workload here.

## Integration

Eight focused tasks took 3.1 seconds on four workers. Eight clients
of the precompiled package took 3.8 seconds on five. Formatting
left 1,449 files unchanged. The package measured 5,516,157 bytes.
The lock stayed unchanged. All 854 tasks passed in 332.8 seconds
on seven workers. The 428 runners covered 2,058 reported cases and
three standalone checks, alongside 426 examples. Generic x86-64
passed the 11 focused tests. The eight clients and driver compiled
for generic Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 650 relative links.
